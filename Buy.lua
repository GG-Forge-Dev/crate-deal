-- La subasta: escaneo rápido de precios al abrirla, precio real de lo que
-- enseña la tira y compra en pasos confirmados: "(1/2) ¿Comprar 1x cajón?" y
-- "(2/2) ¿Comprar 10x relleno?".
-- Empezar una compra (StartCommoditiesPurchase, PlaceBid) necesita una
-- pulsación del jugador: se hace desde el botón "Comprar" de la ventana de cada
-- paso. La confirmación de una mercancía sí puede ir sola cuando el precio no
-- ha subido.
-- Lo comprado llega al correo, no a las bolsas: se cuenta como tuyo hasta que
-- lo recoges, para no comprar otro cajón.
local _, ns = ...
local L = ns.L
local Log = ns.Log or function() end

local queue, queued = {}, {} -- ids pendientes de consultar
local current                -- búsqueda en curso: { id, key }
local tries = {}             -- id -> búsquedas enviadas (se deja a las 2 sin respuesta)
local results = {}           -- id -> { commodity = bool, list = { { unit, qty, auctionID, buyout } } } (más barato primero)
local pending                -- compra en curso: { id, qty, expected, commodity, before }
local scan                   -- escaneo rápido en curso: { batches, i, waiting, prices, total }
local raised                 -- el precio subió: { id, qty, total }; se pregunta otra vez
local plan                   -- compra en pasos: { steps = { { id, qty } }, i, text, waiting, reshown }
local bought = {}            -- id -> { base, qty }: comprado y aún en el correo

local function AH() return _G.C_AuctionHouse end
local function Ready()
    local ah = AH()
    return ah and (not ah.IsThrottledMessageSystemReady or ah.IsThrottledMessageSystemReady())
end

-- Bolsas y banco.
local function RawCount(id)
    local f = (C_Item and C_Item.GetItemCount) or GetItemCount
    return f and f(id, true) or 0
end

-- Lo que tienes, contando lo comprado que aún está en el correo.
local function Count(id)
    local n, b = RawCount(id), bought[id]
    if b then
        if n >= b.base + b.qty then bought[id] = nil else n = b.base + b.qty end
    end
    return n
end
ns.Count = Count

local function Sorts()
    local order = Enum and Enum.AuctionHouseSortOrder and Enum.AuctionHouseSortOrder.Price or 0
    return { { sortOrder = order, reverseSort = false } }
end

local Pump, AskStep, CancelPlan

-- La subasta no siempre está libre (ni avisa siempre cuando lo vuelve a estar):
-- se reintenta en un momento.
local retry
local function RetrySoon()
    if retry then return end
    retry = true
    C_Timer.After(0.3, function()
        retry = false
        Pump()
    end)
end

------------------------------------------------------------------------
-- Escaneo rápido
------------------------------------------------------------------------

-- Fin del escaneo rápido: sus precios mínimos valen hasta cerrar la subasta.
local function FinishScan()
    wipe(ns.scanned)
    local n = 0
    for id, price in pairs(scan.prices) do
        ns.scanned[id] = price
        n = n + 1
    end
    Log("escaneo terminado: %d de %d objetos con precio", n, scan.total)
    scan = nil
    ns.InvalidateRank()
    Pump()
    ns.Update()
end

