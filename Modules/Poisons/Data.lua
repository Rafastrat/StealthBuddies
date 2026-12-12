------------------------------------------------------------------------
-- Poisons: datos: familias de venenos y piedras, constantes y valores por defecto.
------------------------------------------------------------------------

local ADDON, ns = ...
ns.Load(function() -- se ejecuta al cargar las SavedVariables (idioma)
local L = ns.L
ns.Poisons = ns.Poisons or {}
local P = ns.Poisons

local charDB -- SavedVariables del personaje (cdb en los demás archivos)
ns.OnDB(function(_, b) charDB = b end)

------------------------------------------------------------------------
-- Datos
------------------------------------------------------------------------

-- Familias de venenos y piedras. "items" va de rango más bajo a más alto.
-- "spells" son las recetas de la habilidad Venenos (mismo índice que items);
-- sirven para saber qué rango has aprendido.
local TYPES = {
    { key = "instant", kind = "poison", label = L["Instant Poison"], match = ns.Lclient["Instant Poison"],
      items = { 6947, 6949, 6950, 8926, 8927, 8928 },
      spells = { 8681, 8687, 8691, 11341, 11342, 11343 } },
    { key = "deadly", kind = "poison", label = L["Deadly Poison"], match = ns.Lclient["Deadly Poison"],
      items = { 2892, 2893, 8984, 8985, 20844 },
      spells = { 2835, 2837, 11357, 11358, 25347 } },
    { key = "wound", kind = "poison", label = L["Wound Poison"], match = ns.Lclient["Wound Poison"],
      items = { 10918, 10920, 10921, 10922 },
      spells = { 13220, 13228, 13229, 13230 } },
    { key = "crippling", kind = "poison", label = L["Crippling Poison"], match = ns.Lclient["Crippling Poison"],
      items = { 3775, 3776 },
      spells = { 3420, 3421 } },
    { key = "mindnumbing", kind = "poison", label = L["Mind-numbing Poison"], match = ns.Lclient["Mind-numbing Poison"],
      items = { 5237, 6951, 9186 },
      spells = { 5763, 8694, 11400 } },
    { key = "occult", kind = "poison", label = L["Occult Poison"], match = ns.Lclient["Occult Poison"], items = { 226374, 234444 } },
    { key = "sebacious", kind = "poison", label = L["Sebacious Poison"], match = ns.Lclient["Sebacious Poison"], items = { 217345 } },
    { key = "numbing", kind = "poison", label = L["Numbing Poison"], match = ns.Lclient["Numbing Poison"], items = { 217346 } },
    { key = "atrophic", kind = "poison", label = L["Atrophic Poison"], match = ns.Lclient["Atrophic Poison"], items = { 217347 } },
    { key = "sharpen", kind = "stone", fits = "blade", label = L["Sharpening Stone"], match = ns.Lclient["Sharpening Stone"],
      items = { 2862, 2863, 2871, 7964, 12404 } },
    { key = "weight", kind = "stone", fits = "blunt", label = L["Weightstone"], match = ns.Lclient["Weightstone"],
      items = { 3239, 3240, 3241, 7965, 12643 } },
    { key = "elemental", kind = "stone", fits = "any", label = L["Elemental Sharpening Stone"], match = ns.Lclient["Elemental Sharpening Stone"],
      items = { 18262 } },
}
local TYPE_BY_KEY, ITEM_TYPE = {}, {}
for _, t in ipairs(TYPES) do
    TYPE_BY_KEY[t.key] = t
    for i, id in ipairs(t.items) do ITEM_TYPE[id] = { type = t, rank = i } end
end

local POISONS_SKILL = 2842 -- habilidad "Venenos"
local function poisonsSkillName()
    return (C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(POISONS_SKILL))
        or (GetSpellInfo and GetSpellInfo(POISONS_SKILL)) or POISONS_SKILL
end

-- Subclases de arma (Enum.ItemWeaponSubclass) para las piedras.
local BLADE = { [0] = true, [1] = true, [6] = true, [7] = true, [8] = true, [13] = true, [15] = true }
local BLUNT = { [4] = true, [5] = true, [10] = true, [13] = true }
-- Solo armas cuerpo a cuerpo de una mano: las arrojadizas no aceptan venenos.
local WEAPON_LOC = { INVTYPE_WEAPON = true, INVTYPE_WEAPONMAINHAND = true, INVTYPE_WEAPONOFFHAND = true }

-- Descuento de reputación por nivel: nada hasta Amistoso (5), 10 % en
-- Honorable (6), 15 % en Reverenciado (7) y 20 % en Exaltado (8).
local DISCOUNT = { [6] = 0.10, [7] = 0.15, [8] = 0.20 }

-- Ciudades con vendedores, por facción de reputación.
local CITIES = {
    Alliance = { 72, 47, 69 },          -- Ventormenta, Forjaz, Darnassus
    Horde = { 76, 68, 81 },             -- Orgrimmar, Entrañas, Cima del Trueno
    Neutral = { 21, 369, 470, 577 },    -- Bahía del Botín, Gadgetzan, Trinquete, Vista Eterna
}
-- uiMapID -> facción de la ciudad (IDs de Classic y de la numeración moderna).
local MAP_FACTION = {
    [1453] = 72, [84] = 72, [1455] = 47, [87] = 47, [1457] = 69, [89] = 69,
    [1454] = 76, [85] = 76, [1458] = 68, [90] = 68, [1456] = 81, [88] = 81,
    [1446] = 369, [71] = 369, [1452] = 577, [83] = 577,
}


------------------------------------------------------------------------
-- Base de datos
------------------------------------------------------------------------

-- Modos de juego con su propio orden de venenos.
local MODES = { "pve", "pvp" }
local MODE_LABEL = { pve = "PvE", pvp = "PvP" }

-- Orden con todas las familias una vez, venenos antes que piedras.
local function normalizeOrder(list)
    local order, have = {}, {}
    for _, key in ipairs(list or {}) do
        if TYPE_BY_KEY[key] and not have[key] then tinsert(order, key); have[key] = true end
    end
    for _, t in ipairs(TYPES) do
        if not have[t.key] then tinsert(order, t.key) end
    end
    local pos = {}
    for i, k in ipairs(order) do pos[k] = i end
    table.sort(order, function(a, b)
        local ka, kb = TYPE_BY_KEY[a].kind, TYPE_BY_KEY[b].kind
        if ka ~= kb then return ka == "poison" end
        return pos[a] < pos[b]
    end)
    return order
end

-- Valores por defecto del módulo en las SavedVariables de cuenta (db) y de
-- personaje (cdb). Lo llama el núcleo al entrar.
local function InitDB(db, cdb)
    db.base = db.base or {}       -- [itemID] = precio base por unidad (cobre, sin descuento)
    db.vendors = db.vendors or {} -- [factionID] = { zone, npc, t }
    db.recipes = db.recipes or {} -- [itemID veneno] = { made, reagents = { {id, count} } }

    cdb.tracking = cdb.tracking or {}  -- [itemID] = bool (nil = por defecto)
    cdb.known = cdb.known or {}        -- [itemID] = true (recetas vistas)
    cdb.seen = cdb.seen or {}          -- [itemID] = true (alguna vez en la mochila)
    if cdb.waitStones == nil then cdb.waitStones = false end
    if cdb.merchant == nil then cdb.merchant = true end
    if cdb.lowThreshold == nil then cdb.lowThreshold = 6 end
    if cdb.locked == nil then cdb.locked = false end

    -- Perfiles PvE y PvP: cada uno con su orden y qué se muestra en la
    -- barra. El modo principal decide cuál usa la barra. La primera vez, el
    -- orden y "Mostrar" que hubiera pasan a los dos perfiles.
    if not cdb.profiles then
        local function copy(t)
            local c = {}
            for k, v in pairs(t or {}) do c[k] = v end
            return c
        end
        cdb.profiles = {
            pve = { order = copy(cdb.order), show = copy(cdb.show) },
            pvp = { order = copy(cdb.order), show = copy(cdb.show) },
        }
        cdb.order, cdb.show = nil, nil
    end
    -- "Reponer" y "Cantidad" también por perfil (en el vendedor se suman).
    -- Los que hubiera antes pasan a PvE.
    if cdb.topup or cdb.target then
        cdb.profiles.pve.topup = cdb.profiles.pve.topup or cdb.topup
        cdb.profiles.pve.target = cdb.profiles.pve.target or cdb.target
        cdb.topup, cdb.target = nil, nil
    end
    for _, mode in ipairs(MODES) do
        local prof = cdb.profiles[mode] or {}
        cdb.profiles[mode] = prof
        prof.show = prof.show or {}     -- [typeKey] = bool (nil = true)
        prof.topup = prof.topup or (mode == "pve" and { instant = true, deadly = true } or {})
        prof.target = prof.target or {} -- [typeKey] = cantidad deseada
        prof.order = normalizeOrder(prof.order)
    end
    if cdb.mainMode ~= "pvp" then cdb.mainMode = "pve" end
end


-- Perfil (pve o pvp); sin modo, el principal.
local function profile(mode) return charDB.profiles[mode or charDB.mainMode] end
local function orderFor(mode) return profile(mode).order end
local function shown(key, mode) return profile(mode).show[key] ~= false end

-- Reponer: cada perfil marca sus venenos y su cantidad; en el vendedor se
-- suman los dos perfiles.
local function topupIn(key, mode) return profile(mode).topup[key] and true or false end
local function targetIn(key, mode) return profile(mode).target[key] or 20 end
local function wanted(key)
    local n = 0
    for _, mode in ipairs(MODES) do
        if topupIn(key, mode) then n = n + targetIn(key, mode) end
    end
    return n
end
local function wantsTopup(key) return topupIn(key, "pve") or topupIn(key, "pvp") end

-- Para los demás archivos del módulo.
P.TYPES = TYPES
P.TYPE_BY_KEY = TYPE_BY_KEY
P.ITEM_TYPE = ITEM_TYPE
P.POISONS_SKILL = POISONS_SKILL
P.poisonsSkillName = poisonsSkillName
P.BLADE = BLADE
P.BLUNT = BLUNT
P.WEAPON_LOC = WEAPON_LOC
P.DISCOUNT = DISCOUNT
P.CITIES = CITIES
P.MAP_FACTION = MAP_FACTION
P.InitDB = InitDB
P.topupIn = topupIn
P.targetIn = targetIn
P.wanted = wanted
P.wantsTopup = wantsTopup
P.shown = shown
P.MODES = MODES
P.MODE_LABEL = MODE_LABEL
P.profile = profile
P.orderFor = orderFor

end) -- ns.Load
