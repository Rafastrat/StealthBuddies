------------------------------------------------------------------------
-- Stealth Buddies: widgets comunes (estilo estándar de Blizzard).
------------------------------------------------------------------------

local ADDON, ns = ...
ns.Load(function() -- se ejecuta al cargar las SavedVariables (idioma)

-- Icono recortado (sin el borde propio) dentro de un marco negro de 1 px.
-- Devuelve la textura del icono y la del marco.
local function makeIcon(parent, size)
    local icon = parent:CreateTexture(nil, "ARTWORK")
    icon:SetSize(size, size)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local edge = parent:CreateTexture(nil, "BACKGROUND")
    edge:SetColorTexture(0, 0, 0, 1)
    edge:SetPoint("TOPLEFT", icon, -1, 1)
    edge:SetPoint("BOTTOMRIGHT", icon, 1, -1)
    return icon, edge
end

local function addTooltip(frame, title, text)
    frame:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(title, 1, 1, 1)
        if text then GameTooltip:AddLine(text, nil, nil, nil, true) end
        GameTooltip:Show()
        ns.FixTooltip()
    end)
    frame:HookScript("OnLeave", function() GameTooltip:Hide() end)
end

local function makeCheck(parent, label, get, set, tipTitle, tip)
    local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    cb:SetSize(24, 24)
    local builtin = cb.Text or cb.text
    if builtin then builtin:SetText("") end
    cb.label = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    cb.label:SetPoint("LEFT", cb, "RIGHT", 2, 1)
    cb.label:SetText(label or "")
    cb:SetScript("OnClick", function(self) set(self:GetChecked() and true or false) end)
    cb.Refresh = function() cb:SetChecked(get() and true or false) end
    if tipTitle then addTooltip(cb, tipTitle, tip) end
    return cb
end

local function makeNumberBox(parent, width, get, set)
    local eb = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    eb:SetSize(width or 40, 20)
    eb:SetAutoFocus(false)
    eb:SetNumeric(true)
    eb:SetMaxLetters(4)
    eb:SetJustifyH("CENTER")
    local function apply(self)
        local v = tonumber(self:GetText())
        if v then set(v) end
        self:SetText(tostring(get()))
        self:ClearFocus()
    end
    eb:SetScript("OnEnterPressed", apply)
    eb:SetScript("OnEditFocusLost", apply)
    eb:SetScript("OnEscapePressed", function(self) self:SetText(tostring(get())); self:ClearFocus() end)
    eb.Refresh = function() if not eb:HasFocus() then eb:SetText(tostring(get())) end end
    return eb
end

local function makeWindow(name, w, h, title)
    local f = CreateFrame("Frame", name, UIParent, "BasicFrameTemplateWithInset")
    f:SetSize(w, h)
    f:SetFrameStrata("DIALOG")
    local t = f.TitleText or f.title
    if not t then
        t = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        t:SetPoint("TOP", 0, -5)
    end
    t:SetText(title)
    f.titleFS = t
    f:Hide()
    return f
end


ns.makeIcon = makeIcon
ns.addTooltip = addTooltip
ns.makeCheck = makeCheck
ns.makeNumberBox = makeNumberBox
ns.makeWindow = makeWindow

end) -- ns.Load
