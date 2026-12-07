-- ElrhacForever - Métiers : coût / gain d'un craft
-- Fenêtre des métiers moderne (ProfessionsFrame, API C_TradeSkillUI) :
--   * à droite de chaque composant : une case (compter / ignorer ce composant
--     pour cette recette) et son prix (clic gauche : source, clic droit : prix manuel) ;
--   * sous les composants : coût, vente et gain du craft, plus une case
--     "Déduire les composants en sac".
-- Réglages dans EF.db.metiers (voir Core.lua).

local ADDON_NAME, EF = ...
local Prix = EF.Prix

local CC = {}
EF.CoutCraft = CC

local SUMMARY_WIDTH = 280
local SUMMARY_LINE_GAP = 6   -- espace entre les lignes du résumé (coût, vente, gain)

local GRAY = "|cff808080"
local RED = "|cffff4040"
local GREEN = "|cff40ff40"
local LABEL = NORMAL_FONT_COLOR_CODE or "|cffffd100"

local SOURCE_TAGS = {
    manuel = "|cff40c0ffman.|r",
    marchand = "|cff40ff40PNJ|r",
    hdv = "|cffffd100HDV|r",
}

local GetItemInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
local GetItemCount = (C_Item and C_Item.GetItemCount) or GetItemCount

local function Cfg()
    return EF.db.metiers
end

-- Formulaire de recette de la fenêtre des métiers (nil si pas encore chargée)
local function GetSchematicForm()
    return ProfessionsFrame and ProfessionsFrame.CraftingPage and ProfessionsFrame.CraftingPage.SchematicForm
end

local function BasicReagentType()
    return Enum and Enum.CraftingReagentType and Enum.CraftingReagentType.Basic
end

------------------------------------------------------------------------
-- Calcul
------------------------------------------------------------------------

function CC:Compute(form)
    local recipeInfo = form:GetRecipeInfo()
    if not (recipeInfo and recipeInfo.recipeID) then return nil end

    local recipeID = recipeInfo.recipeID
    local level = form.GetCurrentRecipeLevel and form:GetCurrentRecipeLevel()
    local schematic = C_TradeSkillUI.GetRecipeSchematic(recipeID, false, level)
    if not schematic then return nil end

    local cfg = Cfg()
    local res = { reagents = {}, byItem = {}, cost = 0, fullCost = 0, missing = false, notLearned = false }
    res.key = "r" .. recipeID
    local ignored = cfg.ignored[res.key]
    local useBags = cfg.coutCraft.useBags
    local basic = BasicReagentType()

    for _, slot in ipairs(schematic.reagentSlotSchematics or {}) do
        local isBasic = basic == nil or slot.reagentType == basic
        local itemID = slot.reagents and slot.reagents[1] and slot.reagents[1].itemID
        if isBasic and itemID then
            local r = {
                itemID = itemID,
                name = GetItemInfo(itemID) or ("objet #" .. itemID),
                count = slot.quantityRequired or 0,
                have = GetItemCount(itemID) or 0,
            }
            r.ignored = (ignored and ignored[itemID]) and true or false
            r.toBuy = useBags and math.max(0, r.count - r.have) or r.count
            r.unit, r.source = Prix.GetReagentUnitPrice(itemID)

            -- Coût si on achetait tout (hors composants ignorés), pour comparaison
            if r.unit and not r.ignored then
                r.fullTotal = r.unit * r.count
                res.fullCost = res.fullCost + r.fullTotal
            end

            if r.ignored or r.toBuy == 0 then
                r.total = 0
            elseif r.unit then
                r.total = r.unit * r.toBuy
                res.cost = res.cost + r.total
            else
                res.missing = true
                if r.source == "marchand" then res.notLearned = true end
            end
            table.insert(res.reagents, r)
            res.byItem[itemID] = r
        end
    end

    -- Objet produit (absent pour les enchantements)
    if not recipeInfo.isEnchantingRecipe then
        local out = C_TradeSkillUI.GetRecipeOutputItemData(recipeID)
        local outID = out and (out.itemID or Prix.ItemIDFromLink(out.hyperlink))
        if outID then
            local minMade = schematic.quantityMin or 1
            res.made = (minMade + (schematic.quantityMax or minMade)) / 2
            local ah = Prix.GetAHPrice(outID)
            if ah then
                res.saleGross = ah * res.made   -- prix HDV brut, avant la taxe
                res.sale = res.saleGross * Prix.AH_CUT
                res.saleSource = "hdv"
            else
                local sell = Prix.GetSellPrice(outID)
                if sell then
                    res.sale = sell * res.made
                    res.saleSource = "marchand"
                end
            end
            if res.sale then res.profit = res.sale - res.cost end
        end
    end

    return res
