-- ElrhacForever - Métiers : compétence « Compréhension » des mages (WoW Forever).
--
-- Dans l'infobulle d'un parchemin, la ligne « Compréhension (15) requis » prend
-- la couleur de sa difficulté à la compétence du joueur (rouge = pas encore
-- lisible, orange, jaune, vert, gris = plus de gain) et le % de chance de
-- gagner un point est écrit à côté.
--
-- Seuils : ligne de compétence 3012 (table DB2 SkillLine) ; les 4 sorts
-- « Comprehend Scroll » de SkillLineAbility donnent jaune / gris : 15/30,
-- 50/75, 100/200, 250/300. Le lien parchemin -> sort est côté serveur (absent
-- des données client) : correspondance par compétence requise (1, 15, 50, 175),
-- confirmée par warcraft.wiki.gg (Comprehend Scroll) et les guides Forever.
-- Orange = compétence requise ; vert = (jaune + gris) // 2 comme les métiers.
-- Chance : même règle que EF.Progression (Metiers\Progression.lua).
--
-- Compétence du joueur : GetProfessions / GetProfessionInfo (ligne 3012), sinon
-- C_TradeSkillUI.GetProfessionInfoBySkillLineID, sinon ancienne API
-- GetSkillLineInfo (par nom). Vérifié en jeu (2026-12-13) : aucune ne la donne
-- (absente de GetProfessions, GetProfessionInfoBySkillLineID = 0/0, pas de
-- GetSkillLineInfo). Ce client a C_SkillInfo (page « Compétences » du
-- personnage) : essayé en premier (GetSkillLineInfoByID(3012), puis parcours
-- GetNumSkillLines / GetSkillLineInfo(i) par nom), format de réponse non
-- documenté -> lu en table à champs nommés ou en valeurs à l'ancienne, réponse
-- brute dans le diagnostic. Dernier repli : dernier niveau annoncé dans le chat
-- (CHAT_MSG_SKILL, SKILL_RANK_UP), mémorisé par personnage dans
-- EF.db.metiers.comprehensionNiveaux. Source utilisée visible dans le diagnostic,
-- qui liste aussi les fonctions « skill » du jeu et les textes affichés
-- contenant « Compréhension » (pour trouver une vraie source).
-- Réglage : EF.db.metiers.progression.comprehension.
-- Diagnostic : /ef debug comprehension.

local ADDON_NAME, EF = ...

local C = {}
EF.Comprehension = C

local SKILL_LINE = 3012
local RED = { 1, 0.13, 0.13 }

-- [compétence requise par le parchemin] = { jaune, gris }
local TIERS = {
    [1] = { 15, 30 },
    [15] = { 50, 75 },
    [50] = { 100, 200 },
    [175] = { 250, 300 },
}

local function Thresholds(required)
    local t = TIERS[required]
    if not t then return nil end
    return { required, t[1], math.floor((t[1] + t[2]) / 2), t[2] }
end

local function Enabled()
    return EF.db and EF.db.metiers.progression.comprehension
end

-- Minuscules sans accents (comparaison des noms)
local function Simplify(s)
    s = (s or ""):lower()
    s = s:gsub("[\195][\160-\166]", "a"):gsub("\195\167", "c")
        :gsub("[\195][\168-\171]", "e"):gsub("[\195][\172-\175]", "i")
        :gsub("[\195][\178-\182]", "o"):gsub("[\195][\185-\188]", "u")
    return s
end

local skillNames   -- [nom simplifié] = true
local function IsSkillName(name)
    if not skillNames then
        skillNames = { [Simplify("Compréhension")] = true, comprehension = true }
        local f = C_TradeSkillUI and C_TradeSkillUI.GetTradeSkillDisplayName
        local ok, n = f and pcall(f, SKILL_LINE)
        if ok and type(n) == "string" and n ~= "" then skillNames[Simplify(n)] = true end
    end
    return skillNames[Simplify(name)] or false
