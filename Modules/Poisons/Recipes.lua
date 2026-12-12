------------------------------------------------------------------------
-- Poisons: recetas de Venenos (rangos aprendidos y reagentes) e iconos de cada fila.
------------------------------------------------------------------------

local ADDON, ns = ...
ns.Load(function() -- se ejecuta al cargar las SavedVariables (idioma)
ns.Poisons = ns.Poisons or {}
local P = ns.Poisons

local dlog, debugOn, IsPlayerSpell =
    ns.dlog, ns.debugOn, ns.IsPlayerSpell

local ITEM_TYPE, POISONS_SKILL, TYPES, TYPE_BY_KEY, count, minLevel = P.ITEM_TYPE, P.POISONS_SKILL, P.TYPES, P.TYPE_BY_KEY, P.count, P.minLevel
local orderFor, shown, stoneFits = P.orderFor, P.shown, P.stoneFits

local db, cdb
ns.OnDB(function(a, b) db, cdb = a, b end)

------------------------------------------------------------------------
-- Venenos aprendidos
------------------------------------------------------------------------

-- Rango más alto aprendido de una familia de venenos (o nil).
local function highestLearned(t)
    if t.kind ~= "poison" then return end
    local level = UnitLevel("player")
    local hasSkill = IsPlayerSpell(POISONS_SKILL)
    for i = #t.items, 1, -1 do
        local id = t.items[i]
        if cdb.known[id] then return id end
        if t.spells then
            if t.spells[i] and IsPlayerSpell(t.spells[i]) then return id end
            -- Sin la habilidad Venenos (venenos de vendedor): basta con el nivel.
            if not hasSkill then
                local lvl = minLevel(id)
                if lvl and lvl <= level then return id end
            end
        elseif cdb.seen[id] then
            return id
        end
    end
end

local function linkID(link)
    return link and tonumber(link:match("item:(%d+)"))
end

-- Guarda una receta de veneno: db.recipes[producto] = { made, reagents = { {id, count} } }.
-- Si falta algún dato (objeto aún no cargado) no se guarda y se reintenta luego.
local function recordRecipe(product, made, numReagents, reagentLink, reagentInfo)
    local reagents = {}
    for j = 1, numReagents or 0 do
        local rid = linkID(reagentLink(j))
        local _, _, cnt = reagentInfo(j)
        if not rid or not cnt or cnt < 1 then return end
        tinsert(reagents, { id = rid, count = cnt })
    end
    if #reagents == 0 then return end
    db.recipes[product] = { made = math.max(made or 1, 1), reagents = reagents }
end

-- Panel moderno de profesiones (C_TradeSkillUI, el de Forever). El ID de la
-- receta es el del hechizo de fabricación. Como en Auctionator: los
-- reagentes son los huecos "Basic" de reagentSlotSchematics.
local function recordSchematic(recipeID, product)
    local ok, sch = pcall(C_TradeSkillUI.GetRecipeSchematic, recipeID, false)
    if not ok or type(sch) ~= "table" then return end
    product = product or sch.outputItemID
    if not (product and ITEM_TYPE[product]) then return end
    local basic = Enum and Enum.CraftingReagentType and Enum.CraftingReagentType.Basic
    local reagents = {}
    for _, slot in ipairs(sch.reagentSlotSchematics or {}) do
        local r = slot.reagents and slot.reagents[1]
        if r and r.itemID and (basic == nil or slot.reagentType == nil or slot.reagentType == basic) then
            tinsert(reagents, { id = r.itemID, count = slot.quantityRequired or 1 })
        end
    end
    if #reagents > 0 then
        db.recipes[product] = { made = math.max(sch.quantityMin or 1, 1), reagents = reagents,
            recipeID = recipeID }
    end
    return product
end

local function recipeLearned(recipeID)
    local ok, info = pcall(C_TradeSkillUI.GetRecipeInfo, recipeID)
    return ok and type(info) == "table" and info.learned and true or false
end

local function scanRecipesModern()
    if not (C_TradeSkillUI and C_TradeSkillUI.GetRecipeSchematic) then return end
    -- 1) Recetas conocidas por su ID de hechizo.
    for _, t in ipairs(TYPES) do
        for i, spellID in ipairs(t.spells or {}) do
            local id = t.items[i]
            recordSchematic(spellID, id)
            if C_TradeSkillUI.GetRecipeInfo and recipeLearned(spellID) then cdb.known[id] = true end
        end
    end
    -- 2) Con la ventana abierta: todas sus recetas, por el objeto que crean
    --    (cubre venenos sin ID de hechizo en la tabla, como el oculto).
    if C_TradeSkillUI.GetAllRecipeIDs then
        local ok, ids = pcall(C_TradeSkillUI.GetAllRecipeIDs)
        if ok and type(ids) == "table" then
            for _, recipeID in ipairs(ids) do
                local product = recordSchematic(recipeID)
                if product and C_TradeSkillUI.GetRecipeInfo and recipeLearned(recipeID) then
                    cdb.known[product] = true
                end
            end
        end
    end
    if debugOn() then
        local parts = {}
        for id, r in pairs(db.recipes) do
            local rg = {}
            for _, g in ipairs(r.reagents) do rg[#rg + 1] = g.count .. "x" .. g.id end
            parts[#parts + 1] = format("%d%s(x%d: %s)", id, cdb.known[id] and "*" or "", r.made, table.concat(rg, " "))
        end
        table.sort(parts)
        dlog("recetas (* = aprendida): %s", #parts > 0 and table.concat(parts, ", ") or "ninguna")
    end
end

-- Lee la ventana de Venenos (panel moderno, TradeSkill o Craft, según el
-- cliente): qué rangos has aprendido y qué reagentes lleva cada uno.
local function scanRecipes()
    scanRecipesModern()
    if GetNumTradeSkills and GetTradeSkillItemLink then
        for i = 1, GetNumTradeSkills() or 0 do
            local id = linkID(GetTradeSkillItemLink(i))
            if id and ITEM_TYPE[id] then
                cdb.known[id] = true
                if GetTradeSkillNumReagents and GetTradeSkillReagentItemLink and GetTradeSkillReagentInfo then
                    local made = GetTradeSkillNumMade and GetTradeSkillNumMade(i)
                    recordRecipe(id, made, GetTradeSkillNumReagents(i),
                        function(j) return GetTradeSkillReagentItemLink(i, j) end,
                        function(j) return GetTradeSkillReagentInfo(i, j) end)
                end
            end
        end
    end
    if GetNumCrafts and GetCraftItemLink then
        for i = 1, GetNumCrafts() or 0 do
            local id = linkID(GetCraftItemLink(i))
            if id and ITEM_TYPE[id] then
                cdb.known[id] = true
                if GetCraftNumReagents and GetCraftReagentItemLink and GetCraftReagentInfo then
                    local made = GetCraftNumMade and GetCraftNumMade(i)
                    recordRecipe(id, made, GetCraftNumReagents(i),
                        function(j) return GetCraftReagentItemLink(i, j) end,
                        function(j) return GetCraftReagentInfo(i, j) end)
                end
            end
        end
    end
end


-- Iconos de una fila: { id, count, grey }, en el orden del modo (pve o
-- pvp; sin modo, el principal).
local function entriesFor(w, mode)
    local out = {}
    for pass = 1, 2 do
        local kind = pass == 1 and "poison" or "stone"
        for _, key in ipairs(orderFor(mode)) do
            local t = TYPE_BY_KEY[key]
            if t.kind == kind and shown(key, mode) and (kind == "poison" or stoneFits(t, w)) then
                local learned = highestLearned(t)
                local learnedRank = learned and ITEM_TYPE[learned].rank or 0
                local physical, topRank = {}, 0
                for i = #t.items, 1, -1 do
                    local n = count(t.items[i])
                    if n > 0 then
                        tinsert(physical, { id = t.items[i], count = n })
                        if i > topRank then topRank = i end
                    end
                end
                if learned and learnedRank > topRank then
                    tinsert(out, { id = learned, count = 0, grey = true })
                end
                for _, e in ipairs(physical) do tinsert(out, e) end
            end
        end
    end
    return out
end

-- Para los demás archivos del módulo.
P.highestLearned = highestLearned
P.scanRecipes = scanRecipes
P.entriesFor = entriesFor

end) -- ns.Load