end

------------------------------------------------------------------------
-- Actions
------------------------------------------------------------------------

function CC:ToggleIgnore(r)
    local key = self.current and self.current.key
    if not (key and r and r.itemID) then return end
    local ignored = Cfg().ignored
    local t = ignored[key] or {}
    t[r.itemID] = (not t[r.itemID]) or nil
    ignored[key] = next(t) and t or nil
    self:Update()
end

-- Clic (gauche ou droit) sur le prix : saisir un prix marchand manuel
function CC:OnPriceClick(r)
    if not (r and r.itemID) then return end
    StaticPopup_Show("ELRHACFOREVER_PRIX_MARCHAND", r.name or ("#" .. r.itemID), nil, { itemID = r.itemID })
end

local function GetPopupEditBox(popup)
    return popup.editBox or popup.EditBox or (popup.GetEditBox and popup:GetEditBox())
end

-- Valide la saisie de la fenêtre de prix ; renvoie false si le texte est invalide
local function ApplyPopupPrice(popup, data)
    local copper = Prix.ParseMoney(GetPopupEditBox(popup):GetText())
    if copper == false then
        EF:Print("Prix invalide. Exemples : 1g20s, 35s, 50c.")
        return false
    end
    Prix.SetManualPrice(data.itemID, copper)
    return true
end

StaticPopupDialogs["ELRHACFOREVER_PRIX_MARCHAND"] = {
    text = "Prix marchand de %s (par unité)\nEx. : 1g20s, 35s, 50c - laisser vide pour effacer",
    button1 = ACCEPT,
    button2 = CANCEL,
    hasEditBox = true,
    OnShow = function(self, data)
        local eb = GetPopupEditBox(self)
        local manual = data and Cfg().vendorManual[data.itemID]
        eb:SetText(manual and Prix.FormatPlain(manual) or "")
        eb:HighlightText()
        eb:SetFocus()
    end,
    OnAccept = function(self, data)
        ApplyPopupPrice(self, data)
    end,
    EditBoxOnEnterPressed = function(self, data)
        local popup = self:GetParent()
        if ApplyPopupPrice(popup, data or popup.data) then popup:Hide() end
    end,
    EditBoxOnEscapePressed = function(self)
        self:GetParent():Hide()
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
}

------------------------------------------------------------------------
-- Infobulle d'un composant
------------------------------------------------------------------------

local FORCED_LABELS = {
    vendor = "forcée : marchand",
    ah = "forcée : HDV",
}

function CC:ShowReagentTooltip(owner, r)
    if not r then return end
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    GameTooltip:AddLine(r.name or "?")

    GameTooltip:AddDoubleLine("Requis / en sac :", r.count .. " / " .. r.have, 1, 0.82, 0, 1, 1, 1)
    GameTooltip:AddDoubleLine("À acheter :", r.ignored and "ignoré" or tostring(r.toBuy), 1, 0.82, 0, 1, 1, 1)

    if r.unit then
        local text = Prix.FormatMoney(r.unit) .. " " .. (SOURCE_TAGS[r.source] or "")
        GameTooltip:AddDoubleLine("Prix unitaire :", text, 1, 0.82, 0, 1, 1, 1)
    elseif r.source == "marchand" then
        GameTooltip:AddDoubleLine("Prix unitaire :", "prix marchand non appris", 1, 0.82, 0, 1, 0.25, 0.25)
    else
        GameTooltip:AddDoubleLine("Prix unitaire :", "aucun prix HDV", 1, 0.82, 0, 1, 0.25, 0.25)
    end

    if r.source ~= "hdv" then
        local ah = Prix.GetAHPrice(r.itemID)
        GameTooltip:AddDoubleLine("Pour comparer, HDV :", ah and Prix.FormatMoney(ah) or "inconnu",
            0.6, 0.6, 0.6, 0.8, 0.8, 0.8)
    end

    local forced = Prix.GetForcedSource(r.itemID)
    GameTooltip:AddDoubleLine("Source :", FORCED_LABELS[forced] or "automatique", 1, 0.82, 0, 1, 1, 1)

    if not r.unit and r.source == "marchand" then
        GameTooltip:AddLine("Ouvre un marchand qui vend cet objet pour apprendre son prix, "
            .. "ou clique sur le prix pour le saisir.", 1, 0.25, 0.25, true)
    end

    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("Case : compter / ignorer ce composant pour cette recette", 0.5, 0.8, 1, true)
    GameTooltip:AddLine("Bouton Auto / PNJ / HDV : choisir d'où vient le prix", 0.5, 0.8, 1, true)
    GameTooltip:AddLine("  Auto : marchand si connu, sinon HDV", 0.5, 0.8, 1, true)
    GameTooltip:AddLine("  PNJ : toujours le prix marchand", 0.5, 0.8, 1, true)
    GameTooltip:AddLine("  HDV : toujours le prix de l'hôtel des ventes", 0.5, 0.8, 1, true)
    GameTooltip:AddLine("Clic sur le prix : saisir un prix marchand", 0.5, 0.8, 1, true)
    GameTooltip:Show()
