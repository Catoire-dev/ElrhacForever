-- ElrhacForever - Courrier : bouton « Rerolls » de la boîte aux lettres
-- Repris de NaowhForever (NaowhForever_QoL/Loot/Mail.lua + Alts.lua, partie
-- « Alts » seulement) : liste des autres personnages du compte sur ce royaume
-- et cette faction ; un clic sur un nom remplit le destinataire.
-- Les personnages sont connus à leur première connexion avec l'addon.
-- Données : EF.db.global.courrier.persos["Royaume-Faction"][nom] =
--   { class, level, money } ou { autreCompte = true } (ajouté à la main).

local ADDON_NAME, EF = ...

local C = {}
EF.Courrier = C

local ROW_H = 18
local PAD = 8
local COIN_SIZE = 12

local button, popup

local function DB()
    return EF.db.global.courrier
end

-- Clé du royaume + faction (comme NaowhForever : le courrier ne passe qu'entre
-- personnages du même royaume et de la même faction)
-- Sur Forever, GetRealmName() renvoie "" : repli sur le numéro de serveur du
-- GUID du joueur ("Player-<serveur>-<id>"), comme NaowhForever (ns.RealmName)
local function RealmName()
    local name = GetRealmName()
    if name and name ~= "" then return name end
    local guid = UnitGUID("player")
    local server = type(guid) == "string" and guid:match("^Player%-(%d+)%-%x+$")
    return server and ("serveur " .. server) or nil
end

local realmKey
local function RealmKey()
    if realmKey then return realmKey end
    local realm = RealmName()
    if not realm then return nil end
    realmKey = realm .. "-" .. (UnitFactionGroup("player") or "")
    return realmKey
end

local function Realm()
    local key = RealmKey()
    if not key then return nil end
    local persos = DB().persos
    persos[key] = persos[key] or {}
    return persos[key]
end

-- Nom complet sans le royaume (sur Forever, GetUnitName(.., true) peut
-- renvoyer un nom plus long que UnitName : c'est lui qu'il faut au courrier)
local function MyName()
    local full = GetUnitName("player", true)
    return full and full:match("^[^-]+") or UnitName("player")
end

local function Coins(copper)
    copper = copper or 0
    if C_CurrencyInfo and C_CurrencyInfo.GetCoinTextureString then
        return C_CurrencyInfo.GetCoinTextureString(copper, COIN_SIZE)
    end
    return GetCoinTextureString(copper, COIN_SIZE)
end

local function ClassColored(name, class)
    local color = class and C_ClassColor and C_ClassColor.GetClassColor(class)
    return color and color:WrapTextInColorCode(name) or name
end

-- Met à jour la fiche du personnage connecté
function C:UpdateMe()
    local realm = Realm()
    if not realm then return end
    local name, first = MyName(), UnitName("player")
    local class = select(2, UnitClass("player"))
    -- Fiche enregistrée sous le prénom seul : la reprendre sous le nom complet
    if first ~= name and not realm[name] and realm[first] and realm[first].class == class then
        realm[name], realm[first] = realm[first], nil
    end
    local me = realm[name] or {}
    realm[name] = me
    me.autreCompte = nil
    me.class = class
    me.level = UnitLevel("player")
    me.money = GetMoney()
    C.lastUpdate = date("%H:%M:%S")
end

-- Autres personnages, triés par niveau décroissant puis par nom
function C:List()
    local list, mine = {}, MyName()
    for name, c in pairs(Realm() or {}) do
        if name ~= mine then
            list[#list + 1] = { name = name, class = c.class, level = c.level or 0,
                money = c.money or 0, autreCompte = c.autreCompte == true }
        end
    end
    table.sort(list, function(a, b)
        if a.level ~= b.level then return a.level > b.level end
        return a.name < b.name
    end)
    return list
end

local function MailTo(name)
    if popup then popup:Hide() end
    SendMailNameEditBox:SetText(name)
    SendMailSubjectEditBox:SetFocus()
end

-- Personnage d'un autre compte (même royaume, même faction), saisi à la main
local function AddOther(name)
    name = strtrim(name or "")
    if name == "" then return end
    local realm, lower = Realm(), name:lower()
    if not realm then return end
    for known in pairs(realm) do
        if known:lower() == lower then return MailTo(known) end
    end
    if lower ~= MyName():lower() and lower ~= UnitName("player"):lower() then
        realm[name] = { autreCompte = true }
    end
    MailTo(name)
end

