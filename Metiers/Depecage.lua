-- ElrhacForever - Métiers : dépeçage dans l'infobulle des PNJ.
--
-- Avant de tuer un PNJ, une ligne indique s'il est dépeçable, la compétence
-- requise et, à la couleur de la difficulté, la chance de gagner un point :
--   « Dépeçable : Dépeçage 185 - 60 % »                 (orange/jaune/vert/gris)
--   « Dépeçable : Dépeçage 185 requis (vous : 150) »    (rouge)
--
-- Dépeçable (le jeu ne le dit qu'après la mort) : EF.DepecageData[npcID]
-- (Metiers\DepecageData.lua, généré par Outils/generer_depecage.py depuis la
-- base communautaire cMaNGOS classic-db) : 1 = « Dépeçable », 0 = « Non
-- dépeçable » (bêtes / draconiens, ex. araignées). PNJ absent (nouveautés
-- Forever) : deviné par le type : Bête = « Probablement », Draconien =
-- « Peut-être », autres = pas de ligne. Familiers / joueurs ignorés.
-- Cadavre : le jeu ajoute sa ligne « Dépeçable » (UNIT_SKINNABLE_LEATHER) ;
-- elle est REMPLACÉE par la nôtre (demande de l'utilisateur : pas de doublon),
-- quel que soit le type ; sans elle (pas dépeçable, déjà dépecé) = rien.
-- Compétence requise (règle Classic, reprise par Forever d'après les guides) :
-- niveau <= 10 -> 1 ; 11 à 20 -> (niveau - 10) x 10 ; 21+ -> niveau x 5.
-- Couleurs (règle Classic des métiers de récolte, non vérifiée sur Forever) :
-- orange jusqu'à requis + 25, jaune jusqu'à + 50, vert jusqu'à + 100, puis gris.
-- Chance : même règle que EF.Progression.
-- Compétence du joueur : EF.Comprehension.LiveSkill(393) (C_SkillInfo, puis
-- GetProfessions...).
-- Réglage : EF.db.metiers.progression.depecage. Diagnostic : /ef debug depecage.

local ADDON_NAME, EF = ...

local D = {}
EF.Depecage = D

local SKILL_LINE = 393
local RED = { 1, 0.13, 0.13 }
local NO_SKILL = { 0.8, 0.8, 0.8 }

local function Enabled()
    return EF.db and EF.db.metiers.progression.depecage
end

local function Simplify(s)
    return EF.Comprehension.Simplify(s)
end

local skillNames
local function IsSkillName(name)
    if not skillNames then
        skillNames = { [Simplify("Dépeçage")] = true, skinning = true }
        local f = C_TradeSkillUI and C_TradeSkillUI.GetTradeSkillDisplayName
        local ok, n = f and pcall(f, SKILL_LINE)
        if ok and type(n) == "string" and n ~= "" then skillNames[Simplify(n)] = true end
    end
    return skillNames[Simplify(name)] or false
end

-- Compétence requise selon le niveau du PNJ
function D.Required(level)
    if level <= 10 then return 1 end
    if level <= 20 then return (level - 10) * 10 end
    return level * 5
end

function D.Thresholds(required)
    return { required, required + 25, required + 50, required + 100 }
end

local lastSource = "pas encore lue"

-- Compétence (rang + bonus), maximum atteint ? ; nil si pas de dépeçage
function D:Skill()
    local source, rank, modifier, maxRank = EF.Comprehension.LiveSkill(SKILL_LINE, IsSkillName)
    if not source then lastSource = "introuvable (métier non appris ?)"; return nil end
    lastSource = source
    return rank + (modifier or 0), maxRank and maxRank > 0 and rank >= maxRank
end

-- ID du PNJ : GUID « Creature-0-<serveur>-<instance>-<zone>-<npcID>-<spawn> »
function D.NpcID(unit)
    local guid = UnitGUID(unit)
    local kind, id = (guid or ""):match("^(%a+)%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
    if kind == "Creature" or kind == "Vehicle" then return tonumber(id) end
end

-- "oui" | "non" (données) ; "probable" | "peut-etre" (type, PNJ absent des
-- données) ; nil = pas de ligne
local BEAST = { bete = true, beast = true }
local DRAGON = { draconien = true, dragonkin = true }
local function Skinnable(unit)
    if not UnitExists(unit) or UnitIsPlayer(unit) or UnitPlayerControlled(unit) then return nil end
    local known = EF.DepecageData and EF.DepecageData[D.NpcID(unit) or 0]
    if known == 1 then return "oui" end
    if known == 0 then return "non" end
    local name, id = UnitCreatureType(unit)
    local key = Simplify(name)
    if id == 1 or BEAST[key] then return "probable" end
    if id == 2 or DRAGON[key] then return "peut-etre" end
    return nil
end

local PREFIX = {
    oui = "Dépeçable",
    probable = "Probablement dépeçable",
    ["peut-etre"] = "Peut-être dépeçable",
}
local NOT_SKINNABLE = { 0.5, 0.5, 0.5 }

-- { text, color } de la ligne pour ce PNJ, ou nil ; kind forcé = "oui" pour un
-- cadavre que le jeu annonce dépeçable
function D:Describe(unit, kind)
    kind = kind or Skinnable(unit)
    if not kind then return nil end
    if kind == "non" then return { text = "Non dépeçable", color = NOT_SKINNABLE } end
    local prefix = PREFIX[kind]
    local level = UnitLevel(unit)
    if not level or level <= 0 then
        return { text = prefix .. " : niveau inconnu", color = NO_SKILL }
    end
    local required = D.Required(level)
    local skill, capped = self:Skill()
    if not skill then
        return { text = string.format("%s : Dépeçage %d requis", prefix, required), color = NO_SKILL }
    end
    local P = EF.Progression
    local t = D.Thresholds(required)
    local chance = P.ChanceOf(t, skill)
    if not chance then
        return {
            text = string.format("%s : Dépeçage %d requis (vous : %d)", prefix, required, skill),
            color = RED, band = "rouge", thresholds = t, skill = skill,
        }
    end
    if capped then chance = 0 end
    local band = P.BandOf(t, skill)
    return {
        text = string.format("%s : Dépeçage %d - %d %%", prefix, required, math.floor(chance * 100 + 0.5)),
        color = P.COLORS[band] or P.COLORS.grey, band = band, thresholds = t, skill = skill,
    }
end

-- Ligne « Dépeçable » que le jeu ajoute sur un cadavre (UNIT_SKINNABLE_LEATHER)
local function GameSkinnableLine(tooltip)
    local name = tooltip.GetName and tooltip:GetName()
    if not name then return nil end
    local wanted = {
        [Simplify(UNIT_SKINNABLE_LEATHER or "Skinnable")] = true,
        [Simplify("Dépeçable")] = true, skinnable = true,
    }
    for i = 2, tooltip:NumLines() do
        local fs = _G[name .. "TextLeft" .. i]
        local text = fs and fs:GetText()
        if type(text) == "string" then
            text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
            if wanted[Simplify(strtrim(text))] then return fs end
        end
    end
end

local function OnTooltip(tooltip)
    if not Enabled() or not tooltip.GetUnit then return end
    local _, unit = tooltip:GetUnit()
    if not unit then return end
    -- Option « seulement si j'ai le métier » : rien (ligne du jeu laissée)
    if EF.db.metiers.progression.siMetier and not D:Skill() then return end
    -- Cadavre : le jeu sait s'il est dépeçable -> on remplace sa ligne ; sans
    -- elle (pas dépeçable ou déjà dépecé), rien
    if UnitIsDead(unit) then
        local fs = GameSkinnableLine(tooltip)
        if not fs then return end
        local d = D:Describe(unit, "oui")
        if not d then return end
        fs:SetText(d.text)
        fs:SetTextColor(d.color[1], d.color[2], d.color[3])
        tooltip:Show()
        return
    end
    local d = D:Describe(unit)
    if not d then return end
    tooltip:AddLine(d.text, d.color[1], d.color[2], d.color[3])
    tooltip:Show()   -- taille recalculée pour la ligne ajoutée
end

if TooltipDataProcessor and Enum.TooltipDataType then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, function(tooltip)
        pcall(OnTooltip, tooltip)
    end)
else
    GameTooltip:HookScript("OnTooltipSetUnit", function(tooltip) pcall(OnTooltip, tooltip) end)
end

---------------------------------------------------------------------------
-- Diagnostic (/ef debug depecage) : cible (ou PNJ sous la souris)
---------------------------------------------------------------------------

function D:Debug()
    local lines = {}
    local function add(s) table.insert(lines, s) end
    add("Option : " .. tostring(Enabled()) .. " ; seulement si j'ai le métier : "
        .. tostring(EF.db.metiers.progression.siMetier))
    local skill, capped = self:Skill()
    add(string.format("Compétence : %s%s (source : %s)", tostring(skill),
        capped and " (maximum atteint)" or "", lastSource))
    if C_SkillInfo and C_SkillInfo.GetSkillLineInfoByID then
        add(string.format("  C_SkillInfo.GetSkillLineInfoByID(%d) brut : %s", SKILL_LINE,
            select(2, pcall(function() return EF.Comprehension.Dump(C_SkillInfo.GetSkillLineInfoByID(SKILL_LINE)) end))))
    end
    add("")
    add("Compétence requise par niveau (orange / jaune / vert / gris) :")
    for _, level in ipairs({ 5, 10, 15, 20, 25, 30, 40, 50, 60 }) do
        add(string.format("  niveau %d : %s", level, table.concat(D.Thresholds(D.Required(level)), " / ")))
    end
    add("")
    local unit = UnitExists("target") and "target" or (UnitExists("mouseover") and "mouseover")
    if unit then
        local name, id = UnitCreatureType(unit)
        add(string.format("PNJ (%s) : %s, niveau %s, type %s (id %s), joueur %s, contrôlé %s",
            unit, tostring(UnitName(unit)), tostring(UnitLevel(unit)), tostring(name), tostring(id),
            tostring(UnitIsPlayer(unit)), tostring(UnitPlayerControlled(unit))))
        local npcID = D.NpcID(unit)
        local known = npcID and EF.DepecageData and EF.DepecageData[npcID]
        add(string.format("  ID du PNJ : %s ; données : %s", tostring(npcID),
            known == 1 and "dépeçable" or known == 0 and "non dépeçable" or "absent (deviné par le type)"))
        local d = self:Describe(unit)
        add("  ligne : " .. (d and d.text or "aucune (type de créature non dépeçable)")
            .. (d and d.thresholds and ("  [seuils " .. table.concat(d.thresholds, " / ") .. "]") or ""))
    else
        add("PNJ : aucun (cible un PNJ puis relance)")
    end
    EF:ShowCopyWindow("Diagnostic : dépeçage", table.concat(lines, "\n"))
end