end

local function HideTooltip()
    GameTooltip:Hide()
end

------------------------------------------------------------------------
-- Cases des composants
------------------------------------------------------------------------

CC.decoratedSlots = {}   -- emplacements de composants déjà équipés de nos widgets

-- Emplacements de composants affichés, indexés par itemID
local function FindReagentSlots(form)
    local slots = {}
    local function Consider(slot)
        if type(slot) == "table" and slot.GetReagentSlotSchematic and slot:IsShown() then
            local schematic = slot:GetReagentSlotSchematic()
            local itemID = schematic and schematic.reagents and schematic.reagents[1]
                and schematic.reagents[1].itemID
            if itemID then slots[itemID] = slot end
        end
    end

    if type(form.reagentSlots) == "table" then
        for _, list in pairs(form.reagentSlots) do
            if type(list) == "table" then
                for _, slot in ipairs(list) do Consider(slot) end
            end
        end
    end
    if form.Reagents and next(slots) == nil then
        for _, child in ipairs({ form.Reagents:GetChildren() }) do Consider(child) end
    end
    return slots
end

function CC:GetSlotWidgets(slot)
    if slot.EFWidgets then return slot.EFWidgets end

    local w = {}
    local check = CreateFrame("CheckButton", nil, slot, "UICheckButtonTemplate")
    check:SetSize(20, 20)
    check:SetPoint("LEFT", slot, "RIGHT", 2, 0)
    check:SetScript("OnClick", function(b) CC:ToggleIgnore(b.reagent) end)
    check:SetScript("OnEnter", function(b) CC:ShowReagentTooltip(b, b.reagent) end)
    check:SetScript("OnLeave", HideTooltip)
    w.check = check

    -- Bouton de mode : affiche et fait tourner la source (Auto / PNJ / HDV)
    local mode = CreateFrame("Button", nil, slot, "UIPanelButtonTemplate")
    mode:SetSize(46, 18)
    mode:SetPoint("LEFT", check, "RIGHT", 2, 0)
    mode:SetNormalFontObject(GameFontHighlightSmall)
    mode:SetHighlightFontObject(GameFontHighlightSmall)
    mode:SetScript("OnClick", function(b)
        if not (b.reagent and b.reagent.itemID) then return end
        Prix.CycleForcedSource(b.reagent.itemID)
        -- Rafraîchit tout de suite pour que le bouton et l'infobulle suivent
        CC:Update()
        CC:ShowReagentTooltip(b, b.reagent)
    end)
    mode:SetScript("OnEnter", function(b) CC:ShowReagentTooltip(b, b.reagent) end)
    mode:SetScript("OnLeave", HideTooltip)
    w.mode = mode

    -- Prix : clic droit pour saisir un prix marchand
    local price = CreateFrame("Button", nil, slot)
    price:SetSize(110, 20)
    price:SetPoint("LEFT", mode, "RIGHT", 4, 0)
    price:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    price.text = price:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    price.text:SetAllPoints()
    price.text:SetJustifyH("LEFT")
    price:SetScript("OnClick", function(b) CC:OnPriceClick(b.reagent) end)
    price:SetScript("OnEnter", function(b) CC:ShowReagentTooltip(b, b.reagent) end)
    price:SetScript("OnLeave", HideTooltip)
    w.price = price

    slot.EFWidgets = w
    self.decoratedSlots[slot] = true
    return w
end

