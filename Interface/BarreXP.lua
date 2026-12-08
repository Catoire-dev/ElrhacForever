-- ElrhacForever - Interface : barre d'expérience
-- Reprise de la barre d'XP de NaowhForever (NaowhForever_QoL/XP/XPBar.lua et
-- XPBarFX.lua, lus avec la permission de l'utilisateur), réécrite pour l'addon :
--   * remplissage en dégradé, puis à sa suite l'XP des quêtes accomplies (orange),
--     éventuellement celle des quêtes en cours (orange pâle), puis l'XP de repos
--     (bleu) ;
--   * 3 textes SUR la barre (gauche, centre, droite) et 8 emplacements AUTOUR
--     (temps de jeu, session, XP/h, temps avant le niveau...), chaque texte
--     n'étant affiché qu'à un seul endroit ; police réduite si la place manque ;
--   * effets facultatifs : brillance, graduations tous les 10 %, pulsation à la
--     remise d'une quête, lueur quand les quêtes accomplies suffisent pour monter
--     de niveau, flash au passage de niveau, détail au survol ;
--   * cache la barre d'XP de Blizzard (SetAlpha(0), pas Hide : la disposition des
--     barres d'action ne bouge pas), sauf option ;
--   * Ctrl + clic droit sur la barre : nouvelle session (durée, XP/h).
--   * couleurs, police, contour et texture réglables (polices / textures de
--     LibSharedMedia si un autre addon la fournit) ;
--   * réglages par défaut = configuration de l'utilisateur dans NaowhForever
--     (couleurs, position), recréée ici pour pouvoir supprimer NaowhForever.
-- Non repris : aperçu interactif des options, rayures sur le repos (image propre
-- à NaowhForever), lien avec leur barre de réputation.
-- Réglages : EF.db.interface.barreXP. Position : mode déplacement commun
-- (Deplacement.lua, clé "barreXP").

local _, EF = ...

local X = {}
EF.BarreXP = X

------------------------------------------------------------------------
-- Constantes
------------------------------------------------------------------------

local PERCENT = 100
local MINUTE, HOUR, DAY = 60, 3600, 86400
local MIN_RATE_TIME = 60        -- durée minimale pour l'XP/h (pas de pic en début de session)
X.MIN_WIDTH = 400
local SIDE_GAP, SLOT_DROP, TEXT_GAP = 6, 4, 8
local SLOT_FONT_MIN = 8
local INSIDE_INSET = 8
local INSIDE_SHARE, INSIDE_MIN = 0.55, 10   -- taille des textes sur la barre = 55 % de sa hauteur
local RESTED_MIN_W = 3
local HIDDEN_BELOW = 0.5
local TRACK_RAISE, EDGE_RAISE, TEXT_RAISE, FX_RAISE = 1, 4, 5, 6
local QUEST_SCAN_DELAY = 0.3
local PET_LINE = 3
local FLAT = "Interface\\Buttons\\WHITE8x8"
local STAR = "Interface\\Cooldown\\star4"
-- Position par défaut : celle de la barre de l'utilisateur dans NaowhForever
local DEFAULT_POS = { point = "CENTER", relPoint = "CENTER", x = 0, y = -67 }
local PVP_INSTANCES = { pvp = true, arena = true }

local LOOK = { SHEEN = 0.16, SHADE = 0.22, SPARK_W = 8, SPARK = 0.6, TICKS = 10, TICK_ALPHA = 0.35,
    TICK_SHARE = 0.2, TICK_MIN = 3, RESTED_ALPHA = 0.45, RESTED_EDGE = 0.95, LIFT = 1.6 }
local PULSE = { FLASH = 0.9, FADE = 0.8, RISE = 18, HOLD = 0.35, TEXT_FADE = 0.9, SIZE = 13, GAP = 2, EDGE = 24,
    WAIT = 0.15, SETTLE = 0.2 }
local READY = { LOW = 0.1, HIGH = 0.5, BEAT = 0.9, STAR = 16 }
local LEVEL = { FLASH = 0.75, IN = 0.15, DRAIN = 0.7, GONE = 0.01 }
local KILL = { BASE = 45, PER_LEVEL = 5, RESTED = 2 }   -- estimation de l'XP d'un monstre de son niveau

-- Couleurs par défaut : celles de l'utilisateur dans NaowhForever (remplissage,
-- quêtes, quêtes en cours, repos), sinon le thème par défaut de NaowhForever.
-- Réglables : EF.db.interface.barreXP.couleurs[clé] = { r, g, b } (absent = défaut)
local COLOR = {
    gold = { r = 1, g = 0.82, b = 0.25 },
}
local FILL_DARK = 0.55       -- début du dégradé du remplissage = couleur x 0,55

X.COLORS = {
    { key = "remplissage", label = "Remplissage", r = 0, g = 1, b = 0.0470588,
      help = "Ton expérience. Le début de la barre est d'une teinte plus sombre." },
    { key = "quetes", label = "Quêtes accomplies", r = 0, g = 0.2705882, b = 0.0117647,
      help = "L'XP des quêtes accomplies, et son texte." },
    { key = "quetesEnCours", label = "Quêtes en cours", r = 0.4392157, g = 0, b = 0.0235294,
      help = "L'XP des quêtes en cours (case « XP des quêtes en cours »)." },
    { key = "repos", label = "Repos", r = 0, g = 0.4, b = 0.7019608,
      help = "L'XP de repos, et son texte." },
    { key = "familier", label = "XP du familier", r = 0x5f / 255, g = 0xc2 / 255, b = 0x4a / 255,
      help = "L'XP du familier de chasseur, et son texte." },
    { key = "fond", label = "Fond", r = 0x19 / 255, g = 0x1b / 255, b = 0x1d / 255,
      help = "Derrière le remplissage (opacité réglable plus bas)." },
    { key = "bordure", label = "Bordure", r = 0, g = 0, b = 0, help = "Le trait autour de la barre." },
}
local COLOR_BY_KEY = {}
for _, c in ipairs(X.COLORS) do COLOR_BY_KEY[c.key] = c end

-- Couleurs des textes (quêtes, repos, familier : suivent les couleurs de la barre)
local HEX = { label = "|cff9a9ea6", value = "|cfff0f1f3", quest = "|cfff2a900", rested = "|cff6b8cff",
    pet = "|cff5fc24a" }

-- Polices et textures intégrées (+ celles de LibSharedMedia si présente)
local BUILTIN_FONTS = {
    { value = "Friz Quadrata", path = "Fonts\\FRIZQT__.TTF" },
    { value = "Arial Narrow", path = "Fonts\\ARIALN.TTF" },
    { value = "Morpheus", path = "Fonts\\MORPHEUS.TTF" },
    { value = "Skurri", path = "Fonts\\SKURRI.TTF" },
}
local BUILTIN_TEXTURES = {
    { value = "Blizzard", path = "Interface\\TargetingFrame\\UI-StatusBar" },
    { value = "Blizzard (raid)", path = "Interface\\RaidFrame\\Raid-Bar-Hp-Fill" },
    { value = "Blizzard (compétences)", path = "Interface\\PaperDollInfoFrame\\UI-Character-Skills-Bar" },
}
X.OUTLINES = {
    { value = "NONE", label = "Aucun" },
    { value = "", label = "Ombre" },
    { value = "OUTLINE", label = "Contour" },
    { value = "THICKOUTLINE", label = "Contour épais" },
}

------------------------------------------------------------------------
-- Emplacements et textes (aussi utilisés par Options/Interface.lua)
------------------------------------------------------------------------

