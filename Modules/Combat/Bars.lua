------------------------------------------------------------------------
-- Combate: rectángulo con tres barras para tu objetivo enemigo.
--
--   [puntos de combo]                    arriba (no en forma de oso)
--   [icono] [energía / ira] [proc]       icono y proc: Ability.lua (proc: druidas)
--   [maná]                               solo druidas, algo más fina
--   [vida del objetivo]                  abajo (no sobre la placa)
--
-- Druidas: en forma de oso la barra es de ira (con su color) y sin puntos
-- de combo; en el resto, energía como el pícaro. Lanzamiento libre va a la
-- derecha en todas las formas.
--
-- Forever puede ocultar a los addons la energía, el combo y la vida
-- ("valores secretos"): se pueden pasar a una barra pero no comparar ni
-- sumar. Por eso todo se pinta con StatusBar, que los acepta:
--   * energía y vida: una barra normal (SetMinMaxValues/SetValue);
--   * cada punto de combo es su propia barra con mínimo i-1 y máximo i:
--     con N puntos, las barras 1..N quedan llenas y el resto vacías.
------------------------------------------------------------------------

local ADDON, ns = ...
ns.Load(function() -- se ejecuta al cargar las SavedVariables (idioma)
local Lchat = ns.Lchat
ns.Combat = ns.Combat or {}
local C = ns.Combat

local say, dlog, debugOn, isSecret = ns.say, ns.dlog, ns.debugOn, ns.isSecret

local cfg -- StealthBuddiesCharDB.combat
ns.OnDB(function(_, cdb) cfg = cdb.combat end)

local PT = Enum and Enum.PowerType or {}
local ENERGY, COMBO = PT.Energy or 3, PT.ComboPoints or 4
local RAGE, MANA = PT.Rage or 1, PT.Mana or 0
local WHITE = "Interface\\Buttons\\WHITE8X8"
local BAR_TEX = "Interface\\TargetingFrame\\UI-StatusBar"
local CIRCLE = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local PAD = 5       -- margen interior del rectángulo
local GAP = 2       -- separación entre barras y entre puntos de combo
local MAX_COMBO = 5 -- si el juego no deja leer el máximo
local COMBO_R, COMBO_G, COMBO_B = 1, 0.25, 0.1

-- Lecturas protegidas: pueden fallar o devolver valores secretos.
local function safe(fn, ...)
    if not fn then return nil end
    local ok, v = pcall(fn, ...)
    if ok then return v end
end
local function plain(v)
    if v == nil or isSecret(v) then return nil end
    return v
end
C.safe, C.plain, C.ENERGY = safe, plain, ENERGY

-- Colores de las barras de energía, ira y maná de Blizzard.
local FALLBACK = { ENERGY = { 1, 1, 0 }, RAGE = { 1, 0, 0 }, MANA = { 0, 0, 1 } }
local function powerColor(token, index)
    local c = PowerBarColor and (PowerBarColor[token] or PowerBarColor[index])
    if c then return c.r, c.g, c.b end
    return unpack(FALLBACK[token])
end

-- Druida en forma de oso: su recurso es la ira.
local function bearForm()
    if ns.class ~= "DRUID" then return false end
    return plain(safe(UnitPowerType, "player")) == RAGE
end

------------------------------------------------------------------------
-- Marco y barras
------------------------------------------------------------------------

local frame = CreateFrame("Frame", "StealthBuddiesCombatFrame", UIParent)
frame:SetMovable(true)
frame:SetClampedToScreen(true)
frame:EnableMouse(true)
frame:SetFrameStrata("MEDIUM")
frame:Hide()
C.frame = frame
ns.FontRoot(frame)

-- Fondo con borde, en su propio marco por debajo de las barras: con los
-- combos en círculos solo rodea las barras y los círculos quedan sueltos.
local box = CreateFrame("Frame", nil, frame, BackdropTemplateMixin and "BackdropTemplate" or nil)
box:SetFrameLevel(frame:GetFrameLevel())
box:SetAllPoints()
if box.SetBackdrop then
    box:SetBackdrop({
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    box:SetBackdropColor(0.05, 0.05, 0.05, 0.85)
    box:SetBackdropBorderColor(0.6, 0.6, 0.6)
end

local function setColor(bar, r, g, b)
    bar:SetStatusBarColor(r, g, b)
    bar.bg:SetVertexColor(r * 0.2, g * 0.2, b * 0.2, 0.8)
end

local function makeBar(r, g, b)
    local bar = CreateFrame("StatusBar", nil, frame)
    bar:SetStatusBarTexture(BAR_TEX)
    bar:SetMinMaxValues(0, 1)
    bar:SetValue(0)
    bar.bg = bar:CreateTexture(nil, "BACKGROUND")
    bar.bg:SetAllPoints()
    bar.bg:SetTexture(WHITE)
    setColor(bar, r, g, b)
    bar.text = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    bar.text:SetPoint("CENTER")
    return bar
end

local power = makeBar(powerColor("ENERGY", ENERGY)) -- energía o ira
local mana = makeBar(powerColor("MANA", MANA))      -- solo druidas
local health = makeBar(0, 0.8, 0)
local comboRow = CreateFrame("Frame", nil, frame)
local points = {}

-- Un punto de combo: barra de un solo punto (ver arriba).
local function getPoint(i)
    if points[i] then return points[i] end
    local p = CreateFrame("StatusBar", nil, comboRow)
    p:SetMinMaxValues(i - 1, i)
    p:SetValue(0)
    p.bg = p:CreateTexture(nil, "BACKGROUND")
    p.bg:SetAllPoints()
    points[i] = p
    return p
end

------------------------------------------------------------------------
-- Disposición: ancho y alto (todas las barras a la vez) y forma del combo.
------------------------------------------------------------------------

local numPoints = MAX_COMBO

local function layout()
    if not cfg then return end
    -- Sobre la placa los bordes van anclados a su barra de vida (place()):
    -- el ancho es el que tenga ahora el marco.
    local w, h = cfg.width, cfg.height
    if C.onPlate then
        local fw = plain(safe(frame.GetWidth, frame))
        if type(fw) == "number" and fw > PAD * 2 + 20 then w = fw - PAD * 2 end
    end
    local max = plain(safe(UnitPowerMax, "player", COMBO))
    numPoints = (type(max) == "number" and max > 0 and max <= 10) and max or MAX_COMBO
    local druid = ns.class == "DRUID"
    local bear = bearForm()
    C.bear = bear
    if bear then setColor(power, powerColor("RAGE", RAGE)) else setColor(power, powerColor("ENERGY", ENERGY)) end

    local circle = cfg.shape == "circle"
    local size = (w - GAP * (numPoints - 1)) / numPoints
    if circle then size = math.min(size, h * 1.6) end
    local comboH = circle and size or h
    local total = size * numPoints + GAP * (numPoints - 1)
    comboRow:ClearAllPoints()
    -- Los círculos van fuera del fondo, pegados al borde superior del marco.
    comboRow:SetPoint("TOPLEFT", PAD, circle and 0 or -PAD)
    comboRow:SetSize(w, comboH)
    for i = 1, math.max(numPoints, #points) do
        local p = getPoint(i)
        if i <= numPoints then
            p:ClearAllPoints()
            p:SetSize(size, comboH)
            p:SetPoint("LEFT", comboRow, "LEFT", (w - total) / 2 + (i - 1) * (size + GAP), 0)
            p:SetStatusBarTexture(circle and CIRCLE or BAR_TEX)
            p:SetStatusBarColor(COMBO_R, COMBO_G, COMBO_B)
            p.bg:SetTexture(circle and CIRCLE or WHITE)
            p.bg:SetVertexColor(0.25, 0.08, 0.05, 0.9)
            p:Show()
        else
            p:Hide()
        end
    end

    -- En forma de oso no hay puntos de combo: la fila desaparece.
    comboRow:SetShown(not bear)
    local top = bear and 0 or (comboH + GAP)

    -- Círculos: el fondo empieza debajo de ellos.
    local boxTop = (circle and not bear) and top or 0
    box:ClearAllPoints()
    box:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -boxTop)
    box:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
    box:SetFrameLevel(frame:GetFrameLevel())

    power:ClearAllPoints()
    power:SetPoint("TOPLEFT", frame, "TOPLEFT", PAD, -PAD - top)
    power:SetSize(w, h)
    power.h = h
    local last, height = power, top + h

    -- Druidas: maná debajo, algo más fina.
    mana:SetShown(druid)
    if druid then
        local manaH = math.max(4, math.floor(h * 0.65 + 0.5))
        mana:ClearAllPoints()
        mana:SetPoint("TOPLEFT", power, "BOTTOMLEFT", 0, -GAP)
        mana:SetSize(w, manaH)
        mana.h = manaH
        last, height = mana, height + GAP + manaH
    end

    -- Sobre la placa de nombre la vida ya la enseña el juego.
    local showHealth = not C.onPlate
    health:SetShown(showHealth)
    if showHealth then
        health:ClearAllPoints()
        health:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, -GAP)
        health:SetSize(w, h)
        health.h = h
        height = height + GAP + h
    end

    local fontH = math.max(8, math.min(14, h - 2))
    for _, b in ipairs({ power, mana, health }) do
        local font, _, flags = b.text:GetFont()
        local bh = b.h or h
        if font then b.text:SetFont(font, math.min(fontH, bh + 2), flags) end
        b.text:SetShown(cfg.text and bh >= 8)
    end

    C.LayoutAbility(power, h, GAP)
    C.LayoutProc(power, h, GAP)

    height = height + PAD * 2
    if C.onPlate then
        frame:SetHeight(height) -- el ancho lo pone el anclaje
    else
        frame:SetSize(w + PAD * 2, height)
    end
    C.laidWidth = w
end
C.Layout = layout

------------------------------------------------------------------------
-- Posición: libre (Alt+arrastrar) o sobre la placa de nombre del objetivo.
--
-- Sobre la placa, los bordes izquierdo y derecho del marco se anclan a los
-- de su barra de vida: el juego lo estira o encoge con ella (cambia al
-- seleccionarla o en los bordes de la pantalla). Como los addons de placas
-- (Plater, Kui...), funciona en mazmorras: las placas de enemigo están
-- permitidas. El alto del nombre puede ser secreto: se guarda el último
-- que se pudo leer. Si la barra de vida de Blizzard no fuera accesible, se
-- ancla al marco base de la placa. /sbud debug apunta qué camino se usó.
------------------------------------------------------------------------

local function plateParts(plate)
    local uf = plate.UnitFrame or plate
    local hb = uf.healthBar or uf.HealthBar
        or (uf.HealthBarsContainer and (uf.HealthBarsContainer.healthBar or uf.HealthBarsContainer))
    return hb, uf.name or uf.Name
end

local lastPlateLog
local function plateLog(msg)
    if debugOn() and msg ~= lastPlateLog then
        lastPlateLog = msg
        dlog("combate placa: %s", msg)
    end
end

local function forbidden(f)
    return f and f.IsForbidden and f:IsForbidden()
end

local function anchorToPlate()
    if not cfg.nameplate then return false end
    local okP, plate = pcall(C_NamePlate.GetNamePlateForUnit, "target")
    if not okP then plateLog("GetNamePlateForUnit falló: " .. tostring(plate)); return false end
    if not plate then plateLog("el objetivo no tiene placa visible"); return false end
    if forbidden(plate) then plateLog("la placa está prohibida para addons"); return false end

    local okParts, hb, name = pcall(plateParts, plate)
    if okParts and hb and not forbidden(hb) then
        local nameH = cfg.plateNameH or 12
        if name and not forbidden(name) then
            pcall(function()
                if name:IsShown() then
                    local h = name:GetHeight() * name:GetEffectiveScale() / frame:GetEffectiveScale()
                    if not isSecret(h) and h > 0 and h < 60 then nameH = h; cfg.plateNameH = h end
                else
                    nameH = 0
                end
            end)
        end
        local okA, err = pcall(function()
            frame:ClearAllPoints()
            frame:SetPoint("BOTTOMLEFT", hb, "TOPLEFT", 0, nameH + 1)
            frame:SetPoint("BOTTOMRIGHT", hb, "TOPRIGHT", 0, nameH + 1)
        end)
        if okA then plateLog("anclado a la barra de vida de la placa"); return true end
        plateLog("no se pudo anclar a la barra de vida: " .. tostring(err))
    else
        local why = not okParts and tostring(hb) or (hb and "bloqueada para addons" or "no encontrada")
        plateLog("barra de vida de la placa no accesible: " .. why)
    end

    local okB, errB = pcall(function()
        frame:ClearAllPoints()
        frame:SetPoint("BOTTOMLEFT", plate, "TOPLEFT", 0, 0)
        frame:SetPoint("BOTTOMRIGHT", plate, "TOPRIGHT", 0, 0)
    end)
    if okB then plateLog("anclado al marco base de la placa"); return true end
    plateLog("no se pudo anclar a la placa: " .. tostring(errB))
    return false
end

local function place()
    local wasOnPlate = C.onPlate
    C.onPlate = anchorToPlate() and true or false
    if not C.onPlate then
        frame:ClearAllPoints()
        local p = cfg.pos
        if p then
            frame:SetPoint(p[1], UIParent, p[2], p[3], p[4])
        else
            frame:SetPoint("CENTER", UIParent, "CENTER", 0, -180)
        end
    end
    if wasOnPlate ~= C.onPlate then layout() end
end
C.Place = place

frame:SetScript("OnMouseDown", function(self, button)
    if button == "LeftButton" and IsAltKeyDown() and not cfg.locked and not cfg.nameplate then
        self:StartMoving()
        self.moving = true
    end
end)
frame:SetScript("OnMouseUp", function(self)
    if not self.moving then return end
    self:StopMovingOrSizing()
    self.moving = false
    local x, y = self:GetLeft(), self:GetTop()
    self:ClearAllPoints()
    self:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y)
    cfg.pos = { "TOPLEFT", "BOTTOMLEFT", x, y }
end)

-- La placa cambió de ancho: volver a repartir los puntos de combo.
frame:SetScript("OnSizeChanged", function(_, w)
    w = plain(w)
    if C.onPlate and type(w) == "number" and C.laidWidth and math.abs((w - PAD * 2) - C.laidWidth) > 0.5 then
        layout()
    end
end)

------------------------------------------------------------------------
-- Visibilidad: la decide el juego con una condición de macro (objetivo
-- atacable y vivo). En mazmorras Forever oculta a los addons si el objetivo
-- existe o es atacable, pero las condiciones de macro se evalúan dentro del
-- juego. Cambiarla solo se puede fuera de combate: si no, al salir.
------------------------------------------------------------------------

C.testMode = false

local function driverState()
    if not (cfg and cfg.enabled) then return "hide" end
    if C.testMode then return "show" end
    return "[@target,harm,nodead] show; hide"
end

local currentDriver
local function applyDriver()
    local d = driverState()
    if d == currentDriver then return end
    if InCombatLockdown() then C.driverPending = true; return end
    C.driverPending = false
    RegisterStateDriver(frame, "visibility", d)
    currentDriver = d
end

------------------------------------------------------------------------
-- Actualización (20 veces por segundo mientras se ve)
------------------------------------------------------------------------

local function setBar(bar, cur, max)
    if max then pcall(bar.SetMinMaxValues, bar, 0, max) end
    if cur then pcall(bar.SetValue, bar, cur) end
    if bar.text:IsShown() and not pcall(bar.text.SetFormattedText, bar.text, "%d / %d", cur or 0, max or 0) then
        pcall(bar.text.SetText, bar.text, cur)
    end
end

local function update()
    -- Vida del objetivo; sin objetivo (modo prueba), la tuya.
    local unit = "target"
    local ok, exists = pcall(function() return UnitExists("target") and true or false end)
    if ok and not exists then unit = "player" end

    -- Cambio de forma del druida: rehacer la disposición.
    local bear = bearForm()
    if bear ~= C.bear then layout() end

    local kind = bear and RAGE or ENERGY
    local e, emax = safe(UnitPower, "player", kind), safe(UnitPowerMax, "player", kind)
    setBar(power, e, emax)
    if ns.class == "DRUID" then
        setBar(mana, safe(UnitPower, "player", MANA), safe(UnitPowerMax, "player", MANA))
    end
    setBar(health, safe(UnitHealth, unit), safe(UnitHealthMax, unit))

    -- Combo: cada punto se llena solo si los puntos llegan a su número.
    local cp = safe(GetComboPoints, "player", "target")
    if cp == nil then cp = safe(UnitPower, "player", COMBO) end
    if C.testMode and (cp == nil or (not isSecret(cp) and cp == 0)) then cp = 3 end
    if cp ~= nil then
        for i = 1, numPoints do pcall(points[i].SetValue, points[i], cp) end
    end

    C.UpdateAbility(e, emax, bear)
    C.UpdateProc(ns.class == "DRUID")
end

local elapsed, sincePlace = 0, 0
frame:SetScript("OnUpdate", function(_, dt)
    -- Sobre la placa, recolocar cada cuarto de segundo (el nombre cambia).
    sincePlace = sincePlace + dt
    if cfg.nameplate and sincePlace >= 0.25 and not frame.moving then
        sincePlace = 0
        place()
    end
    elapsed = elapsed + dt
    if elapsed < 0.05 then return end
    elapsed = 0
    update()
end)

frame:HookScript("OnShow", function()
    place()
    update()
end)
frame:HookScript("OnHide", function() C.HideGlow() end)

-- Recolocar y actualizar; la visibilidad la lleva el juego.
function C.Refresh()
    applyDriver()
    if frame:IsShown() then
        place()
        update()
    end
end

function C.ToggleTest()
    C.testMode = not C.testMode
    say(C.testMode and Lchat["combat: test mode on."] or Lchat["combat: test mode off."])
    C.Refresh()
end

end) -- ns.Load