-- Texte du bouton de mode (source du prix choisie par l'utilisateur)
local MODE_LABELS = {
    auto = "Auto",
    vendor = "|cff40ff40PNJ|r",
    ah = "|cffffd100HDV|r",
}

local function ReagentPriceText(r)
    if r.ignored then return GRAY .. "ignoré|r" end
    if not r.unit then
        return RED .. (r.source == "marchand" and "prix non appris" or "aucun prix HDV") .. "|r"
    end
    -- Tout est déjà en sac : rien à acheter, on rappelle ce que ça vaut
    if r.toBuy == 0 then
        return GRAY .. "en sac (" .. Prix.FormatMoney(r.fullTotal or 0) .. ")|r"
    end
    local text = Prix.FormatMoney(r.total) .. " " .. (SOURCE_TAGS[r.source] or "")
    -- Une partie seulement est en sac : on précise la quantité achetée
    if r.toBuy < r.count then
        text = GRAY .. r.toBuy .. "x|r " .. text
    end
    return text
end

------------------------------------------------------------------------
-- Résumé sous les composants
------------------------------------------------------------------------

function CC:CreateSummary(parent)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(SUMMARY_WIDTH, 60)
    f:SetFrameLevel(math.max(parent:GetFrameLevel() + 10, 520))

    -- Une FontString par ligne : avec un texte multiligne + SetSpacing, WoW
    -- décale verticalement les icônes de pièces par rapport au texte.
    f.lines = {}

    local bags = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
    bags:SetSize(20, 20)
    bags.label = bags:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    bags.label:SetPoint("LEFT", bags, "RIGHT", 1, 0)
    bags.label:SetText("Déduire les composants en sac")
    bags:SetScript("OnClick", function(b)
        Cfg().coutCraft.useBags = b:GetChecked() and true or false
        CC:Update()
    end)
    f.bags = bags

    return f
end

-- Écrit les lignes du résumé (une FontString chacune) ; renvoie la hauteur occupée
function CC:SetSummaryLines(lines)
    local f = self.frame
    local y = 0
    for i, text in ipairs(lines) do
        local fs = f.lines[i]
        if not fs then
            fs = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            fs:SetWidth(SUMMARY_WIDTH)
            fs:SetJustifyH("LEFT")
            f.lines[i] = fs
        end
        fs:ClearAllPoints()
        fs:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -y)
        fs:SetText(text)
        fs:Show()
        y = y + fs:GetStringHeight() + SUMMARY_LINE_GAP
    end
    for i = #lines + 1, #f.lines do
        f.lines[i]:Hide()
    end
    return math.max(0, y - SUMMARY_LINE_GAP)
end

-- Sous les composants (et sous le bloc d'Auctionator s'il est affiché)
function CC:Reposition()
    local f, form = self.frame, self.form
    if not (f and form) then return end
    f:ClearAllPoints()

    local auc = AuctionatorCraftingInfoProfessionsFrame
    if auc and auc:IsShown() then
        f:SetPoint("TOPLEFT", auc, "BOTTOMLEFT", 0, -6)
        return
    end

    local reagents = form.Reagents
    if not reagents then
        f:SetPoint("BOTTOMLEFT", form, "BOTTOMLEFT", 20, 40)
        return
    end

    -- Le plus bas des blocs de composants affichés
    local lowest = reagents
    local candidates = { form.OptionalReagents }
    for _, extra in ipairs(form.extraSlotFrames or {}) do
        table.insert(candidates, extra)
    end
    for _, c in ipairs(candidates) do
        if c and c:IsShown() and c:GetBottom() and lowest:GetBottom() and c:GetBottom() < lowest:GetBottom() then
            lowest = c
        end
    end

    f:SetPoint("LEFT", reagents, "LEFT", 0, 0)
    f:SetPoint("TOP", lowest, "BOTTOM", 0, -8)
end

------------------------------------------------------------------------
-- Rafraîchissement
------------------------------------------------------------------------

function CC:HideAll()
    for slot in pairs(self.decoratedSlots) do
        slot.EFWidgets.check:Hide()
        slot.EFWidgets.mode:Hide()
        slot.EFWidgets.price:Hide()
        slot:SetAlpha(1)
    end
    if self.frame then self.frame:Hide() end
end

