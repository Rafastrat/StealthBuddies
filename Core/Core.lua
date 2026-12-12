------------------------------------------------------------------------
-- Stealth Buddies: núcleo.
--
-- Lo común a todos los módulos: espacio de nombres, compatibilidad con la
-- API de Forever, chat, registro de depuración, base de datos, eventos,
-- comandos (/stealthbuddies, /sbud; /pois por compatibilidad) y registro de módulos. Cada módulo vive en
-- Modules\<nombre>\ y se registra con ns.RegisterModule.
--
-- Cada módulo dice para qué clases es (classes); el addon solo se activa si
-- alguno es para tu clase: hoy, pícaros (venenos y combate) y druidas
-- (combate).
------------------------------------------------------------------------

local ADDON, ns = ...

------------------------------------------------------------------------
-- Idiomas
--
-- El código usa L["texto en inglés"]; cada Locales\<idioma>.lua rellena su
-- tabla con ns.NewLocale. Sin traducción se ve el inglés.
--
-- El idioma del addon es el del juego hasta que el jugador elige otro en la
-- pestaña General (StealthBuddiesDB.language). Como las SavedVariables
-- llegan después de cargar los archivos, el resto del addon se ejecuta al
-- recibirlas (ns.Load), ya con el idioma decidido.
--
-- WoW no tiene cliente en japonés: para mostrarlo hace falta una fuente con
-- kanji. El addon incluye BIZ UDGothic (Morisawa, licencia SIL OFL 1.1,
-- ver Fonts\OFL-BIZUDGothic.txt), pensada para leerse bien en tamaño
-- pequeño; además el texto en japonés se dibuja un poco más grande.
--
-- La fuente va reducida a los caracteres que usa el addon (latín, kana,
-- signos y los kanji de los textos): ~360 KB en vez de 4,6 MB. Si una
-- traducción añade kanji nuevos, hay que volver a generarla desde la fuente
-- completa (github.com/googlefonts/morisawa-biz-ud-gothic) con pyftsubset
-- (fonttools), con los caracteres de todos los .lua más los rangos
-- U+0020-007E, U+00A0-017F, U+2000-206F, U+3000-30FF y U+FF00-FFEF.
------------------------------------------------------------------------

ns.locales = {}
function ns.NewLocale(code)
    ns.locales[code] = ns.locales[code] or {}
    return ns.locales[code]
end

ns.LANGS = { "enUS", "esES", "frFR", "deDE", "jaJP" }
ns.LANG_NAMES = { enUS = "English", esES = "Español", frFR = "Français", deDE = "Deutsch", jaJP = "日本語" }
local CLIENT_LANG = { enUS = "enUS", enGB = "enUS", esES = "esES", esMX = "esES", frFR = "frFR", deDE = "deDE" }
ns.clientLang = CLIENT_LANG[GetLocale()] or "enUS"
ns.lang = ns.clientLang

local function lookup(lang, k)
    local t = ns.locales[lang]
    return t and t[k] or k
end
-- Textos de la interfaz del addon.
ns.L = setmetatable({}, { __index = function(_, k) return lookup(ns.lang, k) end })
-- En el idioma del juego: para reconocer textos del juego (tooltips).
ns.Lclient = setmetatable({}, { __index = function(_, k) return lookup(ns.clientLang, k) end })
-- Para el chat: su fuente no tiene kanji, así que en japonés va en inglés.
ns.Lchat = setmetatable({}, { __index = function(_, k)
    if ns.font then return k end
    return lookup(ns.lang, k)
end })

local CJK_FONTS = {
    "Interface\\AddOns\\" .. ADDON .. "\\Fonts\\BIZUDGothic-Regular.ttf",
}
-- Los kanji se leen peor que las letras al mismo tamaño.
local JP_SCALE = 1.15
local function jpSize(size) return math.floor((size or 12) * JP_SCALE + 0.5) end
local function findCJKFont()
    local probe = UIParent:CreateFontString(nil, "OVERLAY")
    for _, path in ipairs(CJK_FONTS) do
        local ok, set = pcall(probe.SetFont, probe, path, 12, "")
        if ok and set then return path end
    end
