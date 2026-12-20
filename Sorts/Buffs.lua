-- ElrhacForever - Sorts : buffs traqués
-- Rappel à l'écran des buffs de classe à entretenir (Marque du fauve, Armure de
-- givre…) : une icône par buff traqué ABSENT (bord rouge, pulsation) ou qui expire dans
-- moins de B.THRESHOLD secondes (temps restant).
--
-- Liste des buffs : EF.db.sorts.buffs.liste (commune à tous les persos), créée
-- depuis B.DEFAULTS au 1er chargement, puis modifiable dans la fenêtre de
-- configuration (Sorts/BuffsConfig.lua). Une entrée = { sorts = {spellID…},
-- actif, cle? (buff par défaut), classe? } : les sorts d'une entrée sont
-- équivalents (rangs, version de groupe, armures exclusives…), un seul suffit.
-- Une entrée n'est traquée que si le perso connaît l'un de ses sorts.
-- Buff présent = aura du joueur de même ID ou de même NOM (les rangs ont des
-- IDs différents). Position : mode déplacement commun (clé "buffs").

local ADDON_NAME, EF = ...

local B = {}
EF.Buffs = B

B.THRESHOLD = 60          -- secondes : en dessous, le buff « expire bientôt »
local ICON = 40
local SPACING = 8
local PULSE_SCALE = 1.15  -- taille max. de la pulsation des icônes de buff absent
local PULSE_PERIOD = 1.2  -- secondes pour grandir puis revenir
local DEFAULT_POS = { point = "CENTER", relPoint = "CENTER", x = 0, y = 180 }