function CC:Update()
    if not (self.frame and self.form) then return end
    self.current = nil

    local form = self.form
    local res = Cfg().coutCraft.enabled and form:IsVisible() and self:Compute(form)
    if not res or #res.reagents == 0 then
        self:HideAll()
        return
    end
    self.current = res

    -- Composants
    for slot in pairs(self.decoratedSlots) do
        slot.EFWidgets.check:Hide()
        slot.EFWidgets.mode:Hide()
        slot.EFWidgets.price:Hide()
        slot:SetAlpha(1)
    end
    for itemID, slot in pairs(FindReagentSlots(form)) do
        local r = res.byItem[itemID]
        if r then
            local w = self:GetSlotWidgets(slot)
            w.check.reagent = r
            w.mode.reagent = r
            w.price.reagent = r
            w.check:SetChecked(not r.ignored)
            w.check:Show()
            w.mode:SetText(MODE_LABELS[Prix.GetForcedSource(r.itemID) or "auto"])
            w.mode:Show()
            w.price.text:SetText(ReagentPriceText(r))
            w.price:Show()
            slot:SetAlpha(r.ignored and 0.45 or 1)
        end
    end

    -- Résumé
    local lines = {}
    local cost = Prix.FormatMoney(res.cost)
    if res.notLearned then
        cost = cost .. " " .. RED .. "(prix marchand non appris)|r"
    elseif res.missing then
        cost = cost .. " " .. RED .. "(prix manquant)|r"
    end
    table.insert(lines, LABEL .. "Coût :|r " .. cost)
    -- Si des composants en sac ont été déduits, rappel du coût sans les sacs
    if res.fullCost > res.cost + 0.5 then
        table.insert(lines, GRAY .. "  sans tes sacs : " .. Prix.FormatMoney(res.fullCost)
            .. " (déjà en sac : " .. Prix.FormatMoney(res.fullCost - res.cost) .. ")|r")
    end

    if res.made then
        local qty = res.made ~= 1 and (" (x" .. res.made .. ")") or ""
        if res.sale then
            local label = res.saleSource == "hdv" and "Vente HDV" or "Vente marchand"
            local sale = Prix.FormatMoney(res.sale)
            if res.saleGross then
                local tax = math.floor((1 - Prix.AH_CUT) * 100 + 0.5)
                sale = sale .. " " .. GRAY .. "(" .. Prix.FormatMoney(res.saleGross)
                    .. " -" .. tax .. "% taxe)|r"
            end
            table.insert(lines, LABEL .. label .. qty .. " :|r " .. sale)
            local color = res.profit >= 0 and GREEN or RED
            local sign = res.profit >= 0 and "+" or ""
            table.insert(lines, LABEL .. "Gain :|r " .. color .. sign .. Prix.FormatMoney(res.profit) .. "|r")
        else
            table.insert(lines, LABEL .. "Vente :|r " .. GRAY .. "aucun prix connu|r")
        end
    end

    local f = self.frame
    local height = self:SetSummaryLines(lines)
    f.bags:ClearAllPoints()
    f.bags:SetPoint("TOPLEFT", f, "TOPLEFT", -3, -(height + 2))
    f.bags:SetChecked(Cfg().coutCraft.useBags)
    f:SetHeight(height + 24)
    f:Show()
    self:Reposition()
end

------------------------------------------------------------------------
-- Appels protégés : toute erreur du module est affichée dans le chat
-- (une seule fois par message), même si les erreurs Lua sont masquées.
------------------------------------------------------------------------

local reportedErrors = {}
CC.errors = {}   -- erreurs rencontrées, reprises dans le diagnostic