end

---------------------------------------------------------------------------
-- Compétence du joueur
---------------------------------------------------------------------------

local lastSource = "pas encore lue"

-- GetRealmName() renvoie "" sur ce client : royaume = n° de serveur du GUID
local function CharKey()
    local realm = GetRealmName()
    if not realm or realm == "" then
        realm = (UnitGUID("player") or ""):match("^Player%-(%d+)%-") or "?"
    end
    return (UnitName("player") or "?") .. "-" .. realm
end

-- Dernier niveau connu par personnage : EF.db.metiers.comprehensionNiveaux
-- ["Perso-Royaume"] = { rang, date } (rempli par le message du chat ou par une
-- API qui a répondu)
local function Store()
    return EF.db.metiers.comprehensionNiveaux
end

local function Remember(rank)
    if EF.db and rank then Store()[CharKey()] = { rank, time() } end
end

-- Réponse de C_SkillInfo (format non documenté) : table à champs nommés, ou
-- valeurs à l'ancienne (nom, entête, ouvert, rang, points temp., bonus, max...)
-- -> nom, rang, bonus, max
local function FirstOf(t, keys)
    for _, k in ipairs(keys) do
        if t[k] ~= nil then return t[k] end
    end
end

local function ReadSkillInfo(...)
    local first = ...
    if type(first) == "table" then
        local t = first
        local name = FirstOf(t, { "skillName", "name", "displayName" })
        local rank = FirstOf(t, { "skillRank", "rank", "skillLevel", "currentRank", "level", "currentLevel" })
        local modifier = FirstOf(t, { "skillModifier", "modifier", "rankModifier", "skillRankModifier",
            "bonus", "skillLevelModifier" })
        local maxRank = FirstOf(t, { "skillMaxRank", "maxRank", "maxSkillLevel", "maxLevel", "skillMaxLevel" })
        if t.isHeader or t.header then return nil end
        return name, tonumber(rank), tonumber(modifier), tonumber(maxRank)
    end
    local name, header, _, rank, _, modifier, maxRank = ...
    if header then return nil end
    return name, tonumber(rank), tonumber(modifier), tonumber(maxRank)
end

-- Texte d'une réponse brute (diagnostic)
local function Dump(...)
    local n = select("#", ...)
    if n == 1 and type((...)) == "table" then
        local parts = {}
        for k, v in pairs((...)) do table.insert(parts, tostring(k) .. " = " .. tostring(v)) end
        table.sort(parts)
        return "{ " .. table.concat(parts, ", ") .. " }"
    end
    local parts = {}
    for i = 1, n do table.insert(parts, tostring((select(i, ...)))) end
    return table.concat(parts, ", ")
end

