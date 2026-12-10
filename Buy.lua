-- La subasta: escaneo rápido de precios al abrirla, precio real de lo que
-- enseña la tira y compra con un clic.
-- Empezar una compra (StartCommoditiesPurchase, PlaceBid) necesita una
-- pulsación del jugador, así que cada clic en "Comprar" compra una sola cosa:
-- primero el cajón y después el relleno. La confirmación de una mercancía sí
-- puede ir sola cuando el precio no ha subido.
local _, ns = ...
local L = ns.L

local queue, queued = {}, {} -- ids pendientes de consultar
local current                -- id que se está consultando
local results = {}           -- id -> { commodity = bool, list = { { unit, qty, auctionID, buyout } } } (más barato primero)
local pending                -- compra en curso: { id, qty, expected, commodity, before }
local scan                   -- escaneo rápido en curso: { batches, i, waiting, prices }
local raised                 -- el precio subió: { id, qty, total }; el siguiente clic paga

local function AH() return _G.C_AuctionHouse end
local function Ready()
    local ah = AH()
    return ah and (not ah.IsThrottledMessageSystemReady or ah.IsThrottledMessageSystemReady())
end
local function Count(id)
    local f = (C_Item and C_Item.GetItemCount) or GetItemCount
    return f and f(id) or 0
end
ns.Count = Count

local function Sorts()
    local order = Enum and Enum.AuctionHouseSortOrder and Enum.AuctionHouseSortOrder.Price or 0
    return { { sortOrder = order, reverseSort = false } }
end

local Pump

-- Fin del escaneo rápido: los precios mínimos se guardan para el tooltip y
-- para la próxima vez.
local function FinishScan()
    local db = ns.db
    db.prices, db.scanned = scan.prices, GetServerTime()
    scan = nil
    ns.InvalidateRank()
    ns.Update()
end

-- Siguiente tanda del escaneo rápido (50 objetos por consulta).
local function ScanNext()
    if scan.waiting then return end
    local batch = scan.batches[scan.i]
    if not batch then return FinishScan() end
    scan.waiting = scan.i
    AH().SearchForItemKeys(batch, Sorts())
    local i, s = scan.i, scan
    C_Timer.After(10, function() -- si la subasta no contesta, se pasa a la siguiente tanda
        if scan == s and s.waiting == i then
            s.waiting, s.i = nil, i + 1
            Pump()
        end
    end)
    ns.Update()
end

