-- ElrhacForever - Redimensionnement de la fenêtre des métiers
-- Adaptation de ProfessionsFrame pour le mécanisme commun (Fenetres.lua).
-- Réglages : EF.db.metiers.fenetre = {
--     enabled,
--     size   = { dw, dh } : agrandissement total de la fenêtre,
--     scale  = zoom,
--     listDw = élargissement de la liste des recettes (compris dans size.dw),
-- }
--
-- Onglet Recettes, mode non réduit uniquement :
--   - poignée du coin bas-droit : largeur -> détail de la recette (partie
--     droite) ; hauteur -> liste et détail ;
--   - poignée intermédiaire (entre la liste et le détail) : largeur de la
--     liste ; la fenêtre s'élargit d'autant, le détail garde sa largeur.
-- Les autres onglets (spécialisations, commandes) et le mode réduit restent
-- en zoom seul.
-- Attention : l'onglet ajouté par SkillUpForever (via ForeverCore.ProfessionTabs)
-- impose une largeur fixe à la fenêtre ; la largeur ne marche pas avec lui.

local ADDON_NAME, EF = ...
local F = EF.Fenetres

local SPLITTER_WIDTH = 6

local function DB()
    return EF.db.metiers.fenetre
end

local function ListDw()
    return DB().listDw or 0
end

---------------------------------------------------------------------------
-- Poignée intermédiaire : largeur de la liste des recettes
---------------------------------------------------------------------------

local splitter

local function ShowSplitterTooltip(self)
    GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
    GameTooltip:AddLine(string.format("Liste des recettes : +%d", ListDw()))
    GameTooltip:AddLine("Glisser : largeur de la liste", 1, 1, 1)
    GameTooltip:AddLine("Clic droit : largeur d'origine de la liste", 1, 1, 1)
    GameTooltip:Show()
end

-- Change l'élargissement de la liste ; le détail garde sa largeur
local function SetListDw(frame, listDw, formDw, dh)
    listDw = math.max(0, math.floor(listDw + 0.5))
    DB().listDw = listDw > 0 and listDw or nil
    F:SetDelta(frame, listDw + formDw, dh)
end

local function OnSplitterUpdate(self)
    local d = self.drag
    local cx = GetCursorPosition()
    local listDw = math.max(0, math.floor(d.listDw + (cx - d.cx) / d.eff + 0.5))
    if listDw == d.last then return end
    d.last = listDw
    SetListDw(d.frame, listDw, d.formDw, d.dh)
    ShowSplitterTooltip(self)
end

local function BeginSplitterDrag(self, frame)
    local dw, dh = F:GetDelta(frame)
    local listDw = ListDw()
    return {
        frame = frame,
        cx = (GetCursorPosition()),
        eff = frame:GetEffectiveScale(),
        listDw = listDw,
        formDw = math.max(0, dw - listDw),
        dh = dh,
    }
end

local function OnSplitterMouseDown(self, button)
    local frame = self.frame
    if not F:IsSizeMode(frame) then return end
    if InCombatLockdown() and frame:IsProtected() then return end
    F:AnchorTopLeft(frame)

    if button == "RightButton" then
        local d = BeginSplitterDrag(self, frame)
        SetListDw(frame, 0, d.formDw, d.dh)
        F:SaveSize(frame)
        ShowSplitterTooltip(self)
        return
    end
    if button ~= "LeftButton" then return end

    self.drag = BeginSplitterDrag(self, frame)
    self.line:SetAlpha(1)
    self:SetScript("OnUpdate", OnSplitterUpdate)
end

local function OnSplitterMouseUp(self)
    if not self.drag then return end
    self.drag = nil
    self:SetScript("OnUpdate", nil)
    self.line:SetAlpha(self:IsMouseOver() and 0.8 or 0.3)
    F:SaveSize(self.frame)
end

