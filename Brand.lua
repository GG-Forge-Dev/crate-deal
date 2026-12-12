-- Marca de GG Forge, igual en todos los addons del catálogo:
--   Brand.AddLogo(frame)     logo de fondo muy tenue (solo se carga con la ventana abierta)
--   Brand.AddCredit(frame)   "Desarrollado por GG Forge" con el icono, abajo a la derecha;
--                            al pulsarlo enseña la web en una caja lista para copiar
--   Brand.TooltipLine(tip)   línea gris "GG Forge · gg-forge.com" para el tooltip
--   Brand.SidePanel(frame)   panel junto a una ventana del juego (la subasta): de los
--                            addons de GG Forge solo se ve uno a la vez
--   Brand.OtherSidePanelShown(frame)  true si ya hay otro de esos paneles abierto
-- WoW no puede abrir el navegador: por eso la web se ofrece para copiar.
local ADDON, ns = ...
local L = ns.L

local Brand = {}
ns.Brand = Brand

Brand.MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\Media\\"
-- La web en el idioma del addon; ?ref= cuenta las visitas que llegan desde cada addon.
Brand.URL = (ns.LANG == 2 and "https://gg-forge.com/" or ns.LANG == 3 and "https://gg-forge.com/pt/"
    or "https://gg-forge.com/en/") .. "?ref=" .. strlower(ADDON)

local NORMAL = { 1, 0.6, 0.1 }
local HOVER = { 1, 0.85, 0.3 }

function Brand.AddLogo(frame, alpha)
    local logo = frame:CreateTexture(nil, "BORDER")
    logo:SetPoint("CENTER")
    logo:SetAlpha(alpha or 0.1)
    local function Fit()
        local side = math.min(frame:GetWidth(), frame:GetHeight()) * 0.8
        logo:SetSize(side, side)
    end
    Fit()
    frame:HookScript("OnShow", function() logo:SetTexture(Brand.MEDIA .. "Logo") end)
    frame:HookScript("OnHide", function() logo:SetTexture(nil) end)
    frame:HookScript("OnSizeChanged", Fit)
    return logo
end

function Brand.AddCredit(frame)
    local credit = CreateFrame("Button", nil, frame)
    credit:SetSize(150, 18)
    credit:SetPoint("BOTTOMRIGHT", -8, 6)
    local icon = credit:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(Brand.MEDIA .. "Icon")
    icon:SetSize(16, 16)
    icon:SetPoint("RIGHT")
    local text = credit:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    text:SetPoint("RIGHT", icon, "LEFT", -4, 0)
    text:SetText(L.DEVELOPED)
    text:SetTextColor(unpack(NORMAL))
    credit:SetWidth(text:GetStringWidth() + 22)
    credit:SetScript("OnEnter", function() text:SetTextColor(unpack(HOVER)) end)
    credit:SetScript("OnLeave", function() text:SetTextColor(unpack(NORMAL)) end)

    -- La caja con la web se crea la primera vez que se pulsa.
    local box
    local function CreateBox()
        box = CreateFrame("EditBox", nil, frame, "InputBoxTemplate")
        box:SetSize(210, 20)
        box:SetPoint("BOTTOMRIGHT", credit, "TOPRIGHT", 0, 16)
        box:SetAutoFocus(false)
        box:SetFrameLevel(credit:GetFrameLevel() + 5)
        local hint = box:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        hint:SetPoint("BOTTOMLEFT", box, "TOPLEFT", -4, 2)
        hint:SetText(L.COPY)
        local function Close()
            box:ClearFocus()
            box:Hide()
        end
        box:SetScript("OnEscapePressed", Close)
        box:SetScript("OnEditFocusLost", Close)
        -- El texto no se puede cambiar: solo está para copiarlo.
        box:SetScript("OnTextChanged", function(self, userInput)
            if userInput then
                self:SetText(Brand.URL)
                self:HighlightText()
            end
        end)
    end
    credit:SetScript("OnClick", function()
        if not box then CreateBox() end
        box:SetText(Brand.URL)
        box:Show()
        box:SetFocus()
        box:HighlightText()
    end)
    return credit
end

function Brand.TooltipLine(tip)
    tip:AddLine("GG Forge · gg-forge.com", 0.5, 0.5, 0.5)
end

-- Los paneles de todos los addons de GG Forge comparten una lista global: al
-- abrir uno se cierran los demás, así nunca quedan uno encima de otro.
local function SidePanels()
    _G.GGForgeSidePanels = _G.GGForgeSidePanels or {}
    return _G.GGForgeSidePanels
end

function Brand.SidePanel(frame)
    local list = SidePanels()
    list[#list + 1] = frame
    frame:HookScript("OnShow", function(self)
        for _, other in ipairs(SidePanels()) do
            if other ~= self and other:IsShown() then other:Hide() end
        end
    end)
end

function Brand.OtherSidePanelShown(frame)
    for _, other in ipairs(SidePanels()) do
        if other ~= frame and other:IsShown() then return true end
    end
    return false
end
