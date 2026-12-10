-- Precios y ranking. De más a menos fiable: el precio real que la tira ha
-- comprobado en la subasta, el escaneo rápido de CrateDeal (si tiene menos de
-- 12 horas), el último escaneo de Auctionator si lo tienes, y el escaneo
-- rápido aunque sea viejo. Sin Auctionator funciona igual.
local ADDON, ns = ...
local L = ns.L

local live = {} -- id de objeto -> precio unitario comprobado en la subasta (cobre)
ns.live = live

-- Precio unitario en cobre, o nil si no se sabe.
local FRESH = 12 * 3600

function ns.UnitPrice(itemID)
    if live[itemID] then return live[itemID] end
    local db = ns.db
    local scanned = db and db.prices and db.prices[itemID]
    if scanned and GetServerTime() - (db.scanned or 0) < FRESH then return scanned end
    local api = _G.Auctionator and Auctionator.API and Auctionator.API.v1
    if api and api.GetAuctionPriceByItemID then
        local ok, price = pcall(api.GetAuctionPriceByItemID, ADDON, itemID)
        if ok and type(price) == "number" and price > 0 then return price end
    end
    return scanned
end

-- El ranking se guarda unos segundos: el tooltip lo pide en cada refresco.
local cache, cachedAt
function ns.InvalidateRank() cache = nil end

-- Cajones que puedes usar, del más barato al más caro por punto de Favor.
-- Cada fila: { crate, fill (el fardo más barato), crateCost, fillCost, total, perFavor }.
function ns.Rank()
    local now = GetTime()
    if cache and now - cachedAt < 10 then return cache end
    local level = UnitLevel("player") or 0
    local rows = {}
    for _, crate in ipairs(ns.CRATES) do
        local cratePrice = level >= crate.level and ns.UnitPrice(crate.id)
        if cratePrice then
            local best, bestCost
            for _, fill in ipairs(crate.fills) do
                local p = ns.UnitPrice(fill.id)
                if p and (not bestCost or p * fill.qty < bestCost) then
                    best, bestCost = fill, p * fill.qty
                end
            end
            if best then
                local total = cratePrice + bestCost
                rows[#rows + 1] = { crate = crate, fill = best, crateCost = cratePrice, fillCost = bestCost,
                    total = total, perFavor = total / crate.favor }
            end
        end
    end
    table.sort(rows, function(a, b) return a.perFavor < b.perFavor end)
    cache, cachedAt = rows, now
    return rows
end

-- Dinero corto con iconos: "1 oro 73 plata" -> "1g 73s" con las monedas del juego.
local GOLD = "|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:1:0|t"
local SILVER = "|TInterface\\MoneyFrame\\UI-SilverIcon:0:0:1:0|t"
local COPPER = "|TInterface\\MoneyFrame\\UI-CopperIcon:0:0:1:0|t"
function ns.Money(copper)
    copper = math.floor((copper or 0) + 0.5)
    local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
    if g > 0 then return g .. GOLD .. (s > 0 and (" " .. s .. SILVER) or "") end
    if s > 0 then return s .. SILVER .. (c > 0 and (" " .. c .. COPPER) or "") end
    return c .. COPPER
end

-- Nombre del objeto (el del cliente, en su idioma) o nil si aún no está en caché.
function ns.ItemName(itemID)
    local name = (C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(itemID))
        or (GetItemInfo and GetItemInfo(itemID))
    if not name and C_Item and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(itemID) end
    return name
end

-- Nombre corto del cajón: lo que va detrás de "Cajón arrebatado: ".
function ns.CrateName(crate)
    local name = ns.ItemName(crate.id)
    return name and (name:match(":%s*(.+)$") or name) or ("#" .. crate.id)
end

------------------------------------------------------------------------
-- Línea en el tooltip de cada cajón: coste por Favor y puesto en el ranking.
------------------------------------------------------------------------

local function OnItemTooltip(tip, itemID)
    local crate = itemID and ns.BY_CRATE[itemID]
    if not crate then return end
    local rows = ns.Rank()
    for i, row in ipairs(rows) do
        if row.crate == crate then
            tip:AddLine(string.format(L.TIP_RANK, ns.Money(row.perFavor), i, #rows), 1, 0.82, 0)
            tip:AddLine(string.format(L.TIP_FILL, row.fill.qty, ns.ItemName(row.fill.id) or "?",
                ns.Money(row.total), crate.favor .. (crate.sure and "" or "?")), 0.8, 0.8, 0.8)
            return
        end
    end
    tip:AddLine(L.TIP_NO_PRICE, 0.6, 0.6, 0.6)
end

function ns.HookTooltip()
    if TooltipDataProcessor and Enum and Enum.TooltipDataType then
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tip, data)
            if tip == GameTooltip or tip == ItemRefTooltip then OnItemTooltip(tip, data and data.id) end
        end)
    elseif GameTooltip and GameTooltip.HookScript then
        GameTooltip:HookScript("OnTooltipSetItem", function(tip)
            local _, link = tip:GetItem()
            OnItemTooltip(tip, link and tonumber(link:match("item:(%d+)")))
        end)
    end
end