local function CreateSplitter(frame)
    local page = frame.CraftingPage
    local list = page.RecipeList
    local sp = CreateFrame("Button", nil, page)
    sp.frame = frame
    sp:SetWidth(SPLITTER_WIDTH)
    -- Dans l'espace entre la liste et le détail (sans couvrir la barre de
    -- défilement de la liste)
    sp:SetPoint("TOPLEFT", list, "TOPRIGHT", -1, 0)
    sp:SetPoint("BOTTOMLEFT", list, "BOTTOMRIGHT", -1, 0)

    local line = sp:CreateTexture(nil, "OVERLAY")
    line:SetPoint("TOP", 0, -6)
    line:SetPoint("BOTTOM", 0, 6)
    line:SetWidth(2)
    line:SetColorTexture(1, 0.82, 0, 1)
    line:SetAlpha(0.3)
    sp.line = line

    sp:SetScript("OnEnter", function(self)
        self.line:SetAlpha(0.8)
        ShowSplitterTooltip(self)
    end)
    sp:SetScript("OnLeave", function(self)
        if not self.drag then self.line:SetAlpha(0.3) end
        GameTooltip:Hide()
    end)
    sp:SetScript("OnMouseDown", OnSplitterMouseDown)
    sp:SetScript("OnMouseUp", OnSplitterMouseUp)
    sp:SetScript("OnHide", OnSplitterMouseUp)
    return sp
end

---------------------------------------------------------------------------
-- Rafraîchissement de la liste des recettes
-- Chaque ligne calcule la largeur (et la troncature "...") de son texte quand
-- Blizzard la remplit, pas quand la liste change de taille : on demande donc
-- à la liste de remplir à nouveau ses lignes, en gardant le défilement.
---------------------------------------------------------------------------

local REFRESH_DELAY = 0.1
local refreshQueued = false
local lastListWidth
local lastRefreshMethod = "aucun"

local function RefreshList(page)
    local sb = page.RecipeList and page.RecipeList.ScrollBox
    if not sb then lastRefreshMethod = "pas de ScrollBox"; return end
    local consts = ScrollBoxConstants or {}
    local view = sb.GetView and sb:GetView()
    if sb.Rebuild then
        sb:Rebuild(consts.RetainScrollPosition)
        lastRefreshMethod = "ScrollBox:Rebuild"
    elseif view and view.ReinitializeFrames then
        view:ReinitializeFrames()
        lastRefreshMethod = "view:ReinitializeFrames"
    elseif sb.FullUpdate then
        sb:FullUpdate(consts.UpdateImmediately)
        lastRefreshMethod = "ScrollBox:FullUpdate"
    else
        lastRefreshMethod = "aucune méthode disponible"
    end
end

-- Textures de largeur fixe des lignes (surlignage de la recette sélectionnée,
-- survol...) : accrochées par un seul point, presque aussi larges que la
-- ligne. Elles sont élargies de l'élargissement de la liste (largeur d'origine
-- retenue à la première rencontre, avant toute modification).
local ROW_TEXTURE_MIN_WIDTH = 150
local rowTexturesSeen = 0
local currentListDw = 0   -- élargissement de la liste appliqué par Layout

local function FitRowTextures(row, listDw)
    if not (row and row.GetRegions) then return end
    for _, r in ipairs({ row:GetRegions() }) do
        if r:GetObjectType() == "Texture" and r:GetNumPoints() == 1 then
            if not r.efNativeW then
                local w = r:GetWidth()
                r.efNativeW = w >= ROW_TEXTURE_MIN_WIDTH and w or false
                if r.efNativeW then rowTexturesSeen = rowTexturesSeen + 1 end
            end
            if r.efNativeW then r:SetWidth(r.efNativeW + listDw) end
        end
    end
end

-- Recette sélectionnée : Blizzard perd l'état « sélectionnée » des lignes
-- quand la liste est reremplie (ScrollBox:Rebuild) : on le remet.
local function SelectedRecipeID(page)
    local form = page.SchematicForm
    local info = form and form.GetRecipeInfo and form:GetRecipeInfo()
    return info and info.recipeID
end

local function RowRecipeID(row)
    local node = row.GetElementData and row:GetElementData()
    local data = node and (node.GetData and node:GetData() or node.data)
    local info = data and data.recipeInfo
    return info and info.recipeID
end

