-- ElrhacForever - Sorts : fenêtre de configuration des buffs traqués
-- (ElrhacForeverBuffsConfig, ouverte depuis l'onglet « Sorts et compétences »
-- ou par /ef buffs).
--   - en haut : les buffs traqués (case = actif, croix = supprimer) ;
--   - en bas : ajout d'un buff, par recherche (nom ou n° de sort : grimoire du
--     perso d'abord, puis tous les sorts du jeu, analysés en arrière-plan) ou
--     par Maj + clic sur un sort du grimoire (ou glisser un sort sur la zone de
--     recherche) pendant que la fenêtre est ouverte : le sort est alors proposé
--     en tête des résultats.

local ADDON_NAME, EF = ...

local C = {}
EF.BuffsConfig = C

local B -- EF.Buffs (chargé avant)

local WIDTH, HEIGHT = 560, 580
local ROW_H = 26
local MAX_RESULTS = 60
local SCAN_BUDGET_MS = 6
local SCAN_GAP = 200000     -- fin de l'analyse : autant d'IDs de suite sans sort
local SCAN_MAX = 2000000

local f -- la fenêtre

------------------------------------------------------------------------
-- Widgets
------------------------------------------------------------------------

local function CreateScroll(parent, top, height)
    local scroll = CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 14, top)
    scroll:SetPoint("RIGHT", parent, "RIGHT", -34, 0)
    scroll:SetHeight(height)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(WIDTH - 50, 1)
    scroll:SetScrollChild(content)
    -- Fond léger pour voir la zone
    local bg = parent:CreateTexture(nil, "BACKGROUND", nil, 1)
    bg:SetPoint("TOPLEFT", scroll, "TOPLEFT", -4, 4)
    bg:SetPoint("BOTTOMRIGHT", scroll, "BOTTOMRIGHT", 4, -4)
    bg:SetColorTexture(0, 0, 0, 0.35)
    scroll.content = content
    scroll.rows = {}
    return scroll
end

local function SpellTooltip(self)
    if not self.spellID then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if not pcall(GameTooltip.SetSpellByID, GameTooltip, self.spellID) then
        GameTooltip:AddLine(B.SpellName(self.spellID) or "?")
    end
    if self.extra then GameTooltip:AddLine(self.extra, 0.6, 0.8, 1, true) end
    GameTooltip:Show()
end

local function BaseRow(scroll, i)
    local row = CreateFrame("Frame", nil, scroll.content)
    row:SetHeight(ROW_H)
    row:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
    row:SetPoint("RIGHT", scroll.content, "RIGHT")
    row.hl = row:CreateTexture(nil, "BACKGROUND")
    row.hl:SetAllPoints()
    row.hl:SetColorTexture(1, 1, 1, i % 2 == 0 and 0.04 or 0)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(ROW_H - 4, ROW_H - 4)
    row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    -- Zone de survol (infobulle du sort) sur l'icône et le nom
    row.hover = CreateFrame("Frame", nil, row)
    row.hover:SetScript("OnEnter", SpellTooltip)
    row.hover:SetScript("OnLeave", function() GameTooltip:Hide() end)
    row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    row.name:SetJustifyH("LEFT")
    row.name:SetWordWrap(false)
    scroll.rows[i] = row
    return row
end

------------------------------------------------------------------------
-- Liste des buffs traqués
------------------------------------------------------------------------

