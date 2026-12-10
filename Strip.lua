-- La tira pegada a la subasta: los cajones más baratos por punto de Favor y un
-- botón por fila. Primer clic: compra el cajón. Segundo clic: el relleno que
-- falta (descontando lo que ya llevas en las bolsas). Se crea la primera vez
-- que abres la subasta.
local ADDON, ns = ...
local L, Brand = ns.L, ns.Brand
local Log = ns.Log or function() end

local ROWS = 5
local ROW_H = 20
local strip

-- Siguiente compra de una fila: el cajón si no lo tienes; si no, el relleno que falta.
function ns.Step(row)
    if ns.Count(row.crate.id) == 0 then return row.crate.id, 1 end
    local need = row.fill.qty - ns.Count(row.fill.id)
    if need > 0 then return row.fill.id, need end
end

-- Filas que se enseñan: primero el cajón que ya tienes a medio rellenar (para
-- no perderlo si baja en el ranking) y luego los más baratos.
function ns.Shown()
    local rank, shown, used = ns.Rank(), {}, {}
    for _, row in ipairs(rank) do
        if #shown < ROWS and ns.Count(row.crate.id) > 0 and ns.Step(row) then
            shown[#shown + 1], used[row] = row, true
        end
    end
    for _, row in ipairs(rank) do
        if #shown >= ROWS then break end
        if not used[row] then shown[#shown + 1] = row end
    end
    return shown, #rank
end

local function RowTooltip(self)
    local row = self.row
    if not row then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(ns.ItemName(row.crate.id) or ns.CrateName(row.crate))
    GameTooltip:AddDoubleLine(L.CRATE, ns.Money(row.crateCost), 1, 1, 1, 1, 1, 1)
    GameTooltip:AddDoubleLine(row.fill.qty .. "x " .. (ns.ItemName(row.fill.id) or "?"), ns.Money(row.fillCost), 1, 1, 1, 1, 1, 1)
    GameTooltip:AddDoubleLine(L.TOTAL, ns.Money(row.total), 1, 0.82, 0, 1, 0.82, 0)
    GameTooltip:AddDoubleLine(L.FAVOR, row.crate.favor .. (row.crate.sure and "" or "?"), 1, 0.82, 0, 1, 0.82, 0)
    GameTooltip:AddLine(L.ROW_HINT, 0.6, 0.6, 0.6, true)
    Brand.TooltipLine(GameTooltip)
    GameTooltip:Show()
end

local function OnBuyClick(self)
    local row = self:GetParent().row
    if not row then return end
    local id, qty = ns.Step(row)
    if id then ns.Buy(id, qty) end
end

local function CreateRow(f, i)
    local r = CreateFrame("Frame", nil, f)
    r:SetHeight(ROW_H)
    r:SetPoint("TOPLEFT", 6, -22 - (i - 1) * ROW_H)
    r:SetPoint("TOPRIGHT", -6, -22 - (i - 1) * ROW_H)
    r:EnableMouse(true)
    r:SetScript("OnEnter", RowTooltip)
    r:SetScript("OnLeave", GameTooltip_Hide)
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(16, 16)
    r.icon:SetPoint("LEFT")
    r.buy = CreateFrame("Button", nil, r, "UIPanelButtonTemplate")
    r.buy:SetSize(78, 18)
    r.buy:SetPoint("RIGHT")
    r.buy:SetScript("OnClick", OnBuyClick)
    r.price = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.price:SetPoint("RIGHT", r.buy, "LEFT", -4, 0)
    r.name = r:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    r.name:SetPoint("LEFT", r.icon, "RIGHT", 4, 0)
    r.name:SetPoint("RIGHT", r.price, "LEFT", -4, 0)
    r.name:SetJustifyH("LEFT")
    r.name:SetWordWrap(false)
    return r
end

local function CreateStrip()
    local parent = _G.AuctionHouseFrame or UIParent
    local f = CreateFrame("Frame", ADDON .. "Strip", parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    f:SetSize(340, 22 + ROWS * ROW_H + 26)
    if parent == UIParent then f:SetPoint("CENTER") else f:SetPoint("TOPLEFT", parent, "TOPRIGHT", 4, 0) end
    f:SetFrameStrata("HIGH")
    f:EnableMouse(true)
    f:SetBackdrop({
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    f:SetBackdropColor(0, 0, 0, 0.85)
    f:SetBackdropBorderColor(0.6, 0.6, 0.6, 0.9)

    local icon = f:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(Brand.MEDIA .. "Icon")
    icon:SetSize(14, 14)
    icon:SetPoint("TOPLEFT", 6, -5)
    local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    title:SetPoint("LEFT", icon, "RIGHT", 4, 0)
    title:SetText(ADDON .. " · " .. L.SUBTITLE)
    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetSize(20, 20)
    close:SetPoint("TOPRIGHT", 1, 1)
    close:SetScript("OnClick", function()
        ns.db.hidden = true
        f:Hide()
        ns.Print(L.HIDDEN)
    end)

    f.refresh = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    f.refresh:SetSize(96, 16)
    f.refresh:SetPoint("RIGHT", close, "LEFT", 0, 0)
    f.refresh:SetScript("OnClick", function() ns.Refresh() end)

    f.rows = {}
    for i = 1, ROWS do f.rows[i] = CreateRow(f, i) end
    Brand.AddLogo(f, 0.06)
    local credit = Brand.AddCredit(f)
    f.status = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    f.status:SetPoint("BOTTOMLEFT", 8, 9)
    f.status:SetPoint("RIGHT", credit, "LEFT", -6, 0) -- nunca debajo del crédito
    f.status:SetJustifyH("LEFT")
    f.status:SetWordWrap(false)
    f:Hide() -- ShowStrip la enseña y así carga el logo
    return f
end

local function Draw()
    if not strip or not strip:IsShown() then return end
    local shown, total = ns.Shown()
    -- Primero se piden los precios que faltan: así "ocupado" ya los cuenta.
    local check = {}
    for _, row in ipairs(shown) do
        local id = ns.Step(row)
        if id then check[#check + 1] = id end
    end
    ns.Check(check)
    local busy = ns.Busy()
    strip.refresh:SetEnabled(not busy)
    strip.refresh:SetText(busy and L.REFRESHING or L.REFRESH)
    for i, r in ipairs(strip.rows) do
        local row = shown[i]
        r.row = row
        r:SetShown(row ~= nil)
        if row then
            r.icon:SetTexture((C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(row.crate.id))
                or "Interface\\Icons\\INV_Crate_04")
            r.name:SetText(ns.CrateName(row.crate))
            r.price:SetText(string.format(L.PER_FAVOR, ns.Money(row.perFavor)))
            local id, qty = ns.Step(row)
            local raised = id and ns.Raised(id)
            if not id then
                r.buy:SetText(L.READY)
            elseif raised then
                r.buy:SetText(string.format(L.PAY, ns.Money(raised)))
            else
                r.buy:SetText(id == row.crate.id and L.BUY_CRATE or string.format(L.BUY_FILL, qty))
            end
            r.buy:SetEnabled(id ~= nil and ns.Checked(id) and (not busy or raised ~= nil))
        end
    end
    local status
    local step, steps = ns.Scanning()
    if ns.Buying() then
        status = L.BUYING
    elseif step then
        status = string.format(L.SCANNING, step, steps)
    elseif total == 0 then
        status = L.NO_PRICES
    elseif ns.Checking() > 0 then
        status = string.format(L.CHECKING, ns.Checking())
    else
        status = L.HINT
    end
    strip.status:SetText(status)
end

-- Redibujar se agrupa: muchos eventos seguidos = un solo dibujo.
local queued
function ns.Update()
    if queued or not strip or not strip:IsShown() then return end
    queued = true
    C_Timer.After(0.1, function()
        queued = false
        Draw()
    end)
end

-- Pestaña lateral en el borde derecho de la subasta: una caja del juego con
-- el logo de GG Forge como marca. Enseña u oculta la tira. Va más abajo que la
-- tira para no taparla (ni la pestaña de otros addons de cajones).
local tab

function ns.ToggleStrip()
    local db = ns.db
    db.hidden = ns.StripShown() or nil
    Log("pestaña/comando: lista %s", db.hidden and "oculta" or "visible")
    if db.hidden then ns.HideStrip() else ns.ShowStrip() end
end

local function TabTooltip(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(ADDON)
    GameTooltip:AddLine(L.SUBTITLE, 1, 1, 1)
    GameTooltip:AddLine(L.TAB_HINT, 0.8, 0.8, 0.8, true)
    Brand.TooltipLine(GameTooltip)
    GameTooltip:Show()
end

local function CreateTab()
    local parent = _G.AuctionHouseFrame
    local b = CreateFrame("Button", ADDON .. "Tab", parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    b:SetSize(40, 48)
    b:SetPoint("TOPLEFT", parent, "TOPRIGHT", -2, -215)
    b:SetBackdrop({
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    b:SetBackdropColor(0.08, 0.06, 0.03, 0.95)
    local crate = b:CreateTexture(nil, "ARTWORK")
    crate:SetTexture("Interface\\Icons\\INV_Crate_04")
    crate:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    crate:SetSize(30, 30)
    crate:SetPoint("CENTER", 1, 0)
    local mark = b:CreateTexture(nil, "OVERLAY") -- la marca de GG Forge sobre la caja
    mark:SetTexture(Brand.MEDIA .. "Icon")
    mark:SetSize(15, 15)
    mark:SetPoint("BOTTOMRIGHT", crate, "BOTTOMRIGHT", 2, -2)
    b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    b:SetScript("OnClick", ns.ToggleStrip)
    b:SetScript("OnEnter", TabTooltip)
    b:SetScript("OnLeave", GameTooltip_Hide)
    return b
end

-- Al abrir la subasta: la pestaña siempre; la tira si no la ocultaste.
function ns.OnAuctionShow()
    if _G.AuctionHouseFrame then
        tab = tab or CreateTab()
        tab:Show()
    end
    if not ns.db.hidden then ns.ShowStrip() end
end

function ns.Tab() return tab end

function ns.ShowStrip()
    strip = strip or CreateStrip()
    strip:Show()
    ns.StartScan()
    Draw()
end

function ns.HideStrip()
    if strip then strip:Hide() end
end

function ns.StripShown() return strip ~= nil and strip:IsShown() end