-- Recette choisie dans la liste, retenue par l'événement Blizzard
-- « OnRecipeSelected » (oubliée à la fermeture). Source fiable à tout moment,
-- contrairement à SchematicForm qui renvoie encore l'ancienne recette à la
-- réouverture : avec elle, le surlignage est remis après CHAQUE remplissage
-- de ligne, quel que soit le moment où le jeu (ou un autre addon) la remplit.
-- Piège : une fois la sélection perdue par Blizzard (Rebuild), il ne sait
-- plus quelle ligne désélectionner au choix suivant : la ligne dont on a remis
-- le surlignage le gardait. On enlève donc aussi le surlignage des lignes qui
-- ne sont pas la recette choisie (seulement quand celle-ci est connue).
local listSelectedID
local selectionEventSeen = false
local selectionOwner = {}

-- Repli (événement absent, ou liste cachée puis remontrée sans nouvelle
-- sélection) : SchematicForm, seulement juste après notre remplissage, et
-- seulement pour remettre le surlignage, jamais l'enlever.
local restoreUntil = 0
local RESTORE_WINDOW = 0.5
local selectionRestores, selectionClears = 0, 0

local function SetRowSelected(row, selected)
    if row.SetSelected then
        row:SetSelected(selected)
    else
        row.SelectedOverlay:SetShown(selected)
    end
end

local function RestoreRowSelection(page, row)
    if not row.SelectedOverlay then return end
    local id = RowRecipeID(row)
    if not id then return end
    local shown = row.SelectedOverlay:IsShown()
    if listSelectedID then
        if id == listSelectedID and not shown then
            selectionRestores = selectionRestores + 1
            SetRowSelected(row, true)
        elseif id ~= listSelectedID and shown then
            selectionClears = selectionClears + 1
            SetRowSelected(row, false)
        end
        return
    end
    if shown or GetTime() > restoreUntil or id ~= SelectedRecipeID(page) then return end
    selectionRestores = selectionRestores + 1
    SetRowSelected(row, true)
end

local function SyncAllRowSelections()
    local page = ProfessionsFrame and ProfessionsFrame.CraftingPage
    local sb = page and page.RecipeList and page.RecipeList.ScrollBox
    if not (sb and sb.ForEachFrame) then return end
    sb:ForEachFrame(function(row) pcall(RestoreRowSelection, page, row) end)
end

if EventRegistry and EventRegistry.RegisterCallback then
    EventRegistry:RegisterCallback("ProfessionsRecipeListMixin.Event.OnRecipeSelected",
        function(_, info)
            selectionEventSeen = true
            listSelectedID = info and info.recipeID
            -- Après le traitement de la sélection par Blizzard
            C_Timer.After(0, SyncAllRowSelections)
        end, selectionOwner)
end

local function FitAllRows(page)
    local sb = page.RecipeList and page.RecipeList.ScrollBox
    if not sb then return end
    if sb.ForEachFrame then
        sb:ForEachFrame(function(row) FitRowTextures(row, currentListDw) end)
    elseif sb.GetFrames then
        for _, row in ipairs(sb:GetFrames()) do FitRowTextures(row, currentListDw) end
    end
end

-- Lignes créées ou réutilisées au défilement
local rowsHooked = false
local function HookRows(page)
    local sb = page.RecipeList and page.RecipeList.ScrollBox
    if rowsHooked or not sb then return end
    rowsHooked = true
    if ScrollUtil and ScrollUtil.AddAcquiredFrameCallback then
        ScrollUtil.AddAcquiredFrameCallback(sb, function(_, row)
            FitRowTextures(row, currentListDw)
            -- Après l'initialisation de la ligne par Blizzard
            C_Timer.After(0, function() pcall(RestoreRowSelection, page, row) end)
        end, page, true)
    end
    -- Juste après chaque remplissage d'une ligne par Blizzard (Rebuild compris)
    if ScrollUtil and ScrollUtil.AddInitializedFrameCallback then
        ScrollUtil.AddInitializedFrameCallback(sb, function(_, row)
            pcall(RestoreRowSelection, page, row)
        end, page)
    end
    page.RecipeList:HookScript("OnHide", function() listSelectedID = nil end)
end