-- Buffs de classe traqués par défaut (IDs Classic, rang 1 : les autres rangs
-- sont reconnus par le nom). Un sort inconnu du client est simplement ignoré.
-- Seulement des buffs qu'on LANCE soi-même (rappel pour se buffer) : pas de
-- buff passif / déclenché tout seul (décision de l'utilisateur).
B.DEFAULTS = {
    { cle = "DRUID_MARQUE",     classe = "DRUID",   sorts = { 1126, 21849 } },          -- Marque / Don du fauve
    { cle = "MAGE_INTEL",       classe = "MAGE",    sorts = { 1459, 23028 } },          -- Intelligence / Illumination des Arcanes
    { cle = "MAGE_ARMURE",      classe = "MAGE",    sorts = { 168, 7302, 6117, 30482 } }, -- Armure de givre / de glace / du mage / de la fournaise
    { cle = "PRIEST_ENDU",      classe = "PRIEST",  sorts = { 1243, 21562 } },          -- Mot de pouvoir / Prière d'Endurance
    { cle = "PRIEST_FEU",       classe = "PRIEST",  sorts = { 588 } },                  -- Feu intérieur
    { cle = "WARLOCK_ARMURE",   classe = "WARLOCK", sorts = { 687, 706, 28176 } },      -- Peau / Armure démoniaque, Gangrarmure
    { cle = "PALADIN_BENEDICTION", classe = "PALADIN", sorts = {                         -- une bénédiction (sur soi)
        19740, 19742, 20217, 1038, 19977, 20911,
        25782, 25894, 25898, 25895, 25890, 25899 } },
    { cle = "PALADIN_AURA",     classe = "PALADIN", sorts = {                            -- une aura
        465, 7294, 19746, 19876, 19888, 19891, 20218, 32223 } },
    { cle = "HUNTER_ASPECT",    classe = "HUNTER",  sorts = {                            -- un aspect
        13165, 13163, 5118, 13159, 20043, 13161, 34074, 61846 } },
    { cle = "HUNTER_PRECISION", classe = "HUNTER",  sorts = { 19506 } },                -- Aura de précision (talent)
    { cle = "SHAMAN_BOUCLIER",  classe = "SHAMAN",  sorts = { 324, 24398, 52127 } },    -- Bouclier de foudre / d'eau
}

------------------------------------------------------------------------
-- Réglages et liste
------------------------------------------------------------------------

function B.Settings() return EF.db.sorts.buffs end

local function CopyDefault(d)
    local t = { cle = d.cle, classe = d.classe, actif = true, sorts = {} }
    for i, id in ipairs(d.sorts) do t.sorts[i] = id end
    return t
end

-- Liste des buffs traqués (créée depuis les défauts au 1er appel)
-- Anciens buffs par défaut retirés (passifs) : enlevés des listes enregistrées
local REMOVED_DEFAULTS = { DRUID_AUGURE = true }  -- Augure de clarté

function B:List()
    local s = B.Settings()
    if type(s.liste) ~= "table" then
        s.liste = {}
        for _, d in ipairs(B.DEFAULTS) do table.insert(s.liste, CopyDefault(d)) end
    end
    if not B.listCleaned then
        B.listCleaned = true
        for i = #s.liste, 1, -1 do
            local e = s.liste[i]
            if type(e) ~= "table" or type(e.sorts) ~= "table" or REMOVED_DEFAULTS[e.cle] then
                table.remove(s.liste, i)
            end
        end
    end
    return s.liste
end

------------------------------------------------------------------------
-- Sorts
------------------------------------------------------------------------

function B.SpellName(id)
    id = tonumber(id)
    if not id then return end
    if C_Spell and C_Spell.GetSpellName then return C_Spell.GetSpellName(id) end
    if _G.GetSpellInfo then return (_G.GetSpellInfo(id)) end
end

function B.SpellIcon(id)
    id = tonumber(id)
    if not id then return end
    if C_Spell and C_Spell.GetSpellTexture then return C_Spell.GetSpellTexture(id) end
    if _G.GetSpellTexture then return _G.GetSpellTexture(id) end
end

-- Minuscules sans accents (celle de la recherche d'icônes si elle est chargée)
function B.Normalize(s)
    if EF.Icones and EF.Icones.Normalize then return EF.Icones.Normalize(s) end
    return (s or ""):lower()
end

-- Grimoire du perso : [nom] = spellID (sorts appris seulement)
local book, bookCount, bookDirty = {}, 0, true
B.book = book

-- Tous les noms du grimoire, sorts pas encore appris compris (filtre de classe)
local bookAny = {}

local function AddBook(id, name, future)
    if not id or not name or name == "" then return end
    bookAny[name] = true
    if future then return end
    if not book[name] then bookCount = bookCount + 1 end
    book[name] = id
end

function B:ScanBook()
    wipe(book)
    wipe(bookAny)
    bookCount = 0
    bookDirty = false
    local SB = C_SpellBook
    if SB and SB.GetNumSpellBookSkillLines then
        pcall(function()
            local bank = Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or 0
            local future = Enum.SpellBookItemType and Enum.SpellBookItemType.FutureSpell
            for line = 1, SB.GetNumSpellBookSkillLines() do
                local info = SB.GetSpellBookSkillLineInfo(line)
                if info and info.itemIndexOffset and info.numSpellBookItems then
                    for idx = info.itemIndexOffset + 1, info.itemIndexOffset + info.numSpellBookItems do
                        local item = SB.GetSpellBookItemInfo(idx, bank)
                        if item and item.spellID then
                            AddBook(item.spellID, item.name or B.SpellName(item.spellID),
                                future and item.itemType == future)
                        end
                    end
                end
            end
        end)
    end
    if bookCount == 0 and _G.GetNumSpellTabs then  -- ancienne API (repli)
        pcall(function()
            local bookType = _G.BOOKTYPE_SPELL or "spell"
            for tab = 1, _G.GetNumSpellTabs() do
                local _, _, offset, numSlots = _G.GetSpellTabInfo(tab)
                for slot = offset + 1, offset + numSlots do
                    local kind, id = _G.GetSpellBookItemInfo(slot, bookType)
                    if (kind == "SPELL" or kind == "FUTURESPELL") and id then
                        AddBook(id, B.SpellName(id), kind == "FUTURESPELL")
                    end
                end
            end
        end)
    end
end

function B:BookCount() return bookCount end

-- Classes d'un sort, " MAGE PRIEST " ("" = sort sans classe, ex. « Bien
-- nourri ») : grimoire du perso connecté (appris ou non) = sa classe, sinon
-- classes de l'icône d'après les données de la recherche d'icônes
-- (EF.IconesData, tables du jeu ; approximatif : une icône peut servir à
-- plusieurs classes)
function B.SpellClasses(id)
    local _, myClass = UnitClass("player")
    local name = B.SpellName(id)
    if name and myClass and bookAny[name] then return " " .. myClass .. " " end
    local data = EF.IconesData
    if not data then return "" end
    local icons = {}
    if C_Spell and C_Spell.GetSpellInfo then
        local info = C_Spell.GetSpellInfo(id)
        if info then icons[1], icons[2] = info.iconID, info.originalIconID end
    else
        icons[1] = B.SpellIcon(id)
    end
    local out = ""
    for _, icon in pairs(icons) do
        local d = data[tonumber(icon) or -1]
        local classes = d and d:match("^[^|]*|[^|]*|(.*)$")
        if classes and classes ~= "" then out = out .. " " .. classes end
    end
    return out == "" and "" or (out .. " ")
end

function B.IsMyClassSpell(id)
    local _, myClass = UnitClass("player")
    return myClass ~= nil and B.SpellClasses(id):find(" " .. myClass .. " ", 1, true) ~= nil
end

-- Classe à retenir pour un sort : celle du perso si elle en fait partie, sinon
-- la première trouvée, nil = sans classe (buff global)
function B.SpellClass(id)
    local _, myClass = UnitClass("player")
    local classes = B.SpellClasses(id)
    if myClass and classes:find(" " .. myClass .. " ", 1, true) then return myClass end
    return classes:match("[%u_]+")
end

-- Buff global (sans classe, ex. « Bien nourri ») : surveillé sur tous les
-- persos, sans avoir à connaître le sort
function B.IsGlobal(entry)
    return entry.classe == nil and entry.cle == nil
end

local function Book()
    if bookDirty then B:ScanBook() end
    return book
end

-- Sort que le perso peut lancer (dans son grimoire)
function B:CanCast(id)
    local name = B.SpellName(id)
    return name ~= nil and Book()[name] ~= nil
end

-- Sort connu du perso pour cette entrée (spellID à afficher), sinon nil ;
-- buff global : toujours surveillé (1er sort de l'entrée)
function B:KnownSpell(entry)
    local id = self:KnownClassSpell(entry)
    if id then return id end
    if B.IsGlobal(entry) then return entry.sorts and entry.sorts[1] end
end

function B:KnownClassSpell(entry)
    local bk = Book()
    for _, id in ipairs(entry.sorts or {}) do
        local name = B.SpellName(id)
        if name and bk[name] then return bk[name] end
        local ok, known = pcall(function()
            local SB = C_SpellBook
            if SB and SB.IsSpellInSpellBook then
                local bank = Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or 0
                if SB.IsSpellInSpellBook(id, bank) then return true end
            end
            return _G.IsPlayerSpell and _G.IsPlayerSpell(id)
        end)
        if ok and known then return id end
    end
end

-- Nom affiché d'une entrée : « Armure de givre (ou Armure de glace, …) »
function B:EntryName(entry, maxAlt)
    local main, alts, seen = nil, {}, {}
    for _, id in ipairs(entry.sorts or {}) do
        local n = B.SpellName(id)
        if n and not seen[n] then
            seen[n] = true
            if not main then main = n else table.insert(alts, n) end
        end
    end
    if not main then return "Sort inconnu (" .. tostring(entry.sorts and entry.sorts[1]) .. ")" end
    if #alts == 0 then return main end
    maxAlt = maxAlt or 2
    local shown = {}
    for i = 1, math.min(#alts, maxAlt) do shown[i] = alts[i] end
    local more = #alts > maxAlt and (", +" .. (#alts - maxAlt)) or ""
    return main, "ou " .. table.concat(shown, ", ") .. more
end

-- Entrée qui contient déjà un sort de ce nom
function B:FindByName(name)
    for i, e in ipairs(self:List()) do
        for _, id in ipairs(e.sorts or {}) do
            if B.SpellName(id) == name then return e, i end
        end
    end
end

-- Ajoute un buff traqué : renvoie true, ou false + raison
function B:Add(spellID)
    spellID = tonumber(spellID)
    local name = B.SpellName(spellID)
    if not name then return false, "sort inconnu" end
    if self:FindByName(name) then return false, "« " .. name .. " » est déjà traqué" end
    -- Classe du sort (perso connecté en priorité) ; aucune = buff global
    table.insert(self:List(), { sorts = { spellID }, actif = true, classe = B.SpellClass(spellID) })
    self:Changed()
    return true
end

function B:Remove(index)
    table.remove(self:List(), index)
    self:Changed()
end

-- Remet les buffs par défaut supprimés (les ajouts perso sont gardés)
function B:RestoreDefaults()
    local list, have, added = self:List(), {}, 0
    for _, e in ipairs(list) do if e.cle then have[e.cle] = true end end
    for _, d in ipairs(B.DEFAULTS) do
        if not have[d.cle] then
            table.insert(list, CopyDefault(d))
            added = added + 1
        end
    end
    self:Changed()
    return added
end

function B:Changed()
    self:RequestUpdate()
    if EF.BuffsConfig and EF.BuffsConfig.Refresh then EF.BuffsConfig:Refresh() end
end

------------------------------------------------------------------------
-- Auras du joueur
------------------------------------------------------------------------

local auras = {}        -- [nom] et [spellID] = expirationTime (0 = sans fin)
local auraCount, auraSecret = 0, false

-- Auras illisibles (combat, champ de bataille…) : on se fie aux sorts lancés.
-- casts[entrée] = fin supposée du buff (GetTime ; math.huge = durée inconnue),
-- vidé dès que les auras redeviennent lisibles. Durée d'un buff apprise quand
-- les auras sont lisibles : sorts.buffs.durees[nom du buff] = secondes (0 = sans fin).
local casts = setmetatable({}, { __mode = "k" })
B.lastCast = nil        -- diagnostic : dernier sort lancé vu

local function IsSecret(v) return issecretvalue and issecretvalue(v) end

local function ScanAuras()
    local found, n, secret, durs = {}, 0, false, {}
    local function Add(name, id, exp, dur)
        if IsSecret(name) or IsSecret(id) or IsSecret(exp) then secret = true return end
        exp = tonumber(exp) or 0
        if name then found[name] = exp end
        if id then found[id] = exp end
        if name and not IsSecret(dur) and tonumber(dur) then durs[name] = tonumber(dur) end
        n = n + 1
    end
    if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
        for i = 1, 255 do
            -- Auras « secrètes » (combat) : la fonction lève une erreur
            -- (« Auras cannot be accessed when secret while tainted », vu en jeu)
            local ok, a = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
            if not ok then secret = true break end
            if not a then break end
            Add(a.name, a.spellId, a.expirationTime, a.duration)
        end
    elseif _G.UnitBuff then  -- ancienne API (repli)
        for i = 1, 255 do
            local name, _, _, _, dur, exp, _, _, _, id = _G.UnitBuff("player", i)
            if not name then break end
            Add(name, id, exp, dur)
        end
    end
    auraSecret = secret
    -- Valeurs secrètes (combat, champ de bataille) : on garde l'état précédent
    -- (complété par les sorts lancés, voir B:State) plutôt que d'afficher faux
    if secret then return end
    auras, auraCount = found, n
    wipe(casts)
    if EF.db then
        local s = B.Settings()
        s.durees = s.durees or {}
        for name, d in pairs(durs) do s.durees[name] = d end
    end
end

-- Durée connue d'une entrée (secondes, 0 = sans fin), d'après les auras vues
local function KnownDuration(entry)
    local d = EF.db and B.Settings().durees
    if not d then return nil end
    for _, id in ipairs(entry.sorts or {}) do
        local name = B.SpellName(id)
        if name and d[name] then return d[name] end
    end
end

-- Sort lancé par le joueur : si les auras sont illisibles, le buff de l'entrée
-- est supposé présent jusqu'à la fin de sa durée connue
function B:NoteCast(spellID)
    local name = B.SpellName(spellID)
    B.lastCast = { id = spellID, name = name, time = GetTime(), secret = auraSecret }
    for _, e in ipairs(self:List()) do
        for _, id in ipairs(e.sorts or {}) do
            if id == spellID or (name and B.SpellName(id) == name) then
                local dur = KnownDuration(e)
                casts[e] = (dur and dur > 0) and (GetTime() + dur) or math.huge
                break
            end
        end
    end
    self:RequestUpdate()
end

-- État d'une entrée : spellID connu (nil = non traquée sur ce perso),
-- présent, temps restant (nil = sans fin)
function B:State(entry)
    local known = self:KnownSpell(entry)
    if not known then return nil end
    local best
    for _, id in ipairs(entry.sorts or {}) do
        local exp = auras[id]
        if exp == nil then
            local name = B.SpellName(id)
            exp = name and auras[name]
        end
        if exp ~= nil then
            if exp == 0 then return known, true, nil end
            local rem = exp - GetTime()
            if not best or rem > best then best = rem end
        end
    end
    -- Auras illisibles : buff lancé depuis le dernier relevé = présent
    local cast = auraSecret and casts[entry]
    if cast then
        if cast == math.huge then return known, true, nil end
        local rem = cast - GetTime()
        if rem > 0 and (not best or rem > best) then best = rem end
    end
    if best and best > 0 then return known, true, best end
    return known, false
end

------------------------------------------------------------------------
-- Affichage
------------------------------------------------------------------------

local display
local icons = {}
B.samples = false

local function FormatTime(sec)
    sec = math.max(0, math.floor(sec + 0.5))
    if sec >= 60 then return string.format("%d:%02d", math.floor(sec / 60), sec % 60) end
    return sec .. " s"
end

------------------------------------------------------------------------
-- Ignorer un buff (clic droit sur son icône), par personnage, pendant
-- sorts.buffs.dureeIgnore minutes. Lancer le buff (sort réussi ou buff revenu)
-- annule l'oubli : le rappel reprend normalement.
------------------------------------------------------------------------

B.IGNORE_MIN, B.IGNORE_MAX = 1, 1440   -- minutes

-- Durée de l'oubli en minutes (réglage, borné)
function B.IgnoreMinutes()
    local m = tonumber(B.Settings().dureeIgnore) or 60
    return math.max(B.IGNORE_MIN, math.min(B.IGNORE_MAX, math.floor(m)))
end

-- « 45 min », « 1 h », « 1 h 30 »
function B.FormatMinutes(m)
    m = math.floor(m + 0.5)
    if m < 60 then return m .. " min" end
    local h, r = math.floor(m / 60), m % 60
    return r == 0 and (h .. " h") or string.format("%d h %02d", h, r)
end

-- "Perso-Royaume" ; GetRealmName() est vide sur ce client : n° de serveur du GUID
local function CharKey()
    local realm = GetRealmName()
    if not realm or realm == "" then
        local guid = UnitGUID("player")
        realm = guid and guid:match("^Player%-(%d+)%-") or "?"
    end
    return (UnitName("player") or "?") .. "-" .. realm
end

local function EntryKey(entry)
    return tostring(entry.cle or (entry.sorts and entry.sorts[1]))
end

local function Ignores()
    local s = B.Settings()
    s.ignores = s.ignores or {}
    local key = CharKey()
    s.ignores[key] = s.ignores[key] or {}
    return s.ignores[key]
end

-- Secondes restantes avant la fin de l'oubli, ou nil
function B:IgnoredFor(entry)
    local t = Ignores()
    local k = EntryKey(entry)
    local until_ = t[k]
    if not until_ then return nil end
    local rem = until_ - time()
    if rem <= 0 then t[k] = nil return nil end
    return rem
end

function B:Ignore(entry)
    local sec = B.IgnoreMinutes() * 60
    Ignores()[EntryKey(entry)] = time() + sec
    EF:Print(string.format("« %s » ignoré pendant %s (jusqu'à %s, ou jusqu'à ce que tu le lances). "
        .. "Annuler : fenêtre de configuration des buffs.",
        (B:EntryName(entry)), B.FormatMinutes(sec / 60), date("%H:%M", time() + sec)))
    self:Changed()
end

function B:Unignore(entry)
    Ignores()[EntryKey(entry)] = nil
    self:Changed()
end

-- Sort lancé : annule l'oubli des entrées qui le contiennent (même nom)
function B:OnSpellCast(spellID)
    if type(spellID) ~= "number" or (issecretvalue and issecretvalue(spellID)) then
        B.lastCast = { secretID = true, time = GetTime(), secret = auraSecret }
        return
    end
    self:NoteCast(spellID)
    local name = B.SpellName(spellID)
    local t, changed = Ignores(), false
    for _, e in ipairs(self:List()) do
        local k = EntryKey(e)
        if t[k] then
            for _, id in ipairs(e.sorts or {}) do
                if id == spellID or (name and B.SpellName(id) == name) then
                    t[k], changed = nil, true
                    break
                end
            end
        end
    end
    if changed then self:Changed() end
end

------------------------------------------------------------------------
-- Icônes : boutons sécurisés (clic gauche = lancer le sort sur soi)
-- En combat, le jeu interdit de montrer / cacher / déplacer ces boutons ou de
-- changer leur sort : seuls les textes sont mis à jour, le reste attend la
-- fin du combat (PLAYER_REGEN_ENABLED).
------------------------------------------------------------------------

local function IconOnEnter(self)
    if not self.spellID then return end
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    if not pcall(GameTooltip.SetSpellByID, GameTooltip, self.spellID) then
        GameTooltip:AddLine(B.SpellName(self.spellID) or "?")
    end
    GameTooltip:AddLine(self.missing and "|cffff4040Buff absent|r" or "|cffffd100Expire bientôt|r")
    if self.castable then
        GameTooltip:AddLine("Clic gauche : lancer le sort", 0.6, 0.8, 1)
    end
    GameTooltip:AddLine("Clic droit : ignorer ce buff pendant " .. B.FormatMinutes(B.IgnoreMinutes())
        .. " (ou jusqu'à ce que tu le lances)", 0.6, 0.8, 1)
    GameTooltip:Show()
end

local lastIgnore, lastIgnoreTime
local function IconPostClick(self, button)
    if button ~= "RightButton" or not self.entry then return end
    -- Bouton inscrit au clic enfoncé ET relâché : un seul oubli par clic
    if lastIgnore == self.entry and lastIgnoreTime and GetTime() - lastIgnoreTime < 0.5 then return end
    lastIgnore, lastIgnoreTime = self.entry, GetTime()
    if B.samples then return end
    B:Ignore(self.entry)
end

local function GetIcon(i)
    if icons[i] then return icons[i] end
    local b = CreateFrame("Button", "ElrhacForeverBuffsIcon" .. i, display, "SecureActionButtonTemplate")
    b:SetSize(ICON, ICON)
    -- Comme les barres d'action : le jeu ne réagit qu'à l'un des deux
    -- (réglage « Lancer les sorts à l'appui de la touche »)
    b:RegisterForClicks("AnyUp", "AnyDown")
    b:SetAttribute("type1", "spell")
    b:SetAttribute("unit1", "player")
    -- Dessin dans un cadre enfant NON sécurisé : c'est lui qui est animé (on
    -- peut l'animer même en combat ; la zone cliquable, elle, ne change pas)
    local v = CreateFrame("Frame", nil, b)
    v:SetPoint("CENTER")         -- centré : la pulsation change sa taille
    v:SetSize(ICON, ICON)
    b.visual = v
    b.border = v:CreateTexture(nil, "BACKGROUND")
    b.border:SetPoint("TOPLEFT", -2, 2)
    b.border:SetPoint("BOTTOMRIGHT", 2, -2)
    b.icon = v:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    b.hl = v:CreateTexture(nil, "OVERLAY")
    b.hl:SetAllPoints()
    b.hl:SetTexture("Interface\\Buttons\\ButtonHilight-Square")
    b.hl:SetBlendMode("ADD")
    b.hl:Hide()
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    b.text:SetPoint("TOP", b, "BOTTOM", 0, -3)


    b:SetScript("OnEnter", function(self) self.hl:Show() IconOnEnter(self) end)
    b:SetScript("OnLeave", function(self) self.hl:Hide() GameTooltip:Hide() end)
    b:HookScript("PostClick", IconPostClick)
    icons[i] = b
    return b
end

local function Hidden()
    if UnitIsDeadOrGhost("player") then return true end
    if UnitOnTaxi and UnitOnTaxi("player") then return true end
    if UnitInVehicle and UnitInVehicle("player") then return true end
    if C_PetBattles and C_PetBattles.IsInBattle and C_PetBattles.IsInBattle() then return true end
end

-- Liste des icônes à montrer : { id, entry, missing, rem }
local function Collect()
    local out = {}
    local moving = EF.Deplacement and EF.Deplacement:IsActive()
    if B.samples or moving then
        for _, e in ipairs(B:List()) do
            local id = B:KnownSpell(e)
            if id then
                table.insert(out, { id = id, entry = e, missing = #out % 2 == 0, rem = 42, castable = B:CanCast(id) })
            end
        end
        if #out == 0 then  -- perso sans buff traqué : exemples génériques
            out = { { id = 1126, missing = true }, { id = 1459, rem = 42 } }
        end
        return out
    end
    if not B.Settings().enabled or Hidden() then return out end
    local unignored = false
    for _, e in ipairs(B:List()) do
        if e.actif ~= false then
            local known, present, rem = B:State(e)
            local ignored = B:IgnoredFor(e)
            -- Buff revenu en bon état (relancé par soi ou par un autre) : oubli
            -- annulé. Pas s'il expire encore bientôt : sinon ignorer un buff
            -- « expire bientôt » s'annulerait aussitôt.
            if ignored and known and present and (not rem or rem > B.THRESHOLD) and not auraSecret then
                Ignores()[EntryKey(e)] = nil
                ignored, unignored = nil, true
            end
            if known and not ignored and (not present or (rem and rem <= B.THRESHOLD)) then
                table.insert(out, { id = known, entry = e, missing = not present, rem = rem,
                                    castable = B:CanCast(known) })
            end
        end
    end
    if unignored and EF.BuffsConfig and EF.BuffsConfig.Refresh then EF.BuffsConfig:Refresh() end
    return out
end

-- Pulsation des buffs absents : taille recalculée à chaque image sur une
-- courbe sinusoïdale (1 -> PULSE_SCALE -> 1 en PULSE_PERIOD s). Les
-- animations « Scale » du jeu donnaient un saut de taille (vu en jeu).
local function PulseOnUpdate(v, elapsed)
    v.t = (v.t + elapsed) % PULSE_PERIOD
    local k = (1 - math.cos(2 * math.pi * v.t / PULSE_PERIOD)) / 2   -- 0 -> 1 -> 0
    local size = ICON * (1 + (PULSE_SCALE - 1) * k)
    v:SetSize(size, size)
end

local function SetPulsing(b, on)
    local v = b.visual
    if on then
        if not v.pulsing then
            v.pulsing, v.t = true, 0
            v:SetScript("OnUpdate", PulseOnUpdate)
        end
    elseif v.pulsing then
        v.pulsing = false
        v:SetScript("OnUpdate", nil)
        v:SetSize(ICON, ICON)
    end
end

-- Absent : bord rouge + pulsation, sans texte ; expire bientôt : bord doré + temps
local function Paint(b, data)
    if data.missing then
        b.border:SetColorTexture(0.9, 0.1, 0.1, 1)
        b.text:SetText("")
    else
        b.border:SetColorTexture(1, 0.82, 0, 1)
        b.text:SetText("|cffffd100" .. FormatTime(data.rem or 0) .. "|r")
    end
    SetPulsing(b, data.missing)
end

function B:Update()
    if not display then return end
    ScanAuras()
    local list = Collect()

    if InCombatLockdown() then
        -- Textes seulement, sur les icônes déjà affichées
        local byEntry = {}
        for _, data in ipairs(list) do if data.entry then byEntry[data.entry] = data end end
        for _, b in ipairs(icons) do
            if b:IsShown() and b.entry then
                local data = byEntry[b.entry]
                if data then
                    b.missing = data.missing
                    Paint(b, data)
                else
                    b.text:SetText("|cff40ff40OK|r")   -- buff remis (ou ignoré) : rangé après le combat
                    b.border:SetColorTexture(0.2, 0.8, 0.2, 1)
                    SetPulsing(b, false)
                end
            end
        end
        B.pendingLayout = true
        return
    end
    B.pendingLayout = false

    for i, data in ipairs(list) do
        local b = GetIcon(i)
        b.spellID, b.missing, b.entry, b.castable = data.id, data.missing, data.entry, data.castable
        -- Buff qu'on ne lance pas soi-même (global : nourriture…) : clic gauche sans effet
        b:SetAttribute("type1", data.castable and "spell" or nil)
        b:SetAttribute("spell1", data.id)
        b.icon:SetTexture(B.SpellIcon(data.id) or 134400)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", display, "TOPLEFT", (i - 1) * (ICON + SPACING) + 2, -2)
        Paint(b, data)
        b:Show()
    end
    for i = #list + 1, #icons do
        SetPulsing(icons[i], false)
        icons[i]:Hide()
        icons[i].entry = nil
    end
    local n = math.max(#list, 1)
    display:SetSize(n * ICON + (n - 1) * SPACING + 4, ICON + 20)
    display:SetShown(#list > 0)
end

-- Mise à jour regroupée (image suivante) + chaque seconde pour les décomptes
local dirty = true
local elapsed = 0
local ticker = CreateFrame("Frame")
ticker:SetScript("OnUpdate", function(_, dt)
    elapsed = elapsed + dt
    if not dirty and elapsed < 1 then return end
    if not EF.db or not display then return end
    if not dirty and not B.Settings().enabled and not B.samples then return end
    dirty, elapsed = false, 0
    local ok, err = pcall(B.Update, B)
    if not ok and not B.errorShown then
        B.errorShown = true
        EF:Print("|cffff4040Erreur (buffs traqués) :|r " .. tostring(err))
    end
end)

function B:RequestUpdate() dirty = true end

local function CreateDisplay()
    display = CreateFrame("Frame", "ElrhacForeverBuffs", UIParent)
    display:SetFrameStrata("MEDIUM")
    display:SetClampedToScreen(true)
    display:SetSize(ICON + 4, ICON + 20)
    display:Hide()
    EF.Deplacement:Register("buffs", display, {
        label = "Buffs",
        default = DEFAULT_POS,
        onEnter = function() B.samples = true; B:Update() end,
        onExit = function() B.samples = false; B:Update() end,
        isActive = function() return B.Settings().enabled end,
    })
    B:RequestUpdate()
end

------------------------------------------------------------------------
-- Événements
------------------------------------------------------------------------

local frame = CreateFrame("Frame")
EF:SafeRegisterEvents(frame, {
    "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD",
    "SPELLS_CHANGED", "LEARNED_SPELL_IN_TAB", "LEARNED_SPELL_IN_SKILL_LINE",
    "PLAYER_TALENT_UPDATE", "TRAIT_CONFIG_UPDATED", "CHARACTER_POINTS_CHANGED",
    "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST",
    "PLAYER_CONTROL_LOST", "PLAYER_CONTROL_GAINED",
    "UNIT_ENTERED_VEHICLE", "UNIT_EXITED_VEHICLE",
    "PLAYER_REGEN_ENABLED",
})
if not pcall(frame.RegisterUnitEvent, frame, "UNIT_AURA", "player") then
    EF:SafeRegisterEvents(frame, { "UNIT_AURA" })
end
if not pcall(frame.RegisterUnitEvent, frame, "UNIT_SPELLCAST_SUCCEEDED", "player") then
    EF:SafeRegisterEvents(frame, { "UNIT_SPELLCAST_SUCCEEDED" })
end
frame:SetScript("OnEvent", function(_, event, unit, _, spellID)
    if event == "UNIT_SPELLCAST_SUCCEEDED" then
        if unit == "player" and EF.db then pcall(B.OnSpellCast, B, spellID) end
        return
    end
    if event == "PLAYER_LOGIN" then
        if not display then CreateDisplay() end
        bookDirty = true
    elseif event == "UNIT_AURA" then
        if unit ~= "player" then return end
    elseif event == "SPELLS_CHANGED" or event:find("^LEARNED_SPELL")
        or event == "PLAYER_TALENT_UPDATE" or event == "TRAIT_CONFIG_UPDATED"
        or event == "CHARACTER_POINTS_CHANGED" or event == "PLAYER_ENTERING_WORLD" then
        bookDirty = true
        if EF.BuffsConfig and EF.BuffsConfig.Refresh then EF.BuffsConfig:Refresh() end
    end
    dirty = true
end)

------------------------------------------------------------------------
-- Diagnostic : /ef debug buffs
------------------------------------------------------------------------

function B:Debug()
    if not EF.db then return end
    ScanAuras()
    local lines = {}
    local function L(...) table.insert(lines, string.format(...)) end
    local s = B.Settings()
    L("Buffs traqués : %s ; seuil « expire bientôt » : %d s", s.enabled and "actif" or "désactivé", B.THRESHOLD)
    L("Affichage : %s, %s ; caché (mort / taxi / véhicule) : %s", display and "créé" or "pas créé",
        display and (display:IsShown() and "visible" or "caché") or "-", Hidden() and "oui" or "non")
    Book()
    L("Grimoire : %d sorts ; auras du joueur : %d%s", bookCount, auraCount,
        auraSecret and " (ILLISIBLES : état précédent gardé + sorts lancés)" or "")
    local _, instanceType = IsInInstance()
    L("Instance : %s ; en combat : %s", tostring(instanceType), InCombatLockdown() and "oui" or "non")
    local lc = B.lastCast
    if lc then
        L("Dernier sort lancé vu : %s, il y a %d s (auras alors %s)",
            lc.secretID and "n° secret (illisible)" or ((lc.name or "?") .. " (" .. tostring(lc.id) .. ")"),
            GetTime() - lc.time, lc.secret and "illisibles" or "lisibles")
    else
        L("Dernier sort lancé vu : aucun")
    end
    L("")
    for i, e in ipairs(B:List()) do
        local main, alt = B:EntryName(e, 20)
        local known, present, rem = B:State(e)
        local state
        if not known then state = "non connu par ce perso"
        elseif not present then state = "MANQUANT (sort connu : " .. known .. ")"
        elseif rem then state = string.format("présent, %d s restantes", rem)
        else state = "présent (sans fin)" end
        L("%d. %s%s [%s%s] %s : %s", i, main, alt and (" " .. alt) or "",
            e.actif == false and "inactif, " or "", e.cle or "ajout perso",
            "IDs " .. table.concat(e.sorts or {}, ", "), state)
    end
    L("")
    L("Auras du joueur (nom = fin) :")
    for k, v in pairs(auras) do
        if type(k) == "string" then L("  %s = %s", k, v == 0 and "sans fin" or string.format("%.0f s", v - GetTime())) end
    end
    EF:ShowCopyWindow("Diagnostic : buffs traqués", table.concat(lines, "\n"))
end
