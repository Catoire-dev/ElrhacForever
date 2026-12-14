-- ElrhacForever - Options : onglet "Interface"
-- Les réglages sont stockés dans EF.db.interface
-- Activation de la barre d'XP (case en doublon avec celle de l'onglet
-- "Barre d'XP", Options/BarreXP.lua, qui contient tous ses réglages) et bouton
-- du menu du jeu (Interface/MenuJeu.lua).

local ADDON_NAME, EF = ...

EF:RegisterOptionsPage("interface", "Interface", function(frame)
    local s = EF.BarreXP.Settings()

    local xpBar = CreateFrame("CheckButton", nil, frame, "UICheckButtonTemplate")
    xpBar:SetSize(24, 24)
    xpBar:SetPoint("TOPLEFT", frame.header, "BOTTOMLEFT", -2, -16)
    xpBar.label = xpBar:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    xpBar.label:SetPoint("LEFT", xpBar, "RIGHT", 2, 0)
    xpBar.label:SetText("Afficher la barre d'expérience")
    xpBar:SetScript("OnClick", function(self)
        s.enabled = self:GetChecked() and true or false
        EF.BarreXP:Apply()
    end)
    xpBar:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Afficher la barre d'expérience")
        GameTooltip:AddLine("Barre d'expérience reprise de NaowhForever, à la place de celle de Blizzard. "
            .. "Tous ses réglages sont dans l'onglet « Barre d'XP ».", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    xpBar:SetScript("OnLeave", function() GameTooltip:Hide() end)

    local settingsBtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    settingsBtn:SetSize(160, 22)
    settingsBtn:SetPoint("LEFT", xpBar.label, "RIGHT", 12, 0)
    settingsBtn:SetText("Réglages de la barre")
    settingsBtn:SetScript("OnClick", function() EF:OpenOptions("barreXP") end)

    local menu = CreateFrame("CheckButton", nil, frame, "UICheckButtonTemplate")
    menu:SetSize(24, 24)
    menu:SetPoint("TOPLEFT", xpBar, "BOTTOMLEFT", 0, -8)
    menu.label = menu:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    menu.label:SetPoint("LEFT", menu, "RIGHT", 2, 0)
    menu.label:SetText("Bouton « Elrhac Forever » dans le menu du jeu")
    menu:SetScript("OnClick", function(self)
        EF.db.interface.menuJeu = self:GetChecked() and true or false
        EF.MenuJeu:Apply()
    end)
    menu:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Bouton dans le menu du jeu")
        GameTooltip:AddLine("Remplace le bouton « Boutique » du menu du jeu (Échap) par un raccourci "
            .. "vers les options de l'addon. Pris en compte à la prochaine ouverture du menu.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    menu:SetScript("OnLeave", function() GameTooltip:Hide() end)

    local function Refresh()
        xpBar:SetChecked(s.enabled)
        menu:SetChecked(EF.db.interface.menuJeu ~= false)
    end
    frame:HookScript("OnShow", Refresh)
    Refresh()
end)
