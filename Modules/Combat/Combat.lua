------------------------------------------------------------------------
-- Combate: pestaña de configuración, eventos y comandos del módulo.
------------------------------------------------------------------------

local ADDON, ns = ...
ns.Load(function() -- se ejecuta al cargar las SavedVariables (idioma)
local L = ns.L
local C = ns.Combat
local makeCheck, makeNumberBox, addTooltip = ns.makeCheck, ns.makeNumberBox, ns.addTooltip

local cfg
ns.OnDB(function(_, cdb) cfg = cdb.combat end)

local DEFAULTS = {
    enabled = true,
    width = 180,       -- ancho de las barras (px)
    height = 12,       -- alto de cada barra (px)
    shape = "circle",  -- puntos de combo: "circle" o "rect"
    text = true,       -- números en energía y vida
    nameplate = false, -- encima de la placa de nombre del objetivo
    locked = false,
}

-- Habilidad a vigilar y beneficio del druida, por clase. Con el número de
-- hechizo el nombre sale en el idioma del juego; sin él (o si el juego no lo
-- conoce), se usa el nombre en inglés o en español.
local ES = GetLocale():sub(1, 2) == "es"
local SPELL_ID = {
    ROGUE = nil, -- Apuñalar / Shank: poner aquí su número de hechizo
    DRUID = nil, -- Poder cambiante / Shifting Power: ídem
}
local SPELL = {
    ROGUE = ES and "Apuñalar" or "Shank",
    DRUID = ES and "Poder cambiante" or "Shifting Power",
}
local PROC_ID = 16870 -- Lanzamiento libre (druida)
local PROC = ES and "Lanzamiento libre" or "Clearcasting"

local function spellName(id)
    if not id then return end
    local ok, info = pcall(C_Spell.GetSpellInfo, id)
    local name = ok and type(info) == "table" and info.name
    if name and not ns.isSecret(name) and name ~= "" then return name end
end

------------------------------------------------------------------------
-- Pestaña "Combate"
------------------------------------------------------------------------

local page = ns.AddConfigPage(L["Combat"], 40, "Combat")
ns.ConfigHeader(page,
    L["|cffffd100Combat bars|r  With an enemy target: combo points (top), energy (middle; rage in Bear Form), mana (Druids) and target health (bottom). Alt+drag to move them."])

local widgets = {}
local function check(y, label, help, get, set)
    local cb = makeCheck(page, label, get, set)
    cb:SetPoint("TOPLEFT", 4, y)
    if help then
        local fs = page:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        fs:SetPoint("TOPLEFT", cb, "BOTTOMLEFT", 26, 0)
        fs:SetPoint("RIGHT", page, "RIGHT", -8, 0)
        fs:SetJustifyH("LEFT")
        fs:SetTextColor(0.75, 0.75, 0.75)
        fs:SetText(help)
    end
    tinsert(widgets, cb)
    return cb
end

local function relayout()
    C.Layout()
    C.Refresh()
end

check(-40, L["Enable the combat bars"], nil,
    function() return cfg.enabled end, function(v) cfg.enabled = v; relayout() end)

-- Tamaño: ancho y alto de todas las barras a la vez.
local sizeLabel = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
sizeLabel:SetPoint("TOPLEFT", 8, -76)
sizeLabel:SetText(L["Width"])
local widthBox = makeNumberBox(page, 44,
    function() return cfg.width end,
    function(v) cfg.width = math.max(60, math.min(600, v)); relayout() end)
widthBox:SetPoint("LEFT", sizeLabel, "RIGHT", 10, 0)
local heightLabel = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
heightLabel:SetPoint("LEFT", widthBox, "RIGHT", 18, 0)
heightLabel:SetText(L["Height of each bar"])
local heightBox = makeNumberBox(page, 44,
    function() return cfg.height end,
    function(v) cfg.height = math.max(4, math.min(60, v)); relayout() end)
heightBox:SetPoint("LEFT", heightLabel, "RIGHT", 10, 0)
addTooltip(widthBox, L["Width"], L["Width of the bars, in pixels (60-600)."])
addTooltip(heightBox, L["Height"], L["Height of each bar, in pixels (4-60). All bars change together."])

-- Forma de los puntos de combo.
local shapeLabel = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
shapeLabel:SetPoint("TOPLEFT", 8, -108)
shapeLabel:SetText(L["Combo points:"])
local circleCheck, rectCheck
circleCheck = makeCheck(page, L["Circles"],
    function() return cfg.shape == "circle" end,
    function() cfg.shape = "circle"; circleCheck.Refresh(); rectCheck.Refresh(); relayout() end)
circleCheck:SetPoint("LEFT", shapeLabel, "RIGHT", 8, 0)
rectCheck = makeCheck(page, L["Rectangles"],
    function() return cfg.shape == "rect" end,
    function() cfg.shape = "rect"; circleCheck.Refresh(); rectCheck.Refresh(); relayout() end)
rectCheck:SetPoint("LEFT", circleCheck, "RIGHT", 80, 0)
tinsert(widgets, circleCheck)
tinsert(widgets, rectCheck)

check(-136, L["Show numbers on energy and health"], nil,
    function() return cfg.text end, function(v) cfg.text = v; relayout() end)
check(-162, L["On top of the target's nameplate"],
    L["No health bar: the nameplate already shows it. If the target has no visible nameplate, the bars stay where you put them with Alt+drag."],
    function() return cfg.nameplate end, function(v) cfg.nameplate = v; relayout() end)
check(-210, L["Lock position"], nil,
    function() return cfg.locked end, function(v) cfg.locked = v end)

-- Habilidad a vigilar a la izquierda de la energía.
local spellLabel = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
spellLabel:SetPoint("TOPLEFT", 8, -246)
spellLabel:SetText(L["Ability to track"])
local spellBox = CreateFrame("EditBox", nil, page, "InputBoxTemplate")
spellBox:SetSize(150, 20)
spellBox:SetAutoFocus(false)
spellBox:SetPoint("LEFT", spellLabel, "RIGHT", 12, 0)
local function applySpell(self)
    local v = strtrim(self:GetText() or "")
    if v ~= "" then
        -- Otro nombre: olvidar el número de hechizo de la habilidad anterior.
        if v ~= cfg.spell then cfg.spellID = nil end
        cfg.spell = v
    end
    self:SetText(cfg.spell)
    self:ClearFocus()
    C.FindSpell()
    C.Refresh()
    page.Refresh()
end
spellBox:SetScript("OnEnterPressed", applySpell)
spellBox:SetScript("OnEditFocusLost", applySpell)
spellBox:SetScript("OnEscapePressed", function(self) self:SetText(cfg.spell); self:ClearFocus() end)
addTooltip(spellBox, L["Ability to track"],
    L["Name as shown in your spellbook. Its icon appears to the left of the energy bar with its cooldown, and it glows when it is ready and the energy it grants would not be wasted (if it grants no energy, or in Bear Form, it glows when ready)."])
local spellInfo = page:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
spellInfo:SetPoint("TOPLEFT", spellLabel, "BOTTOMLEFT", 0, -8)
spellInfo:SetPoint("RIGHT", page, "RIGHT", -8, 0)
spellInfo:SetJustifyH("LEFT")

-- Druida: beneficio a vigilar a la derecha de la energía.
local procLabel = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
procLabel:SetPoint("TOPLEFT", 8, -290)
procLabel:SetText(L["Buff to track"])
local procBox = CreateFrame("EditBox", nil, page, "InputBoxTemplate")
procBox:SetSize(150, 20)
procBox:SetAutoFocus(false)
procBox:SetPoint("LEFT", procLabel, "RIGHT", 12, 0)
local function applyProc(self)
    local v = strtrim(self:GetText() or "")
    if v ~= "" and v ~= cfg.proc then cfg.proc = v; cfg.procIDs = {} end
    self:SetText(cfg.proc)
    self:ClearFocus()
end
procBox:SetScript("OnEnterPressed", applyProc)
procBox:SetScript("OnEditFocusLost", applyProc)
procBox:SetScript("OnEscapePressed", function(self) self:SetText(cfg.proc); self:ClearFocus() end)
addTooltip(procBox, L["Buff to track (Druid)"],
    L["Name of the buff as shown on your buff bar. While you have it, its icon appears to the right of the energy bar (or rage, in Bear Form) with the glow."])

local resetBtn = CreateFrame("Button", nil, page, "UIPanelButtonTemplate")
resetBtn:SetSize(190, 24)
resetBtn:SetPoint("TOPLEFT", 6, -326)
resetBtn:SetText(L["Reset position"])
resetBtn:SetScript("OnClick", function() cfg.pos = nil; C.Place() end)
local testBtn = CreateFrame("Button", nil, page, "UIPanelButtonTemplate")
testBtn:SetSize(190, 24)
testBtn:SetPoint("LEFT", resetBtn, "RIGHT", 10, 0)
testBtn:SetText(L["Test the bars"])
addTooltip(testBtn, L["Test mode"], L["Shows the bars without a target, to place them and check their size."])
testBtn:SetScript("OnClick", function() C.ToggleTest() end)

page.Refresh = function()
    for _, cb in ipairs(widgets) do cb.Refresh() end
    widthBox.Refresh()
    heightBox.Refresh()
    if not spellBox:HasFocus() then spellBox:SetText(cfg.spell) end
    local druid = ns.class == "DRUID"
    procLabel:SetShown(druid)
    procBox:SetShown(druid)
    if druid and not procBox:HasFocus() then procBox:SetText(cfg.proc) end
    if C.spellID then
        spellInfo:SetText(format(L["|cff00ff00Learned|r (spell %d). Grants: %s."], C.spellID,
            C.gain and (C.gain .. L[" energy"]) or L["|cffff5555not found in its description|r"]))
    else
        spellInfo:SetText(L["|cff999999Not learned (or the name does not match): its icon is not shown.|r"])
    end
end

------------------------------------------------------------------------
-- Registro del módulo
------------------------------------------------------------------------

local function onEvent(event, unit)
    if event == "PLAYER_TARGET_CHANGED" or event == "NAME_PLATE_UNIT_ADDED"
        or event == "NAME_PLATE_UNIT_REMOVED" or event == "UNIT_FLAGS" or event == "UNIT_HEALTH" then
        if (event == "UNIT_FLAGS" or event == "UNIT_HEALTH") and unit ~= "target" then return end
        C.Refresh()
    elseif event == "UPDATE_SHAPESHIFT_FORM" or event == "UNIT_DISPLAYPOWER" then
        -- Druida: cambio de forma (energía, ira; combo y proc).
        C.Layout()
    elseif event == "UNIT_MAXPOWER" then
        -- Energía máxima nueva (talento, equipo...): el umbral del brillo y
        -- los puntos de combo pueden cambiar.
        if unit == "player" then
            C.FindSpell()
            C.Layout()
        end
    elseif event == "PLAYER_REGEN_ENABLED" then
        -- Cambios de visibilidad hechos en combate: se aplican ahora.
        if C.driverPending then C.Refresh() end
    else
        -- Talentos u hechizos nuevos: la energía que otorga, el cooldown y la
        -- energía máxima pueden haber cambiado.
        C.FindSpell()
        C.Layout()
        C.Refresh()
        ns.RefreshConfig()
    end
end

ns.RegisterModule("Combat", {
    classes = { ROGUE = true, DRUID = true },
    title = L["Combat"], order = 2,
    InitDB = function(_, cdb)
        cdb.combat = cdb.combat or {}
        local c = cdb.combat
        for k, v in pairs(DEFAULTS) do
            if c[k] == nil then c[k] = v end
        end
        if c.spell == nil then
            c.spell = spellName(SPELL_ID[ns.class]) or SPELL[ns.class]
            c.spellID = SPELL_ID[ns.class]
        end
        if c.proc == nil then c.proc = spellName(PROC_ID) or PROC end
    end,
    OnLogin = function()
        for _, e in ipairs({ "PLAYER_TARGET_CHANGED", "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED",
            "UNIT_FLAGS", "UNIT_HEALTH", "UNIT_MAXPOWER", "SPELLS_CHANGED", "LEARNED_SPELL_IN_TAB",
            "PLAYER_TALENT_UPDATE", "CHARACTER_POINTS_CHANGED", "TRAIT_CONFIG_UPDATED",
            "ACTIVE_TALENT_GROUP_CHANGED", "PLAYER_LEVEL_UP", "PLAYER_REGEN_ENABLED",
            "UPDATE_SHAPESHIFT_FORM", "UNIT_DISPLAYPOWER",
            "SPELL_TEXT_UPDATE" }) do
            ns.On(e, onEvent)
        end
        C.FindSpell()
        C.Layout()
        C.Refresh()
    end,
})

local function combatSlash(rest)
    if strlower(rest or "") == "test" then C.ToggleTest() else ns.ToggleConfig() end
end
ns.Slash("combat", combatSlash, "Combat")
ns.Slash("combate", combatSlash, "Combat")

end) -- ns.Load