local TOP_LEFT, TOP, TOP_RIGHT, LEFT, RIGHT, BOTTOM_LEFT, BOTTOM, BOTTOM_RIGHT = 1, 2, 3, 4, 5, 6, 7, 8

-- Autour de la barre : réglages EF.db.interface.barreXP.autour[key]
X.SLOTS = {
    { key = "hautGauche", label = "En haut à gauche", point = "BOTTOMLEFT", rel = "TOPLEFT", y = SLOT_DROP,
      justify = "LEFT" },
    { key = "haut", label = "En haut", point = "BOTTOM", rel = "TOP", y = SLOT_DROP, justify = "CENTER" },
    { key = "hautDroite", label = "En haut à droite", point = "BOTTOMRIGHT", rel = "TOPRIGHT", y = SLOT_DROP,
      justify = "RIGHT" },
    { key = "gauche", label = "À gauche", point = "RIGHT", rel = "LEFT", x = -SIDE_GAP, y = 0, justify = "RIGHT" },
    { key = "droite", label = "À droite", point = "LEFT", rel = "RIGHT", x = SIDE_GAP, y = 0, justify = "LEFT" },
    { key = "basGauche", label = "En bas à gauche", point = "TOPLEFT", rel = "BOTTOMLEFT", y = -SLOT_DROP,
      justify = "LEFT" },
    { key = "bas", label = "En bas", point = "TOP", rel = "BOTTOM", y = -SLOT_DROP, justify = "CENTER" },
    { key = "basDroite", label = "En bas à droite", point = "TOPRIGHT", rel = "BOTTOMRIGHT", y = -SLOT_DROP,
      justify = "RIGHT" },
}

-- Sur la barre : réglages EF.db.interface.barreXP.dans[key]
X.INSIDE = {
    { key = "gauche", label = "À gauche", point = "LEFT", justify = "LEFT" },
    { key = "centre", label = "Au centre", point = "CENTER", justify = "CENTER" },
    { key = "droite", label = "À droite", point = "RIGHT", justify = "RIGHT" },
}

X.INSIDE_CHOICES = {
    { value = "none", label = "Aucun" },
    { value = "level", label = "Niveau (« Niveau 20 »)" },
    { value = "levelshort", label = "Niveau (« Niv. 20 »)" },
    { value = "levelnum", label = "Niveau (« 20 »)" },
    { value = "xp", label = "XP actuelle / maximum" },
    { value = "percent", label = "Pourcentage d'XP" },
    { value = "rested", label = "Pourcentage de repos" },
}

X.SLOT_CHOICES = {
    { value = "none", label = "Aucun" },
    { value = "played", label = "Temps de jeu" },
    { value = "session", label = "Durée de la session" },
    { value = "completed", label = "Quêtes accomplies (%)" },
    { value = "completedxp", label = "Quêtes accomplies (XP)" },
    { value = "rested", label = "XP de repos" },
    { value = "pace", label = "Rythme de progression" },
    { value = "leveling", label = "Temps avant le niveau" },
    { value = "xphour", label = "XP par heure" },
    { value = "pet", label = "XP du familier" },
}

-- Variantes d'un même texte (un seul affiché à la fois)
local SAME_TEXT = { levelshort = "level", levelnum = "level" }

local TEXT = {
    PLAYED = "Joué :|r ",
    THIS_LEVEL = "Ce niveau :|r ",
    SESSION = "Session :|r ",
    COMPLETED = "Quêtes accomplies :|r ",
    RESTED = "Repos :|r ",
    PET = "Familier :|r ",
    TO_LEVEL = "Niveau dans :|r ",
    XP_HOUR = "XP/h :|r ",
    PACE = "Niveau dans %s à %s/h",
    PART = "|r   ",
    PERCENT = "%.1f%%",
    DAYS = "%dj %dh",
    HOURS = "%dh %dmin",
    MINUTES = "%dmin",
    MILLIONS = "%.1fM",
    THOUSANDS = "%.1fk",
    LEVEL = "Niveau ",
    LVL = "Niv. ",
    MAX_LEVEL = "Niveau maximum",
    OF = " / ",
    RESTED_SHARE = "Repos %.1f%%",
    -- Détail au survol
    TIP_LEFT = "XP avant le niveau : %s (%s)",
    TIP_DONE = "Quêtes accomplies : %s",
    TIP_ENOUGH = "Quêtes accomplies : %s, assez pour monter de niveau",
    TIP_OPEN = "Quêtes en cours : %s",
    TIP_RESTED = "Repos : %s",
    TIP_KILLS = "Environ %d monstres de ton niveau",
    TIP_PACE = "%s à ton rythme",
    TIP_RESET = "Ctrl + clic droit : nouvelle session",
}

------------------------------------------------------------------------
-- Réglages
------------------------------------------------------------------------

local function Settings()
    return EF.db and EF.db.interface.barreXP
end
X.Settings = Settings

local function On()
    local s = Settings()
    return s and s.enabled
end

-- Couleur réglée (table {r, g, b}) ou par défaut
function X:Color(key)
    local s = Settings()
    local c = s and s.couleurs[key]
    if c then return c end
    local d = COLOR_BY_KEY[key]
    return { r = d.r, g = d.g, b = d.b }
end

function X:SetColor(key, r, g, b)
    local s = Settings()
    s.couleurs[key] = r and { r = r, g = g, b = b } or nil
    self:Apply()
end

function X:ResetColors()
    wipe(Settings().couleurs)
    self:Apply()
end

local function LSM()
    return LibStub and LibStub("LibSharedMedia-3.0", true)
end

-- Choix proposés dans les options (listes recalculées à chaque ouverture :
-- LibSharedMedia peut avoir reçu de nouvelles entrées)
local function MediaChoices(builtin, kind, defaultLabel, selected)
    local list, seen = { { value = "", label = defaultLabel } }, { [""] = true }
    for _, m in ipairs(builtin) do
        table.insert(list, { value = m.value, label = m.value })
        seen[m.value] = true
    end
    local lsm = LSM()
    if lsm then
        for _, name in ipairs(lsm:List(kind)) do
            if not seen[name] then
                table.insert(list, { value = name, label = name })
                seen[name] = true
            end
        end
    end
    if selected and not seen[selected] then
        table.insert(list, { value = selected, label = selected .. " (indisponible)" })
    end
    return list
end

function X:FontChoices()
    return MediaChoices(BUILTIN_FONTS, "font", "Police du jeu", Settings().police)
end

function X:TextureChoices()
    return MediaChoices(BUILTIN_TEXTURES, "statusbar", "Unie", Settings().texture)
end

local function MediaPath(builtin, kind, name)
    if not name or name == "" then return nil end
    for _, m in ipairs(builtin) do
        if m.value == name then return m.path end
    end
    local lsm = LSM()
    return lsm and lsm:Fetch(kind, name, true) or nil
end

local function FontPath()
    return MediaPath(BUILTIN_FONTS, "font", Settings().police) or STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
end

local function TexturePath()
    return MediaPath(BUILTIN_TEXTURES, "statusbar", Settings().texture) or FLAT
end

local function Hex(c)
    return ("|cff%02x%02x%02x"):format(math.floor(c.r * 255 + 0.5), math.floor(c.g * 255 + 0.5),
        math.floor(c.b * 255 + 0.5))
end

local function TextOf(which)
    return SAME_TEXT[which] or which
end