-- Siguiente tanda del escaneo rápido (50 objetos por consulta).
local function ScanNext()
    if scan.waiting then return end
    local batch = scan.batches[scan.i]
    if not batch then return FinishScan() end
    scan.waiting = scan.i
    Log("escaneo: tanda %d/%d (%d objetos)", scan.i, #scan.batches, #batch)
    AH().SearchForItemKeys(batch, Sorts())
    local i, s = scan.i, scan
    C_Timer.After(10, function() -- si la subasta no contesta, se pasa a la siguiente tanda
        if scan == s and s.waiting == i then
            Log("escaneo: la tanda %d no contestó en 10 s", i)
            s.waiting, s.i = nil, i + 1
            Pump()
        end
    end)
    ns.Update()
end

-- Escaneo rápido: el precio mínimo de los 30 cajones y sus fardos en 3
-- consultas (SearchForItemKeys con todos los ids). Cada vez que abres la
-- subasta, con Actualizar y después de comprar.
function ns.StartScan(why)
    if scan or not AH() or not AH().SearchForItemKeys then return end
    local batches, batch = {}, {}
    for id in pairs(ns.WANTED) do
        batch[#batch + 1] = AH().MakeItemKey(id)
        if #batch == 50 then
            batches[#batches + 1], batch = batch, {}
        end
    end
    if #batch > 0 then batches[#batches + 1] = batch end
    local total = 0
    for _, b in ipairs(batches) do total = total + #b end
    scan = { batches = batches, i = 1, prices = {}, total = total }
    Log("escaneo: empieza (%s), %d objetos en %d tandas", why or "al abrir", total, #batches)
    Pump()
end

function ns.Scanning() return scan and math.min(scan.i, #scan.batches), scan and #scan.batches end

local function OnBrowseResults()
    if not scan or not scan.waiting then return end
    local ah = AH()
    local list = ah.GetBrowseResults() or {}
    Log("escaneo: %d resultados en la tanda %d", #list, scan.i)
    for _, r in ipairs(list) do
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

------------------------------------------------------------------------
-- Precio exacto de un objeto
------------------------------------------------------------------------

local function Store(id, commodity, list)
    if not ns.WANTED[id] then return end -- búsquedas de otros (la propia subasta, otros addons)
    table.sort(list, function(a, b) return a.unit < b.unit end)
    results[id] = { commodity = commodity, list = list }
    ns.live[id] = list[1] and list[1].unit or nil
    Log("precio exacto: %d %s, %d subastas, la más barata %s x%s", id, commodity and "mercancía" or "objeto",
        #list, tostring(list[1] and list[1].unit), tostring(list[1] and list[1].qty))
    ns.InvalidateRank()
    if current and current.id == id then
        current = nil
        tries[id] = nil
    end
    if plan and plan.waiting and plan.steps[plan.i].id == id then AskStep() end
    Pump()
    ns.Update()
end

local function ReadCommodity(id)
    local ah, list = AH(), {}
    for i = 1, ah.GetNumCommoditySearchResults(id) or 0 do
        local r = ah.GetCommoditySearchResultInfo(id, i)
        local qty = r and (r.quantity or 0) - (r.numOwnerItems or 0)
        if qty and qty > 0 and r.unitPrice then list[#list + 1] = { unit = r.unitPrice, qty = qty } end
    end
    Store(id, true, list)
end

local function ReadItem(key)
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

-- La búsqueda en curso ya tiene resultados aunque la subasta no haya avisado
-- (pasa después de comprar): se leen.
local function Poll(c)
    local ah = AH()
    if not ah.HasSearchResults or not ah.HasSearchResults(c.key) then return false end
    local info = ah.GetItemKeyInfo and ah.GetItemKeyInfo(c.key)
    local commodity = info and info.isCommodity
    if commodity == nil then commodity = (ah.GetNumCommoditySearchResults(c.id) or 0) > 0 end
    Log("precio exacto: %d leído sin aviso de la subasta", c.id)
    if commodity then ReadCommodity(c.id) else ReadItem(c.key) end
    return true
end

local function GaveUp(id)
    Log("precio exacto: %d no contestó (intento %d)", id, tries[id] or 0)
    current = nil
    if (tries[id] or 0) < 2 then
        ns.Check({ id })
    elseif plan and plan.waiting and plan.steps[plan.i].id == id then
        CancelPlan(L.NOT_CHECKED)
    end
    Pump()
    ns.Update()
end

function Pump()
    if not scan and (current or #queue == 0) then return end
    if not Ready() then return RetrySoon() end
    if scan then return ScanNext() end -- primero el escaneo; luego los precios exactos
    local id = table.remove(queue, 1)
    queued[id] = nil
    tries[id] = (tries[id] or 0) + 1
    local c = { id = id, key = AH().MakeItemKey(id) }
    current = c
    Log("precio exacto: busca %d (%s), quedan %d", id, ns.ItemName(id) or "?", #queue)
    AH().SendSearchQuery(c.key, Sorts(), true)
    -- Cada medio segundo mira si ya hay resultados; a los 8 s lo deja.
    local polls = 0
    local function Tick()
        if current ~= c then return end
        polls = polls + 1
        if Poll(c) then return end
        if polls >= 16 then return GaveUp(id) end
        C_Timer.After(0.5, Tick)
    end
    C_Timer.After(0.5, Tick)
end

-- Pide el precio real de estos objetos (solo los que aún no tiene).
function ns.Check(ids)
    for _, id in ipairs(ids) do
        if not results[id] and not queued[id] and not (current and current.id == id) and (tries[id] or 0) < 2 then
            queued[id] = true
            queue[#queue + 1] = id
        end
    end
    Pump()
end

function ns.Checking() return (current and 1 or 0) + #queue end
function ns.Checked(id) return results[id] ~= nil end

-- Ocupado: escaneando, buscando precios o comprando. Mientras, la tira no
-- deja hacer nada.
function ns.Busy()
    return scan ~= nil or current ~= nil or #queue > 0 or plan ~= nil or pending ~= nil
end
function ns.Buying() return plan ~= nil or pending ~= nil end

-- Vuelve a buscar todo: escaneo rápido y después el precio exacto de lo que
-- enseña la tira.
local function Refresh(why)
    Log("actualizar: %s", why)
    wipe(queue)
    wipe(queued)
    wipe(results)
    wipe(tries)
    wipe(ns.live)
    current = nil
    ns.InvalidateRank()
    ns.StartScan(why)
    ns.Update()
end

-- Botón Actualizar: no hace nada si ya está ocupado.
function ns.Refresh()
    if ns.Busy() then return Log("actualizar: ignorado, ocupado") end
    Refresh("botón")
end

-- Coste real de comprar qty unidades y si hay bastantes. Una mercancía se paga
-- toda al precio del tramo más caro que hace falta (lo cobra así el servidor:
-- 10 a 435 y 10 a 590 = 20 x 590); un objeto suelto, subasta a subasta.
function ns.Quote(id, qty)
    local r = results[id]
    if not r then return nil, false end
    local total, left = 0, qty
    for _, l in ipairs(r.list) do
        local take = math.min(left, l.qty)
        total, left = total + take * l.unit, left - take
        if left <= 0 then return r.commodity and qty * l.unit or total, true end
    end
    return total, false
end

------------------------------------------------------------------------
-- Compra
------------------------------------------------------------------------

local Done

-- Empieza a comprar qty unidades de id. Se llama desde el clic en "Comprar" de
-- la ventana del paso. Devuelve true si la compra está en marcha.
function ns.Buy(id, qty)
    local ah = AH()
    Log("comprar: %d (%s) x%d", id, ns.ItemName(id) or "?", qty)
    if raised and raised.id == id then -- aceptas el precio nuevo
        Log("acepta el precio nuevo %d: ConfirmCommoditiesPurchase(%d, %d)", raised.total, id, raised.qty)
        ah.ConfirmCommoditiesPurchase(id, raised.qty)
        raised = nil
        return true
    end
    if pending then Log("ocupado: ya hay una compra"); ns.Print(L.BUSY); return false end
    local r = results[id]
    local total, enough = ns.Quote(id, qty)
    if not r or not total then Log("sin precio exacto todavía"); ns.Print(L.NOT_CHECKED); return false end
    if not enough then Log("no hay bastantes: %d", qty); ns.Print(L.NOT_ENOUGH); return false end
    local p
    if r.commodity then
        p = { id = id, qty = qty, expected = total, commodity = true, before = RawCount(id) }
        pending = p
        Log("StartCommoditiesPurchase(%d, %d), esperado %d", id, qty, total)
        ah.StartCommoditiesPurchase(id, qty)
    else
        local l = r.list[1] -- objeto suelto: una subasta por clic
        p = { id = id, qty = l.qty, expected = l.buyout, before = RawCount(id) }
        pending = p
        Log("PlaceBid(subasta %s, %d) x%d", tostring(l.auctionID), l.buyout, l.qty)
        ah.PlaceBid(l.auctionID, l.buyout)
        -- La subasta no avisa cuando ganas una puja: si en 1 s no hay error, está comprado.
        C_Timer.After(1, function()
            if pending == p then Done(true) end
        end)
    end
    -- Si la subasta no dice nada, la tira no se queda bloqueada.
    C_Timer.After(15, function()
        if pending == p then
            Log("compra: la subasta no dijo nada en 15 s")
            pending, raised = nil, nil
            plan = nil
            Refresh("compra sin respuesta")
        end
    end)
    ns.Update()
    return true
end

-- Ventana de confirmación de cada paso. Se abre un instante después: abierta
-- desde el botón de otra ventana, esa la cerraría.
local function Popup(text)
    if not StaticPopupDialogs.CRATEDEAL_BUY then
        StaticPopupDialogs.CRATEDEAL_BUY = {
            text = "%s",
            button1 = L.BUY,
            button2 = CANCEL,
            OnAccept = function() ns.AcceptStep() end,
            OnCancel = function(_, _, reason)
                -- Otra ventana la ha tapado: se vuelve a abrir (hasta 3 veces).
                if reason == "override" and plan and plan.text and (plan.reshown or 0) < 3 then
                    plan.reshown = (plan.reshown or 0) + 1
                    Popup(plan.text)
                else
                    CancelPlan()
                end
            end,
            timeout = 0,
            whileDead = 1,
            hideOnEscape = 1,
            preferredIndex = 3,
        }
    end
    C_Timer.After(0.05, function()
        if plan and plan.text == text then StaticPopup_Show("CRATEDEAL_BUY", text) end
    end)
end

-- Pregunta por el paso actual; si aún no sabe su precio exacto, lo busca y
-- pregunta cuando llega.
function AskStep()
    local step = plan.steps[plan.i]
    local total, enough = ns.Quote(step.id, step.qty)
    if not total then
        plan.waiting = true
        Log("plan: paso %d/%d espera el precio de %d", plan.i, #plan.steps, step.id)
        ns.Check({ step.id })
        return
    end
    plan.waiting = nil
    if not enough then return CancelPlan(L.NOT_ENOUGH) end
    if GetMoney() < total then return CancelPlan(L.NO_GOLD) end
    plan.text = string.format(L.CONFIRM, plan.i, #plan.steps, step.qty, ns.ItemName(step.id) or "?", ns.Money(total))
    Log("plan: pregunta paso %d/%d: %dx %d por %d", plan.i, #plan.steps, step.qty, step.id, total)
    Popup(plan.text)
    ns.Update()
end

function CancelPlan(msg)
    if not plan then return end
    Log("plan: cancelado%s", msg and (" (" .. msg .. ")") or "")
    plan = nil
    if pending and pending.commodity and AH() and AH().CancelCommoditiesPurchase then
        AH().CancelCommoditiesPurchase()
        pending = nil
    end
    raised = nil
    if StaticPopup_Hide then StaticPopup_Hide("CRATEDEAL_BUY") end
    if msg then ns.Print(msg) end
    ns.Update()
end

-- Clic en "Comprar" de la ventana: aquí está la pulsación que pide la subasta.
function ns.AcceptStep()
    if not plan then return end
    plan.text = nil
    local step = plan.steps[plan.i]
    if not ns.Buy(step.id, step.qty) then CancelPlan() end
end

-- Lo que compra el botón de una fila. Si algún cajón tuyo de ese tipo está sin
-- relleno, solo el relleno que le falta; si no, un cajón más y su relleno,
-- descontando el material que te sobra. Cuenta lo que hay en el correo.
function ns.Steps(row)
    local crates, have = Count(row.crate.id), Count(row.fill.id)
    local owed = crates * row.fill.qty - have
    if owed > 0 then return { { id = row.fill.id, qty = owed } } end
    local steps = { { id = row.crate.id, qty = 1 } }
    local need = row.fill.qty + owed -- owed <= 0: lo que sobra
    if need > 0 then steps[2] = { id = row.fill.id, qty = need } end
    return steps
end

-- Botón de una fila: prepara los pasos y pregunta por el primero.
function ns.StartPlan(row)
    if plan or pending then return ns.Print(L.BUSY) end
    local steps = ns.Steps(row)
    Log("plan: cajón %d (tienes %d), relleno %dx %d (tienes %d): %d pasos", row.crate.id, Count(row.crate.id),
        row.fill.qty, row.fill.id, Count(row.fill.id), #steps)
    plan = { steps = steps, i = 1 }
    AskStep()
end

function Done(ok)
    local p = pending
    pending, raised = nil, nil
    if not p then return end
    Log("compra %s: %d x%d por %d", ok and "hecha" or "fallida", p.id, p.qty, p.expected)
    if ok then
        ns.Print(string.format(L.BOUGHT, p.qty, ns.ItemName(p.id) or "?", ns.Money(p.expected)))
        local b = bought[p.id] or { base = p.before, qty = 0 }
        b.qty = b.qty + p.qty
        bought[p.id] = b
    else
        ns.Print(L.FAILED)
    end
    results[p.id], ns.live[p.id] = nil, nil
    if ok and plan then
        local step = plan.steps[plan.i]
        if step.id == p.id and p.qty < step.qty then
            step.qty = step.qty - p.qty -- objeto suelto: faltan más subastas
        else
            plan.i = plan.i + 1
        end
        local nextStep = plan.steps[plan.i]
        if nextStep then
            -- Precio fresco del siguiente paso antes de preguntar.
            results[nextStep.id], ns.live[nextStep.id], tries[nextStep.id] = nil, nil, nil
            AskStep()
            ns.Update()
            return
        end
    end
    plan = nil
    -- Las subastas han cambiado: se vuelve a buscar todo.
    Refresh(ok and "después de comprar" or "después de un fallo")
end

function ns.OnAuctionEvent(event, ...)
    if event == "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED" then
        OnBrowseResults()
    elseif event == "COMMODITY_SEARCH_RESULTS_UPDATED" or event == "COMMODITY_SEARCH_RESULTS_ADDED" then
        -- La subasta avisa dos veces por búsqueda: la segunda ya no hace falta.
        local id = ...
        if ns.WANTED[id] and not (event == "COMMODITY_SEARCH_RESULTS_ADDED" and results[id]) then ReadCommodity(id) end
    elseif event == "ITEM_SEARCH_RESULTS_UPDATED" or event == "ITEM_SEARCH_RESULTS_ADDED" then
        local key = ...
        local id = key and key.itemID
        if id and ns.WANTED[id] and not (event == "ITEM_SEARCH_RESULTS_ADDED" and results[id]) then ReadItem(key) end
    elseif event == "AUCTION_HOUSE_THROTTLED_SYSTEM_READY" then
        Pump()
    elseif event == "AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED" then
        -- La subasta estaba ocupada y tiró la petición: se vuelve a mandar.
        Log("la subasta tiró una petición")
        if current then
            local id = current.id
            current = nil
            tries[id] = math.max(0, (tries[id] or 1) - 1)
            table.insert(queue, 1, id)
            queued[id] = true
        end
        if scan and scan.waiting then scan.waiting = nil end
        RetrySoon()
    elseif event == "COMMODITY_PRICE_UPDATED" then
        local unit, total = ...
        Log("COMMODITY_PRICE_UPDATED unidad %s total %s (esperado %s)", tostring(unit), tostring(total),
            tostring(pending and pending.expected))
        if not pending or not pending.commodity then return end
        if type(total) ~= "number" and type(unit) == "number" then total = unit * pending.qty end
        if not total then return end
        if total <= pending.expected * 1.05 + 100 then
            pending.expected = total -- lo que de verdad se paga
            Log("ConfirmCommoditiesPurchase(%d, %d)", pending.id, pending.qty)
            AH().ConfirmCommoditiesPurchase(pending.id, pending.qty)
        else
            Log("el precio ha subido: se pregunta otra vez")
            raised = { id = pending.id, qty = pending.qty, total = total }
            pending.expected = total
            if plan then
                plan.text = string.format(L.CONFIRM_UP, plan.i, #plan.steps, pending.qty,
                    ns.ItemName(pending.id) or "?", ns.Money(total))
                Popup(plan.text)
            end
            ns.Update()
        end
    elseif event == "COMMODITY_PRICE_UNAVAILABLE" or event == "COMMODITY_PURCHASE_FAILED"
        or event == "AUCTION_HOUSE_SHOW_ERROR" then
        Log("%s %s", event, tostring((...)))
        if pending then
            plan = nil
            Done(false)
        end
    elseif event == "COMMODITY_PURCHASE_SUCCEEDED" then
        Log("COMMODITY_PURCHASE_SUCCEEDED")
        Done(true)
    elseif event == "AUCTION_HOUSE_PURCHASE_COMPLETED" then
        Log("AUCTION_HOUSE_PURCHASE_COMPLETED")
        if pending and not pending.commodity then Done(true) end
    elseif event == "BAG_UPDATE_DELAYED" then
        ns.Update()
    elseif event == "AUCTION_HOUSE_CLOSED" then
        Log("subasta cerrada%s", (plan or pending) and " con una compra en marcha" or "")
        CancelPlan()
        if pending and pending.commodity and AH().CancelCommoditiesPurchase then AH().CancelCommoditiesPurchase() end
        wipe(queue)
        wipe(queued)
        wipe(results)
        wipe(tries)
        wipe(ns.live)
        wipe(ns.scanned) -- fuera de la subasta no hay precios
        current, pending, raised, scan, plan = nil, nil, nil, nil, nil
        ns.InvalidateRank()
    end
end

ns.AUCTION_EVENTS = { "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", "COMMODITY_SEARCH_RESULTS_UPDATED",
    "COMMODITY_SEARCH_RESULTS_ADDED", "ITEM_SEARCH_RESULTS_UPDATED", "ITEM_SEARCH_RESULTS_ADDED",
    "AUCTION_HOUSE_THROTTLED_SYSTEM_READY", "AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED", "COMMODITY_PRICE_UPDATED",
    "COMMODITY_PRICE_UNAVAILABLE", "COMMODITY_PURCHASE_SUCCEEDED", "COMMODITY_PURCHASE_FAILED",
    "AUCTION_HOUSE_PURCHASE_COMPLETED", "AUCTION_HOUSE_SHOW_ERROR", "BAG_UPDATE_DELAYED", "AUCTION_HOUSE_CLOSED" }
