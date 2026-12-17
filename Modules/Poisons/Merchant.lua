------------------------------------------------------------------------
-- Poisons: ventana junto al vendedor: qué comprar y precios por ciudad.
------------------------------------------------------------------------

local ADDON, ns = ...
ns.Load(function() -- se ejecuta al cargar las SavedVariables (idioma)
local L = ns.L
ns.Poisons = ns.Poisons or {}
local P = ns.Poisons

local isSecret, makeIcon, makeNumberBox, makeWindow, GetCoinTextureString =
    ns.isSecret, ns.makeIcon, ns.makeNumberBox, ns.makeWindow, ns.GetCoinTextureString

local CITIES, DISCOUNT, ITEM_TYPE, MAP_FACTION, TYPE_BY_KEY, count = P.CITIES, P.DISCOUNT, P.ITEM_TYPE, P.MAP_FACTION, P.TYPE_BY_KEY, P.count
local highestLearned, itemIcon, itemName, minLevel = P.highestLearned, P.itemIcon, P.itemName, P.minLevel
local MODES, MODE_LABEL, profile, targetIn, topupIn, wanted, wantsTopup = P.MODES, P.MODE_LABEL, P.profile, P.targetIn, P.topupIn, P.wanted, P.wantsTopup
local orderFor, typeName = P.orderFor, P.typeName

local db, cdb
ns.OnDB(function(a, b) db, cdb = a, b end)

------------------------------------------------------------------------
-- Ayudante del vendedor
------------------------------------------------------------------------

local function standingOf(factionID)
    if C_Reputation and C_Reputation.GetFactionDataByID then
        local ok, d = pcall(C_Reputation.GetFactionDataByID, factionID)
        if ok and type(d) == "table" and d.reaction and not isSecret(d.reaction) then
            return d.reaction, d.name
        end
    end
    if GetFactionInfoByID then
        local ok, name, _, standing = pcall(GetFactionInfoByID, factionID)
        if ok and standing and not isSecret(standing) then return standing, name end
    end
end

local function discountFor(factionID)
    local s = factionID and standingOf(factionID)
    return s and DISCOUNT[s] or 0
end

-- Facción de la ciudad donde estás: por mapa, o por el nombre de la zona
-- (las facciones de los goblins se llaman igual que su pueblo).
local function currentCityFaction()
    local mapID = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    if mapID and MAP_FACTION[mapID] then return MAP_FACTION[mapID] end
    local zones = { GetMinimapZoneText and GetMinimapZoneText(), GetSubZoneText and GetSubZoneText(), GetZoneText() }
    for _, list in pairs(CITIES) do
        for _, fid in ipairs(list) do
            local _, name = standingOf(fid)
            if name then
                for _, z in ipairs(zones) do
                    if z and z ~= "" and z == name then return fid end
                end
            end
        end
    end
end

local function merchantItemInfo(i)
    if C_MerchantFrame and C_MerchantFrame.GetItemInfo then
        local info = C_MerchantFrame.GetItemInfo(i)
        if info then return info.price, info.stackCount, info.numAvailable, info.hasExtendedCost end
    elseif GetMerchantItemInfo then
        local _, _, p, q, a, _, _, ext = GetMerchantItemInfo(i)
        return p, q, a, ext
    end
end

-- Reagentes de venenos de Classic (Polestar Codex): sirven para abrir la
-- ventana en un proveedor de reagentes aunque aún no conozcamos las recetas.
local KNOWN_REAGENTS = {
    [2928] = true, -- Polvo de descomposición
    [2930] = true, -- Esencia de dolor
    [3371] = true, -- Vial vacío
    [3372] = true, -- Vial emplomado
    [8925] = true, -- Vial de cristal
    [5173] = true, -- Hierbamuerte
    [8923] = true, -- Esencia de agonía
    [8924] = true, -- Polvo de deterioro
}

local function isReagent(id)
    if KNOWN_REAGENTS[id] then return true end
    for _, r in pairs(db.recipes) do
        for _, g in ipairs(r.reagents) do
            if g.id == id then return true end
        end
    end
    return false
end

-- Lo que vende este vendedor de nuestra lista (venenos, piedras y
-- reagentes): [itemID] = { index, unit, stack, avail }
local function scanMerchant()
    local sells = {}
    for i = 1, (GetMerchantNumItems and GetMerchantNumItems() or 0) do
        local id = GetMerchantItemID and GetMerchantItemID(i)
        if not id then
            local link = GetMerchantItemLink and GetMerchantItemLink(i)
            id = link and tonumber(link:match("item:(%d+)"))
        end
        if id and (ITEM_TYPE[id] or isReagent(id)) then
            local price, stack, avail, ext = merchantItemInfo(i)
            if not ext and GetMerchantItemCostInfo then ext = (GetMerchantItemCostInfo(i) or 0) > 0 end
            stack = math.max(stack or 1, 1)
            if price and price > 0 and not ext then
                sells[id] = { index = i, unit = price / stack, stack = stack, avail = avail }
            end
        end
    end
    return sells
end

local merchant = makeWindow("StealthBuddiesMerchant", 330, 200, L["Stealth Buddies - Restock"])
merchant:SetFrameStrata("HIGH")

-- Escape la cierra, como las ventanas del juego. En combate no: lleva
-- botones seguros (los de Fabricación) y el juego bloquea ocultarla ahí, así
-- que al entrar en combate se quita de la lista y al salir se vuelve a poner
-- (Poisons.lua, PLAYER_REGEN_*).
merchant.SetEscClose = function(on)
    for i = #UISpecialFrames, 1, -1 do
        if UISpecialFrames[i] == "StealthBuddiesMerchant" then tremove(UISpecialFrames, i) end
    end
    if on then tinsert(UISpecialFrames, "StealthBuddiesMerchant") end
end
merchant.SetEscClose(not InCombatLockdown())
local mRows, rRows, cityLines = {}, {}, {}
local plan, here = {}, nil -- plan = lista de compras

local mTotal = merchant:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
local mBuy = CreateFrame("Button", nil, merchant, "UIPanelButtonTemplate")
mBuy:SetSize(110, 24)
mBuy:SetText(L["Buy"])
local mReagTitle = merchant:CreateFontString(nil, "OVERLAY", "GameFontNormal")
mReagTitle:SetText(L["Reagents to craft them"])
local mHint = merchant:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
mHint:SetJustifyH("LEFT")
mHint:SetWidth(300)
local mCityTitle = merchant:CreateFontString(nil, "OVERLAY", "GameFontNormal")
mCityTitle:SetText(L["Price per city (your reputation)"])
local mNote = merchant:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
mNote:SetJustifyH("LEFT")

local function money(c)
    return GetCoinTextureString(math.floor(c + 0.5))
end

-- Fila con icono (tooltip), texto de dos líneas y coste. withQty añade la
-- casilla de cantidad deseada (solo en las filas de venenos).
local function makeMRow(withQty)
    local row = CreateFrame("Frame", nil, merchant)
    row:SetSize(306, 26)
    row.icon = makeIcon(row, 22)
    row.icon:SetPoint("LEFT", 2, 0)
    local hover = CreateFrame("Frame", nil, row)
    hover:SetAllPoints(row.icon)
    hover:EnableMouse(true)
    hover:SetScript("OnEnter", function(self)
        if not row.itemID then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetItemByID(row.itemID)
        GameTooltip:Show()
    end)
    hover:SetScript("OnLeave", function() GameTooltip:Hide() end)
    row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.text:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
    row.text:SetWidth(withQty and 150 or 190)
    row.text:SetJustifyH("LEFT")
    if withQty then
        -- Edita la cantidad del modo principal (o la del otro, si solo ese
        -- tiene marcado reponer). El total es la suma de PvE y PvP.
        local function editMode()
            local main = cdb.mainMode
            if topupIn(row.key, main) then return main end
            return main == "pve" and "pvp" or "pve"
        end
        row.qty = makeNumberBox(row, 34,
            function() return targetIn(row.key, editMode()) end,
            function(v)
                local mode = editMode()
                local prof = profile(mode)
                prof.target[row.key] = v
                prof.topup[row.key] = true
                ns.RefreshConfig()
                merchant.Update()
            end)
        row.qty:SetPoint("LEFT", row.text, "RIGHT", 6, 0)
        row.qty:HookScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(format(L["Desired amount (%s)"], MODE_LABEL[editMode()]), 1, 1, 1)
            for _, mode in ipairs(MODES) do
                if topupIn(row.key, mode) then
                    GameTooltip:AddDoubleLine(MODE_LABEL[mode], targetIn(row.key, mode), 0.8, 0.8, 0.8, 1, 1, 1)
                end
            end
            GameTooltip:AddDoubleLine(L["Total"], wanted(row.key), 1, 0.82, 0, 1, 0.82, 0)
            GameTooltip:AddLine(L["Also saved in that mode's poison tab."], 0.6, 0.6, 0.6, true)
            GameTooltip:Show()
            ns.FixTooltip()
        end)
        row.qty:HookScript("OnLeave", function() GameTooltip:Hide() end)
    end
    row.cost = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.cost:SetPoint("RIGHT", -2, 0)
    row.cost:SetJustifyH("RIGHT")
    return row