local function Safe(fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then
        err = tostring(err)
        if not reportedErrors[err] then
            reportedErrors[err] = true
            table.insert(CC.errors, err)
            EF:Print("|cffff4040Erreur coût des crafts :|r " .. err .. "  (détail : /efdebug)")
        end
    end
end

-- Regroupe les demandes de rafraîchissement rapprochées
function CC:RequestUpdate()
    if self.pending or not self.frame then return end
    self.pending = true
    C_Timer.After(0.05, function()
        self.pending = false
        Safe(self.Update, self)
    end)
end

------------------------------------------------------------------------
-- Initialisation (la fenêtre des métiers est chargée à la demande)
------------------------------------------------------------------------

function CC:Init()
    if self.frame then return end
    local form = GetSchematicForm()
    if not form then
        self.initError = "ProfessionsFrame.CraftingPage.SchematicForm introuvable"
        return
    end
    self.initError = nil
    self.form = form
    self.frame = self:CreateSummary(form)
    self.frame:Hide()

    -- Init est appelé à chaque changement de recette (comme le fait Auctionator)
    if form.Init then
        hooksecurefunc(form, "Init", function() CC:RequestUpdate() end)
    else
        self.initError = "SchematicForm:Init introuvable (rafraîchissement par événements seulement)"
    end
    form:HookScript("OnShow", function() CC:RequestUpdate() end)
    form:HookScript("OnHide", function() Safe(CC.HideAll, CC) end)

    -- Auctionator se replace à chaque mise à jour : on se recale derrière lui
    local auc = AuctionatorCraftingInfoProfessionsFrame
    if auc and auc.ShowIfRelevant then
        hooksecurefunc(auc, "ShowIfRelevant", function() Safe(CC.Reposition, CC) end)
    end
    if Auctionator and Auctionator.API and Auctionator.API.v1 and Auctionator.API.v1.RegisterForDBUpdate then
        Auctionator.API.v1.RegisterForDBUpdate(ADDON_NAME, function() CC:RequestUpdate() end)
    end

    self:Update()
end

-- Initialise si besoin puis rafraîchit
local function InitAndUpdate()
    Safe(CC.Init, CC)
    CC:RequestUpdate()
end

local eventFrame = CreateFrame("Frame")
-- Plusieurs noms possibles selon la version du client : les inconnus sont ignorés
CC.unknownEvents = EF:SafeRegisterEvents(eventFrame, {
    "TRADE_SKILL_SHOW",
    "TRADE_SKILL_LIST_UPDATE",
    "BAG_UPDATE_DELAYED",
    "GET_ITEM_INFO_RECEIVED",
})
eventFrame:SetScript("OnEvent", function(_, event)
    if not EF.db then return end
    if event == "TRADE_SKILL_SHOW" then
        -- Un temps de retard pour laisser Auctionator s'installer avant nous
        C_Timer.After(0, InitAndUpdate)
    elseif CC.form and CC.form:IsVisible() then
        CC:RequestUpdate()
    end
end)

------------------------------------------------------------------------
-- Diagnostic : /efdebug (fenêtre des métiers ouverte, recette choisie)
------------------------------------------------------------------------

local function Describe(obj)
    if obj == nil then return "nil" end
    if type(obj) ~= "table" or not obj.GetObjectType then return tostring(obj) end
    local name = obj.GetName and obj:GetName() or "(sans nom)"
    return name .. " [" .. obj:GetObjectType() .. "]"
end

local function DescribePoint(region)
    if not (region and region.GetPoint) then return "-" end
    local p, rel, rp, x, y = region:GetPoint(1)
    if not p then return "aucun point" end
    return string.format("%s -> %s %s (%.0f, %.0f)", p, Describe(rel), tostring(rp), x or 0, y or 0)
end

local function Visibility(frame)
    if not frame then return "" end
    return frame:IsVisible() and "visible" or "caché"
end

function CC:Debug()
    local out = {}
    local P = function(...)
        local parts = {}
        for i = 1, select("#", ...) do parts[i] = tostring((select(i, ...))) end
        table.insert(out, table.concat(parts, " "))
    end
    P("Diagnostic coût des crafts - ElrhacForever " .. tostring(EF.version)
        .. " - client " .. tostring((select(4, GetBuildInfo()))))

    local form = GetSchematicForm()
    P("ProfessionsFrame :", Describe(ProfessionsFrame), Visibility(ProfessionsFrame))
    P("SchematicForm :", Describe(form), Visibility(form))
    P("SchematicForm.Init :", tostring(form ~= nil and form.Init ~= nil))
    P("SchematicForm.Reagents :", Describe(form and form.Reagents), "|", DescribePoint(form and form.Reagents))
    P("SchematicForm.reagentSlots :", type(form and form.reagentSlots))
    P("AuctionatorCraftingInfoProfessionsFrame :", Describe(AuctionatorCraftingInfoProfessionsFrame),
        Visibility(AuctionatorCraftingInfoProfessionsFrame))
    P("C_TradeSkillUI :", tostring(C_TradeSkillUI ~= nil),
        "| GetRecipeSchematic :", tostring(C_TradeSkillUI ~= nil and C_TradeSkillUI.GetRecipeSchematic ~= nil),
        "| GetRecipeOutputItemData :", tostring(C_TradeSkillUI ~= nil and C_TradeSkillUI.GetRecipeOutputItemData ~= nil))
    P("Enum.CraftingReagentType.Basic :", tostring(BasicReagentType()))
    P("Option activée :", tostring(Cfg().coutCraft.enabled))
    P("Erreur d'init :", tostring(self.initError))
    P("Événements inconnus du client :",
        #self.unknownEvents > 0 and table.concat(self.unknownEvents, ", ") or "aucun")

    if not self.frame then
        P("Résumé : pas encore créé, tentative d'initialisation...")
        Safe(self.Init, self)
        P("Erreur d'init après tentative :", tostring(self.initError))
    end

    if form and form.GetRecipeInfo then
        local info = form:GetRecipeInfo()
        P("Recette :", info and (tostring(info.name) .. " (recipeID " .. tostring(info.recipeID) .. ")") or "aucune")
        if info and info.recipeID then
            local ok, res = pcall(self.Compute, self, form)
            if not ok then
                P("Calcul : ERREUR", res)
            elseif not res then
                P("Calcul : aucun résultat (schéma introuvable)")
            else
                P("Composants de base :", #res.reagents, "| coût", res.cost,
                    "| vente", tostring(res.sale), "| gain", tostring(res.profit))
                for _, r in ipairs(res.reagents) do
                    P(string.format("  - %s (%d) : %d requis, %d en sac, prix %s [%s]%s",
                        r.name, r.itemID, r.count, r.have, tostring(r.unit), tostring(r.source),
                        r.ignored and " ignoré" or ""))
                end
            end
            local slots, n = FindReagentSlots(form), 0
            for itemID, slot in pairs(slots) do
                n = n + 1
                P(string.format("  emplacement %d : %s | %.0fx%.0f | %s", itemID, Describe(slot),
                    slot:GetWidth(), slot:GetHeight(), DescribePoint(slot)))
            end
            P("Emplacements de composants trouvés :", n)
        end
    end

    if self.frame then
        Safe(self.Update, self)
        local f = self.frame
        P("Résumé :", Visibility(f),
            string.format("| taille %.0fx%.0f", f:GetWidth(), f:GetHeight()),
            "| parent", Describe(f:GetParent()), "|", DescribePoint(f))
    end

    local DR = EF.DerniereRecette
    if DR then
        local ok, saved, prof = pcall(DR.GetSaved, DR)
        P("Dernière recette : activée", tostring(Cfg().derniereRecette.enabled),
            "| métier", ok and tostring(prof) or "?", "| mémorisée", ok and tostring(saved) or tostring(saved),
            "| dernière restaurée", tostring(DR.lastRestored), "via", tostring(DR.lastMethod),
            "| erreur", DR.lastError or "aucune")
        if C_TradeSkillUI.GetBaseProfessionInfo then
            local base = C_TradeSkillUI.GetBaseProfessionInfo() or {}
            local child = C_TradeSkillUI.GetChildProfessionInfo and C_TradeSkillUI.GetChildProfessionInfo() or {}
            local ids = C_TradeSkillUI.GetAllRecipeIDs and C_TradeSkillUI.GetAllRecipeIDs() or {}
            local line = "?"
            if ids[1] and C_TradeSkillUI.GetTradeSkillLineForRecipe then
                local a, b, c = C_TradeSkillUI.GetTradeSkillLineForRecipe(ids[1])
                line = string.format("%s / %s / parent %s", tostring(a), tostring(b), tostring(c))
            end
            P(string.format("Métier ouvert : base %s (%s) | sous-métier %s (%s, parent %s) | %d recettes | 1re recette %s -> %s",
                tostring(base.professionID), tostring(base.professionName),
                tostring(child.professionID), tostring(child.professionName), tostring(child.parentProfessionID),
                #ids, tostring(ids[1]), line))
        end
        P("Mémorisées : ")
        for char, profs in pairs(Cfg().derniereRecette.recipes) do
            for prof, recipe in pairs(profs) do
                P(string.format("  %s | métier %s -> recette %s", char, tostring(prof), tostring(recipe)))
            end
        end
        P("Journal de la session (depuis le dernier /reload) :")
        for _, line in ipairs(DR.trace) do P("  " .. line) end
    end

    P("Erreurs rencontrées :", #self.errors == 0 and "aucune" or "")
    for _, err in ipairs(self.errors) do
        P("  - " .. err)
    end

    -- Sans codes couleur, pour un copier-coller propre
    local text = table.concat(out, "\n"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    EF:ShowCopyWindow("Diagnostic coût des crafts", text)
end