-- Un texte n'est affiché qu'à un seul endroit : le choisir ailleurs le retire
-- de son ancien emplacement. group = "dans" | "autour".
function X:SetText(group, key, value)
    local s = Settings()
    local spots = group == "dans" and X.INSIDE or X.SLOTS
    if value ~= "none" then
        for _, spot in ipairs(spots) do
            if spot.key ~= key and TextOf(s[group][spot.key]) == TextOf(value) then
                s[group][spot.key] = "none"
            end
        end
    end
    s[group][key] = value
    self:Apply()
end

-- Après chargement : supprimer les doublons éventuels
local function OneEach(group, spots)
    local t, seen = Settings()[group], {}
    for _, spot in ipairs(spots) do
        local which = t[spot.key]
        if which and which ~= "none" then
            local text = TextOf(which)
            if seen[text] then t[spot.key] = "none" else seen[text] = true end
        end
    end
end

local function ShowsText(which)
    for _, slot in ipairs(X.SLOTS) do
        if Settings().autour[slot.key] == which then return true end
    end
    return false
end

------------------------------------------------------------------------
-- Utilitaires
------------------------------------------------------------------------

local function Short(n)
    if n >= 1000000 then return TEXT.MILLIONS:format(n / 1000000) end
    if n >= 1000 then return TEXT.THOUSANDS:format(n / 1000) end
    return tostring(math.floor(n))
end

local function Grouped(n)
    n = math.floor(n)
    if BreakUpLargeNumbers then return BreakUpLargeNumbers(n) end
    return tostring(n)
end

local function Duration(seconds)
    seconds = math.max(0, math.floor(seconds))
    local d, h, m = math.floor(seconds / DAY), math.floor(seconds / HOUR) % 24, math.floor(seconds / MINUTE) % 60
    if d > 0 then return TEXT.DAYS:format(d, h) end
    if h > 0 then return TEXT.HOURS:format(h, m) end
    return TEXT.MINUTES:format(m)
end

local function Lift(c)
    return math.min(c * LOOK.LIFT, 1)
end

local function MaxLevel()
    if GetMaxLevelForPlayerExpansion then return GetMaxLevelForPlayerExpansion() end
    return MAX_PLAYER_LEVEL or 60
end

local function AtMaxLevel()
    return UnitLevel("player") >= MaxLevel() or (IsXPUserDisabled and IsXPUserDisabled())
end

local function InPvP()
    local _, kind = IsInInstance()
    return PVP_INSTANCES[kind] == true
end

-- GetRealmName() renvoie "" sur ce client : royaume = n° de serveur du GUID
-- (UnitGUID("player") = "Player-<serveur>-<id>")
local function CharKey()
    local realm = GetRealmName()
    if not realm or realm == "" then
        realm = (UnitGUID("player") or ""):match("^Player%-(%d+)%-") or "?"
    end
    return (UnitName("player") or "?") .. "-" .. realm
end

------------------------------------------------------------------------
-- Temps de jeu (/played demandé une fois, sans message dans le chat)
------------------------------------------------------------------------

local Played = {}
local playedTotal, playedLevel, playedAt, playedKnownLevel
local playedFrame, playedListening, playedAsking
local mutedChat = {}
local Update   -- défini plus bas

local function RestoreChat()
    for _, cf in ipairs(mutedChat) do cf:RegisterEvent("TIME_PLAYED_MSG") end
    wipe(mutedChat)
    playedAsking = false
end

local function RequestPlayed()
    if playedAsking then return end
    playedAsking = true
    for i = 1, NUM_CHAT_WINDOWS or 10 do
        local cf = _G["ChatFrame" .. i]
        if cf and cf:IsEventRegistered("TIME_PLAYED_MSG") then
            cf:UnregisterEvent("TIME_PLAYED_MSG")
            table.insert(mutedChat, cf)
        end
    end
    RequestTimePlayed()
    C_Timer.After(5, RestoreChat)   -- au cas où la réponse n'arrive pas
end

local function OnPlayedEvent(_, event, arg1, arg2)
    local now = GetTime()
    if event == "TIME_PLAYED_MSG" then
        playedTotal, playedLevel, playedAt, playedKnownLevel = arg1, arg2, now, UnitLevel("player")
        if playedAsking then C_Timer.After(0, RestoreChat) end
    elseif event == "PLAYER_LEVEL_UP" then
        if playedTotal then
            playedTotal, playedLevel, playedAt = playedTotal + now - playedAt, 0, now
        end
        playedKnownLevel = arg1
    end
    if Update then Update() end
end

function Played.Want()
    if not playedFrame then
        playedFrame = CreateFrame("Frame")
        playedFrame:SetScript("OnEvent", OnPlayedEvent)
    end
    if not playedListening then
        playedFrame:RegisterEvent("TIME_PLAYED_MSG")
        playedFrame:RegisterEvent("PLAYER_LEVEL_UP")
        playedListening = true
    end
    if not playedTotal or playedKnownLevel ~= UnitLevel("player") then RequestPlayed() end
end

function Played.Drop()
    if playedListening then
        playedFrame:UnregisterAllEvents()
        playedListening = false
    end
end

function Played.Total()
    return playedTotal and playedTotal + GetTime() - playedAt
end

function Played.Level()
    return playedTotal and playedLevel + GetTime() - playedAt
end

------------------------------------------------------------------------
-- État
------------------------------------------------------------------------

local bar, clock, questTimer
local unlocked, inPvP, inCombat, hovered
local sessionStart, sessionXP = nil, 0
local lastXP, lastXPMax
local questDone, questOpen = 0, 0
local hiddenQuests = {}

local function PetXP()
    if not HasPetUI or not GetPetExperience then return nil end
    local _, hunterPet = HasPetUI()
    if not hunterPet then return nil end
    local level = UnitLevel("pet")
    if level >= MaxLevel() then return nil end
    local xp, need = GetPetExperience()
    if not need or need <= 0 then return nil end
    return level, xp / need
end

-- XP des quêtes du journal : accomplies (à rendre) et en cours
local function ScanQuests()
    questTimer = nil
    questDone, questOpen = 0, 0
    if not (C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetQuestIDForLogIndex
        and GetQuestLogRewardXP) then return end
    for i = 1, C_QuestLog.GetNumQuestLogEntries() do
        local id = C_QuestLog.GetQuestIDForLogIndex(i)
        if id and id ~= 0 then
            local hidden = hiddenQuests[id]
            if hidden == nil then
                local info = C_QuestLog.GetInfo(i)
                if info then
                    hidden = info.isHidden == true
                    hiddenQuests[id] = hidden
                end
            end
            if hidden == false then
                local xp = GetQuestLogRewardXP(id) or 0
                if C_QuestLog.IsComplete(id) then
                    questDone = questDone + xp
                else
                    questOpen = questOpen + xp
                end
            end
        end
    end
end

-- Session (durée, XP gagnée) : conservée au /reload sauf option
local function SaveSession()
    local s = Settings()
    if not s then return end
    s.sessions[CharKey()] = sessionStart and { start = sessionStart, xp = sessionXP } or nil
end

local function LoadSession(isReload)
    local saved = Settings().sessions[CharKey()]
    if isReload and saved and saved.start and not Settings().sessionReload then
        sessionStart, sessionXP = saved.start, saved.xp or 0
    end
end

local function Rate()
    if not sessionStart then return 0 end
    return sessionXP / (math.max(time() - sessionStart, MIN_RATE_TIME) / HOUR)
end

------------------------------------------------------------------------
-- Textes
------------------------------------------------------------------------

