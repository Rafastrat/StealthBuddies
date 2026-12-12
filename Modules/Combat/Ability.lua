------------------------------------------------------------------------
-- Combate: icono de la habilidad a vigilar a la izquierda de la energía
-- ("Apuñalar"/Shank del pícaro, "Poder cambiante"/Shifting Power del druida)
-- y, en druidas, "Lanzamiento libre" (Clearcasting) a la derecha mientras
-- está activo.
--
-- * Solo si la habilidad está aprendida. Se busca por su nombre en el libro
--   de hechizos (configurable).
-- * La energía que otorga se lee de su descripción, que el juego ya muestra
--   con tus talentos y tu rango. Se vuelve a leer al cambiar talentos,
--   hechizos, nivel o energía máxima.
-- * Cooldown: barrido de reloj y número encima del icono.
-- * Brillo dorado cuando está lista y lo que otorga cabe en la energía que
--   falta para el máximo (no se desperdicia nada). Si su descripción no da
--   energía, o el druida está en forma de oso (ira), brilla al estar lista.
--
-- En combate Forever oculta a los addons la energía y el inicio/duración
-- del cooldown ("valores secretos"); isActive e isOnGCD siguen legibles.
-- Lo oculto no se lee nunca: se le pasa al juego, que sí puede usarlo:
--   * número: el objeto de duración (C_Spell.GetSpellCooldownDuration);
--   * brillo: una curva escalonada que el juego evalúa con tu energía
--     (UnitPowerPercent), 1 hasta el umbral y 0 por encima, puesta como
--     transparencia del brillo. El umbral necesita la energía máxima, que
--     se guarda cada vez que se puede leer.
------------------------------------------------------------------------