local function LiveSkill(skillLine, isName)
    skillLine, isName = skillLine or SKILL_LINE, isName or IsSkillName
    -- 0. Page « Compétences » du personnage (C_SkillInfo, propre à ce client)
    local SI = C_SkillInfo
    if SI and SI.GetSkillLineInfoByID then
        local ok, name, rank, modifier, maxRank = pcall(function()
            return ReadSkillInfo(SI.GetSkillLineInfoByID(skillLine))
        end)
        if ok and rank then return "C_SkillInfo.GetSkillLineInfoByID", rank, modifier, maxRank end
    end
    if SI and SI.GetNumSkillLines and SI.GetSkillLineInfo then
        local okN, count = pcall(SI.GetNumSkillLines)
        for i = 1, (okN and tonumber(count) or 0) do
            local ok, name, rank, modifier, maxRank = pcall(function()
                return ReadSkillInfo(SI.GetSkillLineInfo(i))
            end)
            if ok and rank and type(name) == "string" and isName(name) then
                return "C_SkillInfo.GetSkillLineInfo", rank, modifier, maxRank
            end
        end
    end
    -- 1. Métiers du personnage
    if GetProfessions and GetProfessionInfo then
        local list = { GetProfessions() }
        for i = 1, 6 do
            local index = list[i]
            if index then
                local _, _, rank, maxRank, _, _, line, modifier = GetProfessionInfo(index)
                if line == skillLine and rank then
                    return "GetProfessionInfo", rank, modifier, maxRank
                end
            end
        end
    end
    -- 2. Infos du métier par ligne de compétence
    local f = C_TradeSkillUI and C_TradeSkillUI.GetProfessionInfoBySkillLineID
    if f then
        local ok, info = pcall(f, skillLine)
        if ok and info and info.skillLevel and (info.skillLevel > 0 or (info.maxSkillLevel or 0) > 0) then
            return "GetProfessionInfoBySkillLineID", info.skillLevel, info.skillModifier, info.maxSkillLevel
        end
    end
    -- 3. Ancienne liste des compétences
    if GetNumSkillLines and GetSkillLineInfo then
        for i = 1, GetNumSkillLines() do
            local name, header, _, rank, _, modifier, maxRank = GetSkillLineInfo(i)
            if not header and name and isName(name) and rank then
                return "GetSkillLineInfo", rank, modifier, maxRank
            end
        end
    end
end

-- Exposés pour Metiers\Depecage.lua : LiveSkill(ligne, testNom) -> source,
-- rang, bonus, max ; Simplify(texte) ; Dump(...) (diagnostic)
C.LiveSkill, C.Simplify, C.Dump = LiveSkill, Simplify, Dump

-- Renvoie compétence (rang + bonus), maximum atteint ?
function C:Skill()
    local source, rank, modifier, maxRank = LiveSkill()
    if source then
        lastSource = source
        Remember(rank)
        return rank + (modifier or 0), maxRank and maxRank > 0 and rank >= maxRank
    end
    -- 4. Dernier niveau annoncé dans le chat (aucune API ne le donne)
    local saved = EF.db and Store()[CharKey()]
    if saved then
        lastSource = "message du chat mémorisé le " .. date("%d/%m %H:%M", saved[2])
        return saved[1], false
    end
    lastSource = "introuvable (aucune API ; attendre un gain de compétence)"
    return nil
end

-- « Votre compétence en Compréhension augmente jusqu'à 16. » (SKILL_RANK_UP)
local rankUpPattern
local function OnSkillMessage(msg)
    if not rankUpPattern then
        local fmt = SKILL_RANK_UP or "Your skill in %s has increased to %d."
        local p = fmt:gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1")
        p = p:gsub("%%%d?%$?s", "(.-)"):gsub("%%%d?%$?d", "(%%d+)")
        rankUpPattern = p
    end
    local name, rank = (msg or ""):match(rankUpPattern)
    if name and IsSkillName(name) then Remember(tonumber(rank)) end
end

local chatFrame = CreateFrame("Frame")
EF:SafeRegisterEvents(chatFrame, { "CHAT_MSG_SKILL" })
chatFrame:SetScript("OnEvent", function(_, _, msg)
    if EF.db then pcall(OnSkillMessage, msg) end
end)

---------------------------------------------------------------------------
-- Infobulle
---------------------------------------------------------------------------

-- Motif de la ligne « %s (%d) requis » (ITEM_MIN_SKILL, langue du client)
local linePattern
local function LinePattern()
    if linePattern == nil then
        local fmt = ITEM_MIN_SKILL or "Requires %s (%d)"
        local p = fmt:gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1")
        p = p:gsub("%%%d?%$?s", "(.-)"):gsub("%%%d?%$?d", "(%%d+)")
        linePattern = "^" .. p .. "$"
    end
    return linePattern
end

local last = "aucune infobulle de parchemin vue"