local function SlotText(which, maxed, max)
    local LABEL, VALUE = HEX.label, HEX.value
    if which == "played" then
        local total = Played.Total()
        if not total then return "" end
        return LABEL .. TEXT.PLAYED .. VALUE .. Duration(total) .. TEXT.PART
            .. LABEL .. TEXT.THIS_LEVEL .. VALUE .. Duration(Played.Level()) .. "|r"
    elseif which == "session" then
        return LABEL .. TEXT.SESSION .. VALUE .. Duration(time() - sessionStart) .. "|r"
    elseif which == "pet" then
        local level, share = PetXP()
        if not level then return "" end
        return LABEL .. TEXT.PET .. VALUE .. TEXT.LVL .. level .. " " .. HEX.pet
            .. TEXT.PERCENT:format(share * PERCENT) .. "|r"
    elseif maxed then
        return ""
    elseif which == "completed" then
        return LABEL .. TEXT.COMPLETED .. HEX.quest .. TEXT.PERCENT:format(questDone / max * PERCENT) .. "|r"
    elseif which == "completedxp" then
        return LABEL .. TEXT.COMPLETED .. HEX.quest .. Grouped(questDone) .. "|r"
    elseif which == "rested" then
        return LABEL .. TEXT.RESTED .. HEX.rested
            .. TEXT.PERCENT:format((GetXPExhaustion() or 0) / max * PERCENT) .. "|r"
    end
    local rate = Rate()
    if rate <= 0 then return "" end
    local left = math.max(max - UnitXP("player"), 0)
    if which == "leveling" then
        return LABEL .. TEXT.TO_LEVEL .. VALUE .. Duration(left / rate * HOUR) .. "|r"
    elseif which == "xphour" then
        return LABEL .. TEXT.XP_HOUR .. VALUE .. Short(rate) .. "|r"
    elseif which == "pace" then
        return LABEL .. TEXT.PACE:format(VALUE .. Duration(left / rate * HOUR) .. "|r" .. LABEL,
            VALUE .. Short(rate) .. "|r" .. LABEL) .. "|r"
    end
    return ""
end

local function InsideText(which, level, xp, max, maxed, pct, rested)
    if which == "level" then return TEXT.LEVEL .. level end
    if which == "levelshort" then return TEXT.LVL .. level end
    if which == "levelnum" then return tostring(level) end
    if which == "xp" then return maxed and TEXT.MAX_LEVEL or (Grouped(xp) .. TEXT.OF .. Grouped(max)) end
    if which == "percent" then return TEXT.PERCENT:format(pct) end
    if which == "rested" and not maxed then return TEXT.RESTED_SHARE:format(rested / max * PERCENT) end
    return ""
end

------------------------------------------------------------------------
-- Ajustement des textes : une rangée (gauche, centre, droite) partage la
-- largeur de la barre ; si elle ne suffit pas, la police est réduite.
------------------------------------------------------------------------

local function Natural(fs)
    local text = fs:GetText()
    if not text or text == "" then return 0 end
    local width = fs.GetUnboundedStringWidth and fs:GetUnboundedStringWidth() or fs:GetStringWidth()
    return math.ceil(width) + 1
end

local function RowNeed(nl, nm, nr)
    local shown = (nl > 0 and 1 or 0) + (nm > 0 and 1 or 0) + (nr > 0 and 1 or 0)
    return nl + nm + nr + math.max(0, shown - 1) * TEXT_GAP
end

-- Largeurs des trois textes ; le centre est décalé si un côté est trop long
local function FitRow(w, left, mid, right, placeMid, midIndex)
    local nl, nr, nm = Natural(left), Natural(right), Natural(mid)
    if nm > 0 then
        if nl == 0 and nr == 0 then
            mid:SetWidth(math.max(1, w))
            placeMid(midIndex, 0)
        elseif RowNeed(nl, nm, nr) <= w then
            local from = nl > 0 and nl + TEXT_GAP or 0
            local to = w - (nr > 0 and nr + TEXT_GAP or 0)
            local centre = math.min(math.max(w / 2, from + nm / 2), to - nm / 2)
            mid:SetWidth(nm)
            placeMid(midIndex, centre - w / 2)
            left:SetWidth(math.max(1, centre - nm / 2 - TEXT_GAP))
            right:SetWidth(math.max(1, w - centre - nm / 2 - TEXT_GAP))
        else
            local third = math.max(1, w / 3 - TEXT_GAP)
            left:SetWidth(third)
            mid:SetWidth(third)
            right:SetWidth(third)
            placeMid(midIndex, 0)
        end
    elseif nl + nr + TEXT_GAP <= w then
        left:SetWidth(math.max(1, w - nr - TEXT_GAP))
        right:SetWidth(math.max(1, w - nl - TEXT_GAP))
    else
        left:SetWidth(math.max(1, w / 2 - TEXT_GAP))
        right:SetWidth(math.max(1, w / 2 - TEXT_GAP))
    end
end

-- Police et contour réglés ; "NONE" = rien, "" = ombre portée
local function SetFontSize(fs, size)
    local s = Settings()
    local font, outline = FontPath(), s and s.contour or "OUTLINE"
    if fs.efSize == size and fs.efFont == font and fs.efOutline == outline then return end
    fs.efSize, fs.efFont, fs.efOutline = size, font, outline
    local flags = (outline == "NONE" or outline == "") and "" or outline
    if not fs:SetFont(font, size, flags) then fs:SetFont(STANDARD_TEXT_FONT, size, flags) end
    if outline == "" then
        fs:SetShadowOffset(1, -1)
        fs:SetShadowColor(0, 0, 0, 1)
    else
        fs:SetShadowOffset(0, 0)
    end
end

-- Largeur qu'aurait le texte à la taille de base
local function AtFull(fs, base)
    return Natural(fs) * base / (fs.efSize or base)
end

local function RowSize(w, left, mid, right, base)
    local need = RowNeed(AtFull(left, base), AtFull(mid, base), AtFull(right, base))
    if need <= w then return base end
    return math.max(SLOT_FONT_MIN, math.floor(base * w / need))
end

local function FitSlotRow(slots, w, placeMid, base, l, m, r)
    local size = RowSize(w, slots[l], slots[m], slots[r], base)
    SetFontSize(slots[l], size)
    SetFontSize(slots[m], size)
    SetFontSize(slots[r], size)
    FitRow(w, slots[l], slots[m], slots[r], placeMid, m)
end

local function InsideFont(h)
    return math.max(INSIDE_MIN, math.floor(h * INSIDE_SHARE))
end

local function TextsChanged(list)
    local changed = false
    for _, fs in ipairs(list) do
        local text = fs:GetText()
        if text ~= fs.efText then
            fs.efText = text
            changed = true
        end
    end
    return changed
end

------------------------------------------------------------------------
-- Animations
------------------------------------------------------------------------

local function HideParent(group)
    group:GetParent():Hide()
end

local function Fade(region, from, duration, delay)
    local group = region:CreateAnimationGroup()
    local alpha = group:CreateAnimation("Alpha")
    alpha:SetFromAlpha(from)
    alpha:SetToAlpha(0)
    alpha:SetDuration(duration)
    alpha:SetStartDelay(delay or 0)
    group:SetScript("OnFinished", HideParent)
    return group
end

local function Beat(region)
    local group = region:CreateAnimationGroup()
    group:SetLooping("BOUNCE")
    local alpha = group:CreateAnimation("Alpha")
    alpha:SetFromAlpha(READY.LOW)
    alpha:SetToAlpha(READY.HIGH)
    alpha:SetDuration(READY.BEAT)
    return group
end