end

local function getMRow(i)
    mRows[i] = mRows[i] or makeMRow(true)
    return mRows[i]
end
local function getRRow(i)
    rRows[i] = rRows[i] or makeMRow(false)
    return rRows[i]
end

local function getCityLine(i)
    if cityLines[i] then return cityLines[i] end
    local fs = merchant:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    fs:SetWidth(306)
    fs:SetJustifyH("LEFT")
    cityLines[i] = fs
    return fs
end

-- Compra de "need" unidades de un objeto que vende este vendedor.
local function purchase(id, need, s)
    local lots = math.ceil(need / s.stack)
    if s.avail and s.avail >= 0 then lots = math.min(lots, s.avail) end
    local p = { id = id, lots = lots, buy = lots * s.stack, cost = lots * s.stack * s.unit,
        index = s.index, stack = s.stack }
    if p.buy > 0 then tinsert(plan, p) end
    return p
end

-- La ventana lleva botones seguros (los de Fabricación): en combate no se
-- puede mostrar, ocultar ni recolocar. Se deja anotado y se repinta al salir
-- de combate (PLAYER_REGEN_ENABLED, en Poisons.lua).
merchant.Update = function()
    if InCombatLockdown() then merchant.combatPending = true; return end
    if merchant.mode == "craft" then
        if merchant.UpdateCraft then merchant.UpdateCraft() end
        return
    end
    if not (cdb and cdb.merchant and MerchantFrame and MerchantFrame:IsShown()) then
        merchant:Hide()
        return
    end
    mTotal:Show(); mBuy:Show(); mCityTitle:Show(); mNote:Show()
    local sells = scanMerchant()
    if not next(sells) then merchant:Hide(); return end

    -- Aprender precios base (sin el descuento que tengas aquí).
    here = currentCityFaction()
    local d = discountFor(here)
    for id, s in pairs(sells) do db.base[id] = s.unit / (1 - d) end
    if here then
        db.vendors[here] = { zone = GetZoneText(), npc = UnitName("npc"), t = time() }
    end

    -- Por cada familia marcada: si este vendedor vende el veneno, se compra;
    -- si no, se fabrica el rango más alto aprendido con sus reagentes.
    wipe(plan)
    local rows, reagNeed, reagOrder = {}, {}, {}
    local missingRecipe = false
    local level = UnitLevel("player")
    for _, key in ipairs(orderFor()) do
        local t = TYPE_BY_KEY[key]
        if wantsTopup(key) then
            local row
            for i = #t.items, 1, -1 do
                local id, s = t.items[i], sells[t.items[i]]
                local lvl = minLevel(id)
                if s and (not lvl or lvl <= level) then
                    local have = count(id)
                    local p = purchase(id, math.max(0, wanted(key) - have), s)
                    row = { key = key, id = id, have = have, mode = "buy", n = p.buy, cost = p.cost }
                    break
                end
            end
            if not row then
                local id = highestLearned(t)
                if id then
                    local have = count(id)
                    local need = math.max(0, wanted(key) - have)
                    local recipe = db.recipes[id]
                    if recipe then
                        local crafts = math.ceil(need / math.max(recipe.made or 1, 1))
                        for _, g in ipairs(recipe.reagents) do
                            if not reagNeed[g.id] then reagNeed[g.id] = 0; tinsert(reagOrder, g.id) end
                            reagNeed[g.id] = reagNeed[g.id] + crafts * g.count
                        end
                        row = { key = key, id = id, have = have, mode = "craft", n = crafts * (recipe.made or 1) }
                    else
                        missingRecipe = missingRecipe or need > 0
                        row = { key = key, id = id, have = have, mode = "norecipe", n = need }
                    end
                end
            end
            if row then tinsert(rows, row) end
        end
    end

    local y = -32
    for i, r in ipairs(rows) do
        local row = getMRow(i)
        row.key, row.itemID = r.key, r.id
        row.icon:SetTexture(itemIcon(r.id))
        local t = TYPE_BY_KEY[r.key]
        local name = typeName(t) .. (#t.items > 1 and (" " .. ITEM_TYPE[r.id].rank) or "")
        local what
        if r.mode == "buy" then
            what = format(L["buy %s%d|r"], r.n > 0 and "|cff00ff00" or "|cff999999", r.n)
        elseif r.mode == "craft" then
            what = format(L["craft %s%d|r"], r.n > 0 and "|cff00ff00" or "|cff999999", r.n)
        else
            what = r.n > 0 and L["|cffff5555recipe missing|r"] or L["|cff999999complete|r"]
        end
        row.text:SetText(format(L["%s\n|cff999999You have %d · |r%s"], name, r.have, what))
        row.qty.Refresh()
        row.cost:SetText(r.mode == "buy" and r.n > 0 and money(r.cost) or "")
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 12, y)
        row:Show()
        y = y - 30
    end
    for i = #rows + 1, #mRows do mRows[i]:Hide() end

    -- Reagentes: lo necesario para todas las fabricaciones, menos lo que llevas.
    local nReag = 0
    if #reagOrder > 0 then
        mReagTitle:ClearAllPoints()
        mReagTitle:SetPoint("TOPLEFT", 14, y - 2)
        mReagTitle:Show()
        y = y - 20
        for _, rid in ipairs(reagOrder) do
            local need, have = reagNeed[rid], count(rid)
            local short = math.max(0, need - have)
            local s = sells[rid]
            local row = getRRow(nReag + 1)
            nReag = nReag + 1
            row.itemID = rid
            row.icon:SetTexture(itemIcon(rid))
            local status, cost
            cost = ""
            if short == 0 then
                status = L["|cff999999enough|r"]
            elseif s then
                local p = purchase(rid, short, s)
                status = format(L["buy |cff00ff00%d|r"], p.buy)
                cost = money(p.cost)
            else
                status = format(L["|cffff5555%d missing, not sold here|r"], short)
            end
            row.text:SetText(format(L["%s\n|cff999999Need %d · have %d · |r%s"],
                itemName(rid) or ("item:" .. rid), need, have, status))
            row.cost:SetText(cost)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 12, y)
            row:Show()
            y = y - 30
        end
    else
        mReagTitle:Hide()
    end
    for i = nReag + 1, #rRows do rRows[i]:Hide() end

    local hint
    if #rows == 0 then
        hint = L["Tick poisons in \"Restock\" (settings, poison tabs)."]
    elseif missingRecipe then
        hint = L["Open the Poisons window once so Stealth Buddies can learn the recipes and work out the reagents."]
    end
    if hint then
        mHint:SetText("|cff999999" .. hint .. "|r")
        mHint:ClearAllPoints()
        mHint:SetPoint("TOPLEFT", 14, y - 4)
        mHint:Show()
        y = y - 8 - mHint:GetStringHeight()
    else
        mHint:Hide()
    end

    local total = 0
    for _, p in ipairs(plan) do total = total + p.cost end
    mTotal:SetText(L["Total"] .. ": " .. (total > 0 and money(total) or L["nothing to buy"]))
    mTotal:ClearAllPoints()
    mTotal:SetPoint("TOPLEFT", 14, y - 6)
    mTotal:SetWidth(200)
    mTotal:SetJustifyH("LEFT")
    mBuy:ClearAllPoints()
    mBuy:SetPoint("TOPRIGHT", -12, y - 2)
    if merchant.buying then
        mBuy:SetText(L["Buying..."])
        mBuy:Disable()
    elseif total > 0 and total <= GetMoney() then
        mBuy:Enable()
    else
        mBuy:Disable()
    end
    y = y - 36

    -- Precios por ciudad: precio base × (1 - descuento por tu reputación).
    mCityTitle:ClearAllPoints()
    mCityTitle:SetPoint("TOPLEFT", 14, y)
    y = y - 18
    local cities = {}
    local faction = UnitFactionGroup("player")
    for _, group in ipairs({ faction, "Neutral" }) do
        for _, fid in ipairs(CITIES[group] or {}) do
            local standing, name = standingOf(fid)
            if standing and standing >= 4 then
                local disc = DISCOUNT[standing] or 0
                local cost = 0
                for _, p in ipairs(plan) do cost = cost + p.buy * (db.base[p.id] or 0) * (1 - disc) end
                tinsert(cities, { fid = fid, name = name or ("#" .. fid), standing = standing,
                    disc = disc, cost = cost, visited = db.vendors[fid] ~= nil })
            end
        end
    end
    table.sort(cities, function(a, b)
        if a.cost ~= b.cost then return a.cost < b.cost end
        return a.name < b.name
    end)
    local best = cities[1]
    for i, c in ipairs(cities) do
        local fs = getCityLine(i)
        local label = _G["FACTION_STANDING_LABEL" .. c.standing] or ""
        local color = (c.fid == here) and "|cffffd100" or (c.visited and "|cffffffff" or "|cff888888")
        local tag = (c.fid == here) and L[" (here)"] or (c.visited and "" or " ?")
        fs:SetText(format("%s%s%s|r  |cff999999%s -%d%%|r  %s", color, c.name, tag, label,
            c.disc * 100, total > 0 and money(c.cost) or ""))
        fs:ClearAllPoints()
        fs:SetPoint("TOPLEFT", 16, y)
        fs:Show()
        y = y - 15
    end
    for i = #cities + 1, #cityLines do cityLines[i]:Hide() end

    local note
    if total > 0 and best and best.fid ~= here and best.cost < total - 0.5 then
        note = format(L["|cff00ff00Cheaper in %s: you save %s.|r"], best.name, money(total - best.cost))
    elseif total > 0 then
        note = L["|cff00ff00This is the best price.|r"]
    else
        note = ""
    end
    if not here then
        note = note .. L["\n|cff999999Unknown city for this vendor; the base price assumes no discount.|r"]
    end
    note = note .. L["\n|cff888888? = city where you have not visited a vendor yet.|r"]
    mNote:ClearAllPoints()
    mNote:SetPoint("TOPLEFT", 14, y - 4)
    mNote:SetWidth(300)
    mNote:SetText(note)
    y = y - 8 - mNote:GetStringHeight()

    merchant:SetHeight(-y + 12)
    merchant:ClearAllPoints()
    merchant:SetPoint("TOPLEFT", MerchantFrame, "TOPRIGHT", 4, 0)
    merchant:Show()

    -- Nada que comprar y reagentes en la mochila: directamente a Fabricación
    -- (por ejemplo, si cerraste la ventana con Escape después de comprar).
    local units = 0
    for _, p in ipairs(plan) do units = units + p.buy end
    if units == 0 and merchant.AutoCraft then merchant.AutoCraft() end
end

-- Para los demás archivos del módulo.
P.merchant = merchant
ns.FontRoot(merchant)
P.mRows = mRows
P.rRows = rRows
P.cityLines = cityLines
P.plan = plan
P.mTotal = mTotal
P.mBuy = mBuy
P.mReagTitle = mReagTitle
P.mHint = mHint
P.mCityTitle = mCityTitle
P.mNote = mNote
P.money = money

end) -- ns.Load