-- Décrit un parchemin : { color, text (suffixe), band } ou nil
function C:Describe(required)
    local t = Thresholds(required)
    local skill, capped = self:Skill()
    if not (t and skill) then return nil, t, skill end
    local P = EF.Progression
    local chance = P.ChanceOf(t, skill)
    if not chance then
        return { color = RED, band = "rouge", suffix = "" }, t, skill
    end
    if capped then chance = 0 end
    local band = P.BandOf(t, skill)
    return {
        color = P.COLORS[band] or P.COLORS.grey,
        band = band,
        suffix = string.format(" - %d %%", math.floor(chance * 100 + 0.5)),
    }, t, skill
end

local function OnTooltip(tooltip)
    if not Enabled() then return end
    local name = tooltip and tooltip.GetName and tooltip:GetName()
    if not name or not tooltip.NumLines then return end
    for i = 2, tooltip:NumLines() do
        local fs = _G[name .. "TextLeft" .. i]
        local text = fs and fs:GetText()
        if text then
            local plain = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
            local skillName, rank = plain:match(LinePattern())
            if skillName and IsSkillName(skillName) then
                local required = tonumber(rank)
                local d, t, skill = C:Describe(required)
                if not d then
                    last = string.format("« %s » : %s", plain,
                        not t and "compétence requise inconnue (pas de seuils)" or "compétence du joueur introuvable")
                    return
                end
                fs:SetText(plain .. d.suffix)
                fs:SetTextColor(d.color[1], d.color[2], d.color[3])
                last = string.format("« %s » -> compétence %d, seuils %s, %s%s",
                    plain, skill, table.concat(t, " / "), d.band, d.suffix)
                tooltip:Show()   -- largeur recalculée pour le texte allongé
                return
            end
        end
    end
end

if TooltipDataProcessor and Enum.TooltipDataType then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip)
        pcall(OnTooltip, tooltip)
    end)
else
    GameTooltip:HookScript("OnTooltipSetItem", function(tooltip) pcall(OnTooltip, tooltip) end)
end

---------------------------------------------------------------------------
-- Diagnostic (/ef debug comprehension)
---------------------------------------------------------------------------