local function Rise(region)
    local group = Fade(region, 1, PULSE.TEXT_FADE, PULSE.HOLD)
    local move = group:CreateAnimation("Translation")
    move:SetOffset(0, PULSE.RISE)
    move:SetDuration(PULSE.HOLD + PULSE.TEXT_FADE)
    return group
end

-- Passage de niveau : flash doré qui se vide vers la droite
local function Drain(region)
    local group = region:CreateAnimationGroup()
    local light = group:CreateAnimation("Alpha")
    light:SetFromAlpha(0)
    light:SetToAlpha(LEVEL.FLASH)
    light:SetDuration(LEVEL.IN)
    light:SetOrder(1)
    local shrink = group:CreateAnimation("Scale")
    if shrink.SetScaleFrom then
        shrink:SetScaleFrom(1, 1)
        shrink:SetScaleTo(LEVEL.GONE, 1)
    else
        shrink:SetFromScale(1, 1)
        shrink:SetToScale(LEVEL.GONE, 1)
    end
    shrink:SetOrigin("RIGHT", 0, 0)
    shrink:SetDuration(LEVEL.DRAIN)
    shrink:SetOrder(2)
    local fade = group:CreateAnimation("Alpha")
    fade:SetFromAlpha(LEVEL.FLASH)
    fade:SetToAlpha(0)
    fade:SetDuration(LEVEL.DRAIN)
    fade:SetOrder(2)
    group:SetScript("OnFinished", HideParent)
    return group
end

------------------------------------------------------------------------
-- Construction de la barre
------------------------------------------------------------------------

local function Flat(parent, layer, sub, blend)
    local tex = parent:CreateTexture(nil, layer, nil, sub)
    tex:SetTexture(FLAT)
    if blend then tex:SetBlendMode(blend) end
    return tex
end

local function NewFont(parent, size)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    SetFontSize(fs, size)
    fs:SetTextColor(0xf0 / 255, 0xf1 / 255, 0xf3 / 255, 1)
    fs:SetWordWrap(false)
    return fs
end

local function BuildLook(b)
    b.bg = b:CreateTexture(nil, "BACKGROUND")
    b.bg:SetAllPoints()

    -- Piste (découpe tout ce qui dépasse de la barre)
    b.track = CreateFrame("Frame", nil, b)
    b.track:SetAllPoints()
    b.track:SetClipsChildren(true)
    b.track:SetFrameLevel(b:GetFrameLevel() + TRACK_RAISE)
    local track = b.track

    b.fill = Flat(track, "ARTWORK", 0)
    b.open = Flat(track, "ARTWORK", -1)
    b.rested = Flat(track, "ARTWORK", 0)
    b.done = Flat(track, "ARTWORK", 1)
    b.restedEdge = track:CreateTexture(nil, "ARTWORK", nil, 2)
    b.restedEdge:SetWidth(1)

    -- Familier (chasseur) : fine ligne en bas
    b.petBack = Flat(track, "OVERLAY", 1)
    b.petBack:SetPoint("BOTTOMLEFT")
    b.petBack:SetPoint("BOTTOMRIGHT")
    b.petBack:SetHeight(PET_LINE)
    b.pet = Flat(track, "OVERLAY", 2)
    b.pet:SetPoint("BOTTOMLEFT")
    b.pet:SetHeight(PET_LINE)
    b.petBack:Hide()
    b.pet:Hide()

    -- Brillance, ombre, étincelle au bout du remplissage, graduations
    b.sheen = Flat(track, "OVERLAY", 0)
    b.sheen:SetPoint("TOPLEFT")
    b.sheen:SetPoint("TOPRIGHT")
    b.sheen:SetGradient("VERTICAL", CreateColor(1, 1, 1, 0), CreateColor(1, 1, 1, LOOK.SHEEN))
    b.shade = Flat(track, "OVERLAY", 0)
    b.shade:SetPoint("BOTTOMLEFT")
    b.shade:SetPoint("BOTTOMRIGHT")
    b.shade:SetGradient("VERTICAL", CreateColor(0, 0, 0, LOOK.SHADE), CreateColor(0, 0, 0, 0))
    b.spark = Flat(track, "OVERLAY", 2, "ADD")
    b.spark:SetWidth(LOOK.SPARK_W)
    b.spark:SetGradient("HORIZONTAL", CreateColor(1, 1, 1, 0), CreateColor(1, 1, 1, LOOK.SPARK))
    b.ticks = {}
    for i = 1, LOOK.TICKS - 1 do
        local t = track:CreateTexture(nil, "OVERLAY", nil, 1)
        t:SetColorTexture(0, 0, 0, LOOK.TICK_ALPHA)
        t:SetWidth(1)
        b.ticks[i] = t
    end

    -- Effets
    b.readyGlow = Flat(track, "OVERLAY", 3, "ADD")
    b.readyGlow:SetAllPoints(b.done)
    b.readyGlow:Hide()
    b.readyBeat = Beat(b.readyGlow)
    b.gain = Flat(track, "OVERLAY", 4, "ADD")
    b.gain:Hide()
    b.gainFade = Fade(b.gain, PULSE.FLASH, PULSE.FADE)
    b.levelFlash = Flat(track, "OVERLAY", 5, "ADD")
    b.levelFlash:SetVertexColor(COLOR.gold.r, COLOR.gold.g, COLOR.gold.b, 1)
    b.levelFlash:SetPoint("TOPLEFT")
    b.levelFlash:SetPoint("BOTTOMLEFT")
    b.levelFlash:Hide()
    b.levelDrain = Drain(b.levelFlash)

    -- Bordure noire d'1 pixel
    b.edge = CreateFrame("Frame", nil, b)
    b.edge:SetAllPoints()
    b.edge:SetFrameLevel(b:GetFrameLevel() + EDGE_RAISE)
    b.edges = {}
    local function Edge(p1, p2, horiz)
        local t = b.edge:CreateTexture(nil, "OVERLAY")
        t:SetColorTexture(0, 0, 0, 1)
        table.insert(b.edges, t)
        t:SetPoint(p1)
        t:SetPoint(p2)
        if PixelUtil then
            if horiz then PixelUtil.SetHeight(t, 1) else PixelUtil.SetWidth(t, 1) end
        elseif horiz then
            t:SetHeight(1)
        else
            t:SetWidth(1)
        end
    end
    Edge("TOPLEFT", "TOPRIGHT", true)
    Edge("BOTTOMLEFT", "BOTTOMRIGHT", true)
    Edge("TOPLEFT", "BOTTOMLEFT", false)
    Edge("TOPRIGHT", "BOTTOMRIGHT", false)

    -- Textes sur la barre
    b.text = CreateFrame("Frame", nil, b)
    b.text:SetAllPoints()
    b.text:SetFrameLevel(b:GetFrameLevel() + TEXT_RAISE)
    b.inside = {}
    for i, spot in ipairs(X.INSIDE) do
        local fs = NewFont(b.text, 14)
        fs:SetJustifyH(spot.justify)
        b.inside[i] = fs
    end
    b.inside[1]:SetPoint("LEFT", b.track, "LEFT", INSIDE_INSET, 0)
    b.inside[2]:SetPoint("CENTER", b.track, "CENTER")
    b.inside[3]:SetPoint("RIGHT", b.track, "RIGHT", -INSIDE_INSET, 0)
    b.placeInside = function(_, dx)
        b.inside[2]:ClearAllPoints()
        b.inside[2]:SetPoint("CENTER", b.track, "CENTER", dx, 0)
    end

    -- Textes autour
    b.around = CreateFrame("Frame", nil, b)
    b.around:SetAllPoints()
    b.slots = {}
    for i, slot in ipairs(X.SLOTS) do
        local fs = NewFont(b.around, 13)
        fs:SetPoint(slot.point, b, slot.rel, slot.x or 0, slot.y)
        fs:SetJustifyH(slot.justify)
        b.slots[i] = fs
    end
    b.placeMid = function(i, dx)
        local fs, slot = b.slots[i], X.SLOTS[i]
        fs:ClearAllPoints()
        fs:SetPoint(slot.point, b, slot.rel, dx, slot.y)
    end

    -- Étoile (prêt à monter de niveau) et montant d'XP de quête qui s'élève
    b.fx = CreateFrame("Frame", nil, b)
    b.fx:SetAllPoints()
    b.fx:SetFrameLevel(b:GetFrameLevel() + FX_RAISE)
    b.star = b.fx:CreateTexture(nil, "OVERLAY")
    b.star:SetTexture(STAR)
    b.star:SetBlendMode("ADD")
    b.star:SetSize(READY.STAR, READY.STAR)
    b.star:SetPoint("CENTER", b, "TOPRIGHT")
    b.star:SetVertexColor(COLOR.gold.r, COLOR.gold.g, COLOR.gold.b, 1)
    b.star:Hide()
    b.starBeat = Beat(b.star)
    b.gainText = NewFont(b.fx, PULSE.SIZE)
    b.gainText:Hide()
    b.gainRise = Rise(b.gainText)