end

-- Elige el idioma con lo guardado. ns.font queda con la fuente japonesa
-- solo si el addon va en japonés.
local function setupLanguage()
    ns.cjkFont = findCJKFont()
    local saved = StealthBuddiesDB and StealthBuddiesDB.language
    local lang = (saved and ns.LANG_NAMES[saved]) and saved or ns.clientLang
    if lang == "jaJP" and not ns.cjkFont then lang = "enUS" end
    ns.lang = lang
    ns.font = (lang == "jaJP") and ns.cjkFont or nil
end

-- Idioma guardado (nil = el del juego). Se aplica al recargar la interfaz.
function ns.GetLanguageSetting() return StealthBuddiesDB and StealthBuddiesDB.language end
function ns.SetLanguageSetting(code) StealthBuddiesDB.language = code end

-- Fuente japonesa en los marcos del addon. Los textos ya cambiados se
-- marcan; los botones reciben copias de sus fuentes con la nueva letra.
local fontCopies, nCopies = {}, 0
local function fontCopy(obj)
    if not obj then return end
    if fontCopies[obj] == obj then return obj end
    local copy = fontCopies[obj]
    if not copy then
        nCopies = nCopies + 1
        copy = CreateFont("StealthBuddiesJPFont" .. nCopies)
        copy:CopyFontObject(obj)
        local _, size, flags = obj:GetFont()
        copy:SetFont(ns.font, jpSize(size), flags or "")
        fontCopies[obj], fontCopies[copy] = copy, copy
    end
    return copy
end
local function fixFontString(fs)
    if fs.sbJP then return end
    local _, size, flags = fs:GetFont()
    if fs:SetFont(ns.font, jpSize(size), flags or "") then fs.sbJP = true end
end
ns.jpSize = jpSize
function ns.FixFonts(f)
    if not ns.font or not f then return end
    if f.GetNormalFontObject then
        local n, h, d = f:GetNormalFontObject(), f:GetHighlightFontObject(), f:GetDisabledFontObject()
        if n then f:SetNormalFontObject(fontCopy(n)) end
        if h then f:SetHighlightFontObject(fontCopy(h)) end
        if d then f:SetDisabledFontObject(fontCopy(d)) end
    end
    for _, r in ipairs({ f:GetRegions() }) do
        if r.GetObjectType and r:GetObjectType() == "FontString" then fixFontString(r) end
    end
    for _, c in ipairs({ f:GetChildren() }) do ns.FixFonts(c) end
end

-- Marcos principales del addon: se repasan al mostrarse y, mientras se
-- ven, cada medio segundo (filas que se crean después).
local fontRoots = {}
function ns.FontRoot(f)
    if not ns.font or not f then return end
    tinsert(fontRoots, f)
    f:HookScript("OnShow", function(self) ns.FixFonts(self) end)
    if #fontRoots == 1 then
        C_Timer.NewTicker(0.5, function()
            for _, r in ipairs(fontRoots) do
                if r:IsShown() then ns.FixFonts(r) end
            end
        end)
    end
end

-- Tooltip con líneas del addon: fuente japonesa mientras se ve.
local tipSaved, tipHooked = {}, false
function ns.FixTooltip(tt)
    if not ns.font then return end
    tt = tt or GameTooltip
    local name = tt:GetName()
    for i = 1, (tt:NumLines() or 0) do
        for _, side in ipairs({ "Left", "Right" }) do
            local fs = _G[name .. "Text" .. side .. i]
            if fs and not tipSaved[fs] then
                local font, size, flags = fs:GetFont()
                tipSaved[fs] = { font, size, flags }
                fs:SetFont(ns.font, jpSize(size), flags or "")
            end
        end
    end
    if not tipHooked then
        tipHooked = true
        tt:HookScript("OnHide", function()
            for fs, v in pairs(tipSaved) do
                if v[1] then fs:SetFont(v[1], v[2], v[3] or "") end
            end
            wipe(tipSaved)
        end)
    end
end

-- Carga diferida del resto de archivos (ver arriba).
local deferred = {}
function ns.Load(fn)
    if deferred then tinsert(deferred, fn) else fn() end