-- Rafraîchit la liste si sa largeur a changé (au plus une fois par
-- REFRESH_DELAY pendant un glissement)
local function QueueListRefresh(page)
    local width = page.RecipeList:GetWidth()
    if lastListWidth and math.abs(width - lastListWidth) < 0.5 then return end
    lastListWidth = width
    if refreshQueued then return end
    refreshQueued = true
    C_Timer.After(REFRESH_DELAY, function()
        refreshQueued = false
        lastListWidth = page.RecipeList:GetWidth()
        if page:IsVisible() then
            restoreUntil = GetTime() + RESTORE_WINDOW
            local ok, err = pcall(RefreshList, page)
            if not ok then lastRefreshMethod = "erreur : " .. tostring(err) end
            -- Sélection perdue par le remplissage : remise
            local sb = page.RecipeList.ScrollBox
            if sb and sb.ForEachFrame then
                sb:ForEachFrame(function(row) pcall(RestoreRowSelection, page, row) end)
            end
        end
    end)
end

---------------------------------------------------------------------------
-- Détail de la recette : le contenu suit l'élargissement
--   - composants : chacun s'élargit de toute la largeur gagnée (nos case /
--     source / prix, accrochés à leur bord droit, restent au bord du détail),
--     et leur nom avec ;
--   - nom de la recette : juste assez large pour s'afficher en entier (l'étoile
--     des favoris, accrochée à sa droite, reste collée au texte) ;
--   - description : toute la largeur.
-- Blizzard replace tout à chaque recette (SchematicForm:Init) : on repasse
-- derrière lui.
---------------------------------------------------------------------------

