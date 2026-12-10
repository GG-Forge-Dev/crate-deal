-- CrateDeal - by GG Forge
-- Qué Cajón arrebatado te sale más barato por punto de Favor de mercader, y
-- comprarlo con dos clics desde la subasta.
--
-- Rendimiento: nada corre fuera de la subasta salvo una línea en el tooltip de
-- los cajones. Al abrir la subasta, un escaneo rápido de 3 consultas da el precio
-- mínimo de todo (o se usa Auctionator si lo tienes); después solo se consultan
-- los 5 cajones de la tira y su relleno. Sin OnUpdate ni temporizadores repetitivos.
local ADDON, ns = ...
local L = ns.L

local PREFIX = "|cffe6b84d" .. ADDON .. "|r: "
local db

function ns.Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage(PREFIX .. msg)
end

-- Fuera de la subasta: los 3 mejores en el chat.
local function PrintTop()
    local rank = ns.Rank()
    if #rank == 0 then return ns.Print(L.NO_PRICES) end
    for i = 1, math.min(3, #rank) do
        local row = rank[i]
        ns.Print(string.format(L.TOP_LINE, i, ns.CrateName(row.crate), ns.Money(row.perFavor),
            row.fill.qty, ns.ItemName(row.fill.id) or "?"))
    end
end

-- Clic en el icono o /cratedeal: en la subasta enseña u oculta la tira; fuera,
-- los 3 mejores en el chat.
local function Toggle()
    if _G.AuctionHouseFrame and AuctionHouseFrame:IsShown() then
        ns.ToggleStrip()
    else
        PrintTop()
    end
end

-- Icono del minimapa con LibDBIcon: lo recogen los addons que agrupan
-- iconos (MinimapButtonButton y parecidos).
local function MinimapLibs()
    local stub = _G.LibStub
    if not stub then return nil, nil end
    return stub:GetLibrary("LibDataBroker-1.1", true), stub:GetLibrary("LibDBIcon-1.0", true)
end

local function CreateMinimapIcon()
    local ldb, dbicon = MinimapLibs()
    if not ldb or not dbicon then return end
    local launcher = ldb:NewDataObject(ADDON, {
        type = "launcher",
        text = ADDON,
        icon = ns.Brand.MEDIA .. "Icon",
        OnClick = Toggle,
        OnTooltipShow = function(tip)
            tip:AddLine(ADDON)
            local best = ns.Rank()[1]
            if best then
                tip:AddLine(string.format(L.TOP_LINE, 1, ns.CrateName(best.crate), ns.Money(best.perFavor),
                    best.fill.qty, ns.ItemName(best.fill.id) or "?"), 1, 1, 1)
            end
            tip:AddLine(L.TIP, 0.8, 0.8, 0.8, true)
            ns.Brand.TooltipLine(tip)
        end,
    })
    dbicon:Register(ADDON, launcher, db.minimap)
end

local function ToggleMinimapIcon()
    local _, dbicon = MinimapLibs()
    if not dbicon then return end
    db.minimap.hide = not db.minimap.hide or nil
    if db.minimap.hide then
        dbicon:Hide(ADDON)
        ns.Print(L.MINIMAP_OFF)
    else
        dbicon:Show(ADDON)
        ns.Print(L.MINIMAP_ON)
    end
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:SetScript("OnEvent", function(self, event, ...)
    if event == "AUCTION_HOUSE_SHOW" or event == "AUCTION_HOUSE_CLOSED" then
        if ns.Log then ns.Log("%s", event) end
    end
    if event == "AUCTION_HOUSE_SHOW" then
        ns.OnAuctionShow()
    elseif event == "AUCTION_HOUSE_CLOSED" then
        ns.OnAuctionEvent(event, ...)
        ns.HideStrip()
    elseif event == "GET_ITEM_INFO_RECEIVED" or event == "PLAYER_LEVEL_UP" then
        ns.InvalidateRank()
        ns.Update()
    elseif event == "ADDON_LOADED" then
        if ... ~= ADDON then return end
        CrateDealDB = CrateDealDB or {}
        db = CrateDealDB
        ns.db = db
        if ns.LogStart then ns.LogStart(db) end
        db.minimap = db.minimap or {}
        ns.HookTooltip()
        CreateMinimapIcon()
        self:UnregisterEvent("ADDON_LOADED")
        for _, e in ipairs({ "AUCTION_HOUSE_SHOW", "GET_ITEM_INFO_RECEIVED", "PLAYER_LEVEL_UP" }) do
            pcall(self.RegisterEvent, self, e)
        end
        for _, e in ipairs(ns.AUCTION_EVENTS) do pcall(self.RegisterEvent, self, e) end
    else
        ns.OnAuctionEvent(event, ...)
    end
end)

SLASH_CRATEDEAL1 = "/cratedeal"
SLASH_CRATEDEAL2 = L.SLASH
SlashCmdList.CRATEDEAL = function(msg)
    if not db then return end
    msg = strlower(strtrim(msg or ""))
    if msg == "?" or msg == "help" or msg == "ayuda" or msg == "ajuda" then
        ns.Print(L.HELP)
    elseif msg == "log" and ns.Log then -- TEMPORAL, con Debug.lua
        db.logChat = not db.logChat or nil
        ns.Print("log en el chat: " .. (db.logChat and "sí" or "no") .. " (" .. #(db.log or {}) .. " líneas)")
    elseif msg == "minimap" then
        ToggleMinimapIcon()
    else
        Toggle()
    end
end