end

-- Compatibilidad: Forever tiene la API moderna (C_Container, C_Item...).
ns.Container = C_Container or _G
ns.GetItemInfoInstant = GetItemInfoInstant or (C_Item and C_Item.GetItemInfoInstant)
ns.GetItemCount = GetItemCount or (C_Item and C_Item.GetItemCount)
ns.GetItemInfo = GetItemInfo or (C_Item and C_Item.GetItemInfo)
ns.IsPlayerSpell = IsPlayerSpell or function() return false end
ns.GetCoinTextureString = (C_CurrencyInfo and C_CurrencyInfo.GetCoinTextureString)
    or GetCoinTextureString or GetMoneyString

function ns.say(msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cff33ff99Stealth Buddies|r " .. msg)
end

-- Registro de depuración (/sbud debug). Se guarda en StealthBuddiesDB.log, que el
-- juego escribe en WTF\...\SavedVariables\StealthBuddies.lua al hacer /reload.
local LOG_MAX = 400
function ns.debugOn() return StealthBuddiesDB and StealthBuddiesDB.debug end
function ns.dlog(fmt, ...)
    if not ns.debugOn() then return end
    StealthBuddiesDB.log = StealthBuddiesDB.log or {}
    tinsert(StealthBuddiesDB.log, date("%H:%M:%S ") .. format(fmt, ...))
    while #StealthBuddiesDB.log > LOG_MAX do tremove(StealthBuddiesDB.log, 1) end
end

function ns.hasTemplate(name)
    if C_XMLUtil and C_XMLUtil.GetTemplateInfo then
        return C_XMLUtil.GetTemplateInfo(name) ~= nil
    end
    return true
end

-- Forever oculta algunos valores a los addons ("secret values"). Cualquier
-- lectura dudosa pasa por aquí para no romper el addon.
function ns.isSecret(v)
    return issecretvalue and issecretvalue(v)
end

-- Todos los valores devueltos, nils incluidos: { n = cuántos, ... }.
function ns.pack(...) return { n = select("#", ...), ... } end

------------------------------------------------------------------------
-- Módulos
--
-- Un módulo es una tabla con, opcionalmente:
--   classes          { ROGUE = true, ... }: clases para las que se activa
--                    (sin classes: siempre que el addon esté activo).
--   title            nombre visible: el módulo se puede desactivar por
--                    personaje en la pestaña General (hace falta /reload).
--   InitDB(db, cdb)  rellena sus valores por defecto en las SavedVariables.
--   OnLogin()        arranca (registra eventos con ns.On, crea temporizadores).
--   OnDebug(on)      se llama al activar o desactivar /sbud debug.
------------------------------------------------------------------------

ns.modules = {}

function ns.RegisterModule(name, mod)
    mod = mod or {}
    mod.name = name
    tinsert(ns.modules, mod)
    ns.modules[name] = mod
    return mod
end

-- ¿Está activo el módulo para este personaje? (sin nombre: siempre)
function ns.IsActive(name)
    if not name then return true end
    local mod = ns.modules[name]
    return mod and mod.active or false
end

-- Activar o desactivar un módulo para este personaje. Se guarda en
-- StealthBuddiesCharDB.disabled y se aplica al recargar la interfaz.
function ns.IsModuleEnabled(name)
    local d = StealthBuddiesCharDB and StealthBuddiesCharDB.disabled
    return not (d and d[name])
end
function ns.SetModuleEnabled(name, on)
    StealthBuddiesCharDB.disabled = StealthBuddiesCharDB.disabled or {}
    StealthBuddiesCharDB.disabled[name] = (not on) or nil
end

------------------------------------------------------------------------
-- Base de datos: StealthBuddiesDB (cuenta) y StealthBuddiesCharDB (personaje).
-- Los archivos guardan su copia local con ns.OnDB(function(db, cdb) ... end).
------------------------------------------------------------------------

local dbCallbacks = {}
function ns.OnDB(fn)
    tinsert(dbCallbacks, fn)
    if ns.db then fn(ns.db, ns.cdb) end
end

local function initDB()
    StealthBuddiesDB = StealthBuddiesDB or {}
    StealthBuddiesCharDB = StealthBuddiesCharDB or {}
    ns.db, ns.cdb = StealthBuddiesDB, StealthBuddiesCharDB
    for _, mod in ipairs(ns.modules) do
        if mod.active and mod.InitDB then mod.InitDB(ns.db, ns.cdb) end
    end
    for _, fn in ipairs(dbCallbacks) do fn(ns.db, ns.cdb) end
end

------------------------------------------------------------------------
-- Eventos: ns.On(evento, fn) y ns.OnUnit(evento, unidad, fn).
-- fn recibe (evento, ...). Se registran al entrar, solo con pícaros.
------------------------------------------------------------------------

local frame = CreateFrame("Frame")
local handlers = {}

function ns.On(event, fn)
    if not handlers[event] then
        handlers[event] = {}
        pcall(frame.RegisterEvent, frame, event)
    end
    tinsert(handlers[event], fn)
end

function ns.OnUnit(event, unit, fn)
    if not handlers[event] then
        handlers[event] = {}
        pcall(frame.RegisterUnitEvent, frame, event, unit)
    end
    tinsert(handlers[event], fn)
end

frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")
frame:SetScript("OnEvent", function(_, event, ...)
    if event == "ADDON_LOADED" and ... == ADDON and deferred then
        setupLanguage()
        local list = deferred
        deferred = nil
        for _, fn in ipairs(list) do fn() end
    elseif event == "PLAYER_LOGIN" then
        local class = select(2, UnitClass("player"))
        ns.class = class
        -- available: el módulo es para tu clase; active: además no lo has
        -- desactivado. Con todos desactivados el addon sigue cargado (botón
        -- del minimapa y configuración) para poder volver a activarlos.
        local any = false
        for _, mod in ipairs(ns.modules) do
            mod.available = mod.classes == nil or mod.classes[class] == true
            mod.active = mod.available and ns.IsModuleEnabled(mod.name)
            if mod.classes and mod.available then any = true end
        end
        if not any then
            for _, mod in ipairs(ns.modules) do mod.active, mod.available = false, false end
            return
        end
        initDB()
        for _, mod in ipairs(ns.modules) do
            if mod.active and mod.OnLogin then mod.OnLogin() end
        end
        return
    end
    local list = handlers[event]
    if list then
        for _, fn in ipairs(list) do fn(event, ...) end
    end
end)

------------------------------------------------------------------------
-- Comandos: /stealthbuddies, /sbud (y /pois, el nombre antiguo). Sin argumentos abre la configuración.
-- Los módulos añaden los suyos con ns.Slash(palabra, fn(resto), módulo).
------------------------------------------------------------------------

local commands = {}
function ns.Slash(word, fn, module) commands[word] = { fn = fn, module = module } end

ns.Slash("debug", function()
    StealthBuddiesDB.debug = not StealthBuddiesDB.debug
    if StealthBuddiesDB.debug then StealthBuddiesDB.log = {} end
    for _, mod in ipairs(ns.modules) do
        if mod.OnDebug then mod.OnDebug(StealthBuddiesDB.debug) end
    end
    ns.say(StealthBuddiesDB.debug and ns.Lchat["debug log on (/reload saves it to disk)."]
        or ns.Lchat["debug log off."])
end)

SLASH_STEALTHBUDDIES1 = "/stealthbuddies"
SLASH_STEALTHBUDDIES2 = "/sbud"
SLASH_STEALTHBUDDIES3 = "/pois" -- nombre antiguo
SlashCmdList.STEALTHBUDDIES = function(msg)
    if not ns.cdb then ns.say(ns.Lchat["has nothing for your class (it is for Rogues and Druids)."]); return end
    msg = strtrim(msg or "")
    local word, rest = msg:match("^(%S+)%s*(.-)$")
    local cmd = word and commands[strlower(word)]
    if cmd and ns.IsActive(cmd.module) then
        cmd.fn(rest)
    elseif ns.ToggleConfig then
        ns.ToggleConfig()
    end
end
