-- ElrhacForever - Options : onglet "Métiers"
-- Les réglages sont stockés dans EF.db.metiers

local ADDON_NAME, EF = ...

local ROW_HEIGHT = 20
local LIST_WIDTH = 520
local LIST_HEIGHT = 200

local GetItemInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo

local function CreateCheck(parent, label, tooltip, get, set)
    local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    cb:SetSize(24, 24)
    cb.label = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    cb.label:SetPoint("LEFT", cb, "RIGHT", 2, 0)
    cb.label:SetText(label)
    cb:SetScript("OnClick", function(self)
        set(self:GetChecked() and true or false)
        if EF.CoutCraft then EF.CoutCraft:RequestUpdate() end
    end)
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

local function ItemName(itemID)
    local name, _, quality = GetItemInfo(itemID)
    if not name then return "objet #" .. itemID end
    local color = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
    return color and (color.hex .. name .. "|r") or name
end

local FORCED_TEXT = {
    vendor = "|cff40ff40source : marchand|r",
    ah = "|cffffd100source : HDV|r",
}

EF:RegisterOptionsPage("metiers", "Métiers", function(frame)
    local db = EF.db.metiers
    local checks = {}

    -- Section : coût / gain des crafts
    local title = frame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    title:SetPoint("TOPLEFT", frame.header, "BOTTOMLEFT", 0, -16)
    title:SetText("Fenêtre des métiers")

    local enabled = CreateCheck(frame, "Afficher le coût et le gain dans la fenêtre des métiers",
        "Ajoute le prix de chaque composant, le coût total, la vente et le gain du craft.",
        function() return db.coutCraft.enabled end,
        function(v) db.coutCraft.enabled = v end)
    enabled:SetPoint("TOPLEFT", title, "BOTTOMLEFT", -2, -6)
    table.insert(checks, enabled)

    local bags = CreateCheck(frame, "Déduire les composants en sac",
        "Les composants déjà dans tes sacs ne sont pas comptés dans le coût. "
            .. "Aussi réglable directement dans la fenêtre des métiers.",
        function() return db.coutCraft.useBags end,
        function(v) db.coutCraft.useBags = v end)
    bags:SetPoint("TOPLEFT", enabled, "BOTTOMLEFT", 0, -2)
    table.insert(checks, bags)

    local lastRecipe = CreateCheck(frame, "Rouvrir la dernière recette consultée",
        "À l'ouverture d'un métier, sélectionne la dernière recette consultée "
            .. "(mémorisée par personnage et par métier).",
        function() return db.derniereRecette.enabled end,
        function(v) db.derniereRecette.enabled = v end)
    lastRecipe:SetPoint("TOPLEFT", bags, "BOTTOMLEFT", 0, -2)
    table.insert(checks, lastRecipe)

    local help = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    help:SetPoint("TOPLEFT", lastRecipe, "BOTTOMLEFT", 2, -8)
    help:SetWidth(LIST_WIDTH)
    help:SetJustifyH("LEFT")
    help:SetText(
        "Dans la fenêtre des métiers, à droite de chaque composant :\n"
        .. "  - la case compte ou ignore le composant pour cette recette ;\n"
        .. "  - le bouton Auto / PNJ / HDV choisit d'où vient le prix (Auto : marchand si connu, sinon HDV) ;\n"
        .. "  - un clic sur le prix permet de saisir un prix marchand.\n"
        .. "Les prix marchands sont appris automatiquement en ouvrant un marchand. "
        .. "Les prix HDV viennent d'Auctionator. \"Prix non appris\" : objet marchand dont le prix n'est pas encore connu.")

    -- Section : réglages par objet
    local listTitle = frame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    listTitle:SetPoint("TOPLEFT", help, "BOTTOMLEFT", 0, -16)
    listTitle:SetText("Prix manuels et sources forcées")

    local scroll = CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", listTitle, "BOTTOMLEFT", 0, -6)
    scroll:SetSize(LIST_WIDTH, LIST_HEIGHT)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(LIST_WIDTH, 1)
    scroll:SetScrollChild(content)

    local empty = content:CreateFontString(nil, "ARTWORK", "GameFontDisable")
    empty:SetPoint("TOPLEFT", 4, -4)
    empty:SetText("Aucun réglage pour l'instant.")

    local rows = {}
    local function GetRow(i)
        if rows[i] then return rows[i] end
        local row = CreateFrame("Frame", nil, content)
        row:SetSize(LIST_WIDTH - 10, ROW_HEIGHT)
        row:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_HEIGHT)
        row.text = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        row.text:SetPoint("LEFT", 4, 0)
        row.text:SetPoint("RIGHT", -90, 0)
        row.text:SetJustifyH("LEFT")
        row.reset = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
        row.reset:SetSize(84, ROW_HEIGHT - 2)
        row.reset:SetPoint("RIGHT")
        row.reset:SetText("Effacer")
        row.reset:SetScript("OnClick", function(self) EF.Prix.ResetItem(self.itemID) end)
        rows[i] = row
        return row
    end

    -- Section : remises à zéro
    local learnedBtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    learnedBtn:SetSize(250, 22)
    learnedBtn:SetPoint("TOPLEFT", scroll, "BOTTOMLEFT", 0, -12)
    learnedBtn:SetScript("OnClick", function()
        wipe(db.vendorLearned)
        EF.Prix.Changed()
    end)

    local aucLearnedBtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    aucLearnedBtn:SetSize(330, 22)
    aucLearnedBtn:SetPoint("LEFT", learnedBtn, "RIGHT", 8, 0)
    aucLearnedBtn:SetScript("OnClick", function()
        EF.Prix.WipeAuctionatorVendorPrices()
    end)

    local ignoredBtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    ignoredBtn:SetSize(250, 22)
    ignoredBtn:SetPoint("TOPLEFT", learnedBtn, "BOTTOMLEFT", 0, -8)
    ignoredBtn:SetScript("OnClick", function()
        wipe(db.ignored)
        EF.Prix.Changed()
    end)

    local debugBtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    debugBtn:SetSize(250, 22)
    debugBtn:SetPoint("TOPLEFT", ignoredBtn, "BOTTOMLEFT", 0, -8)
    debugBtn:SetText("Diagnostic (fenêtre copiable)")
    debugBtn:SetScript("OnClick", function() EF:RunDebug() end)

    local function CountKeys(t)
        local n = 0
        for _ in pairs(t) do n = n + 1 end
        return n
    end

    local function Refresh()
        for _, cb in ipairs(checks) do cb:Refresh() end

        -- Objets ayant un prix manuel ou une source forcée, triés par nom
        local ids, seen = {}, {}
        for id in pairs(db.vendorManual) do
            if not seen[id] then seen[id] = true; table.insert(ids, id) end
        end
        for id in pairs(db.sourceForced) do
            if not seen[id] then seen[id] = true; table.insert(ids, id) end
        end
        table.sort(ids, function(a, b)
            return (GetItemInfo(a) or tostring(a)) < (GetItemInfo(b) or tostring(b))
        end)

        for i, id in ipairs(ids) do
            local row = GetRow(i)
            local parts = { ItemName(id) }
            if db.vendorManual[id] then
                table.insert(parts, "prix manuel : " .. EF.Prix.FormatMoney(db.vendorManual[id]))
            end
            if db.sourceForced[id] then
                table.insert(parts, FORCED_TEXT[db.sourceForced[id]])
            end
            row.text:SetText(table.concat(parts, "  -  "))
            row.reset.itemID = id
            row:Show()
        end
        for i = #ids + 1, #rows do rows[i]:Hide() end
        empty:SetShown(#ids == 0)
        content:SetHeight(math.max(1, #ids * ROW_HEIGHT))

        learnedBtn:SetText("Oublier les prix marchands appris (" .. CountKeys(db.vendorLearned) .. ")")
        ignoredBtn:SetText("Réactiver tous les composants ignorés (" .. CountKeys(db.ignored) .. ")")

        local aucCount = EF.Prix.CountAuctionatorVendorPrices()
        if aucCount then
            aucLearnedBtn:SetText("Oublier les prix marchands appris (Auctionator) (" .. aucCount .. ")")
            aucLearnedBtn:Enable()
        else
            aucLearnedBtn:SetText("Oublier les prix marchands appris (Auctionator absent)")
            aucLearnedBtn:Disable()
        end
    end

    function EF:RefreshMetiersOptions()
        if frame:IsVisible() then Refresh() end
    end

    frame:HookScript("OnShow", Refresh)
    Refresh()
end)
