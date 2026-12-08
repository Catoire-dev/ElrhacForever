-- ElrhacForever - Global : dialogue avec les PNJ (choix automatique)
-- Les quêtes en cours PAS ENCORE accomplies (point d'interrogation gris) ne
-- comptent jamais comme un choix. Ensuite :
--   1. s'il y a une quête accomplie à rendre, elle est choisie en priorité ;
--   2. sinon, s'il ne reste qu'UN seul choix (boutique, entraîneur, option de
--      dialogue, quête à prendre...), il est choisi ;
--   3. sinon (plusieurs choix), le dialogue reste affiché normalement.
-- Maj enfoncée en parlant au PNJ : rien d'automatique.
-- Gère le dialogue classique (GOSSIP_SHOW) et l'accueil des PNJ qui n'ont que
-- des quêtes (QUEST_GREETING).
-- Réglages : EF.db.global.dialogue (choixUnique, rendreQuetes)

local _, EF = ...

local D = {}
EF.Dialogue = D

-- Garde-fou : un même choix n'est pas refait automatiquement dans ce délai
-- (option qui réaffiche le même dialogue -> pas de boucle)
local REPEAT_DELAY = 3

local function Settings()
    return EF.db and EF.db.global.dialogue
end

-- Choix -> { label, key (anti-boucle), select = function, auto (Blizzard le fait déjà) }
local function Choice(kind, label, key, select, extra)
    local c = { kind = kind, label = label, key = key, select = select }
    for k, v in pairs(extra or {}) do c[k] = v end
    return c
end

-- Dialogue classique (C_GossipInfo)
local function ReadGossip()
    local info = { source = "dialogue", choices = {}, turnIns = {}, pending = 0 }
    local G = C_GossipInfo
    if not G then return info end

    for _, q in ipairs((G.GetActiveQuests and G.GetActiveQuests()) or {}) do
        if q.isComplete then
            table.insert(info.turnIns, Choice("rendre", q.title, "a" .. tostring(q.questID),
                function() G.SelectActiveQuest(q.questID) end))
        else
            info.pending = info.pending + 1
        end
    end
    for _, q in ipairs((G.GetAvailableQuests and G.GetAvailableQuests()) or {}) do
        table.insert(info.choices, Choice("prendre", q.title, "q" .. tostring(q.questID),
            function() G.SelectAvailableQuest(q.questID) end))
    end
    for _, o in ipairs((G.GetOptions and G.GetOptions()) or {}) do
        table.insert(info.choices, Choice("option", o.name, "o" .. tostring(o.gossipOptionID),
            function() G.SelectOption(o.gossipOptionID) end,
            { icon = o.icon, auto = o.selectOptionWhenOnlyOption }))
    end
    return info
end

-- Accueil d'un PNJ qui n'a que des quêtes (QuestFrame, ancienne API par index)
local function ReadGreeting()
    local info = { source = "accueil", choices = {}, turnIns = {}, pending = 0 }
    for i = 1, (GetNumActiveQuests and GetNumActiveQuests() or 0) do
        local title, isComplete = GetActiveTitle(i)
        if isComplete then
            table.insert(info.turnIns, Choice("rendre", title, "ga" .. tostring(title),
                ---@diagnostic disable-next-line: redundant-parameter
                function() SelectActiveQuest(i) end))
        else
            info.pending = info.pending + 1
        end
    end
    for i = 1, (GetNumAvailableQuests and GetNumAvailableQuests() or 0) do
        local title = GetAvailableTitle(i)
        table.insert(info.choices, Choice("prendre", title, "gq" .. tostring(title),
            ---@diagnostic disable-next-line: redundant-parameter
            function() SelectAvailableQuest(i) end))
    end
    return info
end

-- Choix à faire automatiquement (ou nil), avec la raison
local function Decide(info)
    local s = Settings()
    if not s then return nil, "réglages non chargés" end
    if IsShiftKeyDown() then return nil, "Maj enfoncée" end
    if #info.turnIns > 0 then
        if s.rendreQuetes then return info.turnIns[1], "quête accomplie à rendre" end
        return nil, "quête à rendre (option désactivée)"
    end
    if #info.choices == 1 then
        local c = info.choices[1]
        if not s.choixUnique then return nil, "choix unique (option désactivée)" end
        if c.auto then return nil, "choix unique déjà fait par le jeu" end
        return c, "choix unique"
    end
    return nil, #info.choices == 0 and "aucun choix" or "plusieurs choix"
end

function D:Handle(info)
    self.last = info
    local choice, reason = Decide(info)
    info.reason = reason
    if not choice then return end
    -- Anti-boucle : même choix refait trop vite = on laisse la main au joueur
    local now = GetTime()
    if self.lastKey == choice.key and now - (self.lastTime or 0) < REPEAT_DELAY then
        info.reason = "même choix refait trop vite (anti-boucle)"
        return
    end
    self.lastKey, self.lastTime = choice.key, now
    info.picked = choice
    choice.select()
end

-- Diagnostic : contenu du dernier dialogue (/ef debug pnj)
function D:Debug()
    local lines = {}
    local function Add(text) lines[#lines + 1] = text end
    local info = self.last
    if not info then
        Add("Aucun dialogue de PNJ vu depuis le dernier /reload.")
    else
        Add(("Dernier %s : %d quête(s) accomplie(s) à rendre, %d autre(s) choix, "
            .. "%d quête(s) pas encore accomplie(s) ignorée(s).")
            :format(info.source, #info.turnIns, #info.choices, info.pending))
        for _, c in ipairs(info.turnIns) do
            Add(("  [à rendre] %s"):format(tostring(c.label)))
        end
        for _, c in ipairs(info.choices) do
            Add(("  [%s] %s%s"):format(c.kind, tostring(c.label),
                c.icon and (" (icône " .. tostring(c.icon) .. ")") or ""))
        end
        if info.picked then
            Add(("Choisi automatiquement : %s (%s)"):format(tostring(info.picked.label), info.reason))
        else
            Add("Rien de choisi : " .. tostring(info.reason))
        end
    end
    EF:ShowCopyWindow("Diagnostic : dialogue des PNJ", table.concat(lines, "\n"))
end

local frame = CreateFrame("Frame")
EF:SafeRegisterEvents(frame, { "GOSSIP_SHOW", "QUEST_GREETING" })
frame:SetScript("OnEvent", function(_, event)
    local ok, err = pcall(function()
        D:Handle(event == "QUEST_GREETING" and ReadGreeting() or ReadGossip())
    end)
    if not ok then EF:Print("|cffff4040Erreur (dialogue PNJ) :|r " .. tostring(err)) end
end)
