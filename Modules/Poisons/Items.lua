------------------------------------------------------------------------
-- Poisons: objetos: iconos, nombres, cantidades y líneas de veneno del tooltip.
------------------------------------------------------------------------

local ADDON, ns = ...
ns.Load(function() -- se ejecuta al cargar las SavedVariables (idioma)
ns.Poisons = ns.Poisons or {}
local P = ns.Poisons

local GetItemInfoInstant, GetItemCount, GetItemInfo =
    ns.GetItemInfoInstant, ns.GetItemCount, ns.GetItemInfo

local TYPES = P.TYPES

local cdb
ns.OnDB(function(_, b) cdb = b end)

------------------------------------------------------------------------
-- Objetos y nombres
------------------------------------------------------------------------

local function itemIcon(id)
    return select(5, GetItemInfoInstant(id))
end

local function itemName(id)
    local name = (C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id)) or GetItemInfo(id)
    return name
end

-- Quita el rango del final: "Veneno mortal V" o "Veneno mortal 5".
local function stripRank(name)
    return (name:gsub("%s+[IVX%d]+$", ""))
end

-- Nombre de la familia. Se usa nuestra etiqueta en español (los nombres del
-- cliente de Forever no son coherentes entre rangos: 3775 "Veneno
-- entorpecedor", 3776 "Veneno atroz 2"; 10918 "Envenenar herida") y cuando
-- el addon va en otro idioma que el juego; si no, el nombre del objeto.
local function typeName(t)
    if ns.lang == "esES" or ns.lang ~= ns.clientLang then return t.label end
    local name = itemName(t.items[1])
    return name and stripRank(name) or t.label
end

local function minLevel(id)
    local lvl = select(5, GetItemInfo(id))
    return lvl
end

local function count(id)
    local n = GetItemCount(id) or 0
    if n > 0 then cdb.seen[id] = true end
    return n
end

-- Prefijos de las líneas de veneno en el tooltip ("Veneno instantáneo II (29 min)").
-- Nombre (sin rango, en minúsculas) -> familia, con todos los rangos: los
-- nombres del cliente no son coherentes entre rangos ("Veneno atroz 2").
local poisonPrefixes
local function prefixes()
    if not poisonPrefixes then
        poisonPrefixes = {}
        for _, t in ipairs(TYPES) do
            if t.kind == "poison" then
                poisonPrefixes[t.match:lower()] = t.key
                for _, id in ipairs(t.items) do
                    local name = itemName(id)
                    if name then poisonPrefixes[stripRank(name):lower()] = t.key end
                end
            end
        end
    end
    return poisonPrefixes
end

-- Familia del veneno de una línea del tooltip ("Veneno instantáneo II
-- (29 min)"), por el nombre más largo que coincida; nil si no se reconoce.
local function poisonTypeOfLine(text)
    if type(text) ~= "string" then return end
    local low = text:lower()
    local best, bestLen = nil, 0
    for prefix, key in pairs(prefixes()) do
        if #prefix > bestLen and low:sub(1, #prefix) == prefix then best, bestLen = key, #prefix end
    end
    return best
end

local function isPoisonLine(text)
    local low = text:lower()
    if low:find("poison", 1, true) or low:find("veneno", 1, true) or low:find("gift", 1, true) then return true end
    return poisonTypeOfLine(text) ~= nil
end

-- Al llegar datos de objetos nuevos, recalcular los nombres de venenos.
local function resetPoisonPrefixes() poisonPrefixes = nil end

-- Para los demás archivos del módulo.
P.itemIcon = itemIcon
P.itemName = itemName
P.typeName = typeName
P.minLevel = minLevel
P.count = count
P.isPoisonLine = isPoisonLine
P.poisonTypeOfLine = poisonTypeOfLine
P.resetPoisonPrefixes = resetPoisonPrefixes

end) -- ns.Load
