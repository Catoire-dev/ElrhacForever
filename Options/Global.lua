-- ElrhacForever - Options : onglet "Global"
-- Les réglages sont stockés dans EF.db.global

local ADDON_NAME, EF = ...

local function CreateCheck(parent, label, tooltip, get, set)
    local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    cb:SetSize(24, 24)
    cb.label = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    cb.label:SetPoint("LEFT", cb, "RIGHT", 2, 0)
    cb.label:SetText(label)
    cb:SetScript("OnClick", function(self) set(self:GetChecked() and true or false) end)
    if tooltip then
        cb:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(label)
            GameTooltip:AddLine(tooltip, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        cb:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    cb.Refresh = function(self) self:SetChecked(get()) end
    return cb
end

EF:RegisterOptionsPage("global", "Global", function(frame)
    local db = EF.db.global
    local checks = {}

    -- Section : marchands
    local title = frame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    title:SetPoint("TOPLEFT", frame.header, "BOTTOMLEFT", 0, -16)
    title:SetText("Marchands")

    local sell = CreateCheck(frame, "Vendre automatiquement la camelote",
        "À l'ouverture d'un marchand, vend tous les objets de qualité médiocre (gris) "
            .. "de tes sacs. Les objets marqués « à vendre » le sont même si cette case est décochée. "
            .. "Le total est affiché dans le chat.",
        function() return db.marchand.vendreCamelote end,
        function(v) db.marchand.vendreCamelote = v end)
    sell:SetPoint("TOPLEFT", title, "BOTTOMLEFT", -2, -6)
    table.insert(checks, sell)

    local repair = CreateCheck(frame, "Réparer automatiquement l'équipement",
        "À l'ouverture d'un marchand qui sait réparer, répare tout l'équipement. "
            .. "Si l'argent manque, nouvel essai après la vente de la camelote.",
        function() return db.marchand.reparer end,
        function(v) db.marchand.reparer = v end)
    repair:SetPoint("TOPLEFT", sell, "BOTTOMLEFT", 0, -2)
    table.insert(checks, repair)

    -- Raccourci de marquage : reproduit le widget « Keybinding » d'AceGUI
    -- (options de GatherMate2 & co) : clic = attente d'une touche, la touche
    -- (avec Alt/Ctrl/Maj) est liée, ÉCHAP efface, nouveau clic = annuler.
    -- Différence voulue : Alt/Ctrl/Maj + clic gauche/droit est lié aussi.
    local bindLabel = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    bindLabel:SetPoint("TOPLEFT", repair, "BOTTOMLEFT", 2, -12)
    bindLabel:SetText("Marquer l'objet survolé « à vendre au prochain marchand »")

    local bindBtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    bindBtn:SetSize(200, 24)
    bindBtn:SetPoint("TOPLEFT", bindLabel, "BOTTOMLEFT", 0, -6)
    bindBtn:RegisterForClicks("AnyDown")
    bindBtn:EnableKeyboard(false)
    bindBtn:EnableMouseWheel(false)

    local bindWarn = frame:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    bindWarn:SetPoint("LEFT", bindBtn, "RIGHT", 10, 0)
    bindWarn:SetJustifyH("LEFT")
    bindWarn:SetTextColor(1, 0.5, 0.25)

    -- Message pendant l'attente (comme AceGUI : cadre au-dessus du bouton)
    local msgFrame = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    msgFrame:SetHeight(30)
    msgFrame:SetBackdrop({
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 16,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    msgFrame:SetBackdropColor(0, 0, 0)
    msgFrame:SetFrameStrata("FULLSCREEN_DIALOG")
    msgFrame:SetFrameLevel(1000)
    msgFrame:SetToplevel(true)
    local msg = msgFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    msg:SetPoint("TOPLEFT", 5, -5)
    msg:SetText("Appuie sur une touche (ou Alt/Ctrl/Maj + clic) pour lier, ÉCHAP pour effacer "
        .. "le raccourci ou clique à nouveau sur le bouton pour annuler.")
    msgFrame:SetWidth(msg:GetStringWidth() + 10)
    msgFrame:SetPoint("BOTTOM", bindBtn, "TOP")
    msgFrame:Hide()

    local function RefreshBind()
        local bind = EF.Marchand:GetBind()
        if bind == "" then
            bindBtn:SetText(NOT_BOUND or "Non assigné")
            bindBtn:SetNormalFontObject("GameFontNormal")
        else
            bindBtn:SetText(bind)
            bindBtn:SetNormalFontObject("GameFontHighlight")
        end
        -- Le raccourci ne remplace pas l'action normale de la touche / du clic : prévenir
        local warn = ""
        local bagnon = _G.Bagnon
        if bind == "ALT-BUTTON1" and type(bagnon) == "table" and bagnon.sets and bagnon.sets.flashFind then
            warn = "Bagnon : Alt + clic gauche fait aussi clignoter\nles objets identiques (option Bagnon « Activer Résultat Éclair »)."
        elseif bind == "SHIFT-BUTTON1" then
            warn = "Sert aussi à lier un objet dans le chat\net à diviser une pile."
        elseif bind ~= "" and not bind:find("BUTTON%d$") then
            local action = GetBindingAction(bind)
            if action and action ~= "" then
                warn = "Garde aussi son action du jeu :\n" .. (GetBindingText(action, "BINDING_NAME_") or action)
            end
        end
        bindWarn:SetText(warn)
    end

    local function StopWaiting()
        bindBtn:EnableKeyboard(false)
        bindBtn:EnableMouseWheel(false)
        msgFrame:Hide()
        bindBtn:UnlockHighlight()
        EF.Marchand.capturing = nil
    end

    local function SetBind(key)
        StopWaiting()
        db.marchand.raccourci = key
        RefreshBind()
    end

    local function OnKey(_, key)
        if not EF.Marchand.capturing then return end
        if key == "ESCAPE" then
            SetBind("")
        elseif not EF.Marchand.MODIFIER_KEYS[key] then
            SetBind(EF.Marchand.WithModifiers(key))
        end
    end

    bindBtn:SetScript("OnClick", function(_, button)
        if button ~= "LeftButton" and button ~= "RightButton" then return end
        if EF.Marchand.capturing then
            -- Clic avec Alt/Ctrl/Maj = raccourci ; clic seul = annuler (comme AceGUI)
            if IsAltKeyDown() or IsControlKeyDown() or IsShiftKeyDown() then
                SetBind(EF.Marchand.WithModifiers(EF.Marchand.MOUSE_KEYS[button]))
            else
                StopWaiting()
            end
        else
            bindBtn:EnableKeyboard(true)
            bindBtn:EnableMouseWheel(true)
            msgFrame:Show()
            bindBtn:LockHighlight()
            EF.Marchand.capturing = true
        end
    end)
    bindBtn:SetScript("OnKeyDown", OnKey)
    bindBtn:SetScript("OnMouseDown", function(self, button)
        if button == "LeftButton" or button == "RightButton" then return end
        OnKey(self, EF.Marchand.MOUSE_KEYS[button] or button)
    end)
    bindBtn:SetScript("OnMouseWheel", function(self, delta)
        OnKey(self, delta >= 0 and "MOUSEWHEELUP" or "MOUSEWHEELDOWN")
    end)
    bindBtn:SetScript("OnHide", StopWaiting)
    bindBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Marquer l'objet survolé « à vendre au prochain marchand »")
        GameTooltip:AddLine("Avec la souris sur un objet de tes sacs, ce raccourci le marque ou le "
            .. "démarque. Au prochain marchand, tous les exemplaires de cet objet sont vendus, puis la "
            .. "marque est retirée. Marques propres à chaque personnage ; visibles dans l'infobulle.",
            1, 1, 1, true)
        GameTooltip:Show()
    end)
    bindBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

    -- Objets actuellement marqués (personnage connecté)
    local countText = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    countText:SetPoint("TOPLEFT", bindBtn, "BOTTOMLEFT", 0, -14)

    local clearBtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    clearBtn:SetSize(140, 22)
    clearBtn:SetPoint("LEFT", countText, "RIGHT", 10, 0)
    clearBtn:SetText("Tout démarquer")
    clearBtn:SetScript("OnClick", function()
        EF.Marchand:ClearMarks()
        EF:RefreshGlobalOptions()
    end)

    -- Section : dialogue des PNJ
    local dlgTitle = frame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    dlgTitle:SetPoint("TOPLEFT", countText, "BOTTOMLEFT", 0, -24)
    dlgTitle:SetText("Dialogue des PNJ")

    local single = CreateCheck(frame, "Prendre automatiquement le choix unique",
        "En parlant à un PNJ qui ne propose qu'un seul choix (boutique, entraîneur, option de "
            .. "dialogue, quête à prendre...), ce choix est fait directement. Les quêtes en cours pas "
            .. "encore accomplies (point d'interrogation gris) ne comptent pas comme un choix. "
            .. "Maj enfoncée en parlant au PNJ : rien d'automatique.",
        function() return db.dialogue.choixUnique end,
        function(v) db.dialogue.choixUnique = v end)
    single:SetPoint("TOPLEFT", dlgTitle, "BOTTOMLEFT", -2, -6)
    table.insert(checks, single)

    local turnIn = CreateCheck(frame, "Rendre en priorité les quêtes accomplies",
        "En parlant à un PNJ à qui une quête accomplie peut être rendue (point d'interrogation "
            .. "jaune), elle est choisie directement, même s'il propose d'autres choix. "
            .. "Maj enfoncée en parlant au PNJ : rien d'automatique.",
        function() return db.dialogue.rendreQuetes end,
        function(v) db.dialogue.rendreQuetes = v end)
    turnIn:SetPoint("TOPLEFT", single, "BOTTOMLEFT", 0, -2)
    table.insert(checks, turnIn)

    -- Section : butin
    local lootTitle = frame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    lootTitle:SetPoint("TOPLEFT", turnIn, "BOTTOMLEFT", 2, -16)
    lootTitle:SetText("Butin")

    local fastLoot = CreateCheck(frame, "Butin rapide",
        "Quand le butin automatique est actif (option du jeu, ou touche de butin automatique "
            .. "enfoncée), tout le butin est ramassé d'un coup dès l'ouverture, au lieu d'être pris "
            .. "objet par objet. N'a aucun effet sur le butin ouvert sans butin automatique.",
        function() return db.butin.rapide end,
        function(v) db.butin.rapide = v end)
    fastLoot:SetPoint("TOPLEFT", lootTitle, "BOTTOMLEFT", -2, -6)
    table.insert(checks, fastLoot)

    local feedCheck = CreateCheck(frame, "Afficher les objets ramassés",
        "Une ligne par objet ramassé (icône, nom, quantité, nombre possédé, valeur marchande), "
            .. "qui disparaît après quelques secondes. Survoler une ligne affiche l'infobulle de l'objet.",
        function() return db.butin.flux end,
        function(v)
            db.butin.flux = v
            EF.FluxButin:Apply()
            EF:RefreshGlobalOptions()
        end)
    feedCheck:SetPoint("TOPLEFT", fastLoot, "BOTTOMLEFT", 0, -2)
    table.insert(checks, feedCheck)

    local feedMoney = CreateCheck(frame, "Afficher aussi l'argent ramassé", nil,
        function() return db.butin.fluxArgent end,
        function(v) db.butin.fluxArgent = v end)
    feedMoney:SetPoint("TOPLEFT", feedCheck, "BOTTOMLEFT", 20, -2)
    table.insert(checks, feedMoney)

    local feedJunk = CreateCheck(frame, "Afficher aussi la camelote (objets gris)", nil,
        function() return db.butin.fluxCamelote end,
        function(v) db.butin.fluxCamelote = v end)
    feedJunk:SetPoint("TOPLEFT", feedMoney, "BOTTOMLEFT", 0, -2)
    table.insert(checks, feedJunk)

    -- Position : mode déplacement commun à tout l'addon
    local moveBtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    moveBtn:SetSize(160, 22)
    moveBtn:SetPoint("TOPLEFT", feedJunk, "BOTTOMLEFT", 2, -6)
    moveBtn:SetText("Mode déplacement")
    moveBtn:SetScript("OnClick", function() EF.Deplacement:SetActive(true) end)

    -- Section : courrier
    local mailTitle = frame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    mailTitle:SetPoint("TOPLEFT", moveBtn, "BOTTOMLEFT", 0, -16)
    mailTitle:SetText("Courrier")

    local rerolls = CreateCheck(frame, "Bouton « Rerolls » sur la boîte aux lettres",
        "À côté de l'onglet Envoyer de la boîte aux lettres : liste de tes autres personnages "
            .. "de ce royaume et de cette faction (niveau et or). Cliquer sur un nom remplit le "
            .. "destinataire. Un personnage apparaît après sa première connexion avec l'addon ; "
            .. "ceux d'un autre compte s'ajoutent à la main depuis la liste.",
        function() return db.courrier.rerolls end,
        function(v)
            db.courrier.rerolls = v
            EF.Courrier:Apply()
        end)
    rerolls:SetPoint("TOPLEFT", mailTitle, "BOTTOMLEFT", -2, -6)
    table.insert(checks, rerolls)

    -- Section : macros
    local macroTitle = frame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    macroTitle:SetPoint("TOPLEFT", rerolls, "BOTTOMLEFT", 2, -16)
    macroTitle:SetText("Macros")

    local iconSearch = CreateCheck(frame, "Recherche dans le choix d'icône",
        "Ajoute un panneau à droite de la fenêtre de choix d'icône d'une macro et de celle "
            .. "du gestionnaire d'équipement (ensembles d'objets). On peut y "
            .. "chercher par nom de sort, par couleur (rouge, bleu, doré...) ou par forme / objet "
            .. "(crâne, croix, épée, flamme...), en français ou en anglais, et filtrer par classe "
            .. "ou par couleur. Il montre aussi les mots-clés de l'icône choisie et permet d'en ajouter.",
        function() return db.icones.recherche end,
        function(v)
            db.icones.recherche = v
            EF.Icones:Apply()
        end)
    iconSearch:SetPoint("TOPLEFT", macroTitle, "BOTTOMLEFT", -2, -6)
    table.insert(checks, iconSearch)

    local function RefreshMarks()
        local n = EF.Marchand:CountMarks()
        countText:SetText(("Objets marqués (ce personnage) : %d"):format(n))
        clearBtn:SetEnabled(n > 0)
    end

    local function Refresh()
        for _, cb in ipairs(checks) do cb:Refresh() end
        RefreshBind()
        RefreshMarks()
        local on = db.butin.flux and true or false
        feedMoney:SetEnabled(on)
        feedJunk:SetEnabled(on)
        moveBtn:SetEnabled(on)
    end

    function EF:RefreshGlobalOptions()
        if frame:IsVisible() then Refresh() end
    end

    frame:HookScript("OnShow", Refresh)
    Refresh()
end)