local function Forget(name)
    local realm = Realm()
    if realm then realm[name] = nil end
    if popup and popup:IsShown() then C:ShowList() end
end

StaticPopupDialogs["ELRHACFOREVER_COURRIER_AJOUT"] = {
    text = "Nom de ton personnage sur un autre compte (même royaume, même faction) :",
    button1 = ACCEPT,
    button2 = CANCEL,
    hasEditBox = true,
    maxLetters = 48,
    OnShow = function(self)
        local box = self.editBox or self.EditBox
        box:SetText(SendMailNameEditBox:GetText() or "")
        box:SetFocus()
    end,
    OnAccept = function(self)
        AddOther((self.editBox or self.EditBox):GetText())
    end,
    EditBoxOnEnterPressed = function(self)
        AddOther(self:GetText())
        self:GetParent():Hide()
    end,
    EditBoxOnEscapePressed = function(self) self:GetParent():Hide() end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
}

StaticPopupDialogs["ELRHACFOREVER_COURRIER_OUBLI"] = {
    text = "Retirer %s de la liste des rerolls ?\n(Il reviendra à sa prochaine connexion.)",
    button1 = ACCEPT,
    button2 = CANCEL,
    OnAccept = function(_, name) Forget(name) end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
}

-- Fenêtre de la liste (menu maison, comme ElrhacForeverChoixPopup)
local function CreatePopup()
    popup = CreateFrame("Frame", "ElrhacForeverRerollsPopup", UIParent, "BackdropTemplate")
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
    popup.rows = {}
    popup.lines = {}
    -- Clic ailleurs = fermer
    popup:SetScript("OnEvent", function(self)
        if not self:IsMouseOver() and not (button and button:IsMouseOver()) then self:Hide() end
    end)
    popup:SetScript("OnShow", function(self) self:RegisterEvent("GLOBAL_MOUSE_DOWN") end)
    popup:SetScript("OnHide", function(self) self:UnregisterEvent("GLOBAL_MOUSE_DOWN") end)
    table.insert(UISpecialFrames, "ElrhacForeverRerollsPopup")
end

-- Ligne de texte non cliquable (titre, notes)
local function Line(i, text, r, g, b)
    local fs = popup.lines[i]
    if not fs then
        fs = popup:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        fs:SetJustifyH("LEFT")
        popup.lines[i] = fs
    end
    fs:SetText(text)
    if r then fs:SetTextColor(r, g, b) else fs:SetTextColor(1, 0.82, 0) end
    fs:Show()
    return fs
end

-- Ligne cliquable
local function Row(i)
    local btn = popup.rows[i]
    if not btn then
        btn = CreateFrame("Button", nil, popup)
        btn:SetHeight(ROW_H)
        btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        btn:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
        btn.text = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        btn.text:SetPoint("LEFT", 6, 0)
        btn.text:SetJustifyH("LEFT")
        popup.rows[i] = btn
    end
    btn:Show()
    return btn
end

