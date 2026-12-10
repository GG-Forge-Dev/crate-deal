-- Tests de CrateDeal: ranking con precios de Auctionator, la tira de la subasta
-- y la compra en dos clics, sobre un Auctionator y una subasta de mentira.
local T = {}

local CRATE = 248709 -- Lingotes de experto: 30 de Favor, nivel 20
local GOLD_BAR, STEEL_BAR, MITHRIL_BAR = 3577, 3859, 3860
local HERBS = 248682 -- Hierbas de aprendiz: 5 de Favor, nivel 10

local prices -- id -> precio de Auctionator
local ah     -- subasta de mentira

-- Estado limpio: precios de Auctionator, subasta cerrada, bolsas vacías.
local function Setup(ns, WOW, p)
    prices = p or {
        [CRATE] = 1400, [GOLD_BAR] = 1600, [STEEL_BAR] = 5000, [MITHRIL_BAR] = 2000,
        [HERBS] = 50, [2447] = 200,
    }
    Auctionator = { API = { v1 = { GetAuctionPriceByItemID = function(caller, id)
        assert(caller == ADDON_NAME, "Auctionator pide el nombre del addon")
        return prices[id]
    end } } }
    ah = { calls = {}, commodities = {} }
    local function Log(...) ah.calls[#ah.calls + 1] = { ... } end
    ah.IsThrottledMessageSystemReady = function() return true end
    ah.MakeItemKey = function(id) return { itemID = id } end
    ah.SendSearchQuery = function(key) Log("search", key.itemID); ah.asked = key.itemID end
    ah.GetNumCommoditySearchResults = function(id) return #(ah.commodities[id] or {}) end
    ah.GetCommoditySearchResultInfo = function(id, i) return ah.commodities[id][i] end
    ah.StartCommoditiesPurchase = function(id, qty) Log("start", id, qty) end
    ah.ConfirmCommoditiesPurchase = function(id, qty) Log("confirm", id, qty) end
    ah.CancelCommoditiesPurchase = function() Log("cancel") end
    ah.browse = {}
    ah.SearchForItemKeys = function(keys) Log("keys", #keys); ah.scanAsked = true end
    ah.GetBrowseResults = function() return ah.browse end
    ah.HasFullBrowseResults = function() return true end
    C_AuctionHouse = ah
    WOW.fire("AUCTION_HOUSE_CLOSED")
    -- Escaneo rápido reciente y vacío: estos tests usan los precios de Auctionator.
    ns.db.prices, ns.db.scanned = {}, GetServerTime()
    if AuctionHouseFrame then AuctionHouseFrame:Hide() end
    WOW.level, WOW.bags = 60, {}
    ns.InvalidateRank()
    WOW.advance(30) -- se vacían los temporizadores pendientes
end

local function Last(kind)
    for i = #ah.calls, 1, -1 do
        if ah.calls[i][1] == kind then return ah.calls[i] end
    end
end

-- La subasta contesta a la búsqueda de id con estas subastas { precio, cantidad }.
local function Answer(WOW, id, ...)
    local list = {}
    for _, l in ipairs({ ... }) do list[#list + 1] = { unitPrice = l[1], quantity = l[2] } end
    ah.commodities[id] = list
    WOW.fire("COMMODITY_SEARCH_RESULTS_UPDATED", id)
    WOW.advance(0.2)
end

-- La subasta contesta a todo lo que se le ha pedido (escaneo y precios exactos)
-- con los precios de prueba, hasta que el addon deja de pedir.
local function Settle(WOW)
    for _ = 1, 50 do
        if ah.scanAsked then
            ah.scanAsked = false
            ah.browse = {}
            for id, price in pairs(prices) do
                ah.browse[#ah.browse + 1] = { itemKey = { itemID = id }, minPrice = price, totalQuantity = 100 }
            end
            WOW.fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
            WOW.advance(0.2)
        elseif ah.asked then
            local id = ah.asked
            ah.asked = nil
            ah.commodities[id] = ah.commodities[id] or { { unitPrice = prices[id] or 1000, quantity = 100 } }
            WOW.fire("COMMODITY_SEARCH_RESULTS_UPDATED", id)
            WOW.advance(0.2)
        else
            return
        end
    end
    error("el addon no deja de pedir búsquedas")
end

local function Count(kind)
    local n = 0
    for _, c in ipairs(ah.calls) do if c[1] == kind then n = n + 1 end end
    return n
end

local function OpenAH(WOW)
    AuctionHouseFrame = AuctionHouseFrame or CreateFrame("Frame", nil, UIParent)
    AuctionHouseFrame:Show()
    WOW.fire("AUCTION_HOUSE_SHOW")
    WOW.advance(0.2)
    return _G[ADDON_NAME .. "Strip"]
end

T["ordena por oro por punto de Favor con el relleno más barato"] = function(ns, WOW)
    Setup(ns, WOW)
    local rank = ns.Rank()
    assert(rank[1].crate.id == CRATE, "el más barato por Favor debería ser Lingotes de experto")
    assert(rank[1].fill.id == GOLD_BAR, "el relleno más barato son 10 barras de oro (16000) y no 20 de mitril (40000)")
    assert(rank[1].total == 1400 + 16000, "total = cajón + relleno")
    assert(math.abs(rank[1].perFavor - 17400 / 30) < 0.01, "oro por Favor")
    assert(rank[2].crate.id == HERBS, "Hierbas de aprendiz: (50 + 20 x 200) / 5 = 810 por Favor")
    assert(#rank == 2, "los cajones sin precio no salen")
end

T["solo salen los cajones de tu nivel"] = function(ns, WOW)
    Setup(ns, WOW)
    WOW.level = 15
    ns.InvalidateRank()
    local rank = ns.Rank()
    assert(#rank == 1 and rank[1].crate.id == HERBS, "a nivel 15 no se pueden usar los cajones de experto")
end

T["sin Auctionator ni escaneo pide abrir la subasta"] = function(ns, WOW)
    Setup(ns, WOW)
    Auctionator = nil
    ns.InvalidateRank()
    assert(#ns.Rank() == 0, "sin precios no hay ranking")
    WOW.slash("/cratedeal")
    assert(WOW.lastPrint():find(ns.L.NO_PRICES, 1, true), "debería pedir abrir la subasta")
end

T["sin Auctionator escanea la subasta en 3 consultas y guarda los precios"] = function(ns, WOW)
    Setup(ns, WOW)
    Auctionator = nil
    ns.db.prices, ns.db.scanned = nil, nil
    OpenAH(WOW)
    local batches = 0
    for _, c in ipairs(ah.calls) do if c[1] == "keys" then batches = batches + 1 end end
    assert(batches == 1, "manda la primera tanda al abrir")
    assert(not Last("search"), "los precios exactos esperan a que acabe el escaneo")
    local answers = {
        { itemKey = { itemID = CRATE }, minPrice = 1400, totalQuantity = 5 },
        { itemKey = { itemID = GOLD_BAR }, minPrice = 1600, totalQuantity = 80 },
        { itemKey = { itemID = 99999 }, minPrice = 1, totalQuantity = 1 }, -- otro objeto: se ignora
    }
    for _ = 1, 3 do
        ah.browse = answers
        WOW.fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
        WOW.advance(0.2)
    end
    batches = 0
    for _, c in ipairs(ah.calls) do if c[1] == "keys" then batches = batches + 1 end end
    assert(batches == 3, "126 objetos = 3 consultas de 50, y no " .. batches)
    assert(ns.db.prices[CRATE] == 1400 and ns.db.prices[GOLD_BAR] == 1600, "guarda los precios mínimos")
    assert(ns.db.prices[99999] == nil, "solo guarda cajones y fardos")
    local rank = ns.Rank()
    assert(rank[1] and rank[1].crate.id == CRATE, "ranking con los precios del escaneo")
    assert(Last("search"), "después comprueba en vivo lo que enseña la tira")
end

T["sin Auctionator el tooltip usa el último escaneo"] = function(ns, WOW)
    Setup(ns, WOW)
    Auctionator = nil
    ns.db.prices = { [CRATE] = 1400, [GOLD_BAR] = 1600 }
    ns.InvalidateRank()
    local lines = {}
    GameTooltip.AddLine = function(_, text) lines[#lines + 1] = text end
    GameTooltip.GetItem = function() return "x", "item:" .. CRATE end
    GameTooltip:Fire("OnTooltipSetItem")
    assert(lines[1] and lines[1]:find("1 ", 1, true), "línea con el puesto: " .. tostring(lines[1]))
end

T["fuera de la subasta el comando da los 3 mejores en el chat"] = function(ns, WOW)
    Setup(ns, WOW)
    WOW.slash("/cratedeal")
    assert(WOW.printed[#WOW.printed - 1]:find("1%. "), "primera línea del top")
    assert(WOW.lastPrint():find("2%. "), "segunda línea del top")
end

T["la tira sale al abrir la subasta y se va al cerrarla"] = function(ns, WOW)
    Setup(ns, WOW)
    local strip = OpenAH(WOW)
    assert(strip and strip:IsShown(), "la tira debería verse con la subasta abierta")
    assert(Last("search")[2] == CRATE or Last("search")[2] == HERBS, "comprueba en la subasta lo que enseña")
    WOW.fire("AUCTION_HOUSE_CLOSED")
    assert(not strip:IsShown(), "la tira se cierra con la subasta")
end

T["compra el cajón, vuelve a buscar los precios y después el relleno"] = function(ns, WOW)
    Setup(ns, WOW)
    local strip = OpenAH(WOW)
    local row = strip.rows[1]
    assert(not row.buy:IsEnabled(), "sin precio real todavía no se puede comprar")
    ah.commodities[CRATE] = { { unitPrice = 1400, quantity = 3 } }
    Settle(WOW)
    assert(row.buy:IsEnabled() and row.buy:GetText() == ns.L.BUY_CRATE, "primer botón: el cajón")
    row.buy:Click()
    local start = Last("start")
    assert(start and start[2] == CRATE and start[3] == 1, "compra 1 cajón")
    WOW.advance(0.2)
    assert(not row.buy:IsEnabled() and strip.status:GetText() == ns.L.BUYING, "mientras compra no deja hacer nada")
    WOW.fire("COMMODITY_PRICE_UPDATED", 1400, 1400)
    assert(Last("confirm") and Last("confirm")[2] == CRATE, "si el precio no ha subido, confirma solo")
    local scans = Count("keys")
    WOW.bags[CRATE], WOW.bags[GOLD_BAR] = 1, 4 -- ya tienes el cajón y 4 barras
    WOW.fire("COMMODITY_PURCHASE_SUCCEEDED")
    assert(WOW.lastPrint():find(string.format(ns.L.BOUGHT, 1, "Item " .. CRATE, ""):sub(1, 10), 1, true), "avisa de la compra")
    assert(Count("keys") == scans + 1, "después de comprar vuelve a escanear los precios")
    WOW.advance(0.2)
    assert(not row.buy:IsEnabled() and not strip.refresh:IsEnabled(), "mientras actualiza no deja hacer nada")

    ah.commodities[GOLD_BAR] = { { unitPrice = 1500, quantity = 2 }, { unitPrice = 1600, quantity = 50 } }
    Settle(WOW)
    assert(Last("search")[2] ~= CRATE, "busca el precio del relleno")
    assert(row.buy:IsEnabled() and row.buy:GetText() == string.format(ns.L.BUY_FILL, 6), "segundo botón: las 6 barras que faltan")
    row.buy:Click()
    start = Last("start")
    assert(start[2] == GOLD_BAR and start[3] == 6, "compra solo lo que falta")
    WOW.fire("COMMODITY_PRICE_UPDATED", 1567, 2 * 1500 + 4 * 1600)
    assert(Last("confirm")[2] == GOLD_BAR, "confirma el relleno")
    scans = Count("keys")
    WOW.bags[GOLD_BAR] = 10
    WOW.fire("COMMODITY_PURCHASE_SUCCEEDED")
    assert(Count("keys") == scans + 1, "después del relleno también actualiza")
    Settle(WOW)
    assert(strip.refresh:IsEnabled(), "al terminar se puede volver a usar")
end

T["Actualizar busca otra vez y bloquea la tira mientras tanto"] = function(ns, WOW)
    Setup(ns, WOW)
    local strip = OpenAH(WOW)
    Settle(WOW)
    local row = strip.rows[1]
    assert(strip.refresh:IsEnabled() and strip.refresh:GetText() == ns.L.REFRESH, "Actualizar disponible")
    assert(row.buy:IsEnabled(), "con los precios comprobados se puede comprar")
    local scans, searches = Count("keys"), Count("search")
    strip.refresh:Click()
    WOW.advance(0.2)
    assert(Count("keys") == scans + 1, "escanea aunque el último escaneo sea reciente")
    assert(not strip.refresh:IsEnabled() and strip.refresh:GetText() == ns.L.REFRESHING, "el botón dice que está actualizando")
    assert(not row.buy:IsEnabled(), "no deja comprar mientras actualiza")
    strip.refresh:Click()
    assert(Count("keys") == scans + 1, "un segundo clic mientras actualiza no hace nada")
    Settle(WOW)
    assert(Count("search") > searches, "vuelve a buscar el precio exacto de lo que enseña")
    assert(strip.refresh:IsEnabled() and row.buy:IsEnabled(), "al terminar todo vuelve a funcionar")
end

T["si el precio sube no paga sin otro clic"] = function(ns, WOW)
    Setup(ns, WOW)
    local strip = OpenAH(WOW)
    local row = strip.rows[1]
    ah.commodities[CRATE] = { { unitPrice = 1400, quantity = 3 } }
    Settle(WOW)
    row.buy:Click()
    WOW.fire("COMMODITY_PRICE_UPDATED", 3000, 3000)
    assert(not Last("confirm"), "no debe confirmar un precio más alto")
    WOW.advance(0.2)
    assert(row.buy:GetText():find(ns.L.PAY:sub(1, 4), 1, true), "el botón enseña el precio nuevo")
    assert(row.buy:IsEnabled(), "el botón de pagar se puede pulsar")
    row.buy:Click()
    assert(Last("confirm") and Last("confirm")[2] == CRATE, "el segundo clic paga el precio nuevo")
end

T["el registro temporal apunta la compra"] = function(ns, WOW)
    Setup(ns, WOW)
    local strip = OpenAH(WOW)
    Settle(WOW)
    strip.rows[1].buy:Click()
    local found
    for _, line in ipairs(ns.db.log or {}) do
        if line:find("StartCommoditiesPurchase", 1, true) then found = true end
    end
    assert(found, "el registro debería tener la compra")
end

T["la pestaña lateral enseña y oculta la tira"] = function(ns, WOW)
    Setup(ns, WOW)
    local strip = OpenAH(WOW)
    local tab = ns.Tab()
    assert(tab and tab:IsShown(), "la pestaña sale al abrir la subasta")
    tab:Click()
    assert(not strip:IsShown() and ns.db.hidden, "un clic oculta la tira y lo recuerda")
    WOW.fire("AUCTION_HOUSE_CLOSED")
    OpenAH(WOW)
    assert(not strip:IsShown() and ns.Tab():IsShown(), "oculta, la tira no vuelve sola pero la pestaña sí")
    ns.Tab():Click()
    assert(strip:IsShown() and not ns.db.hidden, "otro clic la vuelve a enseñar")
end

T["el tooltip del cajón dice su coste por Favor y su puesto"] = function(ns, WOW)
    Setup(ns, WOW)
    local lines = {}
    GameTooltip.AddLine = function(_, text) lines[#lines + 1] = text end
    GameTooltip.GetItem = function() return "x", "item:" .. CRATE end
    GameTooltip:Fire("OnTooltipSetItem")
    assert(lines[1] and lines[1]:find("CrateDeal") and lines[1]:find("1 ", 1, true), "línea con el puesto: " .. tostring(lines[1]))
    lines = {}
    GameTooltip.GetItem = function() return "x", "item:2447" end
    GameTooltip:Fire("OnTooltipSetItem")
    assert(#lines == 0, "los objetos que no son cajones no llevan línea")
end

return T
