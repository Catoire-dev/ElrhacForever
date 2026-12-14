-- ElrhacForever - Recherche d'icônes dans la fenêtre des macros
-- Panneau à droite de la fenêtre de choix d'icône (MacroPopupFrame) : recherche,
-- filtres (classe, couleur), mots-clés de l'icône choisie. La grille est filtrée.
-- Une icône correspond à la recherche si chaque mot se trouve dans :
--   - le nom de son fichier (EF.IconesData, généré hors jeu par
--     Outils/generer_icones.py ; mots français traduits par EF.IconesDico) ;
--   - ses couleurs dominantes (même fichier) ;
--   - le nom des sorts qui l'utilisent (analyse de tous les sorts en arrière-plan
--     à la 1re ouverture de la fenêtre, gardée pour la session) ;
--   - ses mots-clés perso (EF.db.global.icones.tags[fileID]).
-- Filtre de classe : classes de l'icône dans EF.IconesData (sorts de classe, de
-- spécialisation, talents et talents JcJ, tirés des tables du jeu hors jeu) ;
-- en complément : grimoire et talents du perso connecté (sorts propres à Forever),
-- sorts de spécialisation lus en jeu, nom de fichier de la classe.
-- Filtre de couleur : couleurs dominantes de EF.IconesData.
-- Filtrage : on remplace GetIconByIndex / GetNumIcons / GetIndexOfIcon de la
-- fenêtre par des versions qui passent par la liste filtrée.

local ADDON_NAME, EF = ...

local I = {}
EF.Icones = I

local SCAN_BUDGET_MS = 4       -- temps d'analyse des sorts par image
local SCAN_GAP = 300000        -- fin de l'analyse après autant d'IDs sans sort
local SCAN_MAX = 3000000
local MAX_NAMES = 12           -- noms de sorts gardés par icône

local function DB()
    return EF.db.global.icones
end

------------------------------------------------------------------------
-- Texte : minuscules sans accents
------------------------------------------------------------------------

local ACCENTS = {
    ["à"] = "a", ["â"] = "a", ["ä"] = "a", ["á"] = "a", ["À"] = "a", ["Â"] = "a", ["Ä"] = "a",
    ["é"] = "e", ["è"] = "e", ["ê"] = "e", ["ë"] = "e", ["É"] = "e", ["È"] = "e", ["Ê"] = "e", ["Ë"] = "e",
    ["î"] = "i", ["ï"] = "i", ["í"] = "i", ["Î"] = "i", ["Ï"] = "i",
    ["ô"] = "o", ["ö"] = "o", ["ó"] = "o", ["Ô"] = "o", ["Ö"] = "o",
    ["ù"] = "u", ["û"] = "u", ["ü"] = "u", ["ú"] = "u", ["Ù"] = "u", ["Û"] = "u", ["Ü"] = "u",
    ["ç"] = "c", ["Ç"] = "c", ["ñ"] = "n", ["Ñ"] = "n",
    ["œ"] = "oe", ["Œ"] = "oe", ["æ"] = "ae", ["Æ"] = "ae",
}

local function Normalize(s)
    s = (s or ""):gsub("[\195\197][\128-\191]", ACCENTS)
    return s:lower()
end
I.Normalize = Normalize

------------------------------------------------------------------------
-- Noms des sorts par icône (analyse en arrière-plan)
------------------------------------------------------------------------

local spellNames = {}  -- [fileID] = " nom1 ; nom2 ; ..."
local nameCount = {}   -- [fileID] = nombre de noms gardés
local scan = { nextID = 1, lastFound = 0, found = 0, running = false, done = false }
I.scan = scan

local function GetSpell(id)
    if C_Spell and C_Spell.GetSpellInfo then
        local info = C_Spell.GetSpellInfo(id)
        if info then return info.name, info.iconID, info.originalIconID end
    elseif _G.GetSpellInfo then  -- ancienne API (repli)
        local name, _, icon, _, _, _, _, orig = _G.GetSpellInfo(id)
        return name, icon, orig
    end
end

local function AddName(icon, name)
    icon = tonumber(icon)
    if not icon or not name or name == "" then return end
    local n = nameCount[icon] or 0
    if n >= MAX_NAMES then return end
    local norm = Normalize(name)
    local cur = spellNames[icon]
    if cur and cur:find(" " .. norm .. " ;", 1, true) then return end
    spellNames[icon] = (cur or "") .. " " .. norm .. " ;"
    nameCount[icon] = n + 1
end

local scanFrame = CreateFrame("Frame")
scanFrame:Hide()
scanFrame:SetScript("OnUpdate", function(self)
    local stop = debugprofilestop() + SCAN_BUDGET_MS
    local id = scan.nextID
    while debugprofilestop() < stop do
        for _ = 1, 200 do
            local name, icon, orig = GetSpell(id)
            if name then
                scan.lastFound = id
                scan.found = scan.found + 1
                AddName(icon, name)
                if orig and orig ~= icon then AddName(orig, name) end
            end
            id = id + 1
        end
        if id > SCAN_MAX or id > scan.lastFound + SCAN_GAP then
            scan.nextID = id
            scan.running = false
            scan.done = true
            self:Hide()
            I:OnScanDone()
            return
        end
    end
    scan.nextID = id
    I:UpdateCount()
end)

