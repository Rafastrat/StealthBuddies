------------------------------------------------------------------------
-- Stealth Buddies: ventana de configuración con pestañas.
--
-- Cada módulo añade sus pestañas con ns.AddConfigPage(texto, orden, módulo);
-- las pestañas se crean al abrir la ventana por primera vez, ordenadas por
-- "orden" (el núcleo pone "General" al final), y solo las de los módulos
-- activos para tu clase. Si una página tiene
-- page.Refresh, se llama al mostrarla.
------------------------------------------------------------------------

local ADDON, ns = ...
ns.Load(function() -- se ejecuta al cargar las SavedVariables (idioma)

local config = ns.makeWindow("StealthBuddiesConfig", 560, 500, "Stealth Buddies")
config:SetPoint("CENTER")
config:SetMovable(true)
config:EnableMouse(true)
config:RegisterForDrag("LeftButton")
config:SetScript("OnDragStart", config.StartMoving)
config:SetScript("OnDragStop", config.StopMovingOrSizing)
tinsert(UISpecialFrames, "StealthBuddiesConfig")
ns.config = config
ns.FontRoot(config)

local pages, tabs, built = {}, {}, false

local function selectTab(i)
    for k, p in ipairs(pages) do p:SetShown(k == i) end
    if PanelTemplates_SetTab then PanelTemplates_SetTab(config, i) end
    config.selected = i
    if pages[i].Refresh then pages[i].Refresh() end
end

local allPages = {}
function ns.AddConfigPage(text, order, module)
    local page = CreateFrame("Frame", nil, config)
    page:SetPoint("TOPLEFT", 12, -30)
    page:SetPoint("BOTTOMRIGHT", -12, 10)
    page:Hide()
    page.tabText, page.order, page.module = text, order or (#allPages + 1), module
    tinsert(allPages, page)
    return page
end

local function buildTabs()
    if built then return end
    built = true
    for _, page in ipairs(allPages) do
        if ns.IsActive(page.module) then tinsert(pages, page) end
    end
    table.sort(pages, function(a, b) return a.order < b.order end)
    local template = ns.hasTemplate("PanelTabButtonTemplate") and "PanelTabButtonTemplate"
        or "CharacterFrameTabButtonTemplate"
    for i, page in ipairs(pages) do
        local tab = CreateFrame("Button", "StealthBuddiesConfigTab" .. i, config, template)
        tab:SetID(i)
        tab:SetText(page.tabText)
        if PanelTemplates_TabResize then PanelTemplates_TabResize(tab, 0) end
        if i == 1 then
            tab:SetPoint("TOPLEFT", config, "BOTTOMLEFT", 12, 2)
        else
            tab:SetPoint("LEFT", tabs[i - 1], "RIGHT", template == "PanelTabButtonTemplate" and 3 or -14, 0)
        end
        tab:SetScript("OnClick", function() selectTab(i) end)
        tabs[i] = tab
    end
    PanelTemplates_SetNumTabs(config, #pages)
end

-- Texto explicativo arriba de una página.
function ns.ConfigHeader(page, text, y)
    local fs = page:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    fs:SetPoint("TOPLEFT", 4, y or -4)
    fs:SetPoint("RIGHT", -4, 0)
    fs:SetJustifyH("LEFT")
    fs:SetText(text)
    return fs
end

-- Vuelve a pintar la página abierta (si la ventana está a la vista).
function ns.RefreshConfig()
    local p = config:IsShown() and config.selected and pages[config.selected]
    if p and p.Refresh then p.Refresh() end
end

config:SetScript("OnShow", function()
    buildTabs()
    selectTab(config.selected or 1)
end)

function ns.ToggleConfig()
    config:SetShown(not config:IsShown())
end

end) -- ns.Load
