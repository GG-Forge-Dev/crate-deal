-- Precios y ranking, solo con lo visto en la subasta en esta visita: el precio
-- exacto de la lista de subastas o, mientras no se ha comprobado, el mínimo del
-- escaneo rápido al abrirla. Al cerrar la subasta se olvida todo: fuera de
-- ella no hay precios, porque cambian mucho.
local ADDON, ns = ...
local L = ns.L

local Log = ns.Log or function() end
local live = {}    -- id de objeto -> precio unitario exacto de la lista de subastas (cobre)
local scanned = {} -- id de objeto -> precio mínimo del escaneo rápido de esta visita
ns.live, ns.scanned = live, scanned

-- Precio unitario en cobre, o nil si no se sabe; también de dónde sale
-- ("vivo" o "escaneo").
function ns.UnitPrice(itemID)
    if live[itemID] then return live[itemID], "vivo" end
    if scanned[itemID] then return scanned[itemID], "escaneo" end
end

-- El ranking se guarda unos segundos: la tira lo pide en cada dibujo.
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
                -- Con el precio exacto, lo que cobraría el servidor por todo el relleno.
                local exact, enough = ns.Quote(fill.id, fill.qty)
                local p = ns.UnitPrice(fill.id)
                local cost = (exact and enough) and exact or (p and p * fill.qty)
                if cost and (not bestCost or cost < bestCost) then
                    best, bestCost = fill, cost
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
    local parts = {}
    for i = 1, math.min(5, #rows) do
        local r = rows[i]
        parts[i] = string.format("%d) cajón %d=%d(%s) + %dx%d=%d(%s) -> %d/Favor", i, r.crate.id, r.crateCost,
            select(2, ns.UnitPrice(r.crate.id)), r.fill.qty, r.fill.id, r.fillCost, select(2, ns.UnitPrice(r.fill.id)),
            math.floor(r.perFavor))
    end
    Log("ranking: %d cajones, nivel %d. %s", #rows, level, table.concat(parts, " | "))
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