-- Fond de la page Recettes : texture sans nom de CraftingPage, accrochée par
-- un seul point (taille fixe, ~ celle de la page d'origine)
local pageBackground   -- cherché tant qu'il n'est pas trouvé

local function PageBackground(page)
    if not pageBackground then
        for _, region in ipairs({ page:GetRegions() }) do
            if region:GetObjectType() == "Texture" and region:GetNumPoints() == 1
                    and region:GetWidth() >= 400 and region:GetHeight() >= 300 then
                pageBackground = region
                break
            end
        end
    end
    return pageBackground
end

local formExtra = 0          -- largeur gagnée par le détail de la recette
local lastFormError = "aucune"

-- Emplacements de composants (même recherche que Metiers\CoutCraft.lua)
local function ReagentSlots(form)
    local list = {}
    if type(form.reagentSlots) == "table" then
        for _, slots in pairs(form.reagentSlots) do
            if type(slots) == "table" then
                for _, slot in ipairs(slots) do
                    if type(slot) == "table" and slot.GetObjectType then table.insert(list, slot) end
                end
            end
        end
    end
    if #list == 0 and form.Reagents then
        for _, child in ipairs({ form.Reagents:GetChildren() }) do
            if child.GetReagentSlotSchematic then table.insert(list, child) end
        end
    end
    return list
end

-- Texte du nom d'un composant : le texte le plus large de l'emplacement
-- (ses propres textes et ceux de ses cadres enfants, hors nos widgets)
local function SlotNameText(slot)
    if slot.EFNameText ~= nil then return slot.EFNameText or nil end
    local best, bestWidth = nil, 40
    local function Consider(region)
        if region:GetObjectType() == "FontString" and region:GetWidth() > bestWidth then
            best, bestWidth = region, region:GetWidth()
        end
    end
    for _, region in ipairs({ slot:GetRegions() }) do Consider(region) end
    for _, child in ipairs({ slot:GetChildren() }) do
        if not (slot.EFWidgets and (child == slot.EFWidgets.check or child == slot.EFWidgets.mode
                or child == slot.EFWidgets.price)) then
            for _, region in ipairs({ child:GetRegions() }) do Consider(region) end
        end
    end
    slot.EFNameText = best or false
    return best
end

-- Nom de la recette : largeur Blizzard au minimum, texte entier si la place
-- gagnée le permet
local fitted = setmetatable({}, { __mode = "k" })

local function FitText(fs, extra)
    local st = fitted[fs]
    if not st then
        st = { base = fs:GetWidth() }
        fitted[fs] = st
        hooksecurefunc(fs, "SetWidth", function(r)
            if st.busy then return end
            st.base = r:GetWidth()
            FitText(r, st.extra or 0)
        end)
    end
    st.extra = extra
    local want = st.base
    if extra > 0 then
        local need = (fs.GetUnboundedStringWidth and fs:GetUnboundedStringWidth() or fs:GetStringWidth()) + 2
        want = math.min(math.max(st.base, need), st.base + extra)
    end
    if math.abs(fs:GetWidth() - want) > 0.5 then
        st.busy = true
        fs:SetWidth(want)
        st.busy = nil
    end
end

local function TextWidth(fs)
    return fs.GetUnboundedStringWidth and fs:GetUnboundedStringWidth() or fs:GetStringWidth()
end

local function LayoutForm(form)
    local extra = formExtra
    if form.OutputText then FitText(form.OutputText, extra) end
    F.Grow(form.Description, extra, 0)

    -- Composants : élargis juste assez pour le nom le plus long (tous de la
    -- même largeur : nos case / source / prix restent alignés en colonne,
    -- juste après les noms)
    local slots, slotExtra = ReagentSlots(form), 0
    if extra > 0 then
        for _, slot in ipairs(slots) do
            local name = SlotNameText(slot)
            if name and slot:IsShown() then
                local need = TextWidth(name) + 2 - F.BaseSize(name)
                if need > slotExtra then slotExtra = need end
            end
        end
        slotExtra = math.min(extra, math.ceil(slotExtra))
    end
    for _, slot in ipairs(slots) do
        F.Grow(slot, slotExtra, 0)
        F.Grow(SlotNameText(slot), slotExtra, 0)
    end
end

-- Les noms d'objets pas encore en cache arrivent un peu après l'affichage de
-- la recette : on recalcule la largeur des composants peu après
local function LayoutFormSoon(form)
    for _, delay in ipairs({ 0.1, 0.6 }) do
        C_Timer.After(delay, function()
            if form:IsVisible() then pcall(LayoutForm, form) end
        end)
    end
end

---------------------------------------------------------------------------
-- Diagnostic : structure du détail de la recette (blocs, tailles, ancrages)
---------------------------------------------------------------------------

local DUMP_MAX_LINES = 150

-- Nom d'un élément : sa clé dans le parent (parentKey) ou son nom global
local function KeyOf(parent, child)
    for k, v in pairs(parent) do
        if v == child and type(k) == "string" then return k end
    end
    return child.GetName and child:GetName() or nil
end

local function RelName(rel)
    if not rel then return "?" end
    local name = rel.GetDebugName and rel:GetDebugName() or rel:GetName()
    return (tostring(name or "?"):gsub("^ProfessionsFrame%.CraftingPage%.SchematicForm", "SF"))
end

local function DumpRegion(lines, indent, label, region)
    local text = ""
    if region.GetObjectType and region:GetObjectType() == "FontString" then
        -- Codes de couleur / icônes (|c, |T...) neutralisés : coupés en plein
        -- milieu, ils empêchent la fenêtre de rapport d'afficher le texte
        local raw = tostring(region:GetText() or ""):gsub("|", "!"):sub(1, 40)
        text = string.format("  texte=\"%s\"", raw)
    end
    local anchors = {}
    for i = 1, region:GetNumPoints() do
        local point, rel, relPoint, x, y = region:GetPoint(i)
        table.insert(anchors, string.format("%s->%s:%s(%.0f,%.0f)",
            point, RelName(rel), tostring(relPoint), x or 0, y or 0))
    end
    table.insert(lines, string.format("%s%s [%s] %.0fx%.0f  %s%s", indent, label,
        region:GetObjectType(), region:GetWidth(), region:GetHeight(),
        table.concat(anchors, " "), text))
end

-- Liste les blocs affichés de `parent` (cadres et textes ; textures aussi si
-- `withTextures`), sur `depth` niveaux
local function DumpChildren(lines, parent, indent, depth, withTextures)
    if #lines > DUMP_MAX_LINES then return end
    local items = {}
    for _, child in ipairs({ parent:GetChildren() }) do table.insert(items, child) end
    for _, region in ipairs({ parent:GetRegions() }) do
        local kind = region:GetObjectType()
        if kind == "FontString" or (withTextures and kind ~= "FontString") then
            table.insert(items, region)
        end
    end
    for _, child in ipairs(items) do
        if child:IsShown() then
            local key = KeyOf(parent, child)
            local isOurs = not key   -- cadres sans nom : souvent ceux des addons
            DumpRegion(lines, indent, key or "(sans nom)", child)
            if depth > 1 and child.GetChildren and not isOurs then
                DumpChildren(lines, child, indent .. "    ", depth - 1, withTextures)
            end
            if #lines > DUMP_MAX_LINES then
                table.insert(lines, indent .. "... (tronqué)")
                return
            end
        end
    end
end

---------------------------------------------------------------------------
-- Adaptation
---------------------------------------------------------------------------

F:RegisterAdapter("ProfessionsFrame", {
    Settings = DB,

    IsActive = function(frame)
        local page = frame.CraftingPage
        if not (page and page:IsShown() and page.RecipeList and page.SchematicForm) then
            return false
        end
        if frame.IsMinimized and frame:IsMinimized() then return false end
        return page.RecipeList:IsShown()
    end,

    -- La poignée du coin ne peut pas reprendre la place donnée à la liste
    MinDelta = function()
        return ListDw(), 0
    end,

    OnReset = function()
        DB().listDw = nil
    end,

    -- Changement d'onglet ou de mode : réappliquer (taille ou zoom seul)
    Setup = function(frame)
        local page = frame.CraftingPage
        if not page then return end
        local function Reapply() F:Apply(frame) end
        page:HookScript("OnShow", Reapply)
        page:HookScript("OnHide", Reapply)
        if page.RecipeList then
            page.RecipeList:HookScript("OnShow", Reapply)
            page.RecipeList:HookScript("OnHide", Reapply)
            splitter = CreateSplitter(frame)
        end
        -- Nouvelle recette : Blizzard replace composants et textes
        local form = page.SchematicForm
        if form and form.Init then
            hooksecurefunc(form, "Init", function(f)
                local ok, err = pcall(LayoutForm, f)
                if not ok then lastFormError = tostring(err) end
                LayoutFormSoon(f)
            end)
        end
    end,

    -- dw = élargissement total : la liste prend listDw, le détail le reste
    Layout = function(frame, dw, dh)
        local page = frame.CraftingPage
        if not page then return end
        local listDw = math.min(ListDw(), dw)
        F.Grow(page.RecipeList, listDw, dh)
        -- Surlignage de la sélection / du survol des lignes de la liste
        currentListDw = listDw
        pcall(HookRows, page)
        pcall(FitAllRows, page)
        F.Grow(page.SchematicForm, dw - listDw, dh)
        QueueListRefresh(page)
        formExtra = dw - listDw
        LayoutForm(page.SchematicForm)
        -- Fond de la page : tout l'agrandissement de la fenêtre
        F.Grow(PageBackground(page), dw, dh)
        -- Barre de rang du métier : remplacée par la nôtre (Metiers\BarreRang.lua),
        -- qui suit la largeur toute seule

        if splitter then
            splitter:SetShown(F:IsSizeMode(frame) and true or false)
            splitter:SetFrameLevel(math.max(page.RecipeList:GetFrameLevel(),
                page.SchematicForm:GetFrameLevel()) + 20)
        end
    end,

    -- Pour /ef debug metiers fenetre
    Describe = function(frame, describe, lines)
        if not frame then return end
        table.insert(lines, "    élargissement de la liste : " .. ListDw())
        table.insert(lines, "    rafraîchissement de la liste : " .. lastRefreshMethod)
        table.insert(lines, string.format("    sélection de la liste : recette %s (événement %s), surlignage remis %d fois, enlevé %d fois",
        tostring(listSelectedID), selectionEventSeen and "reçu" or "jamais reçu", selectionRestores, selectionClears))
        table.insert(lines, string.format("    textures des lignes élargies : %d (+%d, suivi du défilement : %s)",
            rowTexturesSeen, currentListDw, tostring(rowsHooked)))
        -- Détail des textures élargies des lignes visibles (5 lignes max)
        local sb = frame.CraftingPage and frame.CraftingPage.RecipeList
            and frame.CraftingPage.RecipeList.ScrollBox
        local rows = {}
        if sb and sb.ForEachFrame then
            sb:ForEachFrame(function(row) table.insert(rows, row) end)
        end
        local shownRows = 0
        for _, row in ipairs(rows) do
            local texLines = {}
            for _, r in ipairs({ row:GetRegions() }) do
                if r.efNativeW then
                    local p, rel, rp, x, y = r:GetPoint(1)
                    table.insert(texLines, string.format(
                        "        %s : %.0fx%.0f (origine %.0f), %s, alpha %.2f, %s->%s:%s(%.0f,%.0f), image %s, calque %s",
                        KeyOf(row, r) or "(sans nom)", r:GetWidth(), r:GetHeight(), r.efNativeW,
                        r:IsShown() and "affichée" or "cachée", r:GetAlpha(), tostring(p),
                        RelName(rel), tostring(rp), x or 0, y or 0,
                        tostring(r.GetAtlas and r:GetAtlas() or r:GetTexture()), tostring(r:GetDrawLayer())))
                end
            end
            if #texLines > 0 and shownRows < 5 then
                shownRows = shownRows + 1
                local label = row.Label or row.Text
                table.insert(lines, string.format("    ligne %.0fx%.0f \"%s\"", row:GetWidth(), row:GetHeight(),
                    (tostring(label and label.GetText and label:GetText() or "?"):gsub("|", "!"))))
                for _, l in ipairs(texLines) do table.insert(lines, l) end
            end
        end
        describe("ProfessionsFrame", frame)
        local page = frame.CraftingPage
        describe("CraftingPage", page)
        if page then
            describe("RecipeList", page.RecipeList)
            describe("SchematicForm", page.SchematicForm)
        end
        table.insert(lines, "IsMinimized : " .. tostring(frame.IsMinimized and frame:IsMinimized()))
        local BR = EF.BarreRang
        if BR then
            table.insert(lines, "")
            table.insert(lines, "== Notre barre de progression ==")
            table.insert(lines, "activée : " .. tostring(EF.db.metiers.barreRang.enabled)
                .. ", erreur : " .. tostring(BR.lastError or "aucune")
                .. ", métier de base (couleur) : " .. tostring(BR.professionID or "-"))
            local n = 0
            for blizz, ov in pairs(BR.overlays or {}) do
                n = n + 1
                table.insert(lines, string.format("    autre onglet : \"%s\" -> %s, contraste %.1f:1",
                    (tostring(blizz.Rank.Text:GetText() or ""):gsub("|", "!")),
                    ov:IsShown() and "remplacée" or "non remplacée", ov.contrast or 0))
                if blizz:IsVisible() or ov:IsShown() then
                    DumpRegion(lines, "        ", "Blizzard", blizz)
                    table.insert(lines, string.format("            parent %s, niveau %d, alpha %.2f / effectif %.2f",
                        RelName(blizz:GetParent()), blizz:GetFrameLevel(), blizz:GetAlpha(),
                        blizz:GetEffectiveAlpha()))
                    for _, key in ipairs({ "Background", "Fill", "Border" }) do
                        if blizz[key] then DumpRegion(lines, "            ", key, blizz[key]) end
                    end
                    DumpRegion(lines, "        ", "notre barre", ov)
                    table.insert(lines, string.format("            accrochée à %s, visible %s, niveau %d, alpha effectif %.2f, écran %.0f..%.0f",
                        ov.anchor == blizz and "la barre" or (KeyOf(blizz, ov.anchor) or "?"),
                        tostring(ov:IsVisible()), ov:GetFrameLevel(), ov:GetEffectiveAlpha(),
                        ov:GetLeft() or -1, ov:GetRight() or -1))
                    local name = tostring(blizz.Rank.Text:GetText() or ""):match("^%s*(.-)%s*:")
                    if name and BR.ProfessionIDByName then
                        table.insert(lines, string.format("            couleur : \"%s\" -> métier %s",
                            (name:gsub("|", "!")), tostring(BR.ProfessionIDByName(name) or "inconnu")))
                    end
                    -- Éléments affichés par-dessus le centre de notre barre
                    local cx, cy = ov:GetCenter()
                    local covers = {}
                    local function Scan(f, depth)
                        for _, c in ipairs({ f:GetChildren() }) do
                            if c ~= ov and c:IsVisible() then
                                local l, r, b, t = c:GetLeft(), c:GetRight(), c:GetBottom(), c:GetTop()
                                if cx and l and l <= cx and cx <= r and b <= cy and cy <= t
                                        and (c:GetFrameStrata() ~= ov:GetFrameStrata()
                                            or c:GetFrameLevel() >= ov:GetFrameLevel()) then
                                    table.insert(covers, string.format("%s (%s, %s niv %d, %.0fx%.0f)",
                                        KeyOf(f, c) or "?", c:GetObjectType(), c:GetFrameStrata(),
                                        c:GetFrameLevel(), c:GetWidth(), c:GetHeight()))
                                end
                                if depth > 0 then Scan(c, depth - 1) end
                            end
                        end
                    end
                    Scan(frame, 8)
                    table.insert(lines, string.format("            strate %s ; recouverte par : %s",
                        ov:GetFrameStrata(), #covers > 0 and table.concat(covers, " ; ") or "rien"))
                end
            end
            table.insert(lines, "barres des autres onglets recouvertes : " .. n)
            if BR.bar then
                local _, max = BR.bar:GetMinMaxValues()
                table.insert(lines, string.format("valeur %s / %s, texte \"%s\", contraste %.1f:1",
                    tostring(BR.bar:GetValue()), tostring(max),
                    (tostring(BR.bar.fillText:GetText() or ""):gsub("|", "!")), BR.bar.contrast or 0))
                DumpRegion(lines, "", "notre barre", BR.bar)
                table.insert(lines, string.format("    écran : gauche %.0f, droite %.0f, visible %s",
                    BR.bar:GetLeft() or -1, BR.bar:GetRight() or -1, tostring(BR.bar:IsVisible())))
            else
                table.insert(lines, "pas encore créée")
            end
            if page and page.RankBar then
                table.insert(lines, string.format("RankBar Blizzard : écran gauche %.0f, droite %.0f, alpha %.2f",
                    page.RankBar:GetLeft() or -1, page.RankBar:GetRight() or -1, page.RankBar:GetAlpha()))
            end
        end
        table.insert(lines, "")
        table.insert(lines, "== Fenêtre des métiers : éléments de premier niveau (hors pages) ==")
        for _, child in ipairs({ frame:GetChildren() }) do
            local key = KeyOf(frame, child)
            if child:IsShown() and not (key and key:find("Page$")) then
                DumpRegion(lines, "", key or "(sans nom)", child)
            end
        end
        for _, region in ipairs({ frame:GetRegions() }) do
            if region:IsShown() then
                DumpRegion(lines, "", KeyOf(frame, region) or "(sans nom)", region)
            end
        end
        if page then
            table.insert(lines, "")
            table.insert(lines, "== Haut de la page Recettes (CraftingPage, hors liste et détail) ==")
            for _, region in ipairs({ page:GetRegions() }) do
                if region:IsShown() then
                    DumpRegion(lines, "", KeyOf(page, region) or "(sans nom)", region)
                end
            end
            for _, child in ipairs({ page:GetChildren() }) do
                if child ~= page.RecipeList and child ~= page.SchematicForm and child:IsShown() then
                    DumpRegion(lines, "", KeyOf(page, child) or "(sans nom)", child)
                    DumpChildren(lines, child, "    ", child == page.RankBar and 2 or 1,
                        child == page.RankBar)
                end
            end
        end
        if page and page.SchematicForm then
            table.insert(lines, "")
            table.insert(lines, "== Contenu du détail de la recette (SF = SchematicForm) ==")
            DumpChildren(lines, page.SchematicForm, "", 2)

            table.insert(lines, "")
            table.insert(lines, string.format("== Composants : élargissement %d, erreur %s ==",
                formExtra, lastFormError))
            local slots = ReagentSlots(page.SchematicForm)
            table.insert(lines, "Emplacements trouvés : " .. #slots)
            local first = slots[1]
            if first then
                DumpRegion(lines, "", "1er composant", first)
                local name = SlotNameText(first)
                table.insert(lines, "  texte retenu comme nom : "
                    .. (name and (KeyOf(first, name) or "(sans nom)") or "aucun"))
                DumpChildren(lines, first, "    ", 2)
            end
        end
    end,
})