function C:ShowList()
    if not popup then CreatePopup() end
    for _, b in ipairs(popup.rows) do b:Hide() end
    for _, fs in ipairs(popup.lines) do fs:Hide() end

    local list = self:List()
    local total = GetMoney()
    for _, alt in ipairs(list) do total = total + alt.money end

    local items = {}  -- { kind = "line"|"row", region, width }
    local nLines, nRows = 0, 0
    local function AddLine(text, r, g, b)
        nLines = nLines + 1
        local fs = Line(nLines, text, r, g, b)
        items[#items + 1] = { region = fs, width = fs:GetStringWidth() + 2 * PAD, h = ROW_H }
    end
    local function AddRow(text, onLeft, onRight)
        nRows = nRows + 1
        local btn = Row(nRows)
        btn.text:SetText(text)
        btn:SetScript("OnClick", function(_, mouse)
            if mouse == "RightButton" then
                if onRight then onRight() end
            else
                onLeft()
            end
        end)
        items[#items + 1] = { region = btn, button = true, width = btn.text:GetStringWidth() + 2 * PAD + 6, h = ROW_H }
    end

    AddLine("Or sur ce royaume : " .. Coins(total))
    if #list == 0 then
        AddLine("Connecte-toi une fois sur tes autres personnages :\nils apparaîtront ici.", 1, 1, 1)
    end
    for _, alt in ipairs(list) do
        local text
        if alt.autreCompte then
            text = ("%s  |cff808080autre compte|r"):format(alt.name)
        else
            text = ("%s  |cff808080%d|r  %s"):format(ClassColored(alt.name, alt.class), alt.level, Coins(alt.money))
        end
        AddRow(text, function() MailTo(alt.name) end, function()
            popup:Hide()
            StaticPopup_Show("ELRHACFOREVER_COURRIER_OUBLI", alt.name, nil, alt.name)
        end)
    end
    if #list > 0 then AddLine("Clic droit : retirer de la liste", 0.5, 0.5, 0.5) end
    AddRow("|cffffd100Ajouter un personnage (autre compte)…|r", function()
        popup:Hide()
        StaticPopup_Show("ELRHACFOREVER_COURRIER_AJOUT")
    end)

    -- Mise en page
    local width = 160
    for _, it in ipairs(items) do width = math.max(width, it.width) end
    local y = -PAD
    for _, it in ipairs(items) do
        local r = it.region
        r:ClearAllPoints()
        if it.button then
            r:SetPoint("TOPLEFT", PAD - 6, y)
            r:SetWidth(width - 2 * PAD + 12)
            y = y - ROW_H
        else
            r:SetPoint("TOPLEFT", PAD, y - 3)
            r:SetWidth(width - 2 * PAD)
            local h = math.max(ROW_H, r:GetStringHeight() + 6)
            y = y - h
        end
    end
    popup:SetSize(width, -y + PAD)
    popup:ClearAllPoints()
    popup:SetPoint("TOPLEFT", button, "TOPRIGHT", 2, 0)
    popup:Show()
end

local function Build()
    if button or not (SendMailFrame and MailFrame) then return end
    button = CreateFrame("Button", nil, SendMailFrame, "UIPanelButtonTemplate")
    button:SetSize(72, 22)
    button:SetText("Rerolls")
    button:SetPoint("TOPLEFT", MailFrame, "TOPRIGHT", 4, -30)
    button:SetScript("OnClick", function()
        if popup and popup:IsShown() then
            popup:Hide()
        else
            C:ShowList()
        end
    end)
    button:SetScript("OnHide", function()
        if popup then popup:Hide() end
    end)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Tes personnages")
        GameTooltip:AddLine("Choisis un de tes personnages de ce royaume et de cette faction pour "
            .. "remplir le destinataire. Affiche le niveau et l'or de chacun.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

function C:Apply()
    local on = DB().rerolls
    if on then Build() end
    if button then button:SetShown(on and true or false) end
    if not on and popup then popup:Hide() end
end

-- Diagnostic : /ef debug courrier
function C:Debug()
    local lines = {}
    local function Add(text) lines[#lines + 1] = text end
    Add(("GetRealmName = \"%s\", GUID = %s, faction = %s, clé = %s"):format(
        tostring(GetRealmName()), tostring(UnitGUID("player")), tostring(UnitFactionGroup("player")),
        tostring(RealmKey())))
    Add(("Nom : UnitName = %s, GetUnitName(true) = %s, retenu = %s"):format(
        tostring(UnitName("player")), tostring(GetUnitName("player", true)), tostring(MyName())))
    Add("Option « Rerolls » : " .. tostring(DB().rerolls))
    Add("Dernière mise à jour de ce personnage : " .. tostring(C.lastUpdate or "jamais"))
    Add("")
    Add("Personnages enregistrés :")
    local n = 0
    for key, realm in pairs(DB().persos) do
        for name, c in pairs(realm) do
            n = n + 1
            Add(("  [%s] %s : niveau %s, %s cuivre, classe %s%s"):format(key, name, tostring(c.level),
                tostring(c.money), tostring(c.class), c.autreCompte and " (autre compte)" or ""))
        end
    end
    if n == 0 then Add("  Aucun.") end
    EF:ShowCopyWindow("Diagnostic : rerolls (courrier)", table.concat(lines, "\n"))
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_MONEY")
events:RegisterEvent("PLAYER_LEVEL_UP")
events:RegisterEvent("MAIL_SHOW")
events:RegisterEvent("MAIL_CLOSED")
events:SetScript("OnEvent", function(_, event)
    if not EF.db then return end
    if event == "MAIL_SHOW" then
        C:Apply()
    elseif event == "MAIL_CLOSED" then
        if popup then popup:Hide() end
    elseif event == "PLAYER_LEVEL_UP" then
        -- UnitLevel n'est pas encore à jour : petit délai
        C_Timer.After(1, function() C:UpdateMe() end)
    else
        C:UpdateMe()
    end
end)