end

-- Couleurs et texture réglées
local function Paint(b)
    local s = Settings()
    local tex = TexturePath()
    local fill, q, r = X:Color("remplissage"), X:Color("quetes"), X:Color("repos")
    local p, bg, e = X:Color("familier"), X:Color("fond"), X:Color("bordure")

    local o = X:Color("quetesEnCours")
    b.fill:SetTexture(tex)
    b.fill:SetGradient("HORIZONTAL", CreateColor(fill.r * FILL_DARK, fill.g * FILL_DARK, fill.b * FILL_DARK, 1),
        CreateColor(fill.r, fill.g, fill.b, 1))
    b.done:SetTexture(tex)
    b.done:SetVertexColor(q.r, q.g, q.b, 1)
    b.open:SetTexture(tex)
    b.open:SetVertexColor(o.r, o.g, o.b, 1)
    b.rested:SetTexture(tex)
    b.rested:SetVertexColor(r.r, r.g, r.b, LOOK.RESTED_ALPHA)
    b.restedEdge:SetColorTexture(Lift(r.r), Lift(r.g), Lift(r.b), LOOK.RESTED_EDGE)
    b.pet:SetTexture(tex)
    b.pet:SetVertexColor(p.r, p.g, p.b, 1)
    b.petBack:SetVertexColor(bg.r, bg.g, bg.b, 1)
    b.bg:SetColorTexture(bg.r, bg.g, bg.b, s.opaciteFond)
    for _, t in ipairs(b.edges) do t:SetColorTexture(e.r, e.g, e.b, 1) end
    b.readyGlow:SetVertexColor(Lift(q.r), Lift(q.g), Lift(q.b), 1)
    b.gainText:SetTextColor(Lift(q.r), Lift(q.g), Lift(q.b), 1)

    -- Textes : mêmes couleurs que la barre (comme NaowhForever avec des couleurs choisies)
    HEX.quest = Hex(q)
    HEX.rested = Hex(r)
    HEX.pet = Hex(p)

    -- Police / contour : forcer la réapplication
    for _, list in ipairs({ b.inside, b.slots, { b.gainText } }) do
        for _, fs in ipairs(list) do
            local size = fs.efSize
            fs.efSize = nil
            SetFontSize(fs, size or 13)
            fs.efText = nil
        end
    end
    b.fitKey = nil
end

local function SizeBar(b, w, h)
    local s = Settings()
    b:SetSize(w, h)
    b.sheen:SetHeight(h / 2)
    b.shade:SetHeight(h / 3)
    local notch = math.max(LOOK.TICK_MIN, math.floor(h * LOOK.TICK_SHARE + 0.5))
    for i, t in ipairs(b.ticks) do
        t:ClearAllPoints()
        t:SetPoint("BOTTOMLEFT", math.floor(w * i / LOOK.TICKS + 0.5), 0)
        t:SetHeight(notch)
        t:SetShown(s.graduations)
    end
    for _, fs in ipairs(b.inside) do SetFontSize(fs, InsideFont(h)) end
    b.fitKey = nil
end

------------------------------------------------------------------------
-- Segments et effets
------------------------------------------------------------------------

local function Segment(tex, from, width, total)
    local w = math.min(width, total - from)
    if w < HIDDEN_BELOW then tex:Hide() return from end
    tex:ClearAllPoints()
    tex:SetPoint("TOPLEFT", from, 0)
    tex:SetPoint("BOTTOMLEFT", from, 0)
    tex:SetWidth(w)
    tex:Show()
    return from + w
end

local function Pulse(b, from, to, total, amount)
    if to > from + 1 then
        b.gain:ClearAllPoints()
        b.gain:SetPoint("TOPLEFT", from, 0)
        b.gain:SetPoint("BOTTOMLEFT", from, 0)
        b.gain:SetWidth(to - from)
        b.gain:Show()
        b.gainFade:Stop()
        b.gainFade:Play()
    end
    b.gainText:SetText("+" .. Grouped(amount))
    b.gainText:ClearAllPoints()
    b.gainText:SetPoint("BOTTOM", b, "TOPLEFT", math.min(math.max(to, PULSE.EDGE), total - PULSE.EDGE), PULSE.GAP)
    b.gainText:Show()
    b.gainRise:Stop()
    b.gainRise:Play()
end

local function Ready(b, on)
    if on then
        b.readyGlow:Show()
        b.star:Show()
        if not b.readyBeat:IsPlaying() then
            b.readyBeat:Play()
            b.starBeat:Play()
        end
    elseif b.readyGlow:IsShown() then
        b.readyBeat:Stop()
        b.starBeat:Stop()
        b.readyGlow:Hide()
        b.star:Hide()
    end
end

local function Effects(b, total, x, restedEnd, ready, perXP)
    local s = Settings()
    b.sheen:SetShown(s.brillance)
    b.shade:SetShown(s.brillance)
    b.spark:ClearAllPoints()
    b.spark:SetPoint("TOPRIGHT", b.track, "TOPLEFT", x, 0)
    b.spark:SetPoint("BOTTOMRIGHT", b.track, "BOTTOMLEFT", x, 0)
    b.spark:SetShown(s.brillance and x >= LOOK.SPARK_W and x < total)
    if restedEnd and restedEnd < total then
        b.restedEdge:ClearAllPoints()
        b.restedEdge:SetPoint("TOPLEFT", restedEnd - 1, 0)
        b.restedEdge:SetPoint("BOTTOMLEFT", restedEnd - 1, 0)
        b.restedEdge:Show()
    else
        b.restedEdge:Hide()
    end
    Ready(b, ready and s.pretNiveau)
    -- XP de quête rendue : pulsation dès que le remplissage a bougé
    local gained = b.fxGain
    if gained and (x ~= b.fxFillX or GetTime() - b.fxGainAt >= PULSE.WAIT) then
        b.fxGain = nil
        Pulse(b, math.max(0, x - gained * (perXP or 0)), x, total, gained)
    end
    b.fxFillX = x
end

