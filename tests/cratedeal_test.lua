-- Tests de CrateDeal: escaneo y ranking con precios de la subasta, la tira y la
-- compra en pasos confirmados, sobre una subasta de mentira.
local T = {}

local CRATE = 248709 -- Lingotes de experto: 30 de Favor, nivel 20
local GOLD_BAR, STEEL_BAR, MITHRIL_BAR = 3577, 3859, 3860
local HERBS = 248682 -- Hierbas de aprendiz: 5 de Favor, nivel 10

local prices -- id -> precio en la subasta de mentira
local ah     -- subasta de mentira

-- Estado limpio: precios de prueba, subasta cerrada, bolsas vacías.
local function Setup(ns, WOW, p)
    prices = p or {
        [CRATE] = 1400, [GOLD_BAR] = 1600, [STEEL_BAR] = 5000, [MITHRIL_BAR] = 2000,
        [HERBS] = 50, [2447] = 200,
    }
    ah = { calls = {}, commodities = {}, items = {}, answered = {} }
    local function Log(...) ah.calls[#ah.calls + 1] = { ... } end
    ah.IsThrottledMessageSystemReady = function() return true end
    ah.MakeItemKey = function(id) return { itemID = id } end
    ah.SendSearchQuery = function(key)
        Log("search", key.itemID)
        ah.asked, ah.answered[key.itemID] = key.itemID, nil
    end
    ah.HasSearchResults = function(key) return ah.answered[key.itemID] == true end
    ah.GetItemKeyInfo = function(key) return { isCommodity = ah.items[key.itemID] == nil } end
    ah.GetNumItemSearchResults = function(key) return #(ah.items[key.itemID] or {}) end
    ah.GetItemSearchResultInfo = function(key, i) return ah.items[key.itemID][i] end
    ah.PlaceBid = function(auctionID, price) Log("bid", auctionID, price) end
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
    if AuctionHouseFrame then AuctionHouseFrame:Hide() end
    -- Se olvidan las compras de otros tests que "siguen en el correo".
    for id in pairs(ns.WANTED) do WOW.bags[id] = 1e6; ns.Count(id) end
    WOW.level, WOW.bags, WOW.money = 60, {}, 1e9
    WOW.popup = nil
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
            ah.asked, ah.answered[id] = nil, true
            if ah.items[id] then
                WOW.fire("ITEM_SEARCH_RESULTS_UPDATED", { itemID = id })
            else
                ah.commodities[id] = ah.commodities[id] or { { unitPrice = prices[id] or 1000, quantity = 100 } }
                WOW.fire("COMMODITY_SEARCH_RESULTS_UPDATED", id)
            end
            WOW.advance(0.2)
        else
            return
        end
    end
    error("el addon no deja de pedir búsquedas")
end

-- Contesta solo al escaneo rápido (las 3 tandas).
local function SettleScan(WOW)
    for _ = 1, 10 do
        if not ah.scanAsked then return end
        ah.scanAsked = false
        ah.browse = {}
        for id, price in pairs(prices) do
            ah.browse[#ah.browse + 1] = { itemKey = { itemID = id }, minPrice = price, totalQuantity = 100 }
        end
        WOW.fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
        WOW.advance(0.2)
    end
end

local function Count(kind)
    local n = 0
    for _, c in ipairs(ah.calls) do if c[1] == kind then n = n + 1 end end
    return n
end

-- Clic en un botón de la ventana de confirmación abierta.
local function Popup(WOW, accept)
    local p = WOW.popup
    assert(p, "debería haber una ventana de confirmación")
    WOW.popup = nil
    local d = StaticPopupDialogs[p.name]
    if accept then d.OnAccept() else d.OnCancel(nil, nil, "clicked") end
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
    OpenAH(WOW)
    Settle(WOW)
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
    OpenAH(WOW)
    Settle(WOW)
    local rank = ns.Rank()
    assert(#rank == 1 and rank[1].crate.id == HERBS, "a nivel 15 no se pueden usar los cajones de experto")
end

T["escanea en 3 consultas al abrir la subasta y olvida los precios al cerrarla"] = function(ns, WOW)
    Setup(ns, WOW)
    local strip = OpenAH(WOW)
    assert(Count("keys") == 1, "manda la primera tanda al abrir")
    assert(not Last("search"), "los precios exactos esperan a que acabe el escaneo")
    assert(not strip.refresh:IsEnabled(), "mientras escanea no deja hacer nada")
    local answers = {
        { itemKey = { itemID = CRATE }, minPrice = 1400, totalQuantity = 5 },
        { itemKey = { itemID = GOLD_BAR }, minPrice = 1600, totalQuantity = 80 },
        { itemKey = { itemID = 99999 }, minPrice = 1, totalQuantity = 1 }, -- otro objeto: se ignora
    }
    for _ = 1, 3 do
        ah.scanAsked = false
        ah.browse = answers
        WOW.fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
        WOW.advance(0.2)
    end
    assert(Count("keys") == 3, "126 objetos = 3 consultas de 50, y no " .. Count("keys"))
    assert(ns.scanned[CRATE] == 1400 and ns.scanned[99999] == nil, "solo cajones y fardos")
    local rank = ns.Rank()
    assert(rank[1] and rank[1].crate.id == CRATE, "ranking con los precios del escaneo")
    assert(Last("search"), "después comprueba el precio exacto de lo que enseña la tira")
    WOW.fire("AUCTION_HOUSE_CLOSED")
    ns.InvalidateRank()
    assert(#ns.Rank() == 0, "fuera de la subasta no hay precios")
    assert(ns.db.prices == nil, "no guarda precios para otra visita")
end

T["fuera de la subasta el comando solo dice que abras la subasta"] = function(ns, WOW)
    Setup(ns, WOW)
    WOW.slash("/cratedeal")
    assert(WOW.lastPrint():find(ns.L.ONLY_AH, 1, true), "recuerda que funciona en la subasta")
end

T["la tira sale al abrir la subasta y se va al cerrarla"] = function(ns, WOW)
    Setup(ns, WOW)
    local strip = OpenAH(WOW)
    assert(strip and strip:IsShown(), "la tira debería verse con la subasta abierta")
    SettleScan(WOW)
    assert(Last("search")[2] == CRATE or Last("search")[2] == HERBS, "comprueba en la subasta lo que enseña")
    WOW.fire("AUCTION_HOUSE_CLOSED")
    assert(not strip:IsShown(), "la tira se cierra con la subasta")
end

T["compra en dos pasos confirmados: 1/2 el cajón, 2/2 el relleno, y no repite el cajón"] = function(ns, WOW)
    Setup(ns, WOW)
    local strip = OpenAH(WOW)
    local row = strip.rows[1]
    assert(not row:IsShown() or not row.buy:IsEnabled(), "sin precio real todavía no se puede comprar")
    ah.commodities[CRATE] = { { unitPrice = 1400, quantity = 3 } }
    Settle(WOW)
    assert(row.buy:IsEnabled() and row.buy:GetText() == ns.L.BUY, "botón Comprar")
    row.buy:Click()
    WOW.advance(0.1)
    assert(WOW.popup and WOW.popup.text:find("(1/2)", 1, true) and WOW.popup.text:find("1x", 1, true),
        "primero pregunta por el cajón: " .. tostring(WOW.popup and WOW.popup.text))
    assert(not Last("start"), "no compra nada sin confirmar")
    assert(not row.buy:IsEnabled() and strip.status:GetText() == ns.L.BUYING, "mientras compra no deja hacer nada")
    Popup(WOW, true)
    local start = Last("start")
    assert(start and start[2] == CRATE and start[3] == 1, "compra 1 cajón")
    WOW.fire("COMMODITY_PRICE_UPDATED", 1400, 1400)
    assert(Last("confirm") and Last("confirm")[2] == CRATE, "si el precio no ha subido, confirma solo")
    local scans = Count("keys")
    WOW.fire("COMMODITY_PURCHASE_SUCCEEDED") -- el cajón va al correo: las bolsas no cambian
    ah.commodities[GOLD_BAR] = { { unitPrice = 1500, quantity = 2 }, { unitPrice = 1600, quantity = 50 } }
    Settle(WOW)
    WOW.advance(0.1)
    assert(Last("search")[2] == GOLD_BAR, "busca el precio fresco del relleno")
    assert(WOW.popup and WOW.popup.text:find("(2/2)", 1, true) and WOW.popup.text:find("10x", 1, true),
        "después pregunta por el relleno: " .. tostring(WOW.popup and WOW.popup.text))
    Popup(WOW, true)
    start = Last("start")
    assert(start[2] == GOLD_BAR and start[3] == 10, "compra las 10 barras")
    WOW.fire("COMMODITY_PRICE_UPDATED", 1590, 2 * 1500 + 8 * 1600)
    assert(Last("confirm")[2] == GOLD_BAR, "confirma el relleno")
    WOW.fire("COMMODITY_PURCHASE_SUCCEEDED")
    assert(Count("keys") == scans + 1, "al terminar vuelve a escanear los precios")
    Settle(WOW)
    local starts = 0
    for _, c in ipairs(ah.calls) do if c[1] == "start" and c[2] == CRATE then starts = starts + 1 end end
    assert(starts == 1, "solo un cajón")
    assert(WOW.lastPrint():find("1", 1, true), "avisa de la compra")
    local row2
    for _, r in ipairs(strip.rows) do if r.row and r.row.crate.id == CRATE then row2 = r end end
    assert(row2.buy:GetText() == ns.L.BUY and row2.buy:IsEnabled(), "se puede comprar otro juego completo")
    local steps = ns.Steps(row2.row)
    assert(#steps == 2 and steps[1].id == CRATE and steps[2].qty == 10,
        "otro clic: un cajón más y sus 10 barras (lo del correo ya está asignado al primero)")
end

T["el chat dice lo que de verdad se ha pagado"] = function(ns, WOW)
    Setup(ns, WOW)
    local strip = OpenAH(WOW)
    ah.commodities[CRATE] = { { unitPrice = 1400, quantity = 3 } }
    Settle(WOW)
    strip.rows[1].buy:Click()
    WOW.advance(0.1)
    Popup(WOW, true)
    WOW.fire("COMMODITY_PRICE_UPDATED", 1300, 1300) -- más barato de lo esperado
    WOW.fire("COMMODITY_PURCHASE_SUCCEEDED")
    local found
    for _, line in ipairs(WOW.printed) do if line:find(ns.Money(1300), 1, true) then found = true end end
    assert(found, "el aviso lleva el precio pagado (1300), no el esperado (1400)")
end

T["con un cajón sin relleno el botón compra solo el relleno"] = function(ns, WOW)
    Setup(ns, WOW)
    WOW.bags[CRATE], WOW.bags[GOLD_BAR] = 2, 13 -- 2 cajones necesitan 20 barras
    local strip = OpenAH(WOW)
    Settle(WOW)
    assert(strip.rows[1].row.crate.id == CRATE, "el cajón sin relleno sale el primero")
    assert(strip.rows[1].buy:GetText() == string.format(ns.L.BUY_FILL, 7), "faltan 7 barras")
    WOW.bags[GOLD_BAR] = 25 -- sobran 5
    local steps = ns.Steps(strip.rows[1].row)
    assert(#steps == 2 and steps[2].qty == 5, "con 5 de sobra, el siguiente relleno es de 5")
end

T["una mercancía se paga toda al precio del tramo más caro"] = function(ns, WOW)
    Setup(ns, WOW)
    OpenAH(WOW)
    ah.commodities[GOLD_BAR] = { { unitPrice = 435, quantity = 10 }, { unitPrice = 590, quantity = 50 } }
    Settle(WOW)
    ns.Check({ GOLD_BAR })
    Settle(WOW)
    local total, enough = ns.Quote(GOLD_BAR, 20)
    assert(enough and total == 20 * 590, "20 x 590 como cobra el servidor, y no " .. tostring(total))
    assert(ns.Quote(GOLD_BAR, 5) == 5 * 435, "si basta el primer tramo, a su precio")
    ns.InvalidateRank()
    assert(ns.Rank()[1].fillCost == 10 * 435, "el ranking usa el precio exacto del relleno")
end

T["sin oro suficiente no pregunta ni compra"] = function(ns, WOW)
    Setup(ns, WOW)
    WOW.money = 100
    local strip = OpenAH(WOW)
    Settle(WOW)
    strip.rows[1].buy:Click()
    WOW.advance(0.1)
    assert(not WOW.popup and not Last("start"), "no abre la ventana ni compra")
    assert(WOW.lastPrint():find(ns.L.NO_GOLD, 1, true), "avisa de que no hay oro")
end

T["ocultar y volver a enseñar la lista no repite el escaneo"] = function(ns, WOW)
    Setup(ns, WOW)
    OpenAH(WOW)
    Settle(WOW)
    local scans = Count("keys")
    ns.Tab():Click()
    ns.Tab():Click()
    assert(Count("keys") == scans, "los precios de esta visita siguen valiendo; para buscar otra vez, Actualizar")
end

T["cancelar en la ventana no compra nada"] = function(ns, WOW)
    Setup(ns, WOW)
    local strip = OpenAH(WOW)
    Settle(WOW)
    strip.rows[1].buy:Click()
    WOW.advance(0.1)
    Popup(WOW, false)
    WOW.advance(0.2)
    assert(not Last("start"), "no ha comprado")
    assert(strip.rows[1].buy:IsEnabled() and not ns.Buying(), "la tira vuelve a funcionar")
end

T["un cajón que no es mercancía se compra con PlaceBid"] = function(ns, WOW)
    Setup(ns, WOW)
    ah.items[CRATE] = { { auctionID = 77, buyoutAmount = 1400, quantity = 1 } }
    local strip = OpenAH(WOW)
    Settle(WOW)
    strip.rows[1].buy:Click()
    WOW.advance(0.1)
    Popup(WOW, true)
    assert(Last("bid") and Last("bid")[2] == 77 and Last("bid")[3] == 1400, "puja por la subasta más barata")
    WOW.advance(1.1) -- la subasta no avisa: si no hay error, está comprado
    Settle(WOW)
    WOW.advance(0.1)
    assert(WOW.popup and WOW.popup.text:find("(2/2)", 1, true), "pasa al relleno")
end

T["si la subasta no avisa de los resultados, los lee igual"] = function(ns, WOW)
    Setup(ns, WOW)
    local strip = OpenAH(WOW)
    SettleScan(WOW)
    local id = ah.asked
    assert(id, "ha pedido un precio")
    ah.asked, ah.answered[id] = nil, true
    ah.commodities[id] = { { unitPrice = 1400, quantity = 5 } }
    WOW.advance(0.6) -- sin evento
    assert(ns.Checked(id), "lo ha leído mirando por su cuenta")
    assert(strip.status:GetText() ~= nil)
end

T["si la subasta tira la petición, la vuelve a mandar"] = function(ns, WOW)
    Setup(ns, WOW)
    OpenAH(WOW)
    SettleScan(WOW)
    local id = ah.asked
    local before = Count("search")
    WOW.fire("AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED")
    WOW.advance(0.4)
    assert(Count("search") == before + 1 and ah.asked == id, "repite la misma búsqueda")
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

T["si el precio sube pregunta otra vez antes de pagar"] = function(ns, WOW)
    Setup(ns, WOW)
    local strip = OpenAH(WOW)
    ah.commodities[CRATE] = { { unitPrice = 1400, quantity = 3 } }
    Settle(WOW)
    strip.rows[1].buy:Click()
    WOW.advance(0.1)
    Popup(WOW, true)
    WOW.fire("COMMODITY_PRICE_UPDATED", 3000, 3000)
    assert(not Last("confirm"), "no debe confirmar un precio más alto")
    WOW.advance(0.1)
    assert(WOW.popup and WOW.popup.text:find("(1/2)", 1, true), "vuelve a preguntar con el precio nuevo")
    Popup(WOW, true)
    assert(Last("confirm") and Last("confirm")[2] == CRATE, "al aceptar paga el precio nuevo")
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

T["solo se ve un panel de GG Forge a la vez"] = function(ns, WOW)
    Setup(ns, WOW)
    local strip = OpenAH(WOW)
    local other = CreateFrame("Frame", "OtroAddonPanel", UIParent)
    other:Hide() -- los marcos nacen visibles
    ns.Brand.SidePanel(other)
    other:Show()
    assert(not strip:IsShown(), "abrir el otro cierra la tira")
    ns.Tab():Click()
    assert(strip:IsShown() and not other:IsShown(), "abrir la tira cierra el otro")
    WOW.fire("AUCTION_HOUSE_CLOSED")
    other:Show()
    OpenAH(WOW)
    assert(not strip:IsShown(), "al abrir la subasta no tapa el que ya está abierto")
    other:Hide()
end

return T