function I:StartScan()
    if scan.done or scan.running then return end
    scan.running = true
    scanFrame:Show()
end

function I:ScanProgress()
    if scan.done then return 1 end
    -- Estimation : la fin réelle n'est connue qu'à l'arrivée
    local guess = math.max(scan.lastFound + SCAN_GAP, 500000)
    return math.min(scan.nextID / guess, 0.99)
end

------------------------------------------------------------------------
-- Recherche
------------------------------------------------------------------------

local baseCache = {}  -- [icon] = " mots du nom | couleurs | mots-clés perso"

-- Texte de recherche d'une icône hors noms de sorts
local function BaseText(icon)
    local cached = baseCache[icon]
    if cached then return cached end
    local text
    local id = tonumber(icon)
    local data = id and EF.IconesData and EF.IconesData[id]
    if data then
        local name, colors = data:match("^([^|]*)|([^|]*)")
        text = " " .. (name or data):gsub("[_%-]", " ") .. " | " .. (colors or "")
    elseif type(icon) == "string" then
        -- Chemin de texture : garder le nom du fichier
        local base = icon:lower():gsub("\\", "/"):match("([^/]+)$") or icon:lower()
        text = " " .. base:gsub("%.blp$", ""):gsub("[_%-]", " ") .. " |"
    else
        text = " |"
    end
    local tag = id and DB().tags[id]
    if tag and tag ~= "" then
        text = text .. " | " .. Normalize(tag)
    end
    text = text .. " "
    baseCache[icon] = text
    return text
end

