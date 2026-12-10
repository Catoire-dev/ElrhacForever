-- ElrhacForever - Métiers : chance de progresser chez l'entraîneur de métier
-- (idée reprise de SkillUpForever, Integrations/Trainer.lua, lu avec la
-- permission de l'utilisateur ; code réécrit, seulement le %).
--
-- Fenêtre ClassTrainerFrame (Blizzard_TrainerUI, chargée à la demande) :
-- « n % » en bas à droite de chaque ligne de recette, à la couleur de sa
-- difficulté à la compétence actuelle, à droite de « Requiert : ... » (caché
-- s'il n'y a pas la place).
-- Recette d'une ligne : ID du sort appris lu dans l'infobulle du service
-- (C_TooltipInfo.GetTrainerService), repli : nom du sort retrouvé dans
-- EF.SeuilsData (nom porté par des recettes aux seuils différents = ignoré).
-- Compétence : GetTrainerTradeskillRankValues() (rang, max, bonus).
-- Calculs : EF.Progression (Metiers\Progression.lua).
-- Désactivé tant que SkillUpForever est chargé. Réglage :
-- EF.db.metiers.progression.entraineur.

local ADDON_NAME, EF = ...

local T = {}
EF.Entraineur = T

local P = EF.Progression

-- Gabarit ClassTrainerSkillButtonTemplate : « Requiert : » commence à 48 px
-- (icône à 6, 36 de large, puis 6) ; notre texte à 8 px du bord droit
local REQUIREMENT_LEFT, GAP, RIGHT = 48, 6, 8

local rowTexts = setmetatable({}, { __mode = "k" })   -- [bouton] = FontString
local recipes = {}     -- [index du service] = recipeID | false (pas une recette connue)
local skill, capped    -- compétence au dernier remplissage
local hooked = false

local function Enabled()
    return EF.db and EF.db.metiers.progression.entraineur and P and not P.OtherAddon()
end

local function IsTradeskillTrainer()
    if C_Trainer and C_Trainer.GetTrainerType and Enum and Enum.TrainerType then
        return C_Trainer.GetTrainerType() == Enum.TrainerType.Tradeskills
    end
    return true
end

-- Nom du sort -> recipeID (false = nom ambigu), construit à la 1re utilisation
local byName
local function RecipeByName(name)
    if not byName then
        byName = {}
        local seen = {}   -- [nom] = seuils déjà rencontrés
        for id, t in pairs(EF.SeuilsData or {}) do
            local n = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(id)
            if n then
                local prev = seen[n]
                if prev == nil then
                    byName[n], seen[n] = id, t
                elseif prev and (prev[2] ~= t[2] or prev[4] ~= t[4]) then
                    byName[n], seen[n] = false, false
                end
            end
        end
    end
    return byName[name]
end

local function ServiceRecipe(index)
    local cached = recipes[index]
    if cached ~= nil then return cached end
    local id
    local data = C_TooltipInfo and C_TooltipInfo.GetTrainerService
        and C_TooltipInfo.GetTrainerService(index)
    local tid = data and data.id
    if tid and not (issecretvalue and issecretvalue(tid)) and EF.SeuilsData[tid] then
        id = tid
    else
        local name = GetTrainerServiceInfo(index)
        id = name and RecipeByName(name) or nil
    end
    recipes[index] = id or false
    return id
end

local function ReadSkill()
    local rank, maxRank, modifier = GetTrainerTradeskillRankValues()
    if not rank then skill, capped = nil, nil; return end
    skill = rank + (modifier or 0)
    capped = maxRank and maxRank > 0 and rank >= maxRank
end

local function Decorate(button, elementData)
    local text = rowTexts[button]
    if text then text:Hide() end
    if not Enabled() or not IsTradeskillTrainer() then return end
    elementData = elementData and (elementData.data or elementData)
    local index = elementData and elementData.skillIndex
    if not index then return end
    if not skill then ReadSkill() end
    if not skill then return end
    local recipeID = ServiceRecipe(index)
    if not recipeID then return end
    local t = P:Thresholds(recipeID)
    local chance = t and P.ChanceOf(t, skill)
    if not chance then return end
    if capped then chance = 0 end

    if not text then
        text = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        text:SetPoint("BOTTOMRIGHT", -RIGHT, 6)
        text:SetJustifyH("RIGHT")
        text:SetWordWrap(false)
        rowTexts[button] = text
    end
    local req = button.subText
    local reqW = req and math.min(req:GetStringWidth(), req:GetWidth()) or 0
    local room = button:GetWidth() - RIGHT - REQUIREMENT_LEFT - reqW - GAP
    local str = string.format("%d %%", math.floor(chance * 100 + 0.5))
    text:SetText(str)
    if room < text:GetUnboundedStringWidth() then text:Hide(); return end
    local c = P.COLORS[P.BandOf(t, skill)] or P.COLORS.grey
    text:SetTextColor(c[1], c[2], c[3])
    text:Show()
end

function T:Refresh()
    if not (ClassTrainerFrame and ClassTrainerFrame:IsShown()) then return end
    ReadSkill()
    local sb = ClassTrainerFrame.ScrollBox
    if sb and sb.ForEachFrame then
        sb:ForEachFrame(function(button)
            pcall(Decorate, button, button.GetElementData and button:GetElementData())
        end)
    end
    local step = GetTrainerServiceStepIndex and GetTrainerServiceStepIndex()
    local stepButton = ClassTrainerFrame.skillStepButton
    if step and stepButton and stepButton:IsShown() then
        pcall(Decorate, stepButton, { skillIndex = step })
    end
end

-- Blizzard met à jour la liste à chaque nom de service reçu : on oublie les
-- recettes tout de suite et on redessine une fois, à l'image suivante
local pending = false
local function OnUpdateList()
    recipes = {}
    skill = nil
    if pending then return end
    pending = true
    C_Timer.After(0, function()
        pending = false
        pcall(T.Refresh, T)
    end)
end

local function Hook()
    if hooked or not ClassTrainerFrame_InitServiceButton then return end
    hooked = true
    hooksecurefunc("ClassTrainerFrame_InitServiceButton", function(button, elementData)
        pcall(Decorate, button, elementData)
    end)
    if ClassTrainerFrame_Update then
        hooksecurefunc("ClassTrainerFrame_Update", OnUpdateList)
    end
end

local events = CreateFrame("Frame")
EF:SafeRegisterEvents(events, { "ADDON_LOADED", "PLAYER_LOGIN", "TRAINER_SHOW", "TRAINER_UPDATE" })
events:SetScript("OnEvent", function(_, event)
    if not EF.db then return end
    Hook()
    if event == "TRAINER_SHOW" or event == "TRAINER_UPDATE" then OnUpdateList() end
end)
