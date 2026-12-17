------------------------------------------------------------------------
-- Poisons: registro del módulo, eventos y comandos.
------------------------------------------------------------------------

local ADDON, ns = ...
ns.Load(function() -- se ejecuta al cargar las SavedVariables (idioma)
local L = ns.L
local Lchat = ns.Lchat
ns.Poisons = ns.Poisons or {}
local P = ns.Poisons

local say, dlog, pack =
    ns.say, ns.dlog, ns.pack

local ITEM_TYPE, InitDB, collectWeapons, enchants, hideCraftWidgets = P.ITEM_TYPE, P.InitDB, P.collectWeapons, P.enchants, P.hideCraftWidgets
local isTracked, lastDump, layout, locationText, merchant, onProfessionReady = P.isTracked, P.lastDump, P.layout, P.locationText, P.merchant, P.onProfessionReady
local onSpellcast, placeBar, refresh, resetPoisonPrefixes, scanRecipes = P.onSpellcast, P.placeBar, P.refresh, P.resetPoisonPrefixes, P.scanRecipes
local toggleTestMode, warnNoPoison, weaponLink = P.toggleTestMode, P.warnNoPoison, P.weaponLink
local onProfessionClosed, invalidateWeapons = P.onProfessionClosed, P.invalidateWeapons

local cdb
ns.OnDB(function(_, b) cdb = b end)

------------------------------------------------------------------------
-- Registro del módulo: eventos, arranque y comandos.
------------------------------------------------------------------------

local function handle(event, ...)
    if event == "BAG_UPDATE_DELAYED" or event == "PLAYER_EQUIPMENT_CHANGED"
        or event == "UNIT_INVENTORY_CHANGED" or event == "PLAYER_ENTERING_WORLD" then
        invalidateWeapons()
    end
    if event == "PLAYER_REGEN_DISABLED" then
        merchant.SetEscClose(false)
        warnNoPoison()
        return
    end
    if event == "PLAYER_REGEN_ENABLED" then merchant.SetEscClose(true) end
    if event == "PLAYER_REGEN_ENABLED" and merchant.combatPending then
        -- Cambios de la ventana del vendedor que llegaron en combate.
        merchant.combatPending = nil
        merchant.Update()
    end
    if event:sub(1, 15) == "UNIT_SPELLCAST_" then
        local unit, _, spellID = ...
        if unit == "player" then onSpellcast(event, spellID) end
        return
    end
    if event == "TRADE_SKILL_SHOW" or event == "TRADE_SKILL_LIST_UPDATE"
        or event == "TRADE_SKILL_DATA_SOURCE_CHANGED" then
        onProfessionReady()
    elseif event == "TRADE_SKILL_CLOSE" then
        onProfessionClosed()
    end
    if event == "MERCHANT_CLOSED" then
        -- En combate no se puede ocultar: Update la cierra al salir (ya no
        -- habrá vendedor abierto).
        if InCombatLockdown() then merchant.combatPending = true
        elseif merchant.mode ~= "craft" then merchant:Hide() else merchant.UpdateCraft() end
        return
    end
    if event == "GET_ITEM_INFO_RECEIVED" then
        resetPoisonPrefixes()
    elseif event == "TRADE_SKILL_SHOW" or event == "TRADE_SKILL_UPDATE"
        or event == "CRAFT_SHOW" or event == "CRAFT_UPDATE" or event == "TRADE_SKILL_LIST_UPDATE"
        or event == "TRADE_SKILL_DATA_SOURCE_CHANGED" or event == "SKILL_LINES_CHANGED"
        or event == "MERCHANT_SHOW" then
        scanRecipes()
    end
    if event == "MERCHANT_SHOW" then
        -- El MerchantFrame se abre con este mismo evento: esperar un frame.
        merchant.stayBuy = false
        if merchant.mode == "craft" and not InCombatLockdown() then
            merchant.mode = "buy"
            hideCraftWidgets()
            merchant.titleFS:SetText(L["Stealth Buddies - Restock"])
        end
        C_Timer.After(0, merchant.Update)
    elseif event == "MERCHANT_UPDATE" or ((event == "BAG_UPDATE_DELAYED" or event == "PLAYER_MONEY"
        or event == "UPDATE_FACTION") and merchant:IsShown()) then
        merchant.Update()
    elseif merchant.mode == "craft" and merchant:IsShown() and (event == "TRADE_SKILL_SHOW"
        or event == "TRADE_SKILL_LIST_UPDATE" or event == "TRADE_SKILL_DATA_SOURCE_CHANGED"
        or event == "TRADE_SKILL_CLOSE") then
        -- La ventana de Venenos tarda un momento en estar lista.
        C_Timer.After(0.2, merchant.Update)
    end
    if event == "BAG_UPDATE_DELAYED" or event == "PLAYER_EQUIPMENT_CHANGED" then
        ns.RefreshConfig()
    end
    refresh()
end

local EVENTS = {
    "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED", "PLAYER_TARGET_CHANGED",
    "BAG_UPDATE_DELAYED", "PLAYER_EQUIPMENT_CHANGED", "PLAYER_LEVEL_UP", "GET_ITEM_INFO_RECEIVED",
    "MERCHANT_SHOW", "MERCHANT_UPDATE", "MERCHANT_CLOSED", "PLAYER_MONEY",
    "TRADE_SKILL_SHOW", "TRADE_SKILL_UPDATE", "CRAFT_SHOW", "CRAFT_UPDATE",
    "TRADE_SKILL_LIST_UPDATE", "TRADE_SKILL_DATA_SOURCE_CHANGED", "SKILL_LINES_CHANGED",
    "TRADE_SKILL_CLOSE",
    "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_SUCCEEDED", "UNIT_SPELLCAST_INTERRUPTED",
    "UNIT_SPELLCAST_FAILED",
    "UPDATE_FACTION",
}

-- /sbud debug: además del registro, apunta tus auras y lo que devuelve
-- GetWeaponEnchantInfo (sirvió para saber cómo da Forever los venenos).
local function onDebug(on)
    if on then
        wipe(lastDump)
        for i = 1, 40 do
            local name, spellId
            if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
                local ok, a = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
                if ok and a then name, spellId = a.name, a.spellId end
            elseif UnitBuff then
                local ok, n, _, _, _, _, _, _, _, _, id = pcall(UnitBuff, "player", i)
                if ok then name, spellId = n, id end
            end
            if not name then break end
            dlog("aura %d: %s (%s)", i, tostring(name), tostring(spellId))
        end
        local r = pack(pcall(GetWeaponEnchantInfo))
        local vals = {}
        for i = 2, r.n do vals[#vals + 1] = tostring(r[i]) end
        dlog("GetWeaponEnchantInfo (%d valores): %s", #vals, table.concat(vals, ", "))
    end
    refresh()
end

ns.RegisterModule("Poisons", {
    classes = { ROGUE = true },
    title = L["Poisons"], order = 1,
    InitDB = InitDB,
    OnDebug = onDebug,
    OnLogin = function()
        placeBar()
        if C_Item and C_Item.RequestLoadItemDataByID then
            for id in pairs(ITEM_TYPE) do C_Item.RequestLoadItemDataByID(id) end
        end
        for _, e in ipairs(EVENTS) do ns.On(e, handle) end
        ns.OnUnit("UNIT_INVENTORY_CHANGED", "player", handle)
        -- Un veneno que se acaba no siempre lanza evento: se comprueba cada segundo.
        C_Timer.NewTicker(1, layout)
        -- Las recetas del panel moderno se pueden leer sin abrirlo (si el
        -- cliente ya las tiene): se intenta al entrar.
        C_Timer.After(3, function() scanRecipes(); refresh() end)
        refresh()
    end,
})

ns.Slash("test", function() toggleTestMode() end, "Poisons")

ns.Slash("reset", function()
    if InCombatLockdown() then return end
    cdb.pos = nil
    placeBar()
    say(Lchat["bar reset."])
end, "Poisons")

ns.Slash("status", function()
    for _, w in ipairs(collectWeapons()) do
        local st = enchants(w)
        say(format(Lchat["%s (%s): poison %s, stone %s%s"], weaponLink(w) or w.id, locationText(w),
            st.poison and (type(st.poison) == "string" and st.poison or Lchat["yes"]) or Lchat["no"],
            st.stone or Lchat["no"], isTracked(w) and "" or Lchat[" [not tracked]"]))
    end
end, "Poisons")

end) -- ns.Load
