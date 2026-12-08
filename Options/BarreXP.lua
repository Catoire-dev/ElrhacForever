-- ElrhacForever - Options : onglet "Barre d'XP"
-- Réglages : EF.db.interface.barreXP (Interface/BarreXP.lua).
-- La case « Afficher la barre d'expérience » existe aussi dans l'onglet Interface.

local ADDON_NAME, EF = ...

local COL2 = 320   -- décalage de la 2e colonne

------------------------------------------------------------------------
-- Widgets
------------------------------------------------------------------------

local function Tooltip(widget, title, text)
    if not text then return end
    widget:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(title)
        GameTooltip:AddLine(text, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    widget:HookScript("OnLeave", function() GameTooltip:Hide() end)
end

local function CreateCheck(parent, label, tooltip, get, set)
    local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    cb:SetSize(24, 24)
    cb.label = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    cb.label:SetPoint("LEFT", cb, "RIGHT", 2, 0)
    cb.label:SetText(label)
    cb:SetScript("OnClick", function(self) set(self:GetChecked() and true or false) end)
    Tooltip(cb, label, tooltip)
    cb.Refresh = function(self) self:SetChecked(get()) end
    return cb
end

-- Curseur : titre au-dessus, valeur à droite
local function CreateSlider(parent, label, min, max, step, fmt, get, set)
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetSize(260, 38)
    local title = holder:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    title:SetPoint("TOPLEFT")
    title:SetText(label)

    local s = CreateFrame("Slider", nil, holder, "BackdropTemplate")
    s:SetOrientation("HORIZONTAL")
    s:SetSize(190, 17)
    s:SetPoint("TOPLEFT", 0, -18)
    s:SetBackdrop({
        bgFile = "Interface\\Buttons\\UI-SliderBar-Background",
        edgeFile = "Interface\\Buttons\\UI-SliderBar-Border",
        tile = true, tileSize = 8, edgeSize = 8,
        insets = { left = 3, right = 3, top = 6, bottom = 6 },
    })
    s:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
    s:SetMinMaxValues(min, max)
    s:SetValueStep(step)
    s:SetObeyStepOnDrag(true)

    local value = holder:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    value:SetPoint("LEFT", s, "RIGHT", 8, 0)

    s:SetScript("OnValueChanged", function(_, v, userInput)
        v = math.floor(v / step + 0.5) * step
        value:SetText(fmt(v))
        if userInput then set(v) end
    end)
    holder.Refresh = function()
        local v = get()
        s:SetValue(v)
        value:SetText(fmt(v))
    end
    return holder
end

-- Liste de choix (menu maison : pas de dépendance à l'API des menus du client)
local popup

local function ChoiceLabel(choices, value)
    for _, c in ipairs(choices) do
        if c.value == value then return c.label end
    end
    return tostring(value)
end

local function OpenPopup(owner, choices, current, onPick)
    if not popup then
        popup = CreateFrame("Frame", "ElrhacForeverChoixPopup", UIParent, "BackdropTemplate")
        popup:SetFrameStrata("FULLSCREEN_DIALOG")
        popup:SetBackdrop({
            bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            tile = true, tileSize = 16, edgeSize = 16,
            insets = { left = 4, right = 4, top = 4, bottom = 4 },
        })
        popup:SetBackdropColor(0, 0, 0, 0.95)
        popup:EnableMouse(true)
        popup:SetClampedToScreen(true)
        popup.buttons = {}
        -- Clic ailleurs = fermer
        popup:SetScript("OnEvent", function(self)
            if not self:IsMouseOver() and not (self.owner and self.owner:IsMouseOver()) then self:Hide() end
        end)
        popup:SetScript("OnShow", function(self) self:RegisterEvent("GLOBAL_MOUSE_DOWN") end)
        popup:SetScript("OnHide", function(self)
            self:UnregisterEvent("GLOBAL_MOUSE_DOWN")
            self.owner = nil
        end)
        table.insert(UISpecialFrames, "ElrhacForeverChoixPopup")
    end
    if popup:IsShown() and popup.owner == owner then
        popup:Hide()
        return
    end

    local width = owner:GetWidth()
    for i, c in ipairs(choices) do
        local btn = popup.buttons[i]
        if not btn then
            btn = CreateFrame("Button", nil, popup)
            btn:SetHeight(18)
            btn:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
            btn.text = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            btn.text:SetPoint("LEFT", 6, 0)
            btn.text:SetJustifyH("LEFT")
            popup.buttons[i] = btn
        end
        btn:SetPoint("TOPLEFT", 6, -6 - (i - 1) * 18)
        btn.text:SetText((c.value == current and "|cffffd100" or "|cffffffff") .. c.label .. "|r")
        width = math.max(width, btn.text:GetStringWidth() + 24)
        btn:SetScript("OnClick", function()
            popup:Hide()
            onPick(c.value)
        end)
        btn:Show()
    end
    for i = #choices + 1, #popup.buttons do popup.buttons[i]:Hide() end
    for i = 1, #choices do popup.buttons[i]:SetWidth(width - 12) end
    popup:SetSize(width, #choices * 18 + 12)
    popup:ClearAllPoints()
    popup:SetPoint("TOPLEFT", owner, "BOTTOMLEFT", 0, -2)
    popup.owner = owner
    popup:Show()
end

local function CreateChoice(parent, label, width, choices, tooltip, get, set)
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetSize(width, 38)
    local title = holder:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    title:SetPoint("TOPLEFT")
    title:SetText(label)

    local btn = CreateFrame("Button", nil, holder, "UIPanelButtonTemplate")
    btn:SetSize(width, 22)
    btn:SetPoint("TOPLEFT", 0, -14)
    -- choices : liste, ou fonction qui la renvoie (listes calculées à l'ouverture)
    local function List()
        return type(choices) == "function" and choices() or choices
    end
    btn:SetScript("OnClick", function(self)
        OpenPopup(self, List(), get(), set)
    end)
    btn:SetScript("OnHide", function(self)
        if popup and popup.owner == self then popup:Hide() end
    end)
    Tooltip(btn, label, tooltip)
    holder.Refresh = function()
        btn:SetText(ChoiceLabel(List(), get()))
    end
    return holder
end

-- Pastille de couleur : clic = sélecteur de couleur du jeu, clic droit = défaut
local function OpenColorPicker(c, onChange)
    local prev = { r = c.r, g = c.g, b = c.b }
    local function Changed()
        local r, g, b = ColorPickerFrame:GetColorRGB()
        onChange(r, g, b)
    end
    local function Cancel()
        onChange(prev.r, prev.g, prev.b)
    end
    if ColorPickerFrame.SetupColorPickerAndShow then
        ColorPickerFrame:SetupColorPickerAndShow({
            r = c.r, g = c.g, b = c.b, hasOpacity = false,
            swatchFunc = Changed, cancelFunc = Cancel,
        })
    else
        ColorPickerFrame.hasOpacity = false
        ColorPickerFrame.func = Changed
        ColorPickerFrame.cancelFunc = Cancel
        ColorPickerFrame.previousValues = prev
        ColorPickerFrame:SetColorRGB(c.r, c.g, c.b)
        ColorPickerFrame:Hide()
        ColorPickerFrame:Show()
    end
end

local function CreateColorSwatch(parent, label, tooltip, get, set)
    local btn = CreateFrame("Button", nil, parent)
    btn:SetSize(190, 22)
    btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    local border = btn:CreateTexture(nil, "BACKGROUND")
    border:SetSize(20, 20)
    border:SetPoint("LEFT")
    border:SetColorTexture(0.6, 0.6, 0.6, 1)
    local swatch = btn:CreateTexture(nil, "ARTWORK")
    swatch:SetPoint("TOPLEFT", border, "TOPLEFT", 2, -2)
    swatch:SetPoint("BOTTOMRIGHT", border, "BOTTOMRIGHT", -2, 2)
    local text = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    text:SetPoint("LEFT", border, "RIGHT", 6, 0)
    text:SetText(label)
    btn:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")

    btn.Refresh = function()
        local c = get()
        swatch:SetColorTexture(c.r, c.g, c.b, 1)
    end
    btn:SetScript("OnClick", function(self, button)
        if button == "RightButton" then
            set(nil)
        else
            OpenColorPicker(get(), function(r, g, b)
                set(r, g, b)
                self:Refresh()
            end)
        end
        self:Refresh()
    end)
    Tooltip(btn, label, (tooltip and tooltip .. "\n\n" or "") .. "Clic : choisir la couleur. Clic droit : couleur par défaut.")
    return btn
end

local function SectionTitle(parent, text)
    local fs = parent:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    fs:SetText(text)
    return fs
end

------------------------------------------------------------------------
-- Onglet
------------------------------------------------------------------------

EF:RegisterOptionsPage("barreXP", "Barre d'XP", function(frame)
    local X = EF.BarreXP
    local s = X.Settings()
    local widgets = {}

    local function Add(w)
        table.insert(widgets, w)
        return w
    end

    local function RefreshAll()
        for _, w in ipairs(widgets) do w:Refresh() end
    end

    -- Modifie un réglage puis applique
    local function Setter(key)
        return function(v)
            s[key] = v
            X:Apply()
        end
    end

    local function Getter(key)
        return function() return s[key] end
    end

    -- Contenu défilant (la page est plus haute que le panneau des options)
    local scroll = CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", frame.header, "BOTTOMLEFT", 0, -10)
    scroll:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -30, 10)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(640, 760)
    scroll:SetScrollChild(content)
    scroll:SetScript("OnSizeChanged", function(_, w) content:SetWidth(w) end)

    local enable = Add(CreateCheck(content, "Afficher la barre d'expérience",
        "Une barre d'expérience plus lisible (reprise de NaowhForever) : niveau, XP et pourcentage sur "
            .. "la barre, XP des quêtes accomplies (orange) et XP de repos (bleu) dessinées après le "
            .. "remplissage, textes autour (temps de jeu, session, XP/h...). Remplace la barre de Blizzard. "
            .. "Se déplace avec le mode déplacement. Ctrl + clic droit sur la barre : nouvelle session.",
        Getter("enabled"), Setter("enabled")))
    enable:SetPoint("TOPLEFT", -2, -4)

    local moveBtn = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
    moveBtn:SetSize(150, 22)
    moveBtn:SetPoint("TOPLEFT", COL2, -5)
    moveBtn:SetText("Mode déplacement")
    moveBtn:SetScript("OnClick", function() EF.Deplacement:SetActive(true) end)

    local sessionBtn = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
    sessionBtn:SetSize(150, 22)
    sessionBtn:SetPoint("LEFT", moveBtn, "RIGHT", 6, 0)
    sessionBtn:SetText("Nouvelle session")
    sessionBtn:SetScript("OnClick", function() X:ResetSession() end)
    Tooltip(sessionBtn, "Nouvelle session",
        "Remet à zéro la durée de session et l'XP gagnée (XP/h, temps avant le niveau). "
            .. "Aussi : Ctrl + clic droit sur la barre.")

    -- Colonne 1 : affichage
    local showTitle = SectionTitle(content, "Affichage")
    showTitle:SetPoint("TOPLEFT", enable, "BOTTOMLEFT", 2, -14)

    local prev = showTitle
    local function Check(key, label, tooltip, first)
        local cb = Add(CreateCheck(content, label, tooltip, Getter(key), Setter(key)))
        if first then
            cb:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", -2, -4)
        else
            cb:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, -2)
        end
        prev = cb
        return cb
    end

    Check("garderBlizzard", "Garder aussi la barre de Blizzard",
        "Laisse la barre d'expérience de Blizzard affichée en plus de celle-ci.", true)
    Check("niveauMax", "Afficher au niveau maximum",
        "Garde la barre au niveau maximum (seuls le temps de jeu, la session et l'XP du familier s'y affichent).")
    Check("cacherCombat", "Cacher en combat", "Cache la barre pendant les combats.")
    Check("quetesEnCours", "XP des quêtes en cours",
        "Ajoute l'XP des quêtes pas encore accomplies, en orange pâle après celle des quêtes accomplies.")
    Check("familier", "XP du familier (chasseur)",
        "L'expérience du familier de chasseur, en fine ligne verte en bas de la barre.")
    Check("sessionReload", "Nouvelle session à chaque /reload",
        "Coché : un /reload remet à zéro la durée de session et l'XP/h. Décoché : la session continue. "
            .. "Une nouvelle connexion démarre toujours une nouvelle session.")

    local hover = Add(CreateChoice(content, "Textes visibles seulement au survol", 220, {
            { value = "off", label = "Non (toujours visibles)" },
            { value = "around", label = "Textes autour de la barre" },
            { value = "all", label = "Tous les textes" },
        }, "Cache les textes tant que la souris n'est pas sur la barre.",
        Getter("survol"), Setter("survol")))
    hover:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 2, -8)

    -- Colonne 2 : effets
    local fxTitle = SectionTitle(content, "Effets")
    fxTitle:SetPoint("TOPLEFT", showTitle, "TOPLEFT", COL2, 0)
    prev = fxTitle
    Check("brillance", "Brillance", "Reflet en haut de la barre et lueur au bout du remplissage.", true)
    Check("graduations", "Graduations", "Fines marques en bas de la barre tous les 10 %.")
    Check("pulsation", "Pulsation à la remise d'une quête",
        "L'XP d'une quête rendue clignote sur la barre et son montant s'élève au-dessus.")
    Check("pretNiveau", "Prêt à monter de niveau",
        "Les quêtes accomplies brillent, avec une étoile sur la barre, quand les rendre suffirait à monter de niveau.")
    Check("flashNiveau", "Flash au passage de niveau", "La barre s'illumine en doré puis se vide en montant de niveau.")
    Check("detail", "Détail au survol",
        "Survoler la barre affiche l'XP restante, l'XP des quêtes et du repos, et environ combien de "
            .. "monstres il reste à tuer.")

    -- Taille
    local sizeTitle = SectionTitle(content, "Taille")
    sizeTitle:SetPoint("TOPLEFT", hover, "BOTTOMLEFT", 0, -16)

    local width = Add(CreateSlider(content, "Largeur", X.MIN_WIDTH, 1200, 10, tostring,
        Getter("largeur"), Setter("largeur")))
    width:SetPoint("TOPLEFT", sizeTitle, "BOTTOMLEFT", 0, -6)
    local height = Add(CreateSlider(content, "Hauteur", 14, 48, 1, tostring,
        Getter("hauteur"), Setter("hauteur")))
    height:SetPoint("TOPLEFT", width, "TOPLEFT", COL2, 0)
    local font = Add(CreateSlider(content, "Taille des textes autour", 8, 20, 1, tostring,
        Getter("taillePolice"), Setter("taillePolice")))
    font:SetPoint("TOPLEFT", width, "BOTTOMLEFT", 0, -8)
    local alpha = Add(CreateSlider(content, "Opacité du fond", 0, 1, 0.05,
        function(v) return ("%d %%"):format(math.floor(v * 100 + 0.5)) end,
        Getter("opaciteFond"), Setter("opaciteFond")))
    alpha:SetPoint("TOPLEFT", font, "TOPLEFT", COL2, 0)

    -- Apparence : police, contour, texture
    local CHOICE_W, CHOICE_GAP = 195, 10
    local lookTitle = SectionTitle(content, "Apparence")
    lookTitle:SetPoint("TOPLEFT", font, "BOTTOMLEFT", 0, -16)
    local fontChoice = Add(CreateChoice(content, "Police des textes", CHOICE_W,
        function() return X:FontChoices() end,
        "Police de tous les textes de la barre. Les polices d'autres addons (LibSharedMedia) "
            .. "sont proposées si l'un d'eux la fournit.",
        Getter("police"), Setter("police")))
    fontChoice:SetPoint("TOPLEFT", lookTitle, "BOTTOMLEFT", 0, -6)
    local outline = Add(CreateChoice(content, "Contour des textes", CHOICE_W, X.OUTLINES,
        "Contour noir autour des lettres, ou ombre portée.",
        Getter("contour"), Setter("contour")))
    outline:SetPoint("TOPLEFT", fontChoice, "TOPLEFT", CHOICE_W + CHOICE_GAP, 0)
    local texture = Add(CreateChoice(content, "Texture de la barre", CHOICE_W,
        function() return X:TextureChoices() end,
        "Texture du remplissage, des quêtes, du repos et du familier. Les textures d'autres addons "
            .. "(LibSharedMedia) sont proposées si l'un d'eux la fournit.",
        Getter("texture"), Setter("texture")))
    texture:SetPoint("TOPLEFT", outline, "TOPLEFT", CHOICE_W + CHOICE_GAP, 0)

    -- Couleurs (2 colonnes)
    local colorTitle = SectionTitle(content, "Couleurs")
    colorTitle:SetPoint("TOPLEFT", fontChoice, "BOTTOMLEFT", 0, -14)
    local lastColor
    for i, c in ipairs(X.COLORS) do
        local key = c.key
        local sw = Add(CreateColorSwatch(content, c.label, c.help,
            function() return X:Color(key) end,
            function(r, g, b) X:SetColor(key, r, g, b) end))
        local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
        sw:SetPoint("TOPLEFT", colorTitle, "BOTTOMLEFT", col * COL2, -6 - row * 24)
        if col == 0 then lastColor = sw end
    end
    local resetColors = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
    resetColors:SetSize(170, 22)
    resetColors:SetPoint("TOPLEFT", lastColor, "TOPLEFT", COL2, 0)
    resetColors:SetText("Couleurs par défaut")
    resetColors:SetScript("OnClick", function()
        X:ResetColors()
        RefreshAll()
    end)

    -- Textes
    local TEXT_HELP = "Un même texte ne s'affiche qu'à un seul endroit : le choisir ici le retire "
        .. "de son ancien emplacement."
    local insideTitle = SectionTitle(content, "Textes sur la barre")
    insideTitle:SetPoint("TOPLEFT", lastColor, "BOTTOMLEFT", 0, -16)
    local lastInside
    for i, spot in ipairs(X.INSIDE) do
        local key = spot.key
        local w = Add(CreateChoice(content, spot.label, CHOICE_W, X.INSIDE_CHOICES, TEXT_HELP,
            function() return s.dans[key] end,
            function(v)
                X:SetText("dans", key, v)
                RefreshAll()
            end))
        w:SetPoint("TOPLEFT", insideTitle, "BOTTOMLEFT", (i - 1) * (CHOICE_W + CHOICE_GAP), -6)
        lastInside = w
    end

    local aroundTitle = SectionTitle(content, "Textes autour de la barre")
    aroundTitle:SetPoint("TOPLEFT", lastInside, "BOTTOMLEFT", -2 * (CHOICE_W + CHOICE_GAP), -14)
    local AROUND_HELP = TEXT_HELP .. " Au niveau maximum, seuls le temps de jeu, la session et l'XP du "
        .. "familier s'affichent."
    -- Grille 3 x 3 à l'image de la barre (case du milieu = la barre)
    local GRID = { [1] = { 0, 0 }, [2] = { 1, 0 }, [3] = { 2, 0 }, [4] = { 0, 1 }, [5] = { 2, 1 },
        [6] = { 0, 2 }, [7] = { 1, 2 }, [8] = { 2, 2 } }
    local last
    for i, slot in ipairs(X.SLOTS) do
        local key = slot.key
        local w = Add(CreateChoice(content, slot.label, CHOICE_W, X.SLOT_CHOICES, AROUND_HELP,
            function() return s.autour[key] end,
            function(v)
                X:SetText("autour", key, v)
                RefreshAll()
            end))
        local col, row = GRID[i][1], GRID[i][2]
        w:SetPoint("TOPLEFT", aroundTitle, "BOTTOMLEFT", col * (CHOICE_W + CHOICE_GAP), -6 - row * 44)
        last = w
    end
    local middle = content:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    middle:SetPoint("TOPLEFT", aroundTitle, "BOTTOMLEFT", CHOICE_W + CHOICE_GAP, -6 - 44 - 18)
    middle:SetWidth(CHOICE_W)
    middle:SetText("(la barre)")

    local function Refresh()
        RefreshAll()
        local on = s.enabled and true or false
        moveBtn:SetEnabled(on)
        sessionBtn:SetEnabled(on)
        -- Hauteur du contenu défilant
        local top, bottom = content:GetTop(), last:GetBottom()
        if top and bottom then content:SetHeight(top - bottom + 20) end
    end

    enable:HookScript("OnClick", Refresh)
    frame:HookScript("OnShow", Refresh)
    Refresh()
end)
