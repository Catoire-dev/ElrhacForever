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

    local resize = CreateCheck(frame, "Fenêtre des métiers redimensionnable",
        "Onglet Recettes de la fenêtre des métiers :\n"
            .. "  - poignée du coin bas-droit : largeur du détail de la recette et hauteur ; "
            .. "Maj + glisser : zoom ; clic droit : taille d'origine ;\n"
            .. "  - poignée entre la liste et la recette : largeur de la liste ; "
            .. "clic droit : largeur d'origine de la liste.\n"
            .. "La largeur est bloquée si SkillUpForever est actif (son onglet impose la largeur).",
        function() return db.fenetre.enabled end,
        function(v)
            db.fenetre.enabled = v
            EF.Fenetres:ApplyByName("ProfessionsFrame")
        end)
    resize:SetPoint("TOPLEFT", lastRecipe, "BOTTOMLEFT", 0, -2)
    table.insert(checks, resize)

    local resetSize = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    resetSize:SetSize(130, 20)
    resetSize:SetPoint("LEFT", resize.label, "RIGHT", 10, 0)
    resetSize:SetText("Taille d'origine")
    resetSize:SetScript("OnClick", function()
        EF.Fenetres:Reset("ProfessionsFrame")
        EF:RefreshMetiersOptions()
    end)

    local rankBar = CreateCheck(frame, "Barres de progression des métiers plus lisibles",
        "Remplace les barres de progression de la fenêtre des métiers (onglet Recettes et onglet "
            .. "général) par des barres simples à la couleur du métier, texte contrasté. "
            .. "Celle de l'onglet Recettes suit la largeur de la fenêtre.",
        function() return db.barreRang.enabled end,
        function(v)
            db.barreRang.enabled = v
            if EF.BarreRang then EF.BarreRang:Update() end
        end)
    rankBar:SetPoint("TOPLEFT", resize, "BOTTOMLEFT", 0, -2)
    table.insert(checks, rankBar)

    local chanceList = CreateCheck(frame, "Chance de progresser à côté de chaque recette",
        "Affiche dans la liste des recettes le % de chance de gagner un point de compétence, "
            .. "à la couleur de la difficulté (s'il y a la place sans couper le nom).\n"
            .. "Inactif tant que SkillUpForever est chargé (il affiche déjà la même chose).",
        function() return db.progression.liste end,
        function(v)
            db.progression.liste = v
            if EF.Progression then EF.Progression:Refresh() end
        end)
    chanceList:SetPoint("TOPLEFT", rankBar, "BOTTOMLEFT", 0, -2)
    table.insert(checks, chanceList)

    local chanceBar = CreateCheck(frame, "Barre des seuils de difficulté sous le nom de la recette",
        "Barre orange / jaune / vert / gris avec les seuils de la recette et un repère à ta compétence "
            .. "(seulement si le jeu laisse la place au-dessus des composants).\n"
            .. "Inactif tant que SkillUpForever est chargé.",
        function() return db.progression.barre end,
        function(v)
            db.progression.barre = v
            if EF.Progression then EF.Progression:Refresh() end
        end)
    chanceBar:SetPoint("TOPLEFT", chanceList, "BOTTOMLEFT", 0, -2)
    table.insert(checks, chanceBar)

    local chanceTrainer = CreateCheck(frame, "Chance de progresser chez l'entraîneur de métier",
        "Affiche le % de chance de gagner un point de compétence à droite de chaque recette "
            .. "proposée par l'entraîneur, à ta compétence actuelle.\n"
            .. "Inactif tant que SkillUpForever est chargé.",
        function() return db.progression.entraineur end,
        function(v)
            db.progression.entraineur = v
            if EF.Entraineur then EF.Entraineur:Refresh() end
        end)
    chanceTrainer:SetPoint("TOPLEFT", chanceBar, "BOTTOMLEFT", 0, -2)
    table.insert(checks, chanceTrainer)

    local comprehension = CreateCheck(frame, "Compréhension (mage) : difficulté et chance dans l'infobulle des parchemins",
        "Dans l'infobulle d'un parchemin, la ligne « Compréhension (n) requis » prend la couleur "
            .. "de sa difficulté à ta compétence (rouge : pas encore lisible ; orange, jaune, vert ; "
            .. "gris : plus de gain) et le % de chance de gagner un point est écrit à côté.",
        function() return db.progression.comprehension end,
        function(v) db.progression.comprehension = v end)
    comprehension:SetPoint("TOPLEFT", chanceTrainer, "BOTTOMLEFT", 0, -2)
    table.insert(checks, comprehension)

    local skinning = CreateCheck(frame, "Dépeçage : dépeçable, compétence requise et chance dans l'infobulle des PNJ",
        "Avant de le tuer, l'infobulle d'une bête indique la compétence de Dépeçage requise "
            .. "(selon son niveau) et, à la couleur de la difficulté, ta chance de gagner un point. "
            .. "En rouge : compétence insuffisante, avec ton niveau actuel. "
            .. "« Non dépeçable » pour les bêtes qu'on ne peut pas dépecer (araignées…), "
            .. "d'après une liste tirée de la base communautaire cMaNGOS ; créature absente de la liste : "
            .. "deviné par le type (« probablement » / « peut-être »).",
        function() return db.progression.depecage end,
        function(v) db.progression.depecage = v end)
    skinning:SetPoint("TOPLEFT", comprehension, "BOTTOMLEFT", 0, -2)
    table.insert(checks, skinning)

    local gathering = CreateCheck(frame, "Herbes et minerais : compétence requise et chance dans l'infobulle",
        "Au survol d'une herbe ou d'un minerai, l'infobulle indique la compétence d'Herboristerie "
            .. "ou de Minage requise, à la couleur de la difficulté (orange, jaune, vert, gris) avec ta "
            .. "chance de gagner un point. En rouge : compétence insuffisante (ou métier non appris).",
        function() return db.progression.recolte end,
        function(v) db.progression.recolte = v end)
    gathering:SetPoint("TOPLEFT", skinning, "BOTTOMLEFT", 0, -2)
    table.insert(checks, gathering)

    local gatheringPlate = CreateCheck(frame, "Herbes et minerais : même texte au-dessus de l'objet le plus proche",
        "Affiche la compétence requise et la chance sous le nom de l'herbe ou du minerai le plus proche "
            .. "(la cible de la touche d'interaction du jeu, un objet à la fois).\n"
            .. "Active l'interaction douce du jeu (réglages SoftTarget…) ; tes réglages d'origine sont remis "
            .. "quand tu décoches. Inactif tant que le « Glimmer » de NaowhForever est actif.",
        function() return db.progression.recolteTexte end,
        function(v)
            db.progression.recolteTexte = v
            if EF.Recolte then EF.Recolte:RefreshPlate() end
        end)
    gatheringPlate:SetPoint("TOPLEFT", gathering, "BOTTOMLEFT", 0, -2)
    table.insert(checks, gatheringPlate)

    local onlyKnown = CreateCheck(frame, "Dépeçage, herbes et minerais : seulement si j'ai le métier",
        "N'affiche les informations de dépeçage (infobulle des PNJ) et d'herbes / minerais "
            .. "(infobulle et texte au-dessus de l'objet) que si ce personnage a appris le métier "
            .. "correspondant. Décoché : affichées aussi sans le métier (compétence requise seulement).",
        function() return db.progression.siMetier end,
        function(v)
            db.progression.siMetier = v
            if EF.Recolte then EF.Recolte:RefreshPlate() end
        end)
    onlyKnown:SetPoint("TOPLEFT", gatheringPlate, "BOTTOMLEFT", 0, -2)
    table.insert(checks, onlyKnown)

    local help = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    help:SetPoint("TOPLEFT", onlyKnown, "BOTTOMLEFT", 2, -8)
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
        resetSize:SetEnabled((db.fenetre.size or db.fenetre.scale) and true or false)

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
