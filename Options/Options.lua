-- ElrhacForever - Options
-- Enregistre la catégorie principale et ses sous-onglets dans
-- Options -> AddOns du jeu.
-- Chaque fichier Options\*.lua déclare son sous-onglet via EF:RegisterOptionsPage().

local ADDON_NAME, EF = ...

EF.optionsPages = {}
EF.optionsPagesByKey = {}   -- key -> { frame, category } une fois enregistré

-- Déclare un sous-onglet. `build(frame)` est appelé une seule fois,
-- à la première ouverture du panneau, pour créer son contenu.
function EF:RegisterOptionsPage(key, title, build)
    table.insert(self.optionsPages, { key = key, title = title, build = build })
end

-- Crée un panneau vide avec titre + sous-titre
local function CreatePanel(title, subtitle)
    local frame = CreateFrame("Frame")
    frame:Hide()

    local header = frame:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    header:SetPoint("TOPLEFT", 16, -16)
    header:SetText(title)
    frame.header = header

    if subtitle then
        local sub = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        sub:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -8)
        sub:SetPoint("RIGHT", -16, 0)
        sub:SetJustifyH("LEFT")
        sub:SetText(subtitle)
        frame.subtitle = sub
    end

    return frame
end

-- Construit le contenu d'un panneau à sa première ouverture
local function LazyBuild(frame, build)
    if not build then return end
    frame:SetScript("OnShow", function(self)
        self:SetScript("OnShow", nil)
        build(self)
    end)
end

function EF:InitOptions()
    local mainTitle = "Elrhac Forever"
    local main = CreatePanel(mainTitle,
        "Version " .. (self.version or "?") .. "  -  /ef ou /elrhac pour ouvrir ce panneau.")

    if Settings and Settings.RegisterCanvasLayoutCategory then
        -- API moderne (Dragonflight et plus)
        local category = Settings.RegisterCanvasLayoutCategory(main, mainTitle)
        for _, page in ipairs(self.optionsPages) do
            local frame = CreatePanel(page.title)
            LazyBuild(frame, page.build)
            local sub = Settings.RegisterCanvasLayoutSubcategory(category, frame, page.title)
            self.optionsPagesByKey[page.key] = { frame = frame, category = sub }
        end
        Settings.RegisterAddOnCategory(category)
        self.settingsCategory = category
    else
        -- Ancienne API (InterfaceOptions)
        main.name = mainTitle
        InterfaceOptions_AddCategory(main)
        for _, page in ipairs(self.optionsPages) do
            local frame = CreatePanel(page.title)
            frame.name = page.title
            frame.parent = mainTitle
            LazyBuild(frame, page.build)
            InterfaceOptions_AddCategory(frame)
            self.optionsPagesByKey[page.key] = { frame = frame }
        end
    end

    self.optionsPanel = main
    self:BuildMainPanel(main)
end

-- Disposition de la grille de boutons de l'onglet principal
local NAV_BUTTON_WIDTH   = 160
local NAV_BUTTON_HEIGHT  = 24
local NAV_BUTTON_SPACING = 8
local NAV_COLUMNS        = 3

-- Contenu de l'onglet principal : un bouton par sous-onglet, créé
-- automatiquement dans l'ordre d'enregistrement (donc l'ordre de Load.xml).
function EF:BuildMainPanel(main)
    local anchor = main.subtitle or main.header
    main.navButtons = {}

    for i, page in ipairs(self.optionsPages) do
        local btn = CreateFrame("Button", nil, main, "UIPanelButtonTemplate")
        btn:SetSize(NAV_BUTTON_WIDTH, NAV_BUTTON_HEIGHT)

        local col = (i - 1) % NAV_COLUMNS
        local row = math.floor((i - 1) / NAV_COLUMNS)
        btn:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT",
            col * (NAV_BUTTON_WIDTH + NAV_BUTTON_SPACING),
            -16 - row * (NAV_BUTTON_HEIGHT + NAV_BUTTON_SPACING))

        btn:SetText(page.title)
        local key = page.key
        btn:SetScript("OnClick", function()
            EF:OpenOptions(key)
        end)

        main.navButtons[key] = btn
    end

    -- Mode déplacement (Deplacement.lua) : commun à tout l'addon
    local rowsUsed = math.ceil(#self.optionsPages / NAV_COLUMNS)
    local moveTitle = main:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    moveTitle:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0,
        -16 - rowsUsed * (NAV_BUTTON_HEIGHT + NAV_BUTTON_SPACING) - 16)
    moveTitle:SetText("Position des éléments")

    local moveBtn = CreateFrame("Button", nil, main, "UIPanelButtonTemplate")
    moveBtn:SetSize(NAV_BUTTON_WIDTH, NAV_BUTTON_HEIGHT)
    moveBtn:SetPoint("TOPLEFT", moveTitle, "BOTTOMLEFT", 0, -8)
    moveBtn:SetText("Mode déplacement")
    moveBtn:SetScript("OnClick", function() EF.Deplacement:SetActive(true) end)

    local moveHelp = main:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    moveHelp:SetPoint("LEFT", moveBtn, "RIGHT", 10, 0)
    moveHelp:SetText("Aussi : /ef deplacer")

    local follow = CreateFrame("CheckButton", nil, main, "UICheckButtonTemplate")
    follow:SetSize(24, 24)
    follow:SetPoint("TOPLEFT", moveBtn, "BOTTOMLEFT", -2, -6)
    follow.label = follow:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    follow.label:SetPoint("LEFT", follow, "RIGHT", 2, 0)
    follow.label:SetText("Activer aussi avec le mode édition du jeu")
    follow:SetScript("OnClick", function(cb)
        EF.db.deplacement.suivreEditMode = cb:GetChecked() and true or false
    end)
    main:HookScript("OnShow", function() follow:SetChecked(EF.db.deplacement.suivreEditMode) end)
    follow:SetChecked(EF.db.deplacement.suivreEditMode)
end

-- Ouvre les options sur l'onglet principal, ou sur le sous-onglet `key` si fourni.
function EF:OpenOptions(key)
    local page = key and self.optionsPagesByKey[key]
    if page then
        if page.category then
            -- API moderne : si le panneau est déjà ouvert, on sélectionne
            -- simplement le sous-onglet, sinon on l'ouvre dessus.
            if SettingsPanel and SettingsPanel:IsShown() and SettingsPanel.SelectCategory then
                SettingsPanel:SelectCategory(page.category)
            else
                Settings.OpenToCategory(page.category:GetID())
            end
        elseif InterfaceOptionsFrame_OpenToCategory then
            InterfaceOptionsFrame_OpenToCategory(page.frame)
            InterfaceOptionsFrame_OpenToCategory(page.frame)
        end
        return
    end

    if self.settingsCategory and Settings and Settings.OpenToCategory then
        Settings.OpenToCategory(self.settingsCategory:GetID())
    elseif InterfaceOptionsFrame_OpenToCategory and self.optionsPanel then
        -- Appel doublé : contournement d'un bug connu de l'ancienne API
        InterfaceOptionsFrame_OpenToCategory(self.optionsPanel)
        InterfaceOptionsFrame_OpenToCategory(self.optionsPanel)
    end
end
