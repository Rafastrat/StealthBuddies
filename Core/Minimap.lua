------------------------------------------------------------------------
-- Stealth Buddies: botón del minimapa y pestaña "General" de la configuración.
------------------------------------------------------------------------

local ADDON, ns = ...
ns.Load(function() -- se ejecuta al cargar las SavedVariables (idioma)
local L = ns.L
local cdb
ns.OnDB(function(_, c) cdb = c end)

local mm = CreateFrame("Button", "StealthBuddiesMinimapButton", Minimap)
mm:SetSize(31, 31)
mm:SetFrameStrata("MEDIUM")
mm:SetFrameLevel(8)
mm:RegisterForClicks("LeftButtonUp", "RightButtonUp")
mm:RegisterForDrag("LeftButton")
mm:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
do
    local bg = mm:CreateTexture(nil, "BACKGROUND")
    bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    bg:SetSize(20, 20)
    bg:SetPoint("TOPLEFT", 7, -5)
    local icon = mm:CreateTexture(nil, "ARTWORK")
    icon:SetSize(20, 20)
    icon:SetPoint("TOPLEFT", 7, -5)
    icon:SetTexture("Interface\\Icons\\Ability_Stealth")
    icon:SetTexCoord(0.06, 0.94, 0.06, 0.94)
    local border = mm:CreateTexture(nil, "OVERLAY")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT")
end

local function placeMinimap()
    local a = math.rad(cdb.minimap.angle or 200)
    local r = (Minimap:GetWidth() / 2) + 10
    mm:ClearAllPoints()
    mm:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * r, math.sin(a) * r)
end

mm:SetScript("OnDragStart", function(self)
    self:SetScript("OnUpdate", function()
        local mx, my = Minimap:GetCenter()
        local cx, cy = GetCursorPosition()
        local s = Minimap:GetEffectiveScale()
        cdb.minimap.angle = math.deg(math.atan2(cy / s - my, cx / s - mx))
        placeMinimap()
    end)
end)
mm:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
mm:SetScript("OnClick", function() ns.ToggleConfig() end)
mm:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText("Stealth Buddies")
    GameTooltip:AddLine(L["Click: settings"], 1, 1, 1)
    GameTooltip:AddLine(L["Drag: move the button"], 1, 1, 1)
    GameTooltip:Show()
    ns.FixTooltip()
end)
mm:SetScript("OnLeave", function() GameTooltip:Hide() end)
mm:Hide()


-- Pestaña General (al final) -----------------------------------------

local general = ns.AddConfigPage("General", 1000)
ns.ConfigHeader(general, "|cffffd100General|r")
local mmCheck = ns.makeCheck(general, L["Minimap button"],
    function() return not cdb.minimap.hide end,
    function(v) cdb.minimap.hide = not v; mm:SetShown(v) end)
mmCheck:SetPoint("TOPLEFT", 4, -24)
local mmHelp = general:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
mmHelp:SetPoint("TOPLEFT", mmCheck, "BOTTOMLEFT", 26, 0)
mmHelp:SetTextColor(0.75, 0.75, 0.75)
mmHelp:SetText(L["If you hide it, open the settings with /sbud."])

-- Idioma: desplegable propio (sus textos admiten la fuente japonesa aunque
-- el addon aún no esté en japonés). Para toda la cuenta; se aplica al
-- recargar la interfaz.
local loadedLanguage = ns.GetLanguageSetting() or false
local pending -- más abajo

local langHeader = general:CreateFontString(nil, "OVERLAY", "GameFontNormal")
langHeader:SetPoint("TOPLEFT", mmHelp, "BOTTOMLEFT", -26, -18)
langHeader:SetText(L["Language"])

local BACKDROP = {
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 12,
    insets = { left = 3, right = 3, top = 3, bottom = 3 },
}
local function withBackdrop(f)
    if f.SetBackdrop then
        f:SetBackdrop(BACKDROP)
        f:SetBackdropColor(0.05, 0.05, 0.05, 0.95)
        f:SetBackdropBorderColor(0.6, 0.6, 0.6)
    end
end

-- Nombre de una opción: nil es "el del juego".
local function choiceName(code)
    if not code then return format(L["Game language (%s)"], ns.LANG_NAMES[ns.clientLang]) end
    if code == "jaJP" and not ns.cjkFont then return L["Japanese (font not found)"] end
    return ns.LANG_NAMES[code]
end
-- "日本語" necesita la fuente japonesa aunque el addon vaya en otro idioma.
local function setLabel(fs, code)
    fs:SetText(choiceName(code))
    if code == "jaJP" and ns.cjkFont and not ns.font then
        local _, size, flags = fs:GetFont()
        fs:SetFont(ns.cjkFont, ns.jpSize(size), flags or "")
    elseif not ns.font then
        fs:SetFontObject(GameFontHighlight)
    end
end

local langBtn = CreateFrame("Button", nil, general, BackdropTemplateMixin and "BackdropTemplate" or nil)
langBtn:SetSize(240, 24)
langBtn:SetPoint("TOPLEFT", langHeader, "BOTTOMLEFT", 0, -6)
withBackdrop(langBtn)
langBtn.text = langBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
langBtn.text:SetPoint("LEFT", 8, 0)
langBtn.text:SetPoint("RIGHT", -22, 0)
langBtn.text:SetJustifyH("LEFT")
local arrow = langBtn:CreateTexture(nil, "OVERLAY")
arrow:SetTexture("Interface\\ChatFrame\\ChatFrameExpandArrow")
arrow:SetSize(12, 12)
arrow:SetPoint("RIGHT", -6, 0)
arrow:SetRotation(-math.pi / 2)
langBtn:SetHighlightTexture("Interface\\Buttons\\UI-Listbox-Highlight2", "ADD")

