-- ElrhacForever - Métiers : compétence requise des herbes et des minerais.
--
--   « Herboristerie 150 - 60 % »                 (orange/jaune/vert/gris)
--   « Minage 175 requis (vous : 120) »           (rouge)
--
-- 1. AU-DESSUS de l'objet (principe du module « Glimmer » de NaowhForever,
--    NaowhForever_QoL/Glimmer, lu avec la permission de l'utilisateur) : la
--    cible d'interaction douce du jeu (CVar SoftTargetInteract = 3) fait de
--    l'objet le plus proche l'unité « softinteract » ; avec
--    SoftTargetNameplateInteract = 1 elle reçoit une barre de nom ; notre texte
--    est ancré juste sous son nom (UnitFrame.name, repli centre de la barre) (un seul objet à la fois : celui que la touche
--    d'interaction prendrait). CVars d'origine gardés dans
--    EF.db.metiers.recolteCVars et remis quand l'option est coupée. La barre
--    de nom n'est demandée que si la cible est une herbe / un minerai connu.
--    Objet : ID du GUID « GameObject-...-<id>- » -> EF.RecolteData (généré par
--    Outils/generer_recolte.py) ; repli : nom (table NODES). Rien en combat
--    (CVars), inactif si le Glimmer de NaowhForever est actif.
--    Réglage : EF.db.metiers.progression.recolteTexte.
-- 2. Dans l'infobulle au survol : d'abord la ligne que le jeu met lui-même
--    (« Herboristerie 150 », « Requiert Minage (175) »...), REMPLACÉE par la
--    nôtre (pas de doublon) ; sinon la table NODES (valeurs Classic,
--    recherchées dans le nom de l'objet, FR et EN). GameTooltip OnShow,
--    TooltipDataProcessor (tous types) et, après un effacement
--    (OnTooltipCleared), l'image suivante ; une seule fois par affichage (table
--    `done`) ; seulement si le propriétaire est UIParent / WorldFrame.
--    Réglage : EF.db.metiers.progression.recolte.
-- Couleurs (règle Classic des métiers de récolte, comme Depecage.lua) : orange
-- jusqu'à requis + 25, jaune jusqu'à + 50, vert jusqu'à + 100, puis gris.
-- Diagnostic : /ef debug recolte.

local ADDON_NAME, EF = ...

local R = {}
EF.Recolte = R

local RED = { 1, 0.13, 0.13 }

local function Enabled()
    return EF.db and EF.db.metiers.progression.recolte
end

local function Simplify(s)
    return EF.Comprehension.Simplify(s)
end

-- Métiers : ligne de compétence, noms connus (simplifiés)
local SKILLS = {
    herbo = { line = 182, label = "Herboristerie", names = { "herboristerie", "herbalism" } },
    minage = { line = 186, label = "Minage", names = { "minage", "mining" } },
}

local function SkillNames(skill)
    if not skill.set then
        skill.set = {}
        for _, n in ipairs(skill.names) do skill.set[n] = true end
        local f = C_TradeSkillUI and C_TradeSkillUI.GetTradeSkillDisplayName
        local ok, n = f and pcall(f, skill.line)
        if ok and type(n) == "string" and n ~= "" then
            skill.set[Simplify(n)] = true
            skill.label = n
        end
    end
    return skill.set
end

-- Morceaux de nom (simplifiés) -> métier, compétence requise (Classic).
-- Ordre important : le plus précis d'abord (« riche filon de thorium » avant
-- « thorium »...). Les variantes « couvert de vase / ooze covered » contiennent
-- les mêmes mots.
local NODES = {
    -- Minage
    { "riche filon de thorium", "minage", 275 }, { "rich thorium", "minage", 275 },
    { "thorium hakkari", "minage", 275 }, { "hakkari thorium", "minage", 275 },
    { "thorium", "minage", 245 },
    { "obsidien", "minage", 305 }, { "obsidian", "minage", 305 },
    { "vrai-argent", "minage", 230 }, { "vrai argent", "minage", 230 }, { "truesilver", "minage", 230 },
    { "sombrefer", "minage", 230 }, { "dark iron", "minage", 230 },
    { "mithril", "minage", 175 },
    { "gold vein", "minage", 155 }, { "filon d'or", "minage", 155 },
    { "indurium", "minage", 150 },
    { "gisement de fer", "minage", 125 }, { "iron deposit", "minage", 125 },
    { "pierre de sang", "minage", 75 }, { "bloodstone", "minage", 75 },
    { "filon d'argent", "minage", 75 }, { "silver vein", "minage", 75 },
    { "incendicite", "minage", 65 },
    { "filon d'etain", "minage", 65 }, { "tin vein", "minage", 65 },
    { "filon de cuivre", "minage", 1 }, { "copper vein", "minage", 1 },
    -- Herboristerie
    { "lotus noir", "herbo", 300 }, { "black lotus", "herbo", 300 },
    { "calot de glace", "herbo", 290 }, { "icecap", "herbo", 290 },
    { "fleur de peste", "herbo", 285 }, { "plaguebloom", "herbo", 285 },
    { "sauge-argent", "herbo", 280 }, { "sauge argent", "herbo", 280 }, { "silversage", "herbo", 280 },
    { "feuillereve", "herbo", 270 }, { "dreamfoil", "herbo", 270 },
    { "sansam", "herbo", 260 },
    { "gromsang", "herbo", 250 }, { "gromsblood", "herbo", 250 },
    { "champignon fantome", "herbo", 245 }, { "ghost mushroom", "herbo", 245 },
    { "aveuglette", "herbo", 235 }, { "blindweed", "herbo", 235 },
    { "soleillette", "herbo", 230 }, { "sungrass", "herbo", 230 },
    { "larmes d'arthas", "herbo", 220 }, { "arthas' tears", "herbo", 220 },
    { "lotus pourpre", "herbo", 210 }, { "purple lotus", "herbo", 210 },
    { "fleur de feu", "herbo", 205 }, { "firebloom", "herbo", 205 },
    { "hivernale", "herbo", 195 }, { "wintersbite", "herbo", 195 },
    { "moustache de khadgar", "herbo", 185 }, { "khadgar's whisker", "herbo", 185 },
    { "dorepine", "herbo", 170 }, { "goldthorn", "herbo", 170 },
    { "palerette", "herbo", 160 }, { "fadeleaf", "herbo", 160 },
    { "vieterule", "herbo", 150 }, { "liferoot", "herbo", 150 },
    { "sang-royal", "herbo", 125 }, { "sang royal", "herbo", 125 }, { "kingsblood", "herbo", 125 },
    { "tombeline", "herbo", 120 }, { "grave moss", "herbo", 120 },
    { "acierite sauvage", "herbo", 115 }, { "wild steelbloom", "herbo", 115 },
    { "doulourante", "herbo", 100 }, { "bruiseweed", "herbo", 100 },
    { "etouffante", "herbo", 85 }, { "stranglekelp", "herbo", 85 },
    { "eglantine", "herbo", 70 }, { "briarthorn", "herbo", 70 },
    { "mage royal", "herbo", 50 }, { "mageroyal", "herbo", 50 },
    { "terrestrine", "herbo", 15 }, { "earthroot", "herbo", 15 },
    { "feuillargent", "herbo", 1 }, { "silverleaf", "herbo", 1 },
    { "pacifique", "herbo", 1 }, { "peacebloom", "herbo", 1 },
}
R.NODES = NODES

