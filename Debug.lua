-- TEMPORAL, solo para probar en local: se quita antes de publicar (borrar este
-- archivo y su línea del .toc; el resto del addon funciona igual sin él).
-- Apunta lo que hace CrateDeal en CrateDealDB.log, que el juego guarda en
-- WTF/.../SavedVariables/CrateDeal.lua al hacer /reload o salir.
-- "/cratedeal log" lo enseña también en el chat.
local _, ns = ...

local MAX = 3000
local early = {} -- líneas de antes de cargar CrateDealDB

function ns.Log(fmt, ...)
    local ok, text = pcall(string.format, fmt, ...)
    if not ok then text = tostring(fmt) end
    local db = ns.db
    local log = db and db.log or early
    log[#log + 1] = string.format("%s %.1f %s", date("%H:%M:%S"), GetTime(), text)
    if #log > MAX then table.remove(log, 1) end
    if db and db.logChat then DEFAULT_CHAT_FRAME:AddMessage("|cff888888CrateDeal log:|r " .. text) end
end

function ns.LogStart(db)
    db.log = db.log or {}
    for _, line in ipairs(early) do db.log[#db.log + 1] = line end
    wipe(early)
    ns.Log("=== sesión: versión %s, nivel %s, idioma %s, Auctionator %s",
        C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata("CrateDeal", "Version") or "?",
        tostring(UnitLevel("player")), GetLocale(), _G.Auctionator and "sí" or "no")
end
