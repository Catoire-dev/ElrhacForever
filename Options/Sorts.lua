-- ElrhacForever - Options : onglet "Sorts et compétences"
-- Les réglages sont stockés dans EF.db.sorts
-- Buffs traqués (Sorts/Buffs.lua) : activation + bouton vers la fenêtre de
-- configuration (Sorts/BuffsConfig.lua).

local ADDON_NAME, EF = ...

EF:RegisterOptionsPage("sorts", "Sorts et compétences", function(frame)
    local title = frame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    title:SetPoint("TOPLEFT", frame.header, "BOTTOMLEFT", 0, -16)
    title:SetText("Buffs")

    local track = CreateFrame("CheckButton", nil, frame, "UICheckButtonTemplate")
    track:SetSize(24, 24)
    track:SetPoint("TOPLEFT", title, "BOTTOMLEFT", -2, -6)
    track.label = track:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    track.label:SetPoint("LEFT", track, "RIGHT", 2, 0)
    track.label:SetText("Traquer les buffs de classe")
    track:SetScript("OnClick", function(self)
        EF.db.sorts.buffs.enabled = self:GetChecked() and true or false
        EF.Buffs:RequestUpdate()
    end)
    track:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Traquer les buffs de classe")
        GameTooltip:AddLine("Affiche une icône quand un buff traqué que ton personnage sait lancer "
            .. "(Marque du fauve, Armure de givre…) est absent (bord rouge, icône qui grandit et rétrécit en boucle) ou expire dans moins "
            .. "d'une minute (temps restant). Rien quand le personnage est mort, en taxi ou en véhicule. "
            .. "Position : mode déplacement.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    track:SetScript("OnLeave", function() GameTooltip:Hide() end)

    local configBtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    configBtn:SetSize(200, 22)
    configBtn:SetPoint("LEFT", track.label, "RIGHT", 12, 0)
    configBtn:SetText("Configurer les buffs traqués")
    configBtn:SetScript("OnClick", function() EF.BuffsConfig:Open() end)

    local moveBtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    moveBtn:SetSize(160, 22)
    moveBtn:SetPoint("TOPLEFT", track, "BOTTOMLEFT", 2, -8)
    moveBtn:SetText("Mode déplacement")
    moveBtn:SetScript("OnClick", function() EF.Deplacement:SetActive(true) end)

    local help = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    help:SetPoint("LEFT", moveBtn, "RIGHT", 10, 0)
    help:SetText("Aussi : /ef buffs (configuration), /ef debug buffs (diagnostic)")

    -- Durée de l'oubli (clic droit sur une icône)
    local ignLabel = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    ignLabel:SetPoint("TOPLEFT", moveBtn, "BOTTOMLEFT", 0, -14)
    ignLabel:SetText("Clic droit sur une icône : ignorer le buff pendant")

    local ignBox = CreateFrame("EditBox", nil, frame, "InputBoxTemplate")
    ignBox:SetSize(50, 20)
    ignBox:SetPoint("LEFT", ignLabel, "RIGHT", 10, 0)
    ignBox:SetAutoFocus(false)
    ignBox:SetNumeric(true)
    ignBox:SetMaxLetters(4)
    ignBox:SetJustifyH("CENTER")

    local ignUnit = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    ignUnit:SetPoint("LEFT", ignBox, "RIGHT", 6, 0)

    local function ShowIgnore()
        local m = EF.Buffs.IgnoreMinutes()
        ignBox:SetText(tostring(m))
        ignUnit:SetText("minutes" .. (m >= 60 and ("  |cff999999(" .. EF.Buffs.FormatMinutes(m) .. ")|r") or ""))
    end
    local function SaveIgnore(self)
        local m = tonumber(self:GetText())
        if m then
            EF.db.sorts.buffs.dureeIgnore = math.max(EF.Buffs.IGNORE_MIN, math.min(EF.Buffs.IGNORE_MAX, m))
        end
        ShowIgnore()
    end
    ignBox:SetScript("OnEnterPressed", function(self) SaveIgnore(self) self:ClearFocus() end)
    ignBox:SetScript("OnEditFocusLost", SaveIgnore)
    ignBox:SetScript("OnEscapePressed", function(self) ShowIgnore() self:ClearFocus() end)
    ignBox:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Durée de l'oubli")
        GameTooltip:AddLine(string.format("En minutes, de %d à %d. Un buff ignoré revient plus tôt "
            .. "si tu le lances (le rappel reprend alors normalement). Les buffs déjà ignorés "
            .. "gardent leur durée.", EF.Buffs.IGNORE_MIN, EF.Buffs.IGNORE_MAX), 1, 1, 1, true)
        GameTooltip:Show()
    end)
    ignBox:SetScript("OnLeave", function() GameTooltip:Hide() end)

    local function Refresh()
        track:SetChecked(EF.db.sorts.buffs.enabled)
        ShowIgnore()
    end
    frame:HookScript("OnShow", Refresh)
    Refresh()
end)
