------------------------------------------------------------------------
-- Poisons: armas: cuáles vigilar y qué veneno o piedra llevan.
------------------------------------------------------------------------

local ADDON, ns = ...
ns.Load(function() -- se ejecuta al cargar las SavedVariables (idioma)
local L = ns.L
ns.Poisons = ns.Poisons or {}
local P = ns.Poisons

local dlog, debugOn, isSecret, Container, GetItemInfoInstant =
    ns.dlog, ns.debugOn, ns.isSecret, ns.Container, ns.GetItemInfoInstant

local BLADE, BLUNT, TYPES, WEAPON_LOC, count, isPoisonLine = P.BLADE, P.BLUNT, P.TYPES, P.WEAPON_LOC, P.count, P.isPoisonLine
local shown = P.shown

local cdb
ns.OnDB(function(_, b) cdb = b end)

------------------------------------------------------------------------
-- Armas
------------------------------------------------------------------------

local scanner = CreateFrame("GameTooltip", "StealthBuddiesScanner", nil, "GameTooltipTemplate")

local function scanLines(setup)
    scanner:SetOwner(WorldFrame, "ANCHOR_NONE")
    scanner:ClearLines()
    setup(scanner)
    local i, n = 1, scanner:NumLines()
    return function()
        i = i + 1
        if i > n then return end
        local fs = _G["StealthBuddiesScannerTextLeft" .. i]
        return fs, fs and fs:GetText()
    end
end

local function isBound(bag, slot)
    if C_Container and C_Container.GetContainerItemInfo then
        local ok, info = pcall(C_Container.GetContainerItemInfo, bag, slot)
        if ok and type(info) == "table" and info.isBound ~= nil and not isSecret(info.isBound) then
            return info.isBound and true or false
        end
    end
    for _, text in scanLines(function(tt) tt:SetBagItem(bag, slot) end) do
        if text and (text == ITEM_SOULBOUND or text == ITEM_ACCOUNTBOUND or text == ITEM_BNETACCOUNTBOUND) then
            return true
        end
    end
    return false
end

local function weaponInfo(id)
    local _, _, _, equipLoc, icon, classID, subID = GetItemInfoInstant(id)
    if classID == 2 and WEAPON_LOC[equipLoc] then return icon, subID end
end

-- Lista de armas: { id, icon, sub, slot, bag (nil si equipada), equipped }
-- Se guarda hasta que cambian las bolsas o el equipo (invalidateWeapons):
-- la barra la pide cada segundo y recorrer las bolsas cada vez sobra.
local cachedWeapons
local function invalidateWeapons() cachedWeapons = nil end

local function scanWeapons()
    local list = {}
    for _, slot in ipairs({ 16, 17 }) do
        local id = GetInventoryItemID("player", slot)
        if id then
            local icon, sub = weaponInfo(id)
            if icon then
                tinsert(list, { id = id, icon = GetInventoryItemTexture("player", slot) or icon,
                    sub = sub, slot = slot, equipped = true })
            end
        end
    end
    for bag = 0, NUM_BAG_SLOTS or 4 do
        for s = 1, Container.GetContainerNumSlots(bag) or 0 do
            local id = Container.GetContainerItemID(bag, s)
            if id then
                local icon, sub = weaponInfo(id)
                if icon and isBound(bag, s) then
                    tinsert(list, { id = id, icon = icon, sub = sub, bag = bag, slot = s })
                end
            end
        end
    end
    return list
end

local function collectWeapons()
    if not cachedWeapons then cachedWeapons = scanWeapons() end
    return cachedWeapons
end

local function isTracked(w)
    local v = cdb.tracking[w.id]
    if v == nil then return w.equipped and true or false end
    return v
end

local function weaponLink(w)
    if w.bag then return Container.GetContainerItemLink(w.bag, w.slot) end
    return GetInventoryItemLink("player", w.slot)
end

local function locationText(w)
    if w.bag then return L["Bags"] end
    if w.slot == 16 then return MAINHANDSLOT or L["Main hand"] end
    return SECONDARYHANDSLOT or L["Off hand"]
end

-- Qué lleva el arma: { poison = texto|true|nil, stone = texto|nil }.
-- Se lee el tooltip: las mejoras temporales son líneas verdes que acaban en
-- el tiempo restante, p. ej. "Veneno instantáneo II (29 min)". Lo que no es
-- veneno y lleva "+N" es una piedra ("Afilado (+2 de daño) (30 min)").
-- ¿Tiene la mano (16/17) mejora temporal según el juego? true/false, o nil
-- si no se puede leer. Devuelve también todos los valores para el registro.
local function pack(...) return { n = select("#", ...), ... } end

local function apiEnchant(slot)
    local r = pack(pcall(GetWeaponEnchantInfo))
    if not r[1] then return nil, r end
    -- Sin "a and b or c": si la mano principal da false, caería en la izquierda.
    local has
    if slot == 16 then has = r[2] else has = r[6] end
    if isSecret(has) then return nil, r end
    return has and true or false, r
end

local lastDump = {}

local function enchants(w)
    local poison, stone, any
    local dump = {}
    for fs, text in scanLines(function(tt)
        if w.bag then tt:SetBagItem(w.bag, w.slot) else tt:SetInventoryItem("player", w.slot) end
    end) do
        if text and not isSecret(text) then
            local r, g, b = fs:GetTextColor()
            if debugOn() then tinsert(dump, format("  [%.2f %.2f %.2f] %s", r, g, b, text)) end
            if text:find("%(%d+[^%(%)]*%)%s*$") and g > 0.9 and r < 0.2 then
                any = true
                if isPoisonLine(text) then
                    poison = text
                elseif text:find("%+%s*%d") then
                    stone = text
                end
            end
        end
    end
    if not w.bag then
        local has, raw = apiEnchant(w.slot)
        if has == false then
            -- El juego dice que no hay mejora temporal: manda sobre el tooltip.
            poison, stone = nil, nil
        elseif has and not any then
            -- El tooltip no dice nada pero el juego sí: la damos por envenenada.
            poison = true
        end
        if debugOn() then
            local vals = {}
            for i = 2, raw.n do vals[#vals + 1] = tostring(raw[i]) end
            tinsert(dump, 1, "  API: " .. table.concat(vals, ", "))
        end
    end
    if debugOn() then
        local key = (w.bag and (w.bag .. "/") or "") .. w.slot
        local body = table.concat(dump, "\n")
        -- Comparar sin la línea del API ni los números entre paréntesis
        -- (minutos y cargas): cambian solos y llenarían el registro.
        local sig = (tostring(poison) .. tostring(stone) .. table.concat(dump, "\n", w.bag and 1 or 2))
            :gsub("%(%d+[^%)]*%)", "()")
        if lastDump[key] ~= sig then
            lastDump[key] = sig
            dlog("%s %s -> veneno=%s piedra=%s\n%s", locationText(w), tostring(w.id),
                tostring(poison), tostring(stone), body)
        end
    end
    return { poison = poison, stone = stone }
end

local function stoneFits(t, w)
    if t.fits == "any" then return true end
    if t.fits == "blade" then return BLADE[w.sub] or false end
    if t.fits == "blunt" then return BLUNT[w.sub] or false end
end

local function hasApplicableStone(w)
    for _, t in ipairs(TYPES) do
        if t.kind == "stone" and shown(t.key) and stoneFits(t, w) then
            for _, id in ipairs(t.items) do
                if count(id) > 0 then return true end
            end
        end
    end
    return false
end

local function needsWork(w, st)
    if not st.poison then return true end
    if cdb.waitStones and not st.stone and hasApplicableStone(w) then return true end
    return false
end

-- Para los demás archivos del módulo.
P.weaponInfo = weaponInfo
P.collectWeapons = collectWeapons
P.invalidateWeapons = invalidateWeapons
P.isTracked = isTracked
P.weaponLink = weaponLink
P.locationText = locationText
P.lastDump = lastDump
P.enchants = enchants
P.stoneFits = stoneFits
P.needsWork = needsWork

end) -- ns.Load