-- Découpe la recherche en mots ; chaque mot = liste de morceaux possibles
local function ParseQuery(text)
    local q = Normalize(text):gsub("[%-'’,;/%.]", " ")
    q = " " .. q:gsub("%s+", " ") .. " "
    local dico = EF.IconesDico or {}
    for phrase, rep in pairs(dico.phrases or {}) do
        q = q:gsub(" " .. phrase .. " ", " " .. rep .. " ")
    end
    local words = {}
    for w in q:gmatch("%S+") do
        -- Mot de 1-2 lettres : seulement en début de mot (sinon "or" trouve tout)
        local alts = { (#w < 3) and (" " .. w) or w }
        for key, terms in pairs(dico.mots or {}) do
            if key == w or (#w >= 3 and key:sub(1, #w) == w) then
                for _, t in ipairs(terms) do
                    alts[#alts + 1] = t:gsub("^_", " ")
                end
            end
        end
        words[#words + 1] = alts
    end
    return words
end

local function Matches(icon, words)
    local base = BaseText(icon)
    local spells = spellNames[tonumber(icon) or -1]
    for _, alts in ipairs(words) do
        local ok = false
        for _, a in ipairs(alts) do
            if base:find(a, 1, true) or (spells and spells:find(a, 1, true)) then
                ok = true
                break
            end
        end
        if not ok then return false end
    end
    return true
end
I.Matches = Matches


------------------------------------------------------------------------
-- Filtres : couleur et classe
------------------------------------------------------------------------

-- Couleurs détectées par Outils/generer_icones.py (+ teinte de la pastille)
I.COLORS = {
    { "rouge", 0.85, 0.15, 0.15 }, { "orange", 1, 0.55, 0.1 }, { "jaune", 1, 0.85, 0.1 },
    { "vert", 0.2, 0.75, 0.2 }, { "cyan", 0.2, 0.85, 0.85 }, { "bleu", 0.2, 0.4, 1 },
    { "violet", 0.6, 0.3, 0.9 }, { "rose", 1, 0.45, 0.75 }, { "marron", 0.5, 0.3, 0.15 },
    { "noir", 0.05, 0.05, 0.05 }, { "blanc", 0.95, 0.95, 0.95 }, { "gris", 0.5, 0.5, 0.5 },
}

-- Mot du nom de fichier propre à chaque classe (en début de mot : "hunter"
-- ne doit pas trouver "demonhunter")
local CLASS_TOKENS = {
    WARRIOR = " warrior", PALADIN = " paladin", HUNTER = " hunter", ROGUE = " rogue",
    PRIEST = " priest", DEATHKNIGHT = " deathknight", SHAMAN = " shaman", MAGE = " mage",
    WARLOCK = " warlock", MONK = " monk", DRUID = " druid", DEMONHUNTER = " demonhunter",
    EVOKER = " evoker",
}
-- Icônes de classe (fileID, listfile)
local CLASS_ICONS = {
    WARRIOR = 626008, PALADIN = 626003, HUNTER = 626000, ROGUE = 626005, PRIEST = 626004,
    DEATHKNIGHT = 625998, SHAMAN = 626006, MAGE = 626001, WARLOCK = 626007, MONK = 626002,
    DRUID = 625999, DEMONHUNTER = 1260827, EVOKER = 4574311,
}

-- Numéros de classe parcourus : GetNumClasses() donne un NOMBRE de classes, pas
-- le plus grand numéro (numérotation à trous possible : le druide manquait)
local MAX_CLASS_ID = 30

local function ColorsOf(icon)
    local data = EF.IconesData and EF.IconesData[tonumber(icon) or -1]
    return data and (" " .. (data:match("^[^|]*|([^|]*)") or "") .. " ") or ""
end

-- Classes de l'icône d'après les données du jeu (3e champ : "MAGE WARLOCK")
local function ClassesOf(icon)
    local data = EF.IconesData and EF.IconesData[tonumber(icon) or -1]
    return data and (" " .. (data:match("^[^|]*|[^|]*|(.*)$") or "") .. " ") or ""
end

-- Complément en jeu des classes de EF.IconesData : sorts des spécialisations
-- (toutes les classes), grimoire et talents du personnage connecté
local classIcons = {}   -- [classFile] = { [fileID] = true }
local classCollected = false

local function SpellIcon(spellID)
    if C_Spell and C_Spell.GetSpellTexture then
        return C_Spell.GetSpellTexture(spellID)
    elseif _G.GetSpellTexture then
        return _G.GetSpellTexture(spellID)
    end
end

local function AddClassSpell(classFile, spellID)
    if not classFile or not spellID then return end
    local icon, orig = SpellIcon(spellID)
    local t = classIcons[classFile] or {}
    classIcons[classFile] = t
    if tonumber(icon) then t[tonumber(icon)] = true end
    if tonumber(orig) then t[tonumber(orig)] = true end
end

local function CollectClassIcons()
    if classCollected then return end
    classCollected = true
    -- Sorts de spécialisation de toutes les classes
    pcall(function()
        for classID = 1, MAX_CLASS_ID do
            local _, _, classFile = pcall(GetClassInfo, classID)
            local NumSpecs = (C_SpecializationInfo and C_SpecializationInfo.GetNumSpecializationsForClassID)
                or _G.GetNumSpecializationsForClassID
            local n = classFile and NumSpecs and NumSpecs(classID) or 0
            for i = 1, n do
                local specID = GetSpecializationInfoForClassID(classID, i)
                if specID and C_SpecializationInfo and C_SpecializationInfo.GetSpellsDisplay then
                    local ok, spells = pcall(C_SpecializationInfo.GetSpellsDisplay, specID)
                    if ok and type(spells) == "table" then
                        for _, spellID in ipairs(spells) do AddClassSpell(classFile, spellID) end
                    end
                end
                if GetSpecializationSpells then
                    local res = { pcall(GetSpecializationSpells, i, nil, nil, classID) }
                    if res[1] then
                        for k = 2, #res, 2 do AddClassSpell(classFile, res[k]) end
                    end
                end
            end
        end
    end)
    local _, myClass = UnitClass("player")
    -- Grimoire du personnage (sauf la 1re ligne « Général »)
    pcall(function()
        local SB = C_SpellBook
        local bank = Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player
        for line = 2, SB.GetNumSpellBookSkillLines() do
            local info = SB.GetSpellBookSkillLineInfo(line)
            if info and not info.shouldHide then
                for idx = info.itemIndexOffset + 1, info.itemIndexOffset + info.numSpellBookItems do
                    local item = SB.GetSpellBookItemInfo(idx, bank)
                    if item and item.spellID then AddClassSpell(myClass, item.spellID) end
                end
            end
        end
    end)
    -- Arbre de talents du personnage (toutes les spécialisations de l'arbre actif)
    pcall(function()
        local configID = C_ClassTalents.GetActiveConfigID()
        local config = configID and C_Traits.GetConfigInfo(configID)
        for _, treeID in ipairs(config and config.treeIDs or {}) do
            for _, nodeID in ipairs(C_Traits.GetTreeNodes(treeID) or {}) do
                local node = C_Traits.GetNodeInfo(configID, nodeID)
                for _, entryID in ipairs(node and node.entryIDs or {}) do
                    local entry = C_Traits.GetEntryInfo(configID, entryID)
                    local def = entry and entry.definitionID and C_Traits.GetDefinitionInfo(entry.definitionID)
                    if def and def.spellID then AddClassSpell(myClass, def.spellID) end
                end
            end
        end
    end)
end

local function MatchesClass(icon, classFile)
    local id = tonumber(icon)
    if ClassesOf(icon):find(" " .. classFile .. " ", 1, true) then return true end
    if id and classIcons[classFile] and classIcons[classFile][id] then return true end
    return BaseText(icon):find(CLASS_TOKENS[classFile] or "\0", 1, true) ~= nil
end

------------------------------------------------------------------------
-- Fenêtres de choix d'icône (macros, gestionnaire d'équipement)
-- Chaque fenêtre (« cible ») a son panneau et ses filtres ; l'analyse des
-- sorts et les mots-clés perso sont communs.
------------------------------------------------------------------------

local PANEL_W = 236

-- Fenêtres prises en charge : nom global du cadre, nom de notre panneau
I.TARGETS = {
    { key = "macro", frame = "MacroPopupFrame", panelName = "ElrhacForeverIconSearch",
      label = "macros" },
    { key = "equipement", frame = "GearManagerPopupFrame", panelName = "ElrhacForeverIconSearchGear",
      label = "gestionnaire d'équipement" },
}

local function Active(t)
    local f = t.filter
    return EF.db and DB().recherche
        and (f.query:find("%S") ~= nil or f.class ~= nil or f.color ~= nil)
end

-- Liste filtrée (nil = pas de filtre), reconstruite si la fenêtre a changé de liste
local function Filtered(t)
    local self, orig, f = t.popup, t.orig, t.filter
    -- La liste des icônes n'existe qu'une fois la fenêtre ouverte
    if not Active(t) or not self.iconDataProvider then return nil end
    local total = orig.GetNumIcons(self) or 0
    local key = table.concat({ tostring(self.iconDataProvider), total, f.query,
        f.class or "", f.color or "" }, "|")
    if t.filtered and t.filterKey == key then return t.filtered end
    local words = ParseQuery(f.query)
    local color = f.color and (" " .. f.color .. " ")
    local list, pos = {}, {}
    for i = 1, total do
        local icon = orig.GetIconByIndex(self, i)
        if icon
            and (not color or ColorsOf(icon):find(color, 1, true))
            and (not f.class or MatchesClass(icon, f.class))
            and Matches(icon, words) then
            list[#list + 1] = i
            pos[i] = #list
        end
    end
    list.pos = pos
    list.total = total
    t.filtered, t.filterKey = list, key
    return list
end

local function Invalidate(t)
    t.filtered, t.filterKey = nil, nil
end

local function CurrentIcon(t)
    local area = t.popup and t.popup.BorderBox and t.popup.BorderBox.SelectedIconArea
    local btn = area and area.SelectedIconButton
    if btn and btn.GetIconTexture then return btn:GetIconTexture() end
end

local function UpdateCount(t)
    if not t.panel then return end
    local text
    if Active(t) and t.filtered then
        text = ("%d icônes trouvées sur %d"):format(#t.filtered, t.filtered.total)
    else
        local total = t.popup.iconDataProvider and t.orig.GetNumIcons(t.popup)
        text = total and ("%d icônes"):format(total) or ""
    end
    if scan.running then
        text = text .. ("\n|cff999999Analyse des sorts : %d %%|r"):format(I:ScanProgress() * 100)
    end
    t.panel.count:SetText(text)
end

-- Boutons de filtre (classe / couleur) : choisi = cadre doré, autres grisés
local function UpdateFilterButtons(t)
    local p, f = t.panel, t.filter
    if not p then return end
    for _, b in ipairs(p.classButtons) do
        local sel = f.class == b.key
        b.border:SetShown(sel)
        b.icon:SetDesaturated(f.class ~= nil and not sel)
        b.icon:SetAlpha((f.class == nil or sel) and 1 or 0.45)
    end
    for _, b in ipairs(p.colorButtons) do
        local sel = f.color == b.key
        b.border:SetShown(sel)
        b:SetAlpha((f.color == nil or sel) and 1 or 0.35)
    end
    p.clearBtn:SetEnabled(Active(t) and true or false)
end

-- Réaffiche la grille avec le filtre actuel en gardant l'icône choisie
local function Refresh(t)
    local popup = t.popup
    if not popup or not popup:IsShown() then return end
    Invalidate(t)
    local sel = popup.IconSelector
    if sel and sel.SetSelectionsDataProvider then
        sel:SetSelectionsDataProvider(
            function(i) return popup:GetIconByIndex(i) end,
            function() return popup:GetNumIcons() end)
    end
    local icon = CurrentIcon(t)
    if sel and sel.SetSelectedIndex then
        sel:SetSelectedIndex(icon and popup.GetIndexOfIcon and popup:GetIndexOfIcon(icon) or nil)
    end
    if sel and sel.UpdateSelections then sel:UpdateSelections() end
    if sel and sel.ScrollToSelectedIndex and sel.GetSelectedIndex and sel:GetSelectedIndex() then
        sel:ScrollToSelectedIndex()
    elseif sel and sel.ScrollBox and sel.ScrollBox.ScrollToBegin then
        sel.ScrollBox:ScrollToBegin()
    end
    UpdateCount(t)
    UpdateFilterButtons(t)
end

local function RefreshSoon(t)
    t.pending = (t.pending or 0) + 1
    local token = t.pending
    C_Timer.After(0.15, function()
        if token == t.pending then Refresh(t) end
    end)
end

local function ForEachTarget(fn)
    for _, t in ipairs(I.TARGETS) do
        if t.popup then fn(t) end
    end
end

-- Description d'une icône : lignes { titre, texte }
local function DescribeIcon(icon)
    local id = tonumber(icon)
    local lines = {}
    local data = id and EF.IconesData and EF.IconesData[id]
    if data then
        local name, colors = data:match("^([^|]*)|([^|]*)")
        lines[#lines + 1] = { "Fichier", (name and name ~= "") and name or "inconnu" }
        lines[#lines + 1] = { "Couleurs", (colors and colors ~= "") and colors or "inconnues" }
    else
        lines[#lines + 1] = { "Fichier", "inconnu (" .. tostring(icon) .. ")" }
    end
    local classes = {}
    for classFile in pairs(CLASS_TOKENS) do
        if icon and MatchesClass(icon, classFile) then
            classes[#classes + 1] = (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[classFile]) or classFile
        end
    end
    if #classes > 0 then
        table.sort(classes)
        lines[#lines + 1] = { "Classe", table.concat(classes, ", ") }
    end
    local spells = id and spellNames[id]
    if spells then
        lines[#lines + 1] = { "Sorts", (spells:gsub("^ ", ""):gsub(" ;$", ""):gsub(" ; ", ", ")) }
    elseif not scan.done then
        lines[#lines + 1] = { "Sorts", "analyse en cours…" }
    end
    local tag = id and DB().tags[id]
    lines[#lines + 1] = { "Mots-clés perso", (tag and tag ~= "") and tag or "aucun" }
    return lines
end

local function UpdateSelected(t, force)
    if not t.panel then return end
    local icon = CurrentIcon(t)
    if icon == t.lastSelected and not force then return end
    t.lastSelected = icon
    t.panel.selIcon:SetTexture(icon or 134400)
    local out = {}
    for _, l in ipairs(DescribeIcon(icon)) do
        out[#out + 1] = "|cffffd100" .. l[1] .. " :|r " .. l[2]
    end
    t.panel.selText:SetText(table.concat(out, "\n"))
    t.panel.tagBtn:SetEnabled(tonumber(icon) ~= nil)
end

function I:UpdateCount()
    ForEachTarget(UpdateCount)
end

function I:Refresh()
    ForEachTarget(Refresh)
end

function I:UpdateSelected(force)
    ForEachTarget(function(t) UpdateSelected(t, force) end)
end

function I:OnScanDone()
    ForEachTarget(function(t)
        UpdateCount(t)
        if Active(t) then Refresh(t) end
        UpdateSelected(t, true)
    end)
end

-- Mots-clés perso de l'icône choisie (data = fileID)
StaticPopupDialogs["ELRHACFOREVER_ICON_TAGS"] = {
    text = "Mots-clés perso de cette icône (séparés par des espaces) :",
    button1 = ACCEPT,
    button2 = CANCEL,
    hasEditBox = true,
    editBoxWidth = 260,
    OnShow = function(self, data)
        local eb = self.editBox or self.EditBox
        eb:SetText(DB().tags[data] or "")
        eb:HighlightText()
        eb:SetFocus()
    end,
    OnAccept = function(self, data)
        local eb = self.editBox or self.EditBox
        local text = strtrim(eb:GetText() or "")
        DB().tags[data] = text ~= "" and text or nil
        baseCache[data] = nil
        I:Refresh()
        I:UpdateSelected(true)
    end,
    EditBoxOnEnterPressed = function(self)
        local parent = self:GetParent()
        StaticPopupDialogs.ELRHACFOREVER_ICON_TAGS.OnAccept(parent, parent.data)
        parent:Hide()
    end,
    EditBoxOnEscapePressed = function(self) self:GetParent():Hide() end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
}

local function FilterButton(parent, size, onClick, onEnter)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(size, size)
    b.border = b:CreateTexture(nil, "BACKGROUND")
    b.border:SetPoint("TOPLEFT", -2, 2)
    b.border:SetPoint("BOTTOMRIGHT", 2, -2)
    b.border:SetColorTexture(1, 0.82, 0, 1)
    b.border:Hide()
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    b:SetScript("OnClick", onClick)
    b:SetScript("OnEnter", onEnter)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return b
end

local function SectionTitle(parent, text, anchor, y)
    local fs = parent:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    fs:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, y)
    fs:SetText(text)
    return fs
end

local function ClearFilters(t)
    local f = t.filter
    f.class, f.color, f.query = nil, nil, ""
    if t.panel then t.panel.search:SetText("") end
    Refresh(t)
end

local function BuildPanel(t)
    local popup = t.popup
    local f = t.filter
    local p = CreateFrame("Frame", t.panelName, popup, "BackdropTemplate")
    t.panel = p
    p:SetWidth(PANEL_W)
    p:SetPoint("TOPLEFT", popup, "TOPRIGHT", -2, 0)
    p:SetPoint("BOTTOMLEFT", popup, "BOTTOMRIGHT", -2, 0)
    p:SetBackdrop({
        bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 16,
        insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
    p:SetBackdropBorderColor(0.8, 0.65, 0.3)
    p:EnableMouse(true)

    local PAD = 14
    local inner = PANEL_W - 2 * PAD

    local title = p:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", PAD, -14)
    title:SetText("Recherche d'icône")

    -- Zone de recherche
    local ok, box = pcall(CreateFrame, "EditBox", nil, p, "SearchBoxTemplate")
    if not ok then box = CreateFrame("EditBox", nil, p, "InputBoxTemplate") end
    p.search = box
    box:SetSize(inner - 4, 22)
    box:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 6, -10)
    box:SetAutoFocus(false)
    if box.Instructions then box.Instructions:SetText("Sort, couleur, forme…") end
    box:HookScript("OnTextChanged", function(self)
        if box.Instructions then box.Instructions:SetShown(self:GetText() == "") end
        local text = self:GetText() or ""
        if text == f.query then return end
        f.query = text
        RefreshSoon(t)
    end)
    box:HookScript("OnEnterPressed", function(self) self:ClearFocus() end)
    box:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Rechercher une icône")
        GameTooltip:AddLine("Par nom de sort, couleur (rouge, bleu, doré...), forme ou objet "
            .. "(crâne, croix, épée, flamme...), en français ou en anglais. "
            .. "Plusieurs mots : l'icône doit correspondre à tous.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    box:HookScript("OnLeave", function() GameTooltip:Hide() end)

    p.count = p:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    p.count:SetPoint("TOPLEFT", box, "BOTTOMLEFT", -6, -6)
    p.count:SetWidth(inner)
    p.count:SetJustifyH("LEFT")

    -- Filtre : classe
    local classTitle = SectionTitle(p, "Classe", p.count, -26)
    p.classButtons = {}
    local SIZE, GAP, PER_ROW = 26, 4, 7
    local classes = {}
    for classID = 1, MAX_CLASS_ID do
        local okInfo, name, classFile = pcall(GetClassInfo, classID)
        if okInfo and classFile and CLASS_TOKENS[classFile] then
            classes[#classes + 1] = { name = name, file = classFile }
        end
    end
    for i, c in ipairs(classes) do
        local b = FilterButton(p, SIZE,
            function(self)
                f.class = (f.class ~= self.key) and self.key or nil
                CollectClassIcons()
                Refresh(t)
            end,
            function(self)
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                local color = C_ClassColor and C_ClassColor.GetClassColor(c.file)
                GameTooltip:AddLine(color and color:WrapTextInColorCode(c.name) or c.name)
                GameTooltip:AddLine("Icônes des sorts de cette classe : sorts de base, de "
                    .. "spécialisation, talents et talents JcJ (plus, pour ton personnage, son "
                    .. "grimoire et ses talents), et icônes dont le nom de fichier désigne la "
                    .. "classe. Clic à nouveau : retirer le filtre.", 1, 1, 1, true)
                GameTooltip:Show()
            end)
        b.key = c.file
        b.icon:SetTexture(CLASS_ICONS[c.file] or 134400)
        b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        local row, col = math.floor((i - 1) / PER_ROW), (i - 1) % PER_ROW
        b:SetPoint("TOPLEFT", classTitle, "BOTTOMLEFT", 2 + col * (SIZE + GAP), -8 - row * (SIZE + GAP))
        p.classButtons[i] = b
    end
    local classRows = math.max(1, math.ceil(#classes / PER_ROW))

    -- Filtre : couleur dominante
    local colorTitle = SectionTitle(p, "Couleur", classTitle, -(8 + classRows * (SIZE + GAP) + 10))
    p.colorButtons = {}
    PER_ROW = 6
    for i, c in ipairs(I.COLORS) do
        local b = FilterButton(p, SIZE,
            function(self)
                f.color = (f.color ~= self.key) and self.key or nil
                Refresh(t)
            end,
            function(self)
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:AddLine((c[1]:gsub("^%l", string.upper)))
                GameTooltip:AddLine("Icônes où cette couleur domine (calculée sur l'image). "
                    .. "Clic à nouveau : retirer le filtre.", 1, 1, 1, true)
                GameTooltip:Show()
            end)
        b.key = c[1]
        b.icon:SetColorTexture(c[2], c[3], c[4])
        -- liseré sombre pour distinguer noir / blanc du fond
        b.icon:ClearAllPoints()
        b.icon:SetPoint("TOPLEFT", 1, -1)
        b.icon:SetPoint("BOTTOMRIGHT", -1, 1)
        local edge = b:CreateTexture(nil, "BORDER")
        edge:SetAllPoints()
        edge:SetColorTexture(0.35, 0.35, 0.35)
        local row, col = math.floor((i - 1) / PER_ROW), (i - 1) % PER_ROW
        b:SetPoint("TOPLEFT", colorTitle, "BOTTOMLEFT", 2 + col * (SIZE + 8), -8 - row * (SIZE + GAP))
        p.colorButtons[i] = b
    end
    local colorRows = math.ceil(#I.COLORS / PER_ROW)

    -- Effacer recherche et filtres
    local clear = CreateFrame("Button", nil, p, "UIPanelButtonTemplate")
    p.clearBtn = clear
    clear:SetSize(inner, 22)
    clear:SetPoint("TOPLEFT", colorTitle, "BOTTOMLEFT", 0, -(8 + colorRows * (SIZE + GAP) + 8))
    clear:SetText("Tout effacer")
    clear:SetScript("OnClick", function() ClearFilters(t) end)

    -- Icône choisie : mots-clés connus
    local selTitle = SectionTitle(p, "Icône choisie", clear, -14)
    p.selIcon = p:CreateTexture(nil, "ARTWORK")
    p.selIcon:SetSize(36, 36)
    p.selIcon:SetPoint("TOPLEFT", selTitle, "BOTTOMLEFT", 0, -6)

    local tagBtn = CreateFrame("Button", nil, p, "UIPanelButtonTemplate")
    p.tagBtn = tagBtn
    tagBtn:SetHeight(22)
    tagBtn:SetPoint("LEFT", p.selIcon, "RIGHT", 8, 0)
    tagBtn:SetPoint("RIGHT", p, "RIGHT", -PAD, 0)
    tagBtn:SetText("Mots-clés perso…")
    tagBtn:SetScript("OnClick", function()
        local icon = tonumber(CurrentIcon(t))
        if icon then StaticPopup_Show("ELRHACFOREVER_ICON_TAGS", nil, nil, icon) end
    end)
    tagBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Mots-clés perso")
        GameTooltip:AddLine("Ajoute tes propres mots à l'icône choisie : la recherche les "
            .. "trouvera ensuite (enregistrés pour tous tes personnages, communs aux macros "
            .. "et au gestionnaire d'équipement).", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    tagBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

    p.selText = p:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    p.selText:SetPoint("TOPLEFT", p.selIcon, "BOTTOMLEFT", 0, -8)
    p.selText:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", -PAD, PAD)
    p.selText:SetJustifyH("LEFT")
    p.selText:SetJustifyV("TOP")
    p.selText:SetWordWrap(true)

    -- Suivi de l'icône choisie (pas d'événement : comparaison régulière)
    local elapsed = 0
    p:SetScript("OnUpdate", function(_, dt)
        elapsed = elapsed + dt
        if elapsed < 0.2 then return end
        elapsed = 0
        UpdateSelected(t)
    end)
end

-- Affiche / cache le panneau d'une fenêtre selon l'option
local function ApplyTarget(t)
    local on = DB().recherche and true or false
    t.panel:SetShown(on)
    local f = t.filter
    if not on and (f.query ~= "" or f.class or f.color) then
        ClearFilters(t)
    end
    UpdateCount(t)
    UpdateFilterButtons(t)
    UpdateSelected(t, true)
end

function I:Apply()
    ForEachTarget(ApplyTarget)
end

local function Setup(t)
    local popup = _G[t.frame]
    if t.popup or not popup then return end
    if not (popup.GetIconByIndex and popup.GetNumIcons) then return end
    t.popup = popup
    t.filter = { query = "", class = nil, color = nil }
    local orig = {
        GetIconByIndex = popup.GetIconByIndex,
        GetNumIcons = popup.GetNumIcons,
        GetIndexOfIcon = popup.GetIndexOfIcon,
    }
    t.orig = orig

    popup.GetIconByIndex = function(self, index)
        local list = Filtered(t)
        if list then
            index = list[index]
            if not index then return nil end
        end
        return orig.GetIconByIndex(self, index)
    end
    popup.GetNumIcons = function(self)
        local list = Filtered(t)
        if list then return #list end
        return orig.GetNumIcons(self)
    end
    if orig.GetIndexOfIcon then
        popup.GetIndexOfIcon = function(self, icon)
            local index = orig.GetIndexOfIcon(self, icon)
            local list = Filtered(t)
            if list and index then return list.pos[index] end
            return index
        end
    end
    if popup.SetIconFilter then
        hooksecurefunc(popup, "SetIconFilter", function()
            Invalidate(t)
            if Active(t) then C_Timer.After(0, function() Refresh(t) end) end
        end)
    end

    BuildPanel(t)

    popup:HookScript("OnShow", function()
        ApplyTarget(t)
        if DB().recherche then
            I:StartScan()
            CollectClassIcons()
        end
        C_Timer.After(0, function() UpdateCount(t) UpdateSelected(t, true) end)
    end)
    popup:HookScript("OnHide", function()
        local f = t.filter
        f.query, f.class, f.color = "", nil, nil
        Invalidate(t)
        t.panel.search:SetText("")
        UpdateFilterButtons(t)
    end)
    ApplyTarget(t)
    if popup:IsShown() and DB().recherche then
        I:StartScan()
        CollectClassIcons()
    end
end

------------------------------------------------------------------------
-- Diagnostic : /ef debug icones
------------------------------------------------------------------------

function I:Debug()
    local out = {}
    local function add(...) out[#out + 1] = table.concat({ ... }, " ") end
    local n = 0
    for _ in pairs(EF.IconesData or {}) do n = n + 1 end
    add("Données d'icônes (fichier généré) :", n)
    add("Option recherche :", tostring(DB().recherche))
    add(("Analyse des sorts : %s, ID %d, %d sorts, dernier trouvé %d"):format(
        scan.done and "terminée" or (scan.running and "en cours" or "pas commencée"),
        scan.nextID, scan.found, scan.lastFound))
    local withNames = 0
    for _ in pairs(spellNames) do withNames = withNames + 1 end
    add("Icônes avec des noms de sorts :", withNames)
    local perClass = {}
    for classFile, tbl in pairs(classIcons) do
        local c = 0
        for _ in pairs(tbl) do c = c + 1 end
        perClass[#perClass + 1] = classFile .. "=" .. c
    end
    table.sort(perClass)
    add("Icônes de sorts par classe (en jeu) :", classCollected and table.concat(perClass, ", ") or "pas encore collectées")

    for _, t in ipairs(I.TARGETS) do
        add("")
        local mp = _G[t.frame]
        add(("== %s (%s) : existe %s, accroché %s"):format(t.label, t.frame,
            tostring(mp ~= nil), tostring(t.popup ~= nil)))
        if mp then
            local border = mp.BorderBox
            add("  BorderBox :", tostring(border ~= nil),
                "SelectedIconArea :", tostring(border and border.SelectedIconArea ~= nil),
                "GetIconByIndex :", tostring(mp.GetIconByIndex ~= nil))
            add("  IconSelector :", tostring(mp.IconSelector ~= nil),
                "SetSelectionsDataProvider :", tostring(mp.IconSelector and mp.IconSelector.SetSelectionsDataProvider ~= nil),
                "SetSelectedIndex :", tostring(mp.IconSelector and mp.IconSelector.SetSelectedIndex ~= nil))
            add("  iconDataProvider :", tostring(mp.iconDataProvider ~= nil),
                "GetIndexOfIcon :", tostring(mp.GetIndexOfIcon ~= nil),
                "SetIconFilter :", tostring(mp.SetIconFilter ~= nil))
        end
        if t.popup then
            local p = t.panel
            add(("  Panneau : %s, %dx%d"):format(p:IsShown() and "affiché" or "caché",
                p:GetWidth() or 0, p:GetHeight() or 0))
            local f = t.filter
            add("  Filtres :", "recherche = '" .. f.query .. "', classe =", tostring(f.class),
                ", couleur =", tostring(f.color))
            if f.query ~= "" then
                for i, alts in ipairs(ParseQuery(f.query)) do
                    add("    mot " .. i .. " :", "'" .. table.concat(alts, "' '") .. "'")
                end
            end
            if mp.iconDataProvider then
                local total = t.orig.GetNumIcons(mp) or 0
                local known, typesSeen = 0, {}
                for i = 1, total do
                    local icon = t.orig.GetIconByIndex(mp, i)
                    typesSeen[type(icon)] = (typesSeen[type(icon)] or 0) + 1
                    if EF.IconesData and EF.IconesData[tonumber(icon) or -1] then known = known + 1 end
                end
                local types = {}
                for k, v in pairs(typesSeen) do types[#types + 1] = k .. "=" .. v end
                add(("  Icônes de la liste : %d (%s), connues des données : %d"):format(
                    total, table.concat(types, ", "), known))
                add("  Premières icônes :")
                for i = 1, math.min(total, 8) do
                    local parts = {}
                    for _, l in ipairs(DescribeIcon(t.orig.GetIconByIndex(mp, i))) do
                        parts[#parts + 1] = l[1] .. " : " .. l[2]
                    end
                    add("    " .. i .. ". " .. table.concat(parts, " / "))
                end
            else
                add("  (fenêtre jamais ouverte : liste des icônes pas encore créée)")
            end
        end
    end
    EF:ShowCopyWindow("Recherche d'icônes", table.concat(out, "\n"))
end

------------------------------------------------------------------------
-- Accrochage : l'interface des macros est chargée à la demande, la fenêtre
-- d'équipement avec la fiche du personnage ; on réessaie à chaque chargement
------------------------------------------------------------------------

local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:RegisterEvent("PLAYER_LOGIN")
loader:SetScript("OnEvent", function(self)
    if not EF.db then return end
    local all = true
    for _, t in ipairs(I.TARGETS) do
        Setup(t)
        if not t.popup then all = false end
    end
    if all then self:UnregisterAllEvents() end
end)