local function Segments(b, total, pct, done, open, rested, max, maxed)
    local x = Segment(b.fill, 0, total * pct / PERCENT, total)
    if maxed then
        b.done:Hide(); b.open:Hide(); b.rested:Hide()
        return Effects(b, total, x, nil, false, 0)
    end
    local questEnd = Segment(b.done, x, total * done / max, total)
    if Settings().quetesEnCours then
        questEnd = Segment(b.open, questEnd, total * open / max, total)
    else
        b.open:Hide()
    end
    local w = math.min(math.max(total * rested / max, RESTED_MIN_W), total - questEnd)
    local restedEnd
    if rested > 0 and w >= 1 then
        b.rested:ClearAllPoints()
        b.rested:SetPoint("TOPLEFT", questEnd, 0)
        b.rested:SetPoint("BOTTOMLEFT", questEnd, 0)
        b.rested:SetWidth(w)
        b.rested:Show()
        restedEnd = questEnd + w
    else
        b.rested:Hide()
    end
    Effects(b, total, x, restedEnd, done > 0 and done >= max * (1 - pct / PERCENT), total / max)
end

local function PetLine(b, total, share)
    b.petBack:SetShown(share ~= nil)
    if share and total * share >= HIDDEN_BELOW then
        b.pet:SetWidth(total * share)
        b.pet:Show()
    else
        b.pet:Hide()
    end
end

local function Fit(b, total, h)
    local insideChanged = TextsChanged(b.inside)
    local slotsChanged = TextsChanged(b.slots)
    local base = Settings().taillePolice
    local key = total .. ":" .. h .. ":" .. base
    if not (insideChanged or slotsChanged or b.fitKey ~= key) then return end
    b.fitKey = key
    -- Sur la barre
    local row = total - INSIDE_INSET * 2
    local size = RowSize(row, b.inside[1], b.inside[2], b.inside[3], InsideFont(h))
    for _, fs in ipairs(b.inside) do SetFontSize(fs, size) end
    FitRow(row, b.inside[1], b.inside[2], b.inside[3], b.placeInside, 2)
    -- Autour
    FitSlotRow(b.slots, total, b.placeMid, base, TOP_LEFT, TOP, TOP_RIGHT)
    FitSlotRow(b.slots, total, b.placeMid, base, BOTTOM_LEFT, BOTTOM, BOTTOM_RIGHT)
    for _, i in ipairs({ LEFT, RIGHT }) do
        SetFontSize(b.slots[i], base)
        b.slots[i]:SetWidth(math.max(1, Natural(b.slots[i])))
    end
end

------------------------------------------------------------------------
-- Survol
------------------------------------------------------------------------

-- Zone de survol étendue aux textes autour de la barre
local function HoverReach(b)
    local row = Settings().taillePolice + SLOT_DROP
    local top = math.max(Natural(b.slots[TOP_LEFT]), Natural(b.slots[TOP]), Natural(b.slots[TOP_RIGHT]))
    local bottom = math.max(Natural(b.slots[BOTTOM_LEFT]), Natural(b.slots[BOTTOM]), Natural(b.slots[BOTTOM_RIGHT]))
    local left, right = Natural(b.slots[LEFT]), Natural(b.slots[RIGHT])
    b:SetHitRectInsets(left > 0 and -(left + SIDE_GAP) or 0, right > 0 and -(right + SIDE_GAP) or 0,
        top > 0 and -row or 0, bottom > 0 and -row or 0)
end

-- Textes visibles seulement au survol : "off" | "around" | "all"
local function HoverUpdate()
    local mode = Settings().survol
    if mode ~= "off" then HoverReach(bar) end
    local away = (unlocked or hovered) and 1 or 0
    bar.around:SetAlpha(mode ~= "off" and away or 1)
    bar.text:SetAlpha(mode == "all" and away or 1)
end

local function Kills(level, left, rested)
    local kill = KILL.BASE + KILL.PER_LEVEL * level
    local boosted = math.min(math.ceil(left / (KILL.RESTED * kill)), math.floor(rested / kill))
    local rest = left - boosted * KILL.RESTED * kill
    return boosted + math.max(0, math.ceil(rest / kill))
end

local function ShowBreakdown()
    local xp, max = UnitXP("player"), math.max(UnitXPMax("player"), 1)
    local level, left = UnitLevel("player"), math.max(max - xp, 0)
    local rested = GetXPExhaustion() or 0
    GameTooltip:SetOwner(bar, "ANCHOR_TOP")
    GameTooltip:AddLine(TEXT.TIP_LEFT:format(Grouped(left), TEXT.PERCENT:format(left / max * PERCENT)), 1, 1, 1)
    if questDone > 0 then
        local ready = questDone >= left
        GameTooltip:AddLine((ready and TEXT.TIP_ENOUGH or TEXT.TIP_DONE):format(Grouped(questDone)),
            X:Color("quetes").r, X:Color("quetes").g, X:Color("quetes").b)
    end
    if questOpen > 0 then GameTooltip:AddLine(TEXT.TIP_OPEN:format(Grouped(questOpen)), 1, 1, 1) end
    if rested > 0 then GameTooltip:AddLine(TEXT.TIP_RESTED:format(Grouped(rested)), 0.42, 0.55, 1) end
    GameTooltip:AddLine(TEXT.TIP_KILLS:format(Kills(level, left, rested)), 1, 1, 1)
    local rate = Rate()
    if rate > 0 then GameTooltip:AddLine(TEXT.TIP_PACE:format(Duration(left / rate * HOUR)), 1, 1, 1) end
    GameTooltip:AddLine(TEXT.TIP_RESET, 0.6, 0.6, 0.6)
    GameTooltip:Show()
end

local function OnEnter()
    hovered = true
    HoverUpdate()
    if Settings().detail and sessionStart and not AtMaxLevel() then ShowBreakdown() end
end

local function OnLeave()
    hovered = false
    HoverUpdate()
    if GameTooltip:IsOwned(bar) then GameTooltip:Hide() end
end

-- La barre ne prend les clics que Ctrl enfoncé (sinon elle ne gêne pas les
-- clics sur le monde) ; survol seulement si utile.
local function MouseMode()
    local s = Settings()
    local ctrl = IsControlKeyDown()
    local motion = ctrl or s.survol ~= "off" or s.detail
    if not motion then hovered = false end
    bar:SetMouseClickEnabled(ctrl)
    bar:SetMouseMotionEnabled(motion)
end

------------------------------------------------------------------------
-- Barre d'XP de Blizzard
------------------------------------------------------------------------

local hideBlizzard = false
local hookedBlizzard = {}

local function BlizzardBars()
    local manager = StatusTrackingBarManager
    if manager and manager.barContainers then return manager.barContainers end
    local list = {}
    for _, name in ipairs({ "MainMenuExpBar", "ExhaustionTick" }) do
        if _G[name] then table.insert(list, _G[name]) end
    end
    return list
end

-- Conteneur de barres moderne : ne cacher que s'il montre la barre d'XP
local function Hides(frame)
    if not hideBlizzard then return false end
    local enum = StatusTrackingBarInfo and StatusTrackingBarInfo.BarsEnum
    if frame.shownBarIndex == nil or not enum then return true end
    return frame.shownBarIndex == enum.Experience
end

local function RefreshBlizzard(frame)
    frame:SetAlpha(Hides(frame) and 0 or 1)
end

local function HookBlizzard(frame)
    if hookedBlizzard[frame] then return end
    hookedBlizzard[frame] = true
    frame:HookScript("OnShow", function(self)
        if Hides(self) then RefreshBlizzard(self) end
    end)
    if frame.ApplyPendingBarToShow then
        hooksecurefunc(frame, "ApplyPendingBarToShow", function(self)
            if hideBlizzard then RefreshBlizzard(self) end
        end)
    end
    frame:HookScript("OnUpdate", function(self)
        if hideBlizzard and self:GetAlpha() > 0 and Hides(self) then self:SetAlpha(0) end
    end)