function C:Debug()
    local lines = {}
    local function add(s) table.insert(lines, s) end
    add("Option : " .. tostring(Enabled()))
    local skill, capped = self:Skill()
    add(string.format("Compétence : %s%s (source : %s)", tostring(skill),
        capped and " (maximum atteint)" or "", lastSource))
    if GetProfessions and GetProfessionInfo then
        local list = { GetProfessions() }
        for i = 1, 6 do
            if list[i] then
                local n, _, rank, maxRank, _, _, line, modifier = GetProfessionInfo(list[i])
                add(string.format("  métier %d : %s, ligne %s, %s/%s (+%s)", i, tostring(n),
                    tostring(line), tostring(rank), tostring(maxRank), tostring(modifier)))
            end
        end
    end
    local f = C_TradeSkillUI and C_TradeSkillUI.GetProfessionInfoBySkillLineID
    if f then
        local ok, info = pcall(f, SKILL_LINE)
        add(string.format("  GetProfessionInfoBySkillLineID(%d) : %s", SKILL_LINE,
            ok and info and string.format("%s %s/%s (+%s)", tostring(info.professionName),
                tostring(info.skillLevel), tostring(info.maxSkillLevel), tostring(info.skillModifier))
            or "rien"))
    end
    add("  GetSkillLineInfo : " .. tostring(GetSkillLineInfo ~= nil))
    local SI = C_SkillInfo
    if SI then
        if SI.GetSkillLineInfoByID then
            add(string.format("  C_SkillInfo.GetSkillLineInfoByID(%d) brut : %s", SKILL_LINE,
                select(2, pcall(function() return Dump(SI.GetSkillLineInfoByID(SKILL_LINE)) end))))
        end
        if SI.GetNumSkillLines and SI.GetSkillLineInfo then
            local okN, count = pcall(SI.GetNumSkillLines)
            add("  C_SkillInfo.GetNumSkillLines() : " .. tostring(count))
            for i = 1, math.min(okN and tonumber(count) or 0, 40) do
                add(string.format("    %d : %s", i,
                    select(2, pcall(function() return Dump(SI.GetSkillLineInfo(i)) end))))
            end
        end
    else
        add("  C_SkillInfo : absent")
    end
    local names = {}
    IsSkillName("")
    for n in pairs(skillNames) do table.insert(names, n) end
    add("Noms reconnus : " .. table.concat(names, ", "))
    add("ITEM_MIN_SKILL : " .. tostring(ITEM_MIN_SKILL) .. "  ->  motif " .. LinePattern())
    add("")
    add("Seuils (requise : orange / jaune / vert / gris, chance) :")
    for _, req in ipairs({ 1, 15, 50, 175 }) do
        local d, t = self:Describe(req)
        add(string.format("  %d : %s  ->  %s%s", req, table.concat(t, " / "),
            d and d.band or "?", d and d.suffix or ""))
    end
    add("")
    add("Dernière infobulle : " .. last)
    local saved = {}
    for k, v in pairs(Store()) do table.insert(saved, string.format("%s = %d", k, v[1])) end
    add("Niveaux mémorisés (chat) : " .. (#saved > 0 and table.concat(saved, ", ") or "aucun"))

    -- Recherche d'une API : fonctions du jeu dont le nom parle de compétence
    add("")
    add("Fonctions du jeu « skill » (hors TradeSkill / Professions déjà connues) :")
    local found = {}
    for k, v in pairs(_G) do
        if type(k) == "string" then
            if type(v) == "function" and k:find("Skill") and not k:find("TradeSkill")
                and not k:find("^ElrhacForever") then
                table.insert(found, k)
            elseif type(v) == "table" and k:find("^C_") and k ~= "C_TradeSkillUI" then
                for fk, fv in pairs(v) do
                    if type(fv) == "function" and (k:find("Skill") or fk:find("Skill")) then
                        table.insert(found, k .. "." .. fk)
                    end
                end
            end
        end
    end
    table.sort(found)
    for i = 1, math.min(#found, 120) do add("  " .. found[i]) end
    if #found > 120 then add(string.format("  ... (%d de plus)", #found - 120)) end

    -- Textes affichés contenant « Compréhension » (ouvrir la page du
    -- personnage qui montre la compétence avant de lancer le diagnostic)
    add("")
    add("Textes visibles contenant « Compréhension » :")
    local count, seen = 0, {}
    local function Path(region)
        local ok, n = pcall(region.GetDebugName, region)
        return ok and n or tostring(region:GetName())
    end
    local function Scan(frame, depth)
        if count >= 30 or depth > 14 or seen[frame] or not frame:IsVisible() then return end
        seen[frame] = true
        for _, r in ipairs({ frame:GetRegions() }) do
            if r.GetText and r:IsVisible() then
                local text = r:GetText()
                if type(text) == "string" and Simplify(text):find("comprehension") then
                    count = count + 1
                    add("  " .. Path(r) .. " : " .. text:gsub("\n", " / "))
                    -- Textes voisins (souvent le niveau « 15/30 » est à part)
                    for _, s in ipairs({ frame:GetRegions() }) do
                        if s ~= r and s.GetText and s:IsVisible() and type(s:GetText()) == "string" then
                            add("      voisin " .. Path(s) .. " : " .. s:GetText():gsub("\n", " / "))
                        end
                    end
                end
            end
        end
        for _, child in ipairs({ frame:GetChildren() }) do Scan(child, depth + 1) end
    end
    pcall(Scan, UIParent, 0)
    if count == 0 then add("  aucun (ouvre la fenêtre qui affiche ta compétence, puis relance)") end

    EF:ShowCopyWindow("Diagnostic : Compréhension", table.concat(lines, "\n"))
end