local langHelp = general:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
langHelp:SetPoint("TOPLEFT", langBtn, "BOTTOMLEFT", 0, -4)
langHelp:SetPoint("RIGHT", general, "RIGHT", -4, 0)
langHelp:SetJustifyH("LEFT")
langHelp:SetTextColor(0.75, 0.75, 0.75)
langHelp:SetText(L["The addon starts in your game's language. The language you pick is saved for all your characters and applies after reloading the interface."])

local list = CreateFrame("Frame", nil, general, BackdropTemplateMixin and "BackdropTemplate" or nil)
list:SetPoint("TOPLEFT", langBtn, "BOTTOMLEFT", 0, 2)
list:SetWidth(240)
list:SetFrameStrata("FULLSCREEN_DIALOG")
withBackdrop(list)
list:Hide()
general:HookScript("OnHide", function() list:Hide() end)

local function refreshLanguage()
    setLabel(langBtn.text, ns.GetLanguageSetting())
end

local choices = { false }
for _, code in ipairs(ns.LANGS) do tinsert(choices, code) end
for i, code in ipairs(choices) do
    local b = CreateFrame("Button", nil, list)
    b:SetHeight(20)
    b:SetPoint("TOPLEFT", 4, -4 - (i - 1) * 20)
    b:SetPoint("RIGHT", -4, 0)
    b:SetHighlightTexture("Interface\\Buttons\\UI-Listbox-Highlight2", "ADD")
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    b.text:SetPoint("LEFT", 6, 0)
    b.text:SetPoint("RIGHT", -6, 0)
    b.text:SetJustifyH("LEFT")
    setLabel(b.text, code or nil)
    local usable = code ~= "jaJP" or ns.cjkFont
    if not usable then b.text:SetTextColor(0.5, 0.5, 0.5); b:Disable() end
    b:SetScript("OnClick", function()
        ns.SetLanguageSetting(code or nil)
        list:Hide()
        refreshLanguage()
        pending()
    end)
end
list:SetHeight(8 + #choices * 20)
langBtn:SetScript("OnClick", function() list:SetShown(not list:IsShown()) end)

-- Módulos: cada uno se puede desactivar para este personaje. Las casillas
-- se crean al abrir la pestaña (las clases se conocen al entrar).
local modHeader = general:CreateFontString(nil, "OVERLAY", "GameFontNormal")
modHeader:SetPoint("TOPLEFT", langHelp, "BOTTOMLEFT", 0, -18)
modHeader:SetText(L["Modules"])
local modHelp = general:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
modHelp:SetPoint("TOPLEFT", modHeader, "BOTTOMLEFT", 0, -4)
modHelp:SetPoint("RIGHT", general, "RIGHT", -4, 0)
modHelp:SetJustifyH("LEFT")
modHelp:SetTextColor(0.75, 0.75, 0.75)
modHelp:SetText(L["Choose what Stealth Buddies does for this character. Changes apply after reloading the interface."])

local reload = CreateFrame("Button", nil, general, "UIPanelButtonTemplate")
reload:SetSize(160, 22)
reload:SetText(L["Reload interface"])
reload:SetScript("OnClick", function() ReloadUI() end)
reload:Hide()

-- ¿Hay cambios sin aplicar? (lo guardado no coincide con lo cargado)
-- Muestra u oculta el botón de recargar.
local function hasPending()
    if (ns.GetLanguageSetting() or false) ~= loadedLanguage then return true end
    for _, mod in ipairs(ns.modules) do
        if mod.title and mod.available and ns.IsModuleEnabled(mod.name) ~= mod.active then return true end
    end
    return false
end
pending = function() reload:SetShown(hasPending()) end

local modChecks
local function buildModuleChecks()
    if modChecks then return end
    modChecks = {}
    local mods = {}
    for _, mod in ipairs(ns.modules) do
        if mod.title and mod.available then tinsert(mods, mod) end
    end
    table.sort(mods, function(a, b) return (a.order or 99) < (b.order or 99) end)
    local prev = modHelp
    for i, mod in ipairs(mods) do
        local cb = ns.makeCheck(general, mod.title,
            function() return ns.IsModuleEnabled(mod.name) end,
            function(v)
                ns.SetModuleEnabled(mod.name, v)
                pending()
            end)
        cb:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, i == 1 and -6 or 0)
        tinsert(modChecks, cb)
        prev = cb
    end
    reload:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 4, -8)
end

general.Refresh = function()
    mmCheck.Refresh()
    buildModuleChecks()
    for _, cb in ipairs(modChecks) do cb.Refresh() end
    refreshLanguage()
    pending()
end

ns.RegisterModule("Minimapa", {
    InitDB = function(_, c)
        c.minimap = c.minimap or { angle = 200, hide = false }
    end,
    OnLogin = function()
        placeMinimap()
        mm:SetShown(not cdb.minimap.hide)
    end,
})

end) -- ns.Load
