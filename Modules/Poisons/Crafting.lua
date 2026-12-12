------------------------------------------------------------------------
-- Poisons: modo Fabricación de la ventana del vendedor.
------------------------------------------------------------------------

local ADDON, ns = ...
ns.Load(function() -- se ejecuta al cargar las SavedVariables (idioma)
local L = ns.L
local Lchat = ns.Lchat
ns.Poisons = ns.Poisons or {}
local P = ns.Poisons

local say, makeIcon, dlog =
    ns.say, ns.makeIcon, ns.dlog

local ITEM_TYPE, TYPE_BY_KEY, cityLines, count, highestLearned, itemIcon = P.ITEM_TYPE, P.TYPE_BY_KEY, P.cityLines, P.count, P.highestLearned, P.itemIcon
local mBuy, mCityTitle, mHint, mNote, mReagTitle, mRows = P.mBuy, P.mCityTitle, P.mHint, P.mNote, P.mReagTitle, P.mRows
local mTotal, merchant, poisonsSkillName, rRows, typeName = P.mTotal, P.merchant, P.poisonsSkillName, P.rRows, P.typeName
local wanted, wantsTopup = P.wanted, P.wantsTopup
local orderFor = P.orderFor

local db, cdb
ns.OnDB(function(a, b) db, cdb = a, b end)

------------------------------------------------------------------------
-- Modo Fabricación (tras comprar)
--
-- C_TradeSkillUI.CraftRecipe solo funciona con la profesión Venenos abierta
-- y desde un clic del jugador: llamada desde un evento o un temporizador, el
-- juego la bloquea ("Interface action failed because of an addon"). Por eso
-- la fabricación va en dos clics, con el mismo botón de cada fila:
--   "Fabricar": botón seguro que lanza el hechizo "Venenos" (abre la ventana).
--   "Comenzar": con Venenos abierta y la receta cargada, pide la fabricación.
-- Si el juego no sigue solo con la siguiente unidad, el botón pasa a
-- "Continuar N". Si Stealth Buddies abrió Venenos, la cierra al terminar.
------------------------------------------------------------------------

local craftRows = {}
local mBack = CreateFrame("Button", nil, merchant, "UIPanelButtonTemplate")
mBack:SetSize(130, 24)
mBack:SetText(L["Back to buying"])
mBack:Hide()
local mCraftInfo = merchant:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
mCraftInfo:SetJustifyH("LEFT")
mCraftInfo:SetWidth(300)

-- ID de receta (hechizo de fabricación) de un veneno.
local function recipeIDFor(id)
    local r = db.recipes[id]
    if r and r.recipeID then return r.recipeID end
    local it = ITEM_TYPE[id]
    return it and it.type.spells and it.type.spells[it.rank]
end

local function professionFrame()
    return ProfessionsFrame or TradeSkillFrame
end

-- ¿Está abierta la profesión Venenos? (aunque su ventana sea invisible)
local function poisonsOpen()
    if not (C_TradeSkillUI and C_TradeSkillUI.GetAllRecipeIDs) then return false end
    local frame = professionFrame()
    if frame and not frame:IsShown() then return false end
    if C_TradeSkillUI.IsTradeSkillReady then
        local ok, ready = pcall(C_TradeSkillUI.IsTradeSkillReady)
        if not ok or ready ~= true then return false end
    end
    local ok, ids = pcall(C_TradeSkillUI.GetAllRecipeIDs)
    if not ok or type(ids) ~= "table" then return false end
    local mine = {}
    for id in pairs(ITEM_TYPE) do
        local rid = recipeIDFor(id)
        if rid then mine[rid] = true end
    end
    for _, rid in ipairs(ids) do
        if mine[rid] then return true end
    end
    return false
end

-- Estado de la fabricación en curso.
-- crafting: { recipeID, left, casting, started, stalled, token }.
-- opening: se pulsó "Fabricar" y se espera a que Venenos cargue la receta.
-- opened: Stealth Buddies abrió Venenos (la cierra al terminar).
local WATCH = 1.5        -- tiempo para que empiece tras "Comenzar"
local NEXT_WAIT = 0.8    -- tiempo para que el juego empiece la siguiente
local POLL = 0.2         -- mientras Venenos carga, repintar los botones
local OPEN_TIMEOUT = 8   -- máximo esperando a que Venenos cargue

local craft = { crafting = nil, opening = nil, opened = false }

local function refreshCraftUI()
    if merchant.UpdateCraft and merchant:IsShown() and merchant.mode == "craft" then
        merchant.UpdateCraft()
    end
end

local function finishCraft()
    craft.crafting, craft.opening = nil, nil
    if craft.opened then
        craft.opened = false
        if not InCombatLockdown() then
            local f = professionFrame()
            if f and f:IsShown() and HideUIPanel then
                HideUIPanel(f)
            elseif C_TradeSkillUI and C_TradeSkillUI.CloseTradeSkill then
                pcall(C_TradeSkillUI.CloseTradeSkill)
            end
        end
    end
end

-- ¿La receta ya está cargada en la profesión abierta? Si el juego no dice
-- nada (campos ausentes), se da por lista.
local function recipeReady(recipeID)
    if not poisonsOpen() then return false end
    if not C_TradeSkillUI.GetRecipeInfo then return true end
    local ok, info = pcall(C_TradeSkillUI.GetRecipeInfo, recipeID)
    if not ok or type(info) ~= "table" then return false end
    -- "craftable" es false mientras faltan datos de los reagentes (la fila
    -- solo ofrece el botón si los tienes en la mochila).
    return info.learned ~= false and info.craftable ~= false
end

-- Tras "Fabricar": repintar cada POLL segundos hasta que los botones puedan
-- pasar a "Comenzar" (Venenos abierta y receta cargada).
local function pollOpening(o)
    if craft.opening ~= o then return end
    if GetTime() - o.since > OPEN_TIMEOUT then
        dlog("fabricar: Venenos no terminó de cargar en %ds", OPEN_TIMEOUT)
        craft.opening = nil
        refreshCraftUI()
        return
    end
    if poisonsOpen() and recipeReady(o.recipeID) then
        dlog("fabricar: Venenos lista tras %.2fs", GetTime() - o.since)
        craft.opening = nil
        refreshCraftUI()
        return
    end
    C_Timer.After(POLL, function() pollOpening(o) end)
end

local function startOpening(recipeID)
    local o = { recipeID = recipeID, since = GetTime() }
    craft.opening = o
    C_Timer.After(POLL, function() pollOpening(o) end)
end

-- Pide al juego "n" fabricaciones (solo desde el clic en "Comenzar" o
-- "Continuar") y vigila que empiece.
local function startCraft(recipeID, n)
    local ok, err = pcall(C_TradeSkillUI.CraftRecipe, recipeID, n)
    if not ok then
        say(Lchat["could not craft: "] .. tostring(err))
        return false
    end
    local c = craft.crafting
    if not (c and c.recipeID == recipeID) then
        c = { recipeID = recipeID, token = 0 }
        craft.crafting = c
    end
    c.left, c.started, c.stalled, c.casting = n, false, false, false
    c.token = c.token + 1
    local token = c.token
    dlog("fabricar: CraftRecipe(%d, %d)", recipeID, n)
    C_Timer.After(WATCH, function()
        if craft.crafting == c and c.token == token and not c.started then
            dlog("fabricar: %d no empezó: pausa", recipeID)
            c.stalled = true
            refreshCraftUI()
        end
    end)
    refreshCraftUI()
    return true
end

-- Eventos de profesión: repintar (los botones pueden pasar a "Comenzar").
local function onProfessionReady()
    refreshCraftUI()
end

-- Profesión cerrada (a mano o por el juego): no dejar nada a medias. Si se
-- está abriendo Venenos se respeta: el juego puede cerrar antes la profesión
-- que hubiera abierta.
local function onProfessionClosed()
    craft.crafting = nil
    if not craft.opening then craft.opened = false end
    refreshCraftUI()
end

local function onSpellcast(event, spellID)
    local c = craft.crafting
    if not c or spellID ~= c.recipeID then return end
    if event == "UNIT_SPELLCAST_START" then
        c.started, c.casting, c.stalled = true, true, false
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
        c.started, c.casting = true, false
        c.left = c.left - 1
        if c.left <= 0 then
            finishCraft()
        else
            -- Si el juego no empieza la siguiente por sí solo, "Continuar N"
            -- (pedirla sin un clic la bloquearía).
            local left = c.left
            C_Timer.After(NEXT_WAIT, function()
                if craft.crafting == c and not c.casting and c.left == left then
                    c.stalled = true
                    refreshCraftUI()
                end
            end)
        end
    elseif event == "UNIT_SPELLCAST_INTERRUPTED" or event == "UNIT_SPELLCAST_FAILED" then
        dlog("fabricar: %s para %d", event, c.recipeID)
        c.casting, c.stalled = false, true
    end
    refreshCraftUI()
end

local function hideBuyWidgets()
    for _, r in ipairs(mRows) do r:Hide() end
    for _, r in ipairs(rRows) do r:Hide() end
    for _, fs in ipairs(cityLines) do fs:Hide() end
    mTotal:Hide(); mBuy:Hide(); mReagTitle:Hide(); mHint:Hide(); mCityTitle:Hide(); mNote:Hide()
end

local function hideCraftWidgets()
    for _, r in ipairs(craftRows) do r:Hide() end
    mBack:Hide(); mCraftInfo:Hide()
end

local function getCraftRow(i)
    if craftRows[i] then return craftRows[i] end
    local row = CreateFrame("Frame", nil, merchant)
    row:SetSize(306, 28)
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
    row.text:SetWidth(180)
    row.text:SetJustifyH("LEFT")
    local b = CreateFrame("Button", nil, row, "SecureActionButtonTemplate,UIPanelButtonTemplate")
    b:SetSize(90, 22)
    b:SetPoint("RIGHT", -2, 0)
    b:RegisterForClicks("AnyUp", "AnyDown")
    b:SetScript("PostClick", function(_, _, down)
        -- El clic llega dos veces (al pulsar y al soltar): actuar solo en el
        -- mismo momento en que actúa el botón seguro.
        local useDown = GetCVarBool and GetCVarBool("ActionButtonUseKeyDown")
        if (down and true or false) ~= (useDown and true or false) then return end
        if not (row.recipeID and row.n and row.n > 0) then return end
        local c = craft.crafting
        if c and not c.stalled then return end
        if recipeReady(row.recipeID) then
            -- "Comenzar" o "Continuar": este clic es el que deja fabricar.
            local n = (c and c.recipeID == row.recipeID) and math.min(c.left, row.n) or row.n
            startCraft(row.recipeID, n)
        elseif not poisonsOpen() then
            -- "Fabricar": el botón seguro acaba de lanzar "Venenos".
            craft.opened = true
            startOpening(row.recipeID)
            refreshCraftUI()
        end
    end)
    row.button = b
    craftRows[i] = row
    return row
end

merchant.mode = "buy"

merchant.UpdateCraft = function()
    if not cdb then return end
    if InCombatLockdown() then merchant.combatPending = true; return end
    hideBuyWidgets()
    merchant.titleFS:SetText(L["Stealth Buddies - Crafting"])
    local open = poisonsOpen()
    local busy = craft.crafting and not craft.crafting.stalled
    local y = -32

    if MerchantFrame and MerchantFrame:IsShown() then
        mBack:ClearAllPoints()
        mBack:SetPoint("TOPRIGHT", -12, y)
        mBack:Show()
        y = y - 30
    else
        mBack:Hide()
    end

    local n, anyMissing = 0, false
    for _, key in ipairs(orderFor()) do
        local t = TYPE_BY_KEY[key]
        if wantsTopup(key) and t.kind == "poison" then
            local id = highestLearned(t)
            local recipe = id and db.recipes[id]
            local recipeID = id and recipeIDFor(id)
            if recipe and recipeID then
                local have = count(id)
                local need = math.max(0, wanted(key) - have)
                local crafts = math.ceil(need / math.max(recipe.made or 1, 1))
                local possible = math.huge
                for _, g in ipairs(recipe.reagents) do
                    possible = math.min(possible, math.floor(count(g.id) / g.count))
                end
                if possible == math.huge then possible = 0 end
                local todo = math.min(crafts, possible)
                if crafts > todo then anyMissing = true end
                n = n + 1
                local row = getCraftRow(n)
                row.itemID, row.recipeID, row.n = id, recipeID, todo
                row.icon:SetTexture(itemIcon(id))
                local name = typeName(t) .. (#t.items > 1 and (" " .. ITEM_TYPE[id].rank) or "")
                local status
                if crafts == 0 then
                    status = L["|cff999999complete|r"]
                elseif craft.crafting and craft.crafting.recipeID == recipeID then
                    if craft.crafting.stalled then
                        status = format(L["|cffff9900paused, %d left|r"], craft.crafting.left)
                    else
                        status = format(L["|cffffd100crafting, %d left|r"], craft.crafting.left)
                    end
                elseif todo == 0 then
                    status = format(L["|cffff5555%d missing, no reagents|r"], crafts)
                elseif todo < crafts then
                    status = format(L["%d missing, |cffff5555reagents for %d|r"], crafts, todo)
                else
                    status = format(L["|cff00ff00%d|r missing"], crafts)
                end
                row.text:SetText(format(L["%s\n|cff999999You have %d · |r%s"], name, have, status))
                -- El botón solo aparece si hay reagentes, por lo que falta (o lo que den).
                if not InCombatLockdown() then
                    local c = craft.crafting
                    local ready = open and recipeReady(recipeID)
                    if open then
                        row.button:SetAttribute("type1", nil)
                    else
                        row.button:SetAttribute("type1", "spell")
                        row.button:SetAttribute("spell", poisonsSkillName())
                    end
                    if not open then
                        row.button:SetText(L["Craft"])
                    elseif c and c.stalled and c.recipeID == recipeID then
                        row.button:SetText(format(L["Continue %d"], math.min(c.left, todo)))
                    else
                        row.button:SetText(L["Start"])
                    end
                    row.button:SetShown(todo > 0)
                    -- "Comenzar" espera a que Venenos cargue la receta.
                    if busy or (open and not ready) or (not open and craft.opening) then
                        row.button:Disable()
                    else
                        row.button:Enable()
                    end
                end
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", 12, y)
                row:Show()
                y = y - 32
            end
        end
    end
    for i = n + 1, #craftRows do craftRows[i]:Hide() end

    local info
    if n == 0 then
        info = L["No poisons ticked in \"Restock\" with a known recipe."]
    elseif anyMissing then
        info = L["Some poisons do not have enough reagents to reach the desired amount."]
    end
    if info then
        mCraftInfo:SetText("|cff999999" .. info .. "|r")
        mCraftInfo:ClearAllPoints()
        mCraftInfo:SetPoint("TOPLEFT", 14, y - 4)
        mCraftInfo:Show()
        y = y - 10 - mCraftInfo:GetStringHeight()
    else
        mCraftInfo:Hide()
    end
    merchant:SetHeight(-y + 12)
    merchant:Show()
end

-- Al pasar a Fabricación la ventana deja de depender del vendedor: se queda
-- donde está aunque cierres el vendedor.
-- ¿Hay algún veneno marcado que falte y que puedas fabricar ya?
local function anythingToCraft()
    for _, key in ipairs(orderFor()) do
        local t = TYPE_BY_KEY[key]
        if wantsTopup(key) and t.kind == "poison" then
            local id = highestLearned(t)
            local recipe = id and db.recipes[id]
            if recipe and recipeIDFor(id) and wanted(key) > count(id) then
                local possible = math.huge
                for _, g in ipairs(recipe.reagents) do
                    possible = math.min(possible, math.floor(count(g.id) / g.count))
                end
                if possible ~= math.huge and possible > 0 then return true end
            end
        end
    end
    return false
end

local function enterCraftMode()
    merchant.mode = "craft"
    local x, top = merchant:GetLeft(), merchant:GetTop()
    if x and top then
        merchant:ClearAllPoints()
        merchant:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, top)
    end
    merchant.UpdateCraft()
end

merchant.AutoCraft = function()
    if merchant.mode ~= "craft" and not merchant.stayBuy and not merchant.buying
        and not InCombatLockdown() and anythingToCraft() then
        enterCraftMode()
    end
end

mBack:SetScript("OnClick", function()
    if InCombatLockdown() then return end
    -- Quedarse en la compra hasta la próxima visita al vendedor.
    merchant.stayBuy = true
    merchant.mode = "buy"
    hideCraftWidgets()
    merchant.titleFS:SetText(L["Stealth Buddies - Restock"])
    merchant.Update()
end)

merchant:SetMovable(true)
merchant:EnableMouse(true)
merchant:RegisterForDrag("LeftButton")
merchant:SetScript("OnDragStart", merchant.StartMoving)
merchant:SetScript("OnDragStop", merchant.StopMovingOrSizing)
merchant:HookScript("OnHide", function()
    if not InCombatLockdown() then merchant.mode = "buy"; hideCraftWidgets() end
    if merchant.titleFS then merchant.titleFS:SetText(L["Stealth Buddies - Restock"]) end
end)

-- Para los demás archivos del módulo.
P.craft = craft
P.refreshCraftUI = refreshCraftUI
P.onProfessionReady = onProfessionReady
P.onProfessionClosed = onProfessionClosed
P.onSpellcast = onSpellcast
P.hideCraftWidgets = hideCraftWidgets
P.enterCraftMode = enterCraftMode

-- Para las pruebas fuera del juego.
P.craftRows = craftRows

end) -- ns.Load