-- Nom d'objet -> métier ("herbo" | "minage"), requis ; nil si inconnu
function R.FromName(name)
    local s = Simplify(name)
    if s == "" then return nil end
    for _, n in ipairs(NODES) do
        if s:find(n[1], 1, true) then return n[2], n[3] end
    end
end

local function StripColors(text)
    return (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end

-- Ligne de compétence que le jeu a mise dans l'infobulle :
-- fontString, métier, requis (nil si le jeu n'écrit pas de nombre)
local function GameSkillLine(tooltip)
    local name = tooltip.GetName and tooltip:GetName()
    if not name then return nil end
    for i = 2, tooltip:NumLines() do
        local fs = _G[name .. "TextLeft" .. i]
        local text = fs and fs:GetText()
        if type(text) == "string" and text ~= "" and #text <= 60 then
            local s = Simplify(StripColors(text))
            for key, skill in pairs(SKILLS) do
                for n in pairs(SkillNames(skill)) do
                    if s:find(n, 1, true) then
                        return fs, key, tonumber(s:match("(%d+)"))
                    end
                end
            end
        end
    end
end

local lastSource = {}

-- Compétence (rang + bonus), maximum atteint ? ; nil si métier non appris
function R:Skill(key)
    local skill = SKILLS[key]
    local set = SkillNames(skill)
    local source, rank, modifier, maxRank = EF.Comprehension.LiveSkill(skill.line,
        function(n) return set[Simplify(n)] or false end)
    if not source then lastSource[key] = "introuvable (métier non appris ?)"; return nil end
    lastSource[key] = source
    return rank + (modifier or 0), maxRank and maxRank > 0 and rank >= maxRank
end

-- { text, color, band, thresholds, skill } pour ce métier et ce requis
function R:Describe(key, required)
    local label = SKILLS[key].label
    local skill, capped = self:Skill(key)
    if not skill then
        return { text = string.format("%s %d requis (non appris)", label, required), color = RED, band = "rouge" }
    end
    local P = EF.Progression
    local t = EF.Depecage.Thresholds(required)
    local chance = P.ChanceOf(t, skill)
    if not chance then
        return {
            text = string.format("%s %d requis (vous : %d)", label, required, skill),
            color = RED, band = "rouge", thresholds = t, skill = skill,
        }
    end
    if capped then chance = 0 end
    local band = P.BandOf(t, skill)
    return {
        text = string.format("%s %d - %d %%", label, required, math.floor(chance * 100 + 0.5)),
        color = P.COLORS[band] or P.COLORS.grey, band = band, thresholds = t, skill = skill,
    }
end

---------------------------------------------------------------------------
-- Infobulle
---------------------------------------------------------------------------

local done = setmetatable({}, { __mode = "k" })
local last   -- dernière infobulle d'objet traitée (diagnostic)

local function Process(tooltip)
    if not Enabled() or done[tooltip] or not tooltip:IsShown() then return end
    if tooltip.IsForbidden and tooltip:IsForbidden() then return end
    if tooltip.GetUnit and tooltip:GetUnit() then return end
    if tooltip.GetItem and tooltip:GetItem() then return end
    if tooltip.GetSpell and tooltip:GetSpell() then return end
    -- Objets du monde : infobulle à la position par défaut (propriétaire
    -- UIParent / WorldFrame) ; écarte les auras, boutons, minicarte...
    local owner = tooltip.GetOwner and tooltip:GetOwner()
    if owner ~= UIParent and owner ~= WorldFrame then return end
    local name = tooltip.GetName and tooltip:GetName()
    local title = name and _G[name .. "TextLeft1"]
    local text = title and title:GetText()
    if type(text) ~= "string" or text == "" then return end
    text = StripColors(text)

    local fs, key, required = GameSkillLine(tooltip)
    local source = "ligne du jeu"
    if not (key and required) then
        local k, r = R.FromName(text)
        if k and (not key or key == k) then key, required, source = k, r, "table (nom)" end
    end
    if not (key and required) then return end
    done[tooltip] = true
    -- Option « seulement si j'ai le métier » : infobulle laissée telle quelle
    if EF.db.metiers.progression.siMetier and not R:Skill(key) then return end

    local d = R:Describe(key, required)
    last = { name = text, key = key, required = required, source = source,
        gameLine = fs and fs:GetText(), line = d.text, thresholds = d.thresholds }
    if fs then
        fs:SetText(d.text)
        fs:SetTextColor(d.color[1], d.color[2], d.color[3])
    else
        tooltip:AddLine(d.text, d.color[1], d.color[2], d.color[3])
    end
    tooltip:Show()   -- taille recalculée
end

local function SafeProcess(tooltip) pcall(Process, tooltip) end

GameTooltip:HookScript("OnShow", SafeProcess)
GameTooltip:HookScript("OnTooltipCleared", function(tooltip)
    done[tooltip] = nil
    -- Objet du monde réaffiché : lignes remplies après l'effacement
    C_Timer.After(0, function() SafeProcess(tooltip) end)
end)
if TooltipDataProcessor and TooltipDataProcessor.AllTypes then
    TooltipDataProcessor.AddTooltipPostCall(TooltipDataProcessor.AllTypes, function(tooltip)
        if tooltip == GameTooltip then SafeProcess(tooltip) end
    end)
end

---------------------------------------------------------------------------
-- Diagnostic (/ef debug recolte)
---------------------------------------------------------------------------

function R:Debug()
    local lines = {}
    local function add(s) table.insert(lines, s) end
    add("Option : " .. tostring(Enabled()) .. " ; seulement si j'ai le métier : "
        .. tostring(EF.db.metiers.progression.siMetier))
    for _, key in ipairs({ "herbo", "minage" }) do
        local skill, capped = self:Skill(key)
        add(string.format("%s (ligne %d) : %s%s (source : %s)", SKILLS[key].label, SKILLS[key].line,
            tostring(skill), capped and " (maximum atteint)" or "", tostring(lastSource[key])))
    end
    add("")
    if last then
        add("Dernier objet : " .. tostring(last.name))
        add(string.format("  métier %s, requis %d (source : %s)", last.key, last.required, last.source))
        add("  ligne du jeu : " .. tostring(last.gameLine or "aucune"))
        add("  notre ligne : " .. tostring(last.line)
            .. (last.thresholds and ("  [seuils " .. table.concat(last.thresholds, " / ") .. "]") or ""))
    else
        add("Aucun objet reconnu depuis le chargement (survole une herbe ou un minerai puis relance).")
    end
    add("")
    R.DebugPlate(add)
    add("")
    add("Infobulle actuelle :")
    local name = GameTooltip:GetName()
    if GameTooltip:IsShown() then
        for i = 1, GameTooltip:NumLines() do
            local fs = _G[name .. "TextLeft" .. i]
            add(string.format("  %d. %s", i, tostring(fs and fs:GetText())))
        end
    else
        add("  (cachée)")
    end
    EF:ShowCopyWindow("Diagnostic : herbes et minerais", table.concat(lines, "\n"))
end

---------------------------------------------------------------------------
-- Au-dessus de l'objet : barre de nom de la cible d'interaction douce
---------------------------------------------------------------------------

local SOFT = "softinteract"
local GUID_OBJECT = "^GameObject%-%d+%-%d+%-%d+%-%d+%-(%d+)%-"
local KEY_OF = { [1] = "herbo", [2] = "minage" }
local PLATE_CVAR = "SoftTargetNameplateInteract"
-- CVars réglés tant que l'option est active (valeurs de NaowhForever)
local CVARS = {
    SoftTargetInteract = "3",              -- objets du monde = cible douce
    SoftTargetInteractOnlyInRange = "0",   -- aussi hors de portée d'interaction
    SoftTargetInteractRange = "15",
    SoftTargetInteractArc = "2",           -- tout autour du personnage
}

local holder, label, plate
-- Décalage vers le haut du texte (pixels ; demande de l'utilisateur : plus haut)
local RAISE = 20
local plateOpen
local lastPlate = "rien encore"

local function Plain(v)
    return not (issecretvalue and issecretvalue(v))
end

local function OtherAddon()
    local S = _G.NaowhForever and _G.NaowhForever.GlimmerSettings
    if not S then return nil end
    local ok, on = pcall(S.Get, "enabled")
    return ok and on and "NaowhForever (Glimmer)" or nil
end

local function PlateEnabled()
    return EF.db and EF.db.metiers.progression.recolteTexte and not OtherAddon()
end

local function GetCVarValue(name)
    local ok, v = pcall(C_CVar.GetCVar, name)
    return ok and v or nil
end

local function Write(name, value)
    local current = GetCVarValue(name)
    if current == nil or current == value then return end
    pcall(C_CVar.SetCVar, name, value)
end

local function Saved() return EF.db.metiers.recolteCVars end

-- Réglages du jeu : appliqués (valeurs d'origine gardées) ou remis
function R:ApplyCVars()
    if InCombatLockdown() then self.pendingCVars = true; return end
    self.pendingCVars = nil
    local saved = Saved()
    if PlateEnabled() then
        for name, value in pairs(CVARS) do
            if saved[name] == nil then saved[name] = GetCVarValue(name) end
            Write(name, value)
        end
        if saved[PLATE_CVAR] == nil then saved[PLATE_CVAR] = GetCVarValue(PLATE_CVAR) end
        plateOpen = nil
    elseif next(saved) then
        for name, value in pairs(saved) do Write(name, value) end
        wipe(saved)
        plateOpen = nil
    end
end

local function SetPlate(open)
    if open == plateOpen or InCombatLockdown() then return end
    plateOpen = open
    Write(PLATE_CVAR, open and "1" or "0")
end

local function Release()
    if not holder then return end
    holder:Hide()
    holder:ClearAllPoints()
    holder:SetParent(UIParent)
    plate = nil
end

-- Cible douce -> métier ("herbo" | "minage"), requis, objectID, nom
local function ReadTarget()
    local ok, isObject = pcall(UnitIsGameObject, SOFT)
    if not ok or not Plain(isObject) or not isObject then return nil end
    local guid = UnitGUID(SOFT)
    if not (guid and Plain(guid)) then return nil end
    local id = tonumber(guid:match(GUID_OBJECT))
    local name = UnitName(SOFT)
    if not Plain(name) then name = nil end
    local known = id and EF.RecolteData and EF.RecolteData[id]
    if known then return KEY_OF[known[1]], known[2], id, name end
    local key, required = R.FromName(name)
    if key then return key, required, id, name end
    return nil, nil, id, name
end

local function Evaluate()
    if not PlateEnabled() then return Release() end
    if InCombatLockdown() then return Release() end
    local key, required, id, name = ReadTarget()
    if not key then
        lastPlate = string.format("cible douce : %s (ID %s) : pas une herbe / un minerai connu",
            tostring(name), tostring(id))
        SetPlate(false)
        return Release()
    end
    if EF.db.metiers.progression.siMetier and not R:Skill(key) then
        lastPlate = string.format("%s (ID %s) : métier non appris (option « seulement si j'ai le métier »)",
            tostring(name), tostring(id))
        SetPlate(false)
        return Release()
    end
    SetPlate(true)
    local to = C_NamePlate.GetNamePlateForUnit(SOFT)
    if not (to and Plain(to)) then
        lastPlate = string.format("%s (ID %s) : barre de nom pas (encore) affichée", tostring(name), tostring(id))
        return Release()
    end
    if not holder then
        holder = CreateFrame("Frame", nil, UIParent)
        holder:SetSize(1, 1)
        label = holder:CreateFontString(nil, "OVERLAY")
        label:SetFont(STANDARD_TEXT_FONT, 12, "OUTLINE")
        label:SetPoint("TOP", holder, "TOP")
    end
    local d = R:Describe(key, required)
    if to ~= plate then
        holder:SetParent(to)
        holder:SetIgnoreParentAlpha(true)
        plate = to
    end
    -- Juste sous le nom de l'objet (texte du nom de la barre de nom) ; repli :
    -- centre de la barre (le bas de la barre est loin sous le nom)
    holder:ClearAllPoints()
    local nameText = to.UnitFrame and to.UnitFrame.name
    if nameText and nameText.IsShown and nameText:IsShown() and (nameText:GetText() or "") ~= "" then
        holder:SetPoint("TOP", nameText, "BOTTOM", 0, -2 + RAISE)
        R.anchorInfo = "sous le nom de la barre (UnitFrame.name)"
    else
        holder:SetPoint("TOP", to, "CENTER", 0, RAISE)
        R.anchorInfo = "centre de la barre (nom introuvable)"
    end
    holder:SetFrameLevel(to:GetFrameLevel() + 5)
    label:SetText(d.text)
    label:SetTextColor(d.color[1], d.color[2], d.color[3])
    holder:Show()
    lastPlate = string.format("%s (ID %s) : %s", tostring(name), tostring(id), d.text)
end

local function SafeEvaluate()
    local ok, err = pcall(Evaluate)
    if not ok then lastPlate = "erreur : " .. tostring(err) end
end

function R:RefreshPlate()
    self:ApplyCVars()
    if PlateEnabled() then
        SafeEvaluate()
    else
        Release()
    end
end

local events = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "PLAYER_SOFT_INTERACT_CHANGED", "NAME_PLATE_UNIT_ADDED",
    "NAME_PLATE_UNIT_REMOVED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "SKILL_LINES_CHANGED",
    "CHAT_MSG_SKILL" }) do
    pcall(events.RegisterEvent, events, e)
end
events:SetScript("OnEvent", function(_, event, unit)
    if event == "PLAYER_LOGIN" then
        R:RefreshPlate()
    elseif event == "PLAYER_REGEN_DISABLED" then
        Release()
    elseif event == "PLAYER_REGEN_ENABLED" then
        if R.pendingCVars then R:ApplyCVars() end
        SafeEvaluate()
    elseif event == "NAME_PLATE_UNIT_ADDED" then
        if not plate then
            local ok, soft = pcall(UnitIsUnit, unit, SOFT)
            if ok and Plain(soft) and soft then SafeEvaluate() end
        end
    elseif event == "NAME_PLATE_UNIT_REMOVED" then
        if plate and C_NamePlate.GetNamePlateForUnit(unit) == plate then Release() end
    elseif event == "PLAYER_SOFT_INTERACT_CHANGED" then
        Release()
        SafeEvaluate()
    elseif plate then
        SafeEvaluate()   -- compétence changée
    end
end)

function R.DebugPlate(add)
    add("Au-dessus des objets : option " .. tostring(EF.db.metiers.progression.recolteTexte)
        .. (OtherAddon() and (" (inactif : " .. OtherAddon() .. " actif)") or ""))
    local names = { PLATE_CVAR }
    for name in pairs(CVARS) do table.insert(names, name) end
    table.sort(names)
    for _, name in ipairs(names) do
        add(string.format("  CVar %s = %s (origine gardée : %s)", name, tostring(GetCVarValue(name)),
            tostring(Saved()[name])))
    end
    add("  dernier état : " .. lastPlate)
    add("  ancrage du texte : " .. tostring(R.anchorInfo))
    if plate then
        local function Geo(f)
            if not f then return "absent" end
            local l, b, w, h = f:GetRect()
            return string.format("x %s, y %s, %s x %s", tostring(l and math.floor(l)), tostring(b and math.floor(b)),
                tostring(w and math.floor(w)), tostring(h and math.floor(h)))
        end
        add("  barre de nom : " .. Geo(plate))
        local nameText = plate.UnitFrame and plate.UnitFrame.name
        add("  nom : " .. Geo(nameText) .. (nameText and (" « " .. tostring(nameText:GetText()) .. " » visible "
            .. tostring(nameText:IsShown())) or ""))
        add("  notre texte : " .. Geo(label))
    end
    add(string.format("  données : %d objets", EF.RecolteData and (function()
        local n = 0
        for _ in pairs(EF.RecolteData) do n = n + 1 end
        return n
    end)() or 0))
end