local ADDON, ns = ...
ns.Load(function() -- se ejecuta al cargar las SavedVariables (idioma)
local L = ns.L
local C = ns.Combat

local dlog, debugOn, isSecret, makeIcon = ns.dlog, ns.debugOn, ns.isSecret, ns.makeIcon
local safe, plain, ENERGY = C.safe, C.plain, C.ENERGY

local cfg
ns.OnDB(function(_, cdb) cfg = cdb.combat end)

------------------------------------------------------------------------
-- Icono, cooldown y número
------------------------------------------------------------------------

local ability = CreateFrame("Frame", nil, C.frame)
ability.icon = makeIcon(ability, 20)
ability.icon:SetAllPoints()
ability.cd = CreateFrame("Cooldown", nil, ability, "CooldownFrameTemplate")
ability.cd:SetAllPoints(ability.icon)
-- El número lo pinta el addon: así sale también en combate y no depende de
-- opciones del cliente. Sin números de Blizzard ni de OmniCC encima.
if ability.cd.SetHideCountdownNumbers then ability.cd:SetHideCountdownNumbers(true) end
ability.cd.noCooldownCount = true
ability.timer = ability:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
ability.timer:SetPoint("CENTER")
ability.timer:SetTextColor(1, 1, 1)
ability.timer:SetDrawLayer("OVERLAY", 7)
ability:EnableMouse(true)
ability:SetScript("OnEnter", function(self)
    if not C.spellID then return end
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetSpellByID(C.spellID)
    if C.gain then
        GameTooltip:AddLine(format(L["Stealth Buddies: grants %d energy. It glows when none of it would be wasted."], C.gain),
            0.6, 0.8, 1, true)
    end
    GameTooltip:Show()
    ns.FixTooltip()
end)
ability:SetScript("OnLeave", function() GameTooltip:Hide() end)
ability:Hide()

------------------------------------------------------------------------
-- Brillo: texturas del aviso de habilidad activada de Blizzard (IconAlert:
-- brillo exterior e interior), por fuera del icono y latiendo.
------------------------------------------------------------------------

local ALERT = "Interface\\SpellActivationOverlay\\IconAlert"

-- Brillo para un icono: devuelve el marco (mostrar/ocultar) y una función
-- para darle tamaño según el icono.
local function makeGlow(parent)
    local g = CreateFrame("Frame", nil, parent)
    g:SetPoint("CENTER")
    g:SetFrameLevel(parent:GetFrameLevel() + 5)
    local outer = g:CreateTexture(nil, "ARTWORK")
    outer:SetTexture(ALERT)
    outer:SetTexCoord(0.00781250, 0.50781250, 0.27734375, 0.52734375)
    outer:SetBlendMode("ADD")
    outer:SetAllPoints()
    local inner = g:CreateTexture(nil, "ARTWORK")
    inner:SetTexture(ALERT)
    inner:SetTexCoord(0.00781250, 0.50781250, 0.53515625, 0.78515625)
    inner:SetBlendMode("ADD")
    inner:SetPoint("CENTER")
    local pulse = g:CreateAnimationGroup()
    pulse:SetLooping("BOUNCE")
    local grow = pulse:CreateAnimation("Scale")
    if grow.SetScaleFrom then grow:SetScaleFrom(1, 1); grow:SetScaleTo(1.18, 1.18)
    elseif grow.SetScale then grow:SetScale(1.18, 1.18) end
    grow:SetDuration(0.45)
    for _, tex in ipairs({ outer, inner }) do
        local ag = tex:CreateAnimationGroup()
        ag:SetLooping("BOUNCE")
        local fade = ag:CreateAnimation("Alpha")
        fade:SetFromAlpha(0.55)
        fade:SetToAlpha(1)
        fade:SetDuration(0.45)
        tex.anim = ag
    end
    g:SetScript("OnShow", function() pulse:Play(); outer.anim:Play(); inner.anim:Play() end)
    g:SetScript("OnHide", function() pulse:Stop(); outer.anim:Stop(); inner.anim:Stop() end)
    g:Hide()
    local function size(iconSize)
        g:SetSize(iconSize * 2.2, iconSize * 2.2)
        inner:SetSize(iconSize * 1.25, iconSize * 1.25)
    end
    return g, size
end

local glowFrame, sizeGlow = makeGlow(ability)

-- Reserva si la transparencia no admitiera el valor secreto: barra de
-- estado con forma de brillo, llena (visible) o vacía.
local reserveGlow = CreateFrame("StatusBar", nil, ability)
reserveGlow:SetPoint("CENTER")
reserveGlow:SetFrameLevel(ability:GetFrameLevel() + 5)
reserveGlow:SetStatusBarTexture("Interface\\Buttons\\UI-ActionButton-Border")
reserveGlow:SetStatusBarColor(1, 0.85, 0.2)
reserveGlow:SetMinMaxValues(0, 1)
do
    local tex = reserveGlow:GetStatusBarTexture()
    if tex and tex.SetBlendMode then tex:SetBlendMode("ADD") end
end
reserveGlow:Hide()

local glowing = false
-- Valor normal: mostrar u ocultar.
local function setGlow(on)
    on = on and true or false
    reserveGlow:Hide()
    if on then glowFrame:SetAlpha(1) end
    if on == glowing then return end
    glowing = on
    glowFrame:SetShown(on)
end

-- Valor secreto (0 o 1): a la transparencia; si no lo admite, a la reserva.
local glowLogged
local function setGlowSecret(v)
    glowing = true
    glowFrame:Show()
    local how = "transparencia"
    if not pcall(glowFrame.SetAlpha, glowFrame, v) then
        glowFrame:SetAlpha(0)
        pcall(reserveGlow.SetValue, reserveGlow, v)
        reserveGlow:Show()
        how = "barra de reserva"
    else
        reserveGlow:Hide()
    end
    if debugOn() and how ~= glowLogged then
        glowLogged = how
        dlog("combate brillo con energía secreta: %s", how)
    end
end

-- Curva escalonada para el umbral actual (se rehace si cambia la ganancia
-- o la energía máxima): 1 hasta (máximo - ganancia), 0 por encima.
local glowCurve, curveKey
local function getGlowCurve(maxEnergy)
    if not (C_CurveUtil and C_CurveUtil.CreateCurve and UnitPowerPercent and C.gain and maxEnergy) then return end
    local key = C.gain .. "/" .. maxEnergy
    if key == curveKey then return glowCurve end
    local t = (maxEnergy - C.gain) / maxEnergy
    local ok, curve = pcall(C_CurveUtil.CreateCurve)
    if not ok or not curve then return end
    pcall(function()
        local step = Enum and Enum.LuaCurveType and Enum.LuaCurveType.Step
        if step and curve.SetType then curve:SetType(step) end
        if t < 0 then
            curve:AddPoint(0, 0); curve:AddPoint(1, 0)
        elseif t >= 1 then
            curve:AddPoint(0, 1); curve:AddPoint(1, 1)
        else
            curve:AddPoint(0, 1); curve:AddPoint(t, 1); curve:AddPoint(t + 0.0001, 0); curve:AddPoint(1, 0)
        end
    end)
    glowCurve, curveKey = curve, key
    return curve
end

------------------------------------------------------------------------
-- Habilidad: aprendida y energía que otorga
------------------------------------------------------------------------

-- Energía que otorga según la descripción: un número seguido de "energía"
-- (o "energy") con un verbo de ganancia cerca. Sin verbo, el primero.
local VERBS = { "otorg", "gener", "restaur", "recuper", "gana", "obtien", "devuelv",
    "grant", "gain", "restor", "generat", "regain", "return" }
local function parseGain(text)
    if not text then return end
    local low = text:lower()
    local first
    local pos = 1
    while true do
        local s, e, num = low:find("(%d+)[^%d]-energ", pos)
        if not s then break end
        if e - s < 30 then
            local before = low:sub(math.max(1, s - 50), s)
            for _, v in ipairs(VERBS) do
                if before:find(v, 1, true) then return tonumber(num) end
            end
            first = first or tonumber(num)
        end
        pos = s + 1
    end
    return first
end
C.ParseGain = parseGain

-- Habilidad por defecto de cada clase, por número de hechizo (rangos de
-- menor a mayor): no depende del nombre ni del idioma del juego.
C.DEFAULT_SPELLS = {
    ROGUE = { 1329283, 1329549 }, -- Apuñalar / Shank, rangos 1 y 2
    DRUID = { 1322605 },          -- Poder cambiante / Shifting Power
}

-- Rango más alto aprendido de la habilidad por defecto (o nil).
local function defaultSpell()
    local ids = C.DEFAULT_SPELLS[ns.class] or {}
    for i = #ids, 1, -1 do
        if IsPlayerSpell(ids[i]) then return ids[i] end
    end
end

-- Nombre de la habilidad por defecto en el idioma del juego (aunque aún no
-- esté aprendida).
function C.DefaultSpellName()
    for _, id in ipairs(C.DEFAULT_SPELLS[ns.class] or {}) do
        local info = safe(C_Spell.GetSpellInfo, id)
        local name = info and plain(info.name)
        if name and name ~= "" then return name end
    end
end

-- La habilidad que se vigila es siempre la de la clase, por número de
-- hechizo (el rango más alto aprendido).
function C.FindSpell()
    C.spellID, C.gain = nil, nil
    if not cfg then return end
    local id = defaultSpell()
    local info = id and safe(C_Spell.GetSpellInfo, id)
    if not (id and info) then return end
    C.spellID = id
    C.icon = info.iconID
    local text = safe(C_Spell.GetSpellDescription, id)
    C.gain = (text and not isSecret(text)) and parseGain(text) or nil
    if debugOn() then
        dlog("combate: habilidad = hechizo %d, otorga %s de energía", id, tostring(C.gain))
    end
end

------------------------------------------------------------------------
-- Cooldown
------------------------------------------------------------------------

local cdState = {}
local function cdLog(msg)
    if debugOn() and msg ~= cdState.log then
        cdState.log = msg
        dlog("combate cooldown: %s", msg)
    end
end

local function timeText(r)
    if r >= 60 then return format("%dm", math.ceil(r / 60)) end
    return format("%d", math.ceil(r))
end

-- ¿Lista? Sin cooldown, o solo el global. Con valores normales se mira la
-- duración; ocultos (combate), isActive e isOnGCD, que siguen legibles.
-- Devuelve: lista, ocultos (si inicio/duración llegan secretos).
local function isReady(cd)
    if not cd then return true, false end
    if not (isSecret(cd.duration) or isSecret(cd.startTime)) then
        return cd.duration == 0 or cd.isOnGCD == true or cd.duration <= 1.5, false
    end
    local gcd = cd.isOnGCD
    return (not cd.isActive) or (gcd == true and not isSecret(gcd)), true
end

-- Barrido y número. El barrido solo se pone cuando cambia: ponerlo en cada
-- actualización lo reinicia.
local function showCooldown(id, cd, ready, hidden)
    if not hidden then
        local start, duration = cd and cd.startTime or 0, cd and cd.duration or 0
        if start ~= cdState.start or duration ~= cdState.duration then
            cdState.start, cdState.duration, cdState.hidden = start, duration, false
            pcall(ability.cd.SetCooldown, ability.cd, start, duration)
        end
        local ok, remaining = pcall(function()
            return duration > 0 and (start + duration - GetTime()) or 0
        end)
        ability.timer:SetText((ok and remaining > 0 and not ready) and timeText(remaining) or "")
        cdLog("valores normales")
        return
    end

    if ready then
        if cdState.hidden then pcall(ability.cd.Clear or ability.cd.SetCooldown, ability.cd, 0, 0) end
        cdState.start, cdState.duration, cdState.hidden = nil, nil, false
        ability.timer:SetText("")
        return
    end
    local dur = safe(C_Spell.GetSpellCooldownDuration, id)
    if not dur then
        ability.timer:SetText("")
        cdLog("oculto: el juego no dio el objeto de duración")
        return
    end
    if not cdState.hidden then
        cdState.hidden = true
        cdState.start, cdState.duration = nil, nil
        pcall(ability.cd.SetCooldownFromDurationObject, ability.cd, dur)
    end
    local okR, rem = pcall(dur.GetRemainingDuration, dur)
    if okR and pcall(ability.timer.SetFormattedText, ability.timer, "%.0f", rem) then
        cdLog("oculto: número con el objeto de duración")
    else
        ability.timer:SetText("")
        cdLog("oculto: no se pudo poner el número")
    end
end

------------------------------------------------------------------------
-- Para Bars.lua
------------------------------------------------------------------------

-- Tamaño y posición: a la izquierda de la barra de energía.
function C.LayoutAbility(energyBar, h, gap)
    local iconSize = math.max(h, 18)
    ability:SetSize(iconSize, iconSize)
    ability:ClearAllPoints()
    ability:SetPoint("RIGHT", energyBar, "LEFT", -gap - 2, 0)
    local font = ability.timer:GetFont()
    if font then ability.timer:SetFont(font, math.max(10, math.floor(iconSize * 0.62)), "OUTLINE") end
    sizeGlow(iconSize)
    reserveGlow:SetSize(iconSize * 2.4, iconSize * 2.4)
end

function C.HideGlow()
    setGlow(false)
end

-- Cada actualización, con la energía tal y como llega (quizá secreta).
-- rage: druida en forma de oso (no hay energía que desperdiciar).
function C.UpdateAbility(e, emax, rage)
    local id = C.spellID
    if not id then
        setGlow(false)
        ability:Hide()
        return
    end
    ability.icon:SetTexture(C.icon)
    ability:Show()

    local cd = safe(C_Spell.GetSpellCooldown, id)
    local ready, hidden = isReady(cd)
    ability.icon:SetDesaturated(not ready)
    showCooldown(id, cd, ready, hidden)

    -- Energía máxima: la de ahora, o la última que se pudo leer.
    local maxE = plain(emax)
    if type(maxE) == "number" and maxE > 0 then cfg.maxEnergy = maxE else maxE = cfg.maxEnergy end

    if not ready then
        setGlow(false)
        return
    end
    -- Sin energía que comparar (no la otorga, u oso): brilla al estar lista.
    if rage or not C.gain then
        setGlow(true)
        return
    end
    -- Energía legible: la cuenta normal. Secreta: la curva del juego.
    local okE, fits = pcall(function() return C.gain <= (emax - e) end)
    if okE then
        setGlow(fits)
        return
    end
    local curve = getGlowCurve(maxE)
    local okV, v = false, nil
    if curve then okV, v = pcall(UnitPowerPercent, "player", ENERGY, false, curve) end
    if okV then setGlowSecret(v) else setGlow(false) end
end

------------------------------------------------------------------------
-- Druida: "Lanzamiento libre" (Clearcasting) a la derecha de la energía,
-- visible y brillando solo mientras el beneficio está activo.
--
-- Se busca por ID de hechizo (el 16870 de Classic y los que se vayan
-- aprendiendo) y, si no, por nombre (configurable). Cuando se encuentra por
-- nombre con un ID legible, ese ID se guarda: en combate el nombre puede
-- llegar oculto y el ID sigue sirviendo.
------------------------------------------------------------------------

local proc = CreateFrame("Frame", nil, C.frame)
proc.icon = makeIcon(proc, 20)
proc.icon:SetAllPoints()
local procGlow, sizeProcGlow = makeGlow(proc)
proc:Hide()

local PROC_IDS = { 16870 }

local procLogged
local function procLog(msg)
    if debugOn() and msg ~= procLogged then
        procLogged = msg
        dlog("combate %s", msg)
    end
end

local function findProc()
    cfg.procIDs = cfg.procIDs or {}
    if C_UnitAuras.GetPlayerAuraBySpellID then
        local ids = {}
        for id in pairs(cfg.procIDs) do ids[#ids + 1] = id end
        for _, id in ipairs(PROC_IDS) do ids[#ids + 1] = id end
        for _, id in ipairs(ids) do
            local aura = safe(C_UnitAuras.GetPlayerAuraBySpellID, id)
            if aura then return aura, "id " .. id end
        end
    end
    -- Si el juego no da el aura por su número (API antigua o otro número en
    -- Forever), se busca por el nombre de Lanzamiento libre en el idioma del
    -- juego y se apunta el número que tenga.
    local info = safe(C_Spell.GetSpellInfo, PROC_IDS[1])
    local name = info and plain(info.name)
    if not name or name == "" then return end
    for i = 1, 40 do
        local a = safe(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
        if not a then break end
        local ok, match = pcall(function() return a.name == name end)
        if ok and match then
            local id = plain(a.spellId)
            if id then cfg.procIDs[id] = true end
            return a, "nombre"
        end
    end
end

function C.LayoutProc(bar, h, gap)
    local size = math.max(h, 18)
    proc:SetSize(size, size)
    proc:ClearAllPoints()
    proc:SetPoint("LEFT", bar, "RIGHT", gap + 2, 0)
    sizeProcGlow(size)
end

-- show: druida (en cualquier forma).
function C.UpdateProc(show)
    if not show then proc:Hide(); return end
    local aura, how = findProc()
    if not aura then
        proc:Hide()
        procLog("lanzamiento libre: inactivo")
        return
    end
    if not pcall(proc.icon.SetTexture, proc.icon, aura.icon) then
        proc.icon:SetTexture(C_Spell.GetSpellTexture(16870))
    end
    proc:Show()
    procGlow:Show()
    procLog("lanzamiento libre: activo (encontrado por " .. how .. ")")
end

-- Para las pruebas fuera del juego.
C.ability, C.glowFrame, C.reserveGlow, C.proc = ability, glowFrame, reserveGlow, proc

end) -- ns.Load
