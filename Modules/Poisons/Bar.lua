------------------------------------------------------------------------
-- Poisons: barra para aplicar venenos y piedras con un clic.
------------------------------------------------------------------------

local ADDON, ns = ...
ns.Load(function() -- se ejecuta al cargar las SavedVariables (idioma)
local L = ns.L
local Lchat = ns.Lchat
ns.Poisons = ns.Poisons or {}
local P = ns.Poisons

local say, makeIcon, IsPlayerSpell =
    ns.say, ns.makeIcon, ns.IsPlayerSpell

local POISONS_SKILL, collectWeapons, enchants, entriesFor, isTracked, itemIcon = P.POISONS_SKILL, P.collectWeapons, P.enchants, P.entriesFor, P.isTracked, P.itemIcon
local needsWork, poisonsSkillName, poisonTypeOfLine, shown = P.needsWork, P.poisonsSkillName, P.poisonTypeOfLine, P.shown

local cdb
ns.OnDB(function(_, b) cdb = b end)

------------------------------------------------------------------------
-- Barra
------------------------------------------------------------------------

local ICON, BUTTON, GAP, PAD, ROW_GAP = 36, 32, 4, 8, 6

local bar = CreateFrame("Frame", "StealthBuddiesBar", UIParent)
bar:SetSize(1, 1)
bar:SetMovable(true)
bar:SetClampedToScreen(true)
RegisterStateDriver(bar, "visibility", "[combat] hide; show")
ns.FontRoot(bar)

local panel = CreateFrame("Frame", nil, bar, BackdropTemplateMixin and "BackdropTemplate" or nil)
panel:SetAllPoints(bar)
panel:EnableMouse(true)
if panel.SetBackdrop then
    panel:SetBackdrop({
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 16,
        insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
    panel:SetBackdropColor(0.05, 0.05, 0.05, 0.9)
    panel:SetBackdropBorderColor(0.6, 0.6, 0.6)
end
panel:Hide()

local function placeBar()
    bar:ClearAllPoints()
    local p = cdb and cdb.pos
    if p then
        bar:SetPoint(p[1], UIParent, p[2], p[3], p[4])
    else
        bar:SetPoint("TOP", UIParent, "TOP", 0, -120)
    end
end

-- Alt + clic izquierdo y arrastrar mueve la barra.
local function dragStart(_, button)
    if button == "LeftButton" and IsAltKeyDown() and not cdb.locked and not InCombatLockdown() then
        bar:StartMoving()
        bar.moving = true
    end
end
local function dragStop()
    if not bar.moving then return end
    bar:StopMovingOrSizing()
    bar.moving = false
    local x, y = bar:GetLeft(), bar:GetTop()
    bar:ClearAllPoints()
    bar:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y)
    cdb.pos = { "TOPLEFT", "BOTTOMLEFT", x, y }
end
panel:SetScript("OnMouseDown", dragStart)
panel:SetScript("OnMouseUp", dragStop)

local function setLow(b, low)
    b.edge:ClearAllPoints()
    if low then
        b.edge:SetColorTexture(1, 0.1, 0.1, 1)
        b.edge:SetPoint("TOPLEFT", b.icon, -2, 2)
        b.edge:SetPoint("BOTTOMRIGHT", b.icon, 2, -2)
    else
        b.edge:SetColorTexture(0, 0, 0, 1)
        b.edge:SetPoint("TOPLEFT", b.icon, -1, 1)
        b.edge:SetPoint("BOTTOMRIGHT", b.icon, 1, -1)
    end
end

local function makeButton(row)
    local b = CreateFrame("Button", nil, row, "SecureActionButtonTemplate")
    b:SetSize(BUTTON, BUTTON)
    -- Las dos, para que el clic salte una vez sea cual sea "lanzar al pulsar".
    b:RegisterForClicks("AnyUp", "AnyDown")
    -- Alt+clic sirve para mover la barra, no para aplicar.
    b:SetAttribute("alt-type1", "stop")
    b.icon, b.edge = makeIcon(b, BUTTON)
    b.icon:SetPoint("CENTER")
    b.count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
    b.count:SetPoint("BOTTOMRIGHT", -1, 2)
    b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetItemByID(self.itemID)
        if self.grey then
            GameTooltip:AddLine(L["Learned, but you are not carrying any."], 1, 0.3, 0.3)
            if IsPlayerSpell(POISONS_SKILL) then
                GameTooltip:AddLine(L["Click: open Poisons."], 0.6, 0.6, 0.6)
            end
        else
            if self.low then GameTooltip:AddLine(L["Running low!"], 1, 0.3, 0.3) end
            GameTooltip:AddLine(L["Click: apply to the weapon."], 0.6, 0.6, 0.6)
        end
        if not cdb.locked then GameTooltip:AddLine(L["Alt+drag: move the bar."], 0.6, 0.6, 0.6) end
        GameTooltip:Show()
        ns.FixTooltip()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:HookScript("OnMouseDown", dragStart)
    b:HookScript("OnMouseUp", dragStop)
    b:Hide()
    return b
end

local rows = {}
local function getRow(i)
    if rows[i] then return rows[i] end
    local row = CreateFrame("Frame", nil, panel)
    row:SetHeight(ICON)
    row.icon = makeIcon(row, ICON)
    row.icon:SetPoint("LEFT")
    local hover = CreateFrame("Frame", nil, row)
    hover:SetAllPoints(row.icon)
    hover:EnableMouse(true)
    hover:SetScript("OnEnter", function(self)
        local w = row.weapon
        if not w then return end
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        if w.bag then GameTooltip:SetBagItem(w.bag, w.slot) else GameTooltip:SetInventoryItem("player", w.slot) end
        GameTooltip:Show()
    end)
    hover:SetScript("OnLeave", function() GameTooltip:Hide() end)
    hover:SetScript("OnMouseDown", dragStart)
    hover:SetScript("OnMouseUp", dragStop)
    -- Marca roja si le falta el veneno, amarilla si solo le falta la piedra.
    row.mark = row:CreateTexture(nil, "OVERLAY")
    row.mark:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
    row.mark:SetBlendMode("ADD")
    row.mark:SetSize(ICON * 1.8, ICON * 1.8)
    row.mark:SetPoint("CENTER", row.icon)
    -- "PvP" sobre el arma cuando la barra sugiere cambiar a venenos PvP.
    row.tag = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    row.tag:SetPoint("BOTTOM", row.icon, "BOTTOM", 0, 1)
    row.tag:SetTextColor(0.8, 0.5, 1)
    row.buttons = {}
    row:Hide()
    rows[i] = row
    return row
end

local function getButton(row, j)
    row.buttons[j] = row.buttons[j] or makeButton(row)
    return row.buttons[j]
end

local testMode = false
local lastKey

-- ¿El objetivo es un jugador enemigo, atacable y vivo? Si el juego lo
-- oculta (valores secretos), se responde que no.
local function enemyPlayerTarget()
    local ok, yes = pcall(function()
        return (UnitIsPlayer("target") and UnitCanAttack("player", "target")
            and not UnitIsDeadOrGhost("target")) and true or false
    end)
    return ok and yes
end

-- Sugerencia PvP: el veneno del arma no está marcado en "Mostrar" de PvP
-- (por ejemplo, un veneno de PvE). Al revés no se sugiere nada.
local function wantsPvP(st)
    local key = poisonTypeOfLine(st.poison)
    return key ~= nil and not shown(key, "pvp")
end

local function layout()
    if InCombatLockdown() or not cdb then return end

    local pvpTarget = enemyPlayerTarget()
    local show = {}
    for _, w in ipairs(collectWeapons()) do
        if isTracked(w) then
            local st = enchants(w)
            local suggest = pvpTarget and st.poison and wantsPvP(st)
            if suggest or testMode or needsWork(w, st) then
                w.state = st
                w.mode = suggest and "pvp" or nil -- nil: modo principal
                w.entries = entriesFor(w, w.mode)
                if #w.entries > 0 then tinsert(show, w) end
            end
        end
    end

    -- Solo se reconstruye si algo cambió (el ticker llama cada segundo).
    local parts = { cdb.lowThreshold }
    for _, w in ipairs(show) do
        tinsert(parts, format("%s/%s:%d:%s%s%s", tostring(w.bag), w.slot, w.id,
            w.state.poison and "p" or "-", w.state.stone and "s" or "-", w.mode or ""))
        for _, e in ipairs(w.entries) do tinsert(parts, e.id .. "x" .. e.count) end
    end
    local key = table.concat(parts, ",")
    if key == lastKey then return end
    lastKey = key

    for _, row in ipairs(rows) do row:Hide(); row.weapon = nil end
    if #show == 0 then panel:Hide(); bar:SetSize(1, 1); return end

    local width = 0
    for idx, w in ipairs(show) do
        local row = getRow(idx)
        row.weapon = w
        row.icon:SetTexture(w.icon)
        -- Marca: roja sin veneno, amarilla si solo falta la piedra, morada
        -- si es la sugerencia de venenos PvP.
        if w.mode == "pvp" then
            row.mark:SetVertexColor(0.7, 0.3, 1)
        elseif w.state.poison then
            row.mark:SetVertexColor(1, 0.85, 0.1)
        else
            row.mark:SetVertexColor(1, 0.15, 0.15)
        end
        row.mark:SetShown(w.mode == "pvp" or not testMode or not w.state.poison)
        row.tag:SetText(w.mode == "pvp" and "PvP" or "")
        local x = ICON + 10
        for j, e in ipairs(w.entries) do
            local b = getButton(row, j)
            b.itemID, b.grey = e.id, e.grey
            b.low = not e.grey and e.count <= cdb.lowThreshold
            b.icon:SetTexture(itemIcon(e.id))
            b.icon:SetDesaturated(e.grey and true or false)
            b.icon:SetAlpha(e.grey and 0.55 or 1)
            b.count:SetText(e.grey and "" or e.count)
            setLow(b, b.low)
            if e.grey then
                b:SetAttribute("item", nil)
                b:SetAttribute("target-bag", nil)
                b:SetAttribute("target-slot", nil)
                if IsPlayerSpell(POISONS_SKILL) then
                    b:SetAttribute("type1", "spell")
                    b:SetAttribute("spell", poisonsSkillName())
                else
                    b:SetAttribute("type1", nil)
                end
            else
                b:SetAttribute("type1", "item")
                b:SetAttribute("item", "item:" .. e.id)
                b:SetAttribute("target-bag", w.bag)
                b:SetAttribute("target-slot", w.slot)
            end
            b:ClearAllPoints()
            b:SetPoint("LEFT", row, "LEFT", x, 0)
            b:Show()
            x = x + BUTTON + GAP
        end
        for j = #w.entries + 1, #row.buttons do row.buttons[j]:Hide() end
        width = math.max(width, x - GAP)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", panel, "TOPLEFT", PAD + 2, -PAD - 2 - (idx - 1) * (ICON + ROW_GAP))
        row:SetWidth(x)
        row:Show()
    end
    bar:SetSize(width + 2 * PAD + 4, #show * ICON + (#show - 1) * ROW_GAP + 2 * PAD + 4)
    panel:Show()
end

local function refresh()
    lastKey = nil
    layout()
end


-- Modo prueba (/sbud test): la barra se muestra aunque las armas tengan veneno.
local function toggleTestMode()
    testMode = not testMode
    say(testMode and Lchat["test mode on."] or Lchat["test mode off."])
    refresh()
end

-- Para los demás archivos del módulo.
P.placeBar = placeBar
P.layout = layout
P.refresh = refresh
P.toggleTestMode = toggleTestMode

-- Para las pruebas fuera del juego.
P.barRows = rows

end) -- ns.Load
