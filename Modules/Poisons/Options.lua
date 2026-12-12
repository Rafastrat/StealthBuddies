------------------------------------------------------------------------
-- Poisons: pestañas Tracking, Venenos y Opciones de la configuración.
------------------------------------------------------------------------

local ADDON, ns = ...
ns.Load(function() -- se ejecuta al cargar las SavedVariables (idioma)
local L = ns.L
ns.Poisons = ns.Poisons or {}
local P = ns.Poisons

local makeIcon, addTooltip, makeCheck, makeNumberBox =
    ns.makeIcon, ns.addTooltip, ns.makeCheck, ns.makeNumberBox

local TYPES, TYPE_BY_KEY, collectWeapons, highestLearned, isTracked, itemIcon = P.TYPES, P.TYPE_BY_KEY, P.collectWeapons, P.highestLearned, P.isTracked, P.itemIcon
local itemName, locationText, placeBar, refresh, shown = P.itemName, P.locationText, P.placeBar, P.refresh, P.shown
local targetIn, topupIn = P.targetIn, P.topupIn
local toggleTestMode, typeName, weaponLink = P.toggleTestMode, P.typeName, P.weaponLink
local MODE_LABEL, orderFor, profile = P.MODE_LABEL, P.orderFor, P.profile

local cdb
ns.OnDB(function(_, b) cdb = b end)

-- Pestaña Tracking ----------------------------------------------------

local trackPage = ns.AddConfigPage(L["Tracking"], 10, "Poisons")
local trackHelp = ns.ConfigHeader(trackPage,
    L["|cffffd100Tracked weapons|r\nWhen ticked, the weapon appears on the bar and the bar stays until that weapon is poisoned. Untick it to keep the weapon off the bar.\nEquipped weapons are tracked by default; soulbound weapons in your bags start unticked."])
local trackRows = {}
local trackEmpty = trackPage:CreateFontString(nil, "OVERLAY", "GameFontDisable")
trackEmpty:SetPoint("TOPLEFT", trackHelp, "BOTTOMLEFT", 0, -20)
trackEmpty:SetText(L["You have no melee weapons equipped or soulbound in your bags."])

trackPage.Refresh = function()
    local weapons = collectWeapons()
    trackEmpty:SetShown(#weapons == 0)
    for i, w in ipairs(weapons) do
        local row = trackRows[i]
        if not row then
            row = CreateFrame("Frame", nil, trackPage)
            row:SetSize(420, 30)
            row:SetPoint("TOPLEFT", trackHelp, "BOTTOMLEFT", 0, -12 - (i - 1) * 32)
            row.check = makeCheck(row, nil,
                function() return row.weapon and isTracked(row.weapon) end,
                function(v) cdb.tracking[row.weapon.id] = v; refresh() end,
                L["Track this weapon"],
                L["On: the weapon appears on the bar and the bar stays until it is poisoned.\nOff: the weapon does not appear on the bar."])
            row.check:SetPoint("LEFT")
            row.icon = makeIcon(row, 24)
            row.icon:SetPoint("LEFT", row.check, "RIGHT", 4, 0)
            row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            row.text:SetPoint("LEFT", row.icon, "RIGHT", 8, 0)
            row.text:SetJustifyH("LEFT")
            trackRows[i] = row
        end
        row.weapon = w
        row.icon:SetTexture(w.icon)
        local link = weaponLink(w)
        row.text:SetText((link or itemName(w.id) or ("item:" .. w.id)) ..
            "  |cff999999(" .. locationText(w) .. ")|r")
        row.check.Refresh()
        row:Show()
    end
    for i = #weapons + 1, #trackRows do trackRows[i]:Hide() end
end

-- Pestañas Venenos PvE y Venenos PvP ---------------------------------
-- Cada una con su orden, su "Mostrar" y su "Reponer"/"Cantidad" (en el
-- vendedor se suman las de las dos pestañas). Una casilla marca cuál es
-- el modo de juego principal: el que usa la barra.

local modePages = {}

local function buildModePage(mode, order)
    local label = MODE_LABEL[mode]
    local page = ns.AddConfigPage(format(L["%s poisons"], label), order, "Poisons")
    modePages[mode] = page
    ns.ConfigHeader(page,
        format(L["|cffffd100%s poisons|r  Use the arrows to reorder and untick \"Show\" to remove a poison from the bar. \"Restock\" and \"Amount\" belong to this tab: at the vendor, PvE and PvP amounts are added up."], label))

    local main = makeCheck(page, L["Use as main game mode"],
        function() return cdb.mainMode == mode end,
        function(v)
            cdb.mainMode = v and mode or (mode == "pve" and "pvp" or "pve")
            for _, pg in pairs(modePages) do pg.Refresh() end
            refresh()
        end,
        L["Main game mode"],
        L["The bar shows poisons in this mode\'s order.\nWith PvE as main mode, if you target an enemy player while your weapons carry a poison that is not ticked in \"Show\" for PvP, the bar suggests your PvP poisons."])
    main:SetPoint("TOPLEFT", 4, -34)

    local colY = -64
    local function col(text, x)
        local fs = page:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        fs:SetPoint("TOPLEFT", x, colY)
        fs:SetText(text)
    end
    col(L["Show"], 268); col(L["Restock"], 322); col(L["Amount"], 380)

    local rows = {}
    local function move(i, dir)
        local list = orderFor(mode)
        local j = i + dir
        if not list[j] then return end
        if TYPE_BY_KEY[list[i]].kind ~= TYPE_BY_KEY[list[j]].kind then return end
        list[i], list[j] = list[j], list[i]
        page.Refresh()
        refresh()
    end

    local function arrow(row, dir)
        local b = CreateFrame("Button", nil, row)
        b:SetSize(22, 22)
        local base = "Interface\\ChatFrame\\UI-ChatIcon-Scroll" .. (dir < 0 and "Up" or "Down")
        b:SetNormalTexture(base .. "-Up")
        b:SetPushedTexture(base .. "-Down")
        b:SetDisabledTexture(base .. "-Disabled")
        b:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
        return b
    end

    for i = 1, #TYPES do
        local row = CreateFrame("Frame", nil, page)
        row:SetSize(440, 26)
        row:SetPoint("TOPLEFT", 0, colY - 16 - (i - 1) * 27)
        row.up = arrow(row, -1)
        row.up:SetPoint("LEFT", 0, 0)
        row.up:SetScript("OnClick", function() move(i, -1) end)
        row.down = arrow(row, 1)
        row.down:SetPoint("LEFT", row.up, "RIGHT", 0, 0)
        row.down:SetScript("OnClick", function() move(i, 1) end)
        row.icon = makeIcon(row, 20)
        row.icon:SetPoint("LEFT", row.down, "RIGHT", 6, 0)
        row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        row.text:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
        row.text:SetWidth(180)
        row.text:SetJustifyH("LEFT")
        row.show = makeCheck(row, nil,
            function() return shown(row.key, mode) end,
            function(v) profile(mode).show[row.key] = v; refresh() end)
        row.show:SetPoint("LEFT", 272, 0)
        row.topup = makeCheck(row, nil,
            function() return topupIn(row.key, mode) end,
            function(v) profile(mode).topup[row.key] = v; if StealthBuddiesMerchant:IsShown() then StealthBuddiesMerchant.Update() end end)
        row.topup:SetPoint("LEFT", 326, 0)
        row.qty = makeNumberBox(row, 40,
            function() return targetIn(row.key, mode) end,
            function(v) profile(mode).target[row.key] = v; if StealthBuddiesMerchant:IsShown() then StealthBuddiesMerchant.Update() end end)
        row.qty:SetPoint("LEFT", 386, 0)
        rows[i] = row
    end

    page.Refresh = function()
        main.Refresh()
        local list = orderFor(mode)
        for i, key in ipairs(list) do
            local row, t = rows[i], TYPE_BY_KEY[key]
            row.key = key
            local learned = highestLearned(t)
            row.icon:SetTexture(itemIcon(learned or t.items[#t.items]))
            local color = t.kind == "stone" and "|cffb0b0ff" or "|cffffffff"
            row.text:SetText(color .. typeName(t) .. "|r")
            local prev, nxt = list[i - 1], list[i + 1]
            if prev and TYPE_BY_KEY[prev].kind == t.kind then row.up:Enable() else row.up:Disable() end
            if nxt and TYPE_BY_KEY[nxt].kind == t.kind then row.down:Enable() else row.down:Disable() end
            row.show.Refresh(); row.topup.Refresh(); row.qty.Refresh()
        end
    end
end

buildModePage("pve", 20)
buildModePage("pvp", 21)

-- Pestaña Opciones ----------------------------------------------------

local optPage = ns.AddConfigPage(L["Options"], 30, "Poisons")
local optWidgets = {}
local function optCheck(y, label, help, get, set)
    local cb = makeCheck(optPage, label, get, set)
    cb:SetPoint("TOPLEFT", 4, y)
    local fs = optPage:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    fs:SetPoint("TOPLEFT", cb, "BOTTOMLEFT", 26, 0)
    fs:SetPoint("RIGHT", optPage, "RIGHT", -8, 0)
    fs:SetJustifyH("LEFT")
    fs:SetTextColor(0.75, 0.75, 0.75)
    fs:SetText(help)
    tinsert(optWidgets, cb)
    return cb
end

optCheck(-6, L["Wait for sharpening stones"],
    L["When ticked and you carry sharpening stones or weightstones that fit the weapon, the bar stays until the weapon has both a poison and a stone."],
    function() return cdb.waitStones end, function(v) cdb.waitStones = v; refresh() end)
optCheck(-66, L["Poison vendor helper"],
    L["When you talk to a vendor that sells poisons, shows a window next to it to restock the poisons ticked in \"Restock\" up to the chosen amount, with the cost and the price per city by reputation."],
    function() return cdb.merchant end,
    function(v)
        cdb.merchant = v
        if InCombatLockdown() then P.merchant.combatPending = true
        elseif not v then StealthBuddiesMerchant:Hide()
        elseif MerchantFrame:IsShown() then StealthBuddiesMerchant.Update() end
    end)
optCheck(-136, L["Lock the bar"],
    L["Disables Alt+left-click to move the bar."],
    function() return cdb.locked end, function(v) cdb.locked = v end)

local lowLabel = optPage:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
lowLabel:SetPoint("TOPLEFT", 8, -186)
lowLabel:SetText(L["Red border at"])
local lowBox = makeNumberBox(optPage, 40,
    function() return cdb.lowThreshold end,
    function(v) cdb.lowThreshold = v; refresh() end)
lowBox:SetPoint("LEFT", lowLabel, "RIGHT", 10, 0)
local lowLabel2 = optPage:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
lowLabel2:SetPoint("LEFT", lowBox, "RIGHT", 6, 0)
lowLabel2:SetText(L["or fewer"])

local resetBtn = CreateFrame("Button", nil, optPage, "UIPanelButtonTemplate")
resetBtn:SetSize(190, 24)
resetBtn:SetPoint("TOPLEFT", 6, -222)
resetBtn:SetText(L["Reset bar position"])
resetBtn:SetScript("OnClick", function()
    if InCombatLockdown() then return end
    cdb.pos = nil
    placeBar()
end)
local testBtn = CreateFrame("Button", nil, optPage, "UIPanelButtonTemplate")
testBtn:SetSize(190, 24)
testBtn:SetPoint("LEFT", resetBtn, "RIGHT", 10, 0)
testBtn:SetText(L["Test the bar"])
addTooltip(testBtn, L["Test mode"], L["Shows the bar even on poisoned weapons, to place it or change the poison."])
testBtn:SetScript("OnClick", function() toggleTestMode() end)

optPage.Refresh = function()
    for _, cb in ipairs(optWidgets) do cb.Refresh() end
    lowBox.Refresh()
end

-- Para los demás archivos del módulo.

end) -- ns.Load