-- Escaneo rápido: el precio mínimo de los 30 cajones y sus fardos en 3
-- consultas (SearchForItemKeys con todos los ids). No se repite si el último
-- tiene menos de 5 minutos.
function ns.StartScan()
    local db = ns.db
    if scan or not AH() or not AH().SearchForItemKeys then return end
    if db.scanned and GetServerTime() - db.scanned < 300 then return end
    local batches, batch = {}, {}
    for id in pairs(ns.WANTED) do
        batch[#batch + 1] = AH().MakeItemKey(id)
        if #batch == 50 then
            batches[#batches + 1], batch = batch, {}
        end
    end
    if #batch > 0 then batches[#batches + 1] = batch end
    scan = { batches = batches, i = 1, prices = {} }
    Pump()
end

function ns.Scanning() return scan and math.min(scan.i, #scan.batches), scan and #scan.batches end

local function OnBrowseResults()
    if not scan or not scan.waiting then return end
    local ah = AH()
    for _, r in ipairs(ah.GetBrowseResults() or {}) do
        local id = r.itemKey and r.itemKey.itemID
        if id and ns.WANTED[id] and r.minPrice and r.minPrice > 0 and (r.totalQuantity or 1) > 0 then
            scan.prices[id] = r.minPrice
        end
    end
    if ah.HasFullBrowseResults and not ah.HasFullBrowseResults() then
        ah.RequestMoreBrowseResults()
        return
    end
    scan.waiting, scan.i = nil, scan.i + 1
    Pump()
end

function Pump()
    if not Ready() then return end
    if scan then return ScanNext() end -- primero el escaneo; luego los precios exactos
    if current or #queue == 0 then return end
    local id = table.remove(queue, 1)
    queued[id] = nil
    current = id
    AH().SendSearchQuery(AH().MakeItemKey(id), Sorts(), true)
    -- Si la subasta no contesta, se pasa al siguiente.
    C_Timer.After(5, function()
        if current == id then
            current = nil
            Pump()
        end
    end)
end

-- Pide el precio real de estos objetos (solo los que aún no tiene).
function ns.Check(ids)
    for _, id in ipairs(ids) do
        if not results[id] and not queued[id] and current ~= id then
            queued[id] = true
            queue[#queue + 1] = id
        end
    end
    Pump()
end

function ns.Checking() return (current and 1 or 0) + #queue end
function ns.Checked(id) return results[id] ~= nil end
function ns.Raised(id) return raised and raised.id == id and raised.total or nil end

local function Store(id, commodity, list)
    if not ns.WANTED[id] then return end -- búsquedas de otros (la propia subasta, Auctionator)
    table.sort(list, function(a, b) return a.unit < b.unit end)
    results[id] = { commodity = commodity, list = list }
    ns.live[id] = list[1] and list[1].unit or nil
    ns.InvalidateRank()
    if current == id then current = nil end
    Pump()
    ns.Update()
end

local function OnCommodityResults(id)
    local ah, list = AH(), {}
    for i = 1, ah.GetNumCommoditySearchResults(id) or 0 do
        local r = ah.GetCommoditySearchResultInfo(id, i)
        local qty = r and (r.quantity or 0) - (r.numOwnerItems or 0)
        if qty and qty > 0 and r.unitPrice then list[#list + 1] = { unit = r.unitPrice, qty = qty } end
    end
    Store(id, true, list)
end

local function OnItemResults(key)
    local ah, id, list = AH(), key and key.itemID, {}
    if not id then return end
    for i = 1, ah.GetNumItemSearchResults(key) or 0 do
        local r = ah.GetItemSearchResultInfo(key, i)
        if r and r.buyoutAmount and r.auctionID and not r.containsOwnerItem then
            local qty = r.quantity or 1
            list[#list + 1] = { unit = r.buyoutAmount / qty, qty = qty, auctionID = r.auctionID, buyout = r.buyoutAmount }
        end
    end
    Store(id, false, list)
end

-- Coste real de comprar qty unidades (las más baratas primero) y si hay bastantes.
function ns.Quote(id, qty)
    local r = results[id]
    if not r then return nil, false end
    local total, left = 0, qty
    for _, l in ipairs(r.list) do
        local take = math.min(left, l.qty)
        total, left = total + take * l.unit, left - take
        if left <= 0 then return total, true end
    end
    return total, false
end

-- Compra qty unidades de id. Se llama desde el clic del jugador.
function ns.Buy(id, qty)
    local ah = AH()
    if raised and raised.id == id then -- el jugador acepta el precio nuevo
        ah.ConfirmCommoditiesPurchase(id, raised.qty)
        raised = nil
        return
    end
    if pending then return ns.Print(L.BUSY) end
    local r = results[id]
    local total, enough = ns.Quote(id, qty)
    if not r or not total then return ns.Print(L.NOT_CHECKED) end
    if not enough then return ns.Print(L.NOT_ENOUGH) end
    if r.commodity then
        pending = { id = id, qty = qty, expected = total, commodity = true }
        ah.StartCommoditiesPurchase(id, qty)
    else
        local l = r.list[1] -- objeto suelto: una subasta por clic
        pending = { id = id, qty = l.qty, expected = l.buyout, before = Count(id) }
        ah.PlaceBid(l.auctionID, l.buyout)
    end
    -- Si la subasta no dice nada, la tira no se queda bloqueada.
    local p = pending
    C_Timer.After(15, function()
        if pending == p then
            pending, raised = nil, nil
            ns.Update()
        end
    end)
end

local function Done(ok)
    local p = pending
    pending, raised = nil, nil
    if not p then return end
    if ok then
        ns.Print(string.format(L.BOUGHT, p.qty, ns.ItemName(p.id) or "?", ns.Money(p.expected)))
    else
        ns.Print(L.FAILED)
    end
    results[p.id] = nil -- las subastas han cambiado: se vuelve a mirar
    ns.Check({ p.id })
    ns.Update()
end

function ns.OnAuctionEvent(event, ...)
    if event == "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED" then
        OnBrowseResults()
    elseif event == "COMMODITY_SEARCH_RESULTS_UPDATED" then
        OnCommodityResults(...)
    elseif event == "ITEM_SEARCH_RESULTS_UPDATED" then
        OnItemResults(...)
    elseif event == "AUCTION_HOUSE_THROTTLED_SYSTEM_READY" then
        Pump()
    elseif event == "COMMODITY_PRICE_UPDATED" then
        local _, total = ...
        if not pending or not pending.commodity or not total then return end
        if total <= pending.expected * 1.05 + 100 then
            AH().ConfirmCommoditiesPurchase(pending.id, pending.qty)
        else
            raised = { id = pending.id, qty = pending.qty, total = total }
            pending.expected = total
            ns.Print(string.format(L.PRICE_UP, ns.Money(total)))
            ns.Update()
        end
    elseif event == "COMMODITY_PRICE_UNAVAILABLE" or event == "COMMODITY_PURCHASE_FAILED"
        or event == "AUCTION_HOUSE_SHOW_ERROR" then
        Done(false)
    elseif event == "COMMODITY_PURCHASE_SUCCEEDED" then
        Done(true)
    elseif event == "BAG_UPDATE_DELAYED" then
        if pending and not pending.commodity and Count(pending.id) > pending.before then Done(true) end
        ns.Update()
    elseif event == "AUCTION_HOUSE_CLOSED" then
        if pending and pending.commodity and AH().CancelCommoditiesPurchase then AH().CancelCommoditiesPurchase() end
        wipe(queue)
        wipe(queued)
        wipe(results)
        wipe(ns.live)
        current, pending, raised, scan = nil, nil, nil, nil
        ns.InvalidateRank()
    end
end

ns.AUCTION_EVENTS = { "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", "COMMODITY_SEARCH_RESULTS_UPDATED", "ITEM_SEARCH_RESULTS_UPDATED",
    "AUCTION_HOUSE_THROTTLED_SYSTEM_READY", "COMMODITY_PRICE_UPDATED", "COMMODITY_PRICE_UNAVAILABLE",
    "COMMODITY_PURCHASE_SUCCEEDED", "COMMODITY_PURCHASE_FAILED", "AUCTION_HOUSE_SHOW_ERROR",
    "BAG_UPDATE_DELAYED", "AUCTION_HOUSE_CLOSED" }
