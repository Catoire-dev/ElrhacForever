-- ElrhacForever - Options : onglet "Interface"
-- Les réglages sont stockés dans EF.db.interface
-- Pour l'instant : activation de la barre d'XP (case en doublon avec celle de
-- l'onglet "Barre d'XP", Options/BarreXP.lua, qui contient tous ses réglages).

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

    local function Refresh()
        xpBar:SetChecked(s.enabled)
    end
    frame:HookScript("OnShow", Refresh)
    Refresh()
end)