local function TrackedRow(i)
    local scroll = f.tracked
    if scroll.rows[i] then return scroll.rows[i] end
    local row = BaseRow(scroll, i)

    row.check = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
    row.check:SetSize(22, 22)
    row.check:SetPoint("LEFT", 2, 0)
    row.check:SetScript("OnClick", function(self)
        local e = B:List()[row.index]
        if e then e.actif = self:GetChecked() and true or false end
        B:Changed()
    end)
    row.check:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Traquer ce buff")
        GameTooltip:AddLine("Décoché : gardé dans la liste mais plus surveillé.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    row.check:SetScript("OnLeave", function() GameTooltip:Hide() end)

    row.icon:SetPoint("LEFT", row.check, "RIGHT", 4, 0)

    row.del = CreateFrame("Button", nil, row, "UIPanelCloseButton")
    row.del:SetSize(24, 24)
    row.del:SetPoint("RIGHT", -2, 0)
    row.del:SetScript("OnClick", function()
        local e = B:List()[row.index]
        if not e then return end
        EF:Print("Buff retiré de la liste : " .. (B:EntryName(e)))
        B:Remove(row.index)
    end)
    row.del:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Ne plus traquer ce buff")
        GameTooltip:AddLine("Un buff par défaut supprimé revient avec « Rétablir les buffs par défaut ».",
            1, 1, 1, true)
        GameTooltip:Show()
    end)
    row.del:SetScript("OnLeave", function() GameTooltip:Hide() end)

    row.status = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    row.status:SetPoint("RIGHT", row.del, "LEFT", -4, 0)
    row.status:SetJustifyH("RIGHT")
    row.status:SetWidth(130)

    -- Buff ignoré (clic droit sur son icône) : clic sur l'état = annuler
    row.statusBtn = CreateFrame("Button", nil, row)
    row.statusBtn:SetAllPoints(row.status)
    row.statusBtn:SetScript("OnClick", function()
        local e = B:List()[row.index]
        if e and B:IgnoredFor(e) then B:Unignore(e) end
    end)
    row.statusBtn:SetScript("OnEnter", function(self)
        local e = B:List()[row.index]
        if not (e and B:IgnoredFor(e)) then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Buff ignoré")
        GameTooltip:AddLine("Ignoré par un clic droit sur son icône : plus de rappel pour ce "
            .. "personnage pendant la durée réglée dans les options (onglet Sorts et compétences), "
            .. "ou jusqu'à ce que tu le lances. Clic : ne plus l'ignorer.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    row.statusBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

    row.name:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
    row.name:SetPoint("RIGHT", row.status, "LEFT", -6, 0)
    row.hover:SetPoint("TOPLEFT", row.icon, "TOPLEFT")
    row.hover:SetPoint("BOTTOMRIGHT", row.name, "BOTTOMRIGHT")
    return row
end

local function ClassName(classFile)
    return classFile and (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[classFile] or classFile)
end

local function ClassLabel(classFile)
    local name = ClassName(classFile)
    if not name then return nil end
    local color = (C_ClassColor and C_ClassColor.GetClassColor and C_ClassColor.GetClassColor(classFile))
        or (RAID_CLASS_COLORS and RAID_CLASS_COLORS[classFile])
    if color and color.GenerateHexColor then
        return "|c" .. color:GenerateHexColor() .. name .. "|r"
    end
    return name
end

-- Entrées à afficher (filtre « ma classe uniquement »), triées par classe
-- (nom affiché ; sans classe = à la fin) puis par nom
local function SortedView()
    local list, view = B:List(), {}
    local _, myClass = UnitClass("player")
    local onlyMine = B.Settings().maClasse ~= false
    for i, e in ipairs(list) do
        if not onlyMine or e.classe == myClass or B.IsGlobal(e) then
            table.insert(view, {
                index = i, entry = e,
                cls = B.Normalize(ClassName(e.classe) or "\255"),   -- sans classe : à la fin
                name = B.Normalize((B:EntryName(e))),
            })
        end
    end
    table.sort(view, function(a, b)
        if a.cls ~= b.cls then return a.cls < b.cls end
        if a.name ~= b.name then return a.name < b.name end
        return a.index < b.index
    end)
    return view, #list
end

function C:RefreshTracked()
    local view, total = SortedView()
    local active = 0
    for i, v in ipairs(view) do
        local e = v.entry
        local row = TrackedRow(i)
        row.index = v.index
        local main, alt = B:EntryName(e)
        local known = B:KnownSpell(e)
        local shown = known or e.sorts[1]
        row.icon:SetTexture(B.SpellIcon(shown) or 134400)
        row.icon:SetDesaturated(not known)
        row.name:SetText(main .. (alt and ("  |cff999999" .. alt .. "|r") or ""))
        row.name:SetTextColor(known and 1 or 0.6, known and 1 or 0.6, known and 1 or 0.6)
        row.check:SetChecked(e.actif ~= false)
        local global = B.IsGlobal(e)
        local cls = global and "|cffaaaaaaGlobal|r" or ClassLabel(e.classe)
        local ignored = B:IgnoredFor(e)
        if ignored then
            row.status:SetText((cls and (cls .. " · ") or "")
                .. string.format("|cffff9900ignoré %d min|r", math.ceil(ignored / 60)))
            if known and e.actif ~= false then active = active + 1 end
        elseif known then
            row.status:SetText((cls and (cls .. " · ") or "")
                .. (global and "|cff40ff40surveillé|r" or "|cff40ff40connu|r"))
            if e.actif ~= false then active = active + 1 end
        else
            row.status:SetText((cls and (cls .. " · ") or "") .. "|cff808080non connu|r")
        end
        row.spellID = shown
        row.hover.spellID = shown
        local all = {}
        for _, id in ipairs(e.sorts) do table.insert(all, (B.SpellName(id) or "?") .. " (" .. id .. ")") end
        row.hover.extra = (#e.sorts > 1 and ("Un seul suffit : " .. table.concat(all, ", ")) or nil)
        row:Show()
    end
    for i = #view + 1, #f.tracked.rows do f.tracked.rows[i]:Hide() end
    f.tracked.content:SetHeight(math.max(#view * ROW_H, 1))
    f.trackedInfo:SetText(string.format("%d affiché%s sur %d, %d surveillé%s ici",
        #view, #view > 1 and "s" or "", total, active, active > 1 and "s" or ""))
    f.mineCheck:SetChecked(B.Settings().maClasse ~= false)
end

------------------------------------------------------------------------
-- Recherche
------------------------------------------------------------------------

local search = { query = "", results = {}, seen = {}, pinned = nil,
                 nextID = 1, lastFound = 0, running = false }
C.search = search

local SortResults  -- défini plus bas (utilisé par C:RenderResults)

local function ResultRow(i)
    local scroll = f.results
    if scroll.rows[i] then return scroll.rows[i] end
    local row = BaseRow(scroll, i)
    row.icon:SetPoint("LEFT", 4, 0)

    row.add = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
    row.add:SetSize(80, 20)
    row.add:SetPoint("RIGHT", -2, 0)
    row.add:SetText("Ajouter")
    row.add:SetScript("OnClick", function()
        local ok, why = B:Add(row.spellID)
        if ok then
            EF:Print("Buff traqué ajouté : " .. (B.SpellName(row.spellID) or row.spellID))
            C:RenderResults()
        else
            EF:Print("|cffff4040Impossible d'ajouter :|r " .. tostring(why))
        end
    end)

    row.info = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    row.info:SetPoint("RIGHT", row.add, "LEFT", -6, 0)
    row.info:SetJustifyH("RIGHT")
    row.info:SetWidth(150)

    row.name:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
    row.name:SetPoint("RIGHT", row.info, "LEFT", -6, 0)
    row.hover:SetPoint("TOPLEFT", row.icon, "TOPLEFT")
    row.hover:SetPoint("BOTTOMRIGHT", row.name, "BOTTOMRIGHT")
    return row
end

function C:RenderResults()
    if not f then return end
    SortResults()
    local res = search.results
    for i, r in ipairs(res) do
        local row = ResultRow(i)
        row.spellID = r.id
        row.hover.spellID = r.id
        row.hover.extra = "Sort n° " .. r.id
        row.icon:SetTexture(B.SpellIcon(r.id) or 134400)
        row.name:SetText(r.name)
        local info = (r.cls and ClassLabel(r.cls) or "|cffaaaaaaGlobal|r")
            .. (r.inBook and " · grimoire" or "")
        if r.pinned then info = "|cff40ff40sort lié|r · " .. info end
        row.info:SetText(info)
        local tracked = B:FindByName(r.name) ~= nil
        row.add:SetEnabled(not tracked)
        row.add:SetText(tracked and "Traqué" or "Ajouter")
        row:Show()
    end
    for i = #res + 1, #f.results.rows do f.results.rows[i]:Hide() end
    f.results.content:SetHeight(math.max(#res * ROW_H, 1))

    local status
    if search.running then
        local guess = math.max(search.lastFound + SCAN_GAP, 500000)
        status = string.format("Recherche dans tous les sorts… %d %%", math.min(search.nextID / guess, 0.99) * 100)
    elseif search.query == "" and not search.pinned then
        status = ""
    elseif #res == 0 then
        status = "|cffff8040Aucun sort trouvé|r" .. (search.onlyMine and " (ma classe)" or "")
    else
        status = #res .. " résultat" .. (#res > 1 and "s" or "") .. (#res >= MAX_RESULTS and " (max.)" or "")
            .. (search.onlyMine and " (ma classe)" or "")
    end
    f.searchStatus:SetText(status)
end

local function AddResult(id, inBook, pinned)
    local name = B.SpellName(id)
    if not name or name == "" or search.seen[name] then return false end
    if #search.results >= MAX_RESULTS then return false end
    search.seen[name] = true
    table.insert(search.results, {
        id = id, name = name, inBook = inBook, pinned = pinned,
        cls = B.SpellClass(id),   -- nil = sans classe (buff global)
    })
    return true
end

-- Tri des résultats : sort lié, puis ma classe, autres classes (par nom),
-- sans classe ; dans chaque classe par ordre alphabétique
function SortResults()   -- affecte le local déclaré plus haut
    local _, myClass = UnitClass("player")
    local function Key(r)
        if r.pinned then return 0, "" end
        if not r.cls then return 3, "" end
        if r.cls == myClass then return 1, "" end
        return 2, B.Normalize(ClassName(r.cls) or r.cls)
    end
    for _, r in ipairs(search.results) do
        r.group, r.clsKey = Key(r)
        r.nameKey = r.nameKey or B.Normalize(r.name)
    end
    table.sort(search.results, function(a, b)
        if a.group ~= b.group then return a.group < b.group end
        if a.clsKey ~= b.clsKey then return a.clsKey < b.clsKey end
        if a.nameKey ~= b.nameKey then return a.nameKey < b.nameKey end
        return a.id < b.id
    end)
end

local scanFrame = CreateFrame("Frame")
scanFrame:Hide()
scanFrame:SetScript("OnUpdate", function(self)
    local stop = debugprofilestop() + SCAN_BUDGET_MS
    local id, q, added = search.nextID, search.query, false
    while debugprofilestop() < stop do
        for _ = 1, 100 do
            local name = B.SpellName(id)
            if name then
                search.lastFound = id
                if not search.seen[name] and B.Normalize(name):find(q, 1, true)
                    and (not search.onlyMine or B.IsMyClassSpell(id) or B.SpellClasses(id) == "") then
                    if AddResult(id) then added = true end
                end
            end
            id = id + 1
        end
        if id > SCAN_MAX or id > search.lastFound + SCAN_GAP or #search.results >= MAX_RESULTS then
            search.running = false
            self:Hide()
            break
        end
    end
    search.nextID = id
    if added or not search.running or (id % 5000) < 200 then C:RenderResults() end
end)

function C:StartSearch(text)
    scanFrame:Hide()
    search.running = false
    search.query = B.Normalize(strtrim(text or ""))
    search.onlyMine = B.Settings().maClasse ~= false
    if B:BookCount() == 0 then B:ScanBook() end
    wipe(search.results)
    wipe(search.seen)
    if search.pinned then AddResult(search.pinned, nil, true) end

    local q = search.query
    if q ~= "" then
        local num = tonumber(q)
        if num then AddResult(num) end
        -- Grimoire du perso d'abord (triés par nom)
        local fromBook = {}
        for name, id in pairs(B.book) do
            if B.Normalize(name):find(q, 1, true) then table.insert(fromBook, { name = name, id = id }) end
        end
        table.sort(fromBook, function(a, b) return a.name < b.name end)
        for _, r in ipairs(fromBook) do AddResult(r.id, true) end
        -- Puis tous les sorts du jeu (3 lettres au moins)
        if not num and #q >= 3 then
            search.nextID, search.lastFound = 1, 0
            search.running = true
            scanFrame:Show()
        end
    end
    self:RenderResults()
end

-- Sort reçu par Maj + clic (grimoire) ou glissé sur la zone de recherche
function C:ShowLinked(spellID)
    local name = B.SpellName(spellID)
    if not name or not f then return end
    search.pinned = spellID
    f.searchBox:SetText(name)   -- programmatique : garde le sort lié en tête
    f.searchBox:ClearFocus()
    self:StartSearch(name)
end

local lastLink, lastLinkTime
local function OnInsertLink(link)
    if not (f and f:IsShown()) or type(link) ~= "string" then return end
    local id = tonumber(link:match("|Hspell:(%d+)") or link:match("^spell:(%d+)"))
    if not id then return end
    if link == lastLink and lastLinkTime == GetTime() then return end  -- deux crochets pour le même clic
    lastLink, lastLinkTime = link, GetTime()
    C:ShowLinked(id)
end

local function HookLinks()
    if C.linksHooked then return end
    C.linksHooked = true
    if _G.ChatEdit_InsertLink then hooksecurefunc("ChatEdit_InsertLink", OnInsertLink) end
    local util = _G.ChatFrameUtil
    if type(util) == "table" and type(util.InsertLink) == "function" then
        hooksecurefunc(util, "InsertLink", OnInsertLink)
    end
end

------------------------------------------------------------------------
-- Fenêtre
------------------------------------------------------------------------

local function CreateWindow()
    local ok, frame = pcall(CreateFrame, "Frame", "ElrhacForeverBuffsConfig", UIParent, "BasicFrameTemplateWithInset")
    if not ok then
        frame = CreateFrame("Frame", "ElrhacForeverBuffsConfig", UIParent, "BackdropTemplate")
        frame:SetBackdrop({
            bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
            edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
            tile = true, tileSize = 32, edgeSize = 32,
            insets = { left = 11, right = 12, top = 12, bottom = 11 },
        })
        local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
        close:SetPoint("TOPRIGHT", -4, -4)
    end
    f = frame
    f:SetSize(WIDTH, HEIGHT)
    f:SetPoint("CENTER")
    f:SetFrameStrata("DIALOG")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    table.insert(UISpecialFrames, "ElrhacForeverBuffsConfig")

    local title = f.TitleText or f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    if not f.TitleText then title:SetPoint("TOP", 0, -8) end
    title:SetText("Elrhac Forever - Buffs traqués")

    -- Buffs traqués
    local h1 = f:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    h1:SetPoint("TOPLEFT", 16, -34)
    h1:SetText("Buffs traqués")
    f.trackedInfo = f:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    f.trackedInfo:SetPoint("LEFT", h1, "RIGHT", 10, 0)

    -- Filtre : seulement les buffs de la classe du perso connecté
    local mine = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
    mine:SetSize(22, 22)
    mine:SetPoint("TOPRIGHT", -190, -30)
    mine.label = mine:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    mine.label:SetPoint("LEFT", mine, "RIGHT", 2, 0)
    mine.label:SetText("Ma classe uniquement")
    mine:SetScript("OnClick", function(self)
        B.Settings().maClasse = self:GetChecked() and true or false
        C:RefreshTracked()
        C:StartSearch(f.searchBox:GetText())
    end)
    mine:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Ma classe uniquement")
        GameTooltip:AddLine("Liste : seulement les buffs de la classe du personnage connecté, "
            .. "plus les buffs globaux (sans classe, ex. « Bien nourri »).", 1, 1, 1, true)
        GameTooltip:AddLine("Recherche : seulement les sorts de sa classe (grimoire, appris ou non, "
            .. "et sorts dont l'icône est celle d'un sort de la classe) et les sorts sans classe. "
            .. "Un sort lié par Maj + clic ou un n° de sort tapé est toujours proposé.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    mine:SetScript("OnLeave", function() GameTooltip:Hide() end)
    f.mineCheck = mine

    local help1 = f:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    help1:SetPoint("TOPLEFT", h1, "BOTTOMLEFT", 0, -4)
    help1:SetPoint("RIGHT", -16, 0)
    help1:SetJustifyH("LEFT")
    help1:SetText("Seuls les buffs dont le personnage connaît le sort sont surveillés. "
        .. "Une icône s'affiche quand l'un d'eux manque ou expire dans moins d'une minute : "
        .. "clic gauche = lancer le sort, clic droit = l'ignorer un moment.")

    f.tracked = CreateScroll(f, -90, 206)

    -- Ajout
    local h2 = f:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    h2:SetPoint("TOPLEFT", 16, -312)
    h2:SetText("Ajouter un buff")

    local help2 = f:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    help2:SetPoint("TOPLEFT", h2, "BOTTOMLEFT", 0, -4)
    help2:SetPoint("RIGHT", -16, 0)
    help2:SetJustifyH("LEFT")
    help2:SetText("Tape un nom de sort (ou son n°), ou fais Maj + clic sur un sort du grimoire "
        .. "(ou glisse-le ici) pendant que cette fenêtre est ouverte.")

    local okBox, box = pcall(CreateFrame, "EditBox", nil, f, "SearchBoxTemplate")
    if not okBox then box = CreateFrame("EditBox", nil, f, "InputBoxTemplate") end
    box:SetSize(260, 22)
    box:SetPoint("TOPLEFT", help2, "BOTTOMLEFT", 6, -8)
    box:SetAutoFocus(false)
    box:HookScript("OnTextChanged", function(self, userInput)
        if not userInput then return end
        search.pinned = nil
        C:StartSearch(self:GetText())
    end)
    box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    local function Drop()
        local kind, a, b, c = GetCursorInfo()
        if kind ~= "spell" then return end
        -- Selon la version : spell, slot, banque, spellID
        local id = tonumber(c) or tonumber(b)
        if not id or not B.SpellName(id) then id = tonumber(a) end
        ClearCursor()
        if id then C:ShowLinked(id) end
    end
    box:SetScript("OnReceiveDrag", Drop)
    box:HookScript("OnMouseDown", function() if GetCursorInfo() then Drop() end end)
    f.searchBox = box

    f.searchStatus = f:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    f.searchStatus:SetPoint("LEFT", box, "RIGHT", 12, 0)

    f.results = CreateScroll(f, -386, 140)

    -- Bas
    local restore = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    restore:SetSize(220, 22)
    restore:SetPoint("BOTTOMLEFT", 14, 14)
    restore:SetText("Rétablir les buffs par défaut")
    restore:SetScript("OnClick", function()
        local n = B:RestoreDefaults()
        EF:Print(n > 0 and (n .. " buff(s) par défaut remis dans la liste.")
            or "Tous les buffs par défaut sont déjà dans la liste.")
    end)
    restore:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Rétablir les buffs par défaut")
        GameTooltip:AddLine("Remet les buffs de classe par défaut qui ont été supprimés. "
            .. "Tes ajouts sont gardés.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    restore:SetScript("OnLeave", function() GameTooltip:Hide() end)

    local closeBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    closeBtn:SetSize(100, 22)
    closeBtn:SetPoint("BOTTOMRIGHT", -14, 14)
    closeBtn:SetText("Fermer")
    closeBtn:SetScript("OnClick", function() f:Hide() end)

    f:SetScript("OnShow", function() C:Refresh() end)
    f:SetScript("OnHide", function()
        scanFrame:Hide()
        search.running = false
    end)
    f:Hide()
end

function C:Refresh()
    if not (f and f:IsShown()) then return end
    if B:BookCount() == 0 then B:ScanBook() end
    self:RefreshTracked()
    self:RenderResults()
end

function C:Open()
    B = B or EF.Buffs
    if not f then CreateWindow() end
    HookLinks()
    f:Show()
    f:Raise()
end

function C:Toggle()
    if f and f:IsShown() then f:Hide() else self:Open() end
end

B = EF.Buffs