end

local function SetBlizzardHidden(hide)
    hide = hide and true or false
    if hide == hideBlizzard then return end
    hideBlizzard = hide
    for _, frame in ipairs(BlizzardBars()) do
        HookBlizzard(frame)
        RefreshBlizzard(frame)
    end
end

------------------------------------------------------------------------
-- Mise à jour
------------------------------------------------------------------------

Update = function()
    if not bar then return end
    local s = Settings()
    if not s.enabled then bar:Hide() return end
    local maxed = AtMaxLevel()
    if not unlocked and (inPvP or (maxed and not s.niveauMax) or (inCombat and s.cacherCombat)) then
        bar:Hide()
        return
    end

    local xp, max = UnitXP("player"), math.max(UnitXPMax("player"), 1)
    local pct = maxed and PERCENT or xp / max * PERCENT
    local rested = GetXPExhaustion() or 0
    local level = UnitLevel("player")
    for i, spot in ipairs(X.INSIDE) do
        bar.inside[i]:SetText(InsideText(s.dans[spot.key], level, xp, max, maxed, pct, rested))
    end

    local total = bar:GetWidth()
    Segments(bar, total, pct, questDone, questOpen, rested, max, maxed)
    local _, share
    if s.familier then _, share = PetXP() end
    PetLine(bar, total, share)

    for i, slot in ipairs(X.SLOTS) do
        bar.slots[i]:SetText(SlotText(s.autour[slot.key], maxed, max))
    end
    Fit(bar, total, bar:GetHeight())
    HoverUpdate()
    bar:Show()
end

local function ScanAndUpdate()
    ScanQuests()
    Update()
end

local function QueueQuestScan()
    if questTimer then return end
    questTimer = C_Timer.NewTimer(QUEST_SCAN_DELAY, ScanAndUpdate)
end

function X:ResetSession()
    if not sessionStart then return end
    sessionStart, sessionXP = time(), 0
    SaveSession()
    Update()
    EF:Print("Barre d'XP : nouvelle session.")
end

local function CountXP()
    local xp, max = UnitXP("player"), UnitXPMax("player")
    local gained = xp >= lastXP and xp - lastXP or (lastXPMax - lastXP) + xp
    lastXP, lastXPMax = xp, max
    sessionXP = sessionXP + gained
end

------------------------------------------------------------------------
-- Événements
------------------------------------------------------------------------

local EVENTS = { "PLAYER_XP_UPDATE", "PLAYER_LEVEL_UP", "UPDATE_EXHAUSTION", "PLAYER_UPDATE_RESTING",
    "QUEST_LOG_UPDATE", "DISABLE_XP_GAIN", "ENABLE_XP_GAIN", "PLAYER_LOGOUT", "MODIFIER_STATE_CHANGED",
    "PLAYER_ENTERING_WORLD", "QUEST_TURNED_IN" }

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event, _, questXP)
    if event == "PLAYER_LOGOUT" then
        SaveSession()
        return
    end
    if not bar then return end
    if event == "QUEST_TURNED_IN" then
        if questXP and questXP > 0 and Settings().pulsation then
            bar.fxGain = (bar.fxGain or 0) + questXP
            bar.fxGainAt = GetTime()
            C_Timer.After(PULSE.SETTLE, Update)
        end
        return
    elseif event == "QUEST_LOG_UPDATE" then
        QueueQuestScan()
        return
    elseif event == "MODIFIER_STATE_CHANGED" then
        MouseMode()
        return
    elseif event == "PLAYER_ENTERING_WORLD" then
        inPvP = InPvP()
    elseif event == "PLAYER_LEVEL_UP" then
        QueueQuestScan()
        if Settings().flashNiveau then
            bar.levelFlash:SetWidth(math.max(bar.track:GetWidth(), 1))
            bar.levelFlash:Show()
            bar.levelDrain:Stop()
            bar.levelDrain:Play()
        end
    elseif event == "PLAYER_XP_UPDATE" then
        CountXP()
    elseif event == "PLAYER_REGEN_DISABLED" then
        inCombat = true
    elseif event == "PLAYER_REGEN_ENABLED" then
        inCombat = false
    end
    Update()
end)

------------------------------------------------------------------------
-- Création et application des réglages
------------------------------------------------------------------------

local function Create()
    bar = CreateFrame("Frame", "ElrhacForeverBarreXP", UIParent)
    bar:SetClampedToScreen(true)
    bar:EnableMouse(false)
    bar:SetScript("OnMouseUp", function(_, button)
        if button == "RightButton" and IsControlKeyDown() then X:ResetSession() end
    end)
    bar:SetScript("OnEnter", OnEnter)
    bar:SetScript("OnLeave", OnLeave)
    BuildLook(bar)
    bar:Hide()

    EF.Deplacement:Register("barreXP", bar, {
        label = "Barre d'XP",
        default = DEFAULT_POS,
        onEnter = function()
            unlocked = true
            Update()
        end,
        onExit = function()
            unlocked = false
            Update()
        end,
        isActive = On,
    })
end

function X:Apply()
    local s = Settings()
    if not s then return end
    OneEach("dans", X.INSIDE)
    OneEach("autour", X.SLOTS)
    if not s.enabled then
        events:UnregisterAllEvents()
        events:RegisterEvent("PLAYER_LOGOUT")
        Played.Drop()
        if clock then clock:Cancel(); clock = nil end
        if bar then bar:Hide() end
        SetBlizzardHidden(false)
        sessionStart, sessionXP = nil, 0
        return
    end
    if not bar then Create() end
    if not sessionStart then sessionStart, sessionXP = time(), 0 end

    SizeBar(bar, math.max(s.largeur, X.MIN_WIDTH), s.hauteur)
    Paint(bar)

    lastXP, lastXPMax = UnitXP("player"), UnitXPMax("player")
    inPvP = InPvP()
    EF:SafeRegisterEvents(events, EVENTS)
    inCombat = UnitAffectingCombat("player")
    if s.cacherCombat then
        events:RegisterEvent("PLAYER_REGEN_DISABLED")
        events:RegisterEvent("PLAYER_REGEN_ENABLED")
    else
        events:UnregisterEvent("PLAYER_REGEN_DISABLED")
        events:UnregisterEvent("PLAYER_REGEN_ENABLED")
    end
    if s.familier or ShowsText("pet") then
        EF:SafeRegisterEvents(events, { "UNIT_PET_EXPERIENCE" })
        events:RegisterUnitEvent("UNIT_PET", "player")
    else
        events:UnregisterEvent("UNIT_PET_EXPERIENCE")
        events:UnregisterEvent("UNIT_PET")
    end
    if ShowsText("played") then Played.Want() else Played.Drop() end
    if not clock then clock = C_Timer.NewTicker(1, Update) end

    SetBlizzardHidden(not s.garderBlizzard)
    ScanQuests()
    MouseMode()
    Update()
end

-- Démarrage : à la connexion ou après un /reload (session reprise si /reload)
local boot = CreateFrame("Frame")
boot:RegisterEvent("PLAYER_ENTERING_WORLD")
boot:SetScript("OnEvent", function(self, _, isLogin, isReload)
    if not (isLogin or isReload) then return end
    self:UnregisterAllEvents()
    LoadSession(isReload)
    X:Apply()
end)
