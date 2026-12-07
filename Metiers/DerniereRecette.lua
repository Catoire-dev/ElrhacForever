-- ElrhacForever - Métiers : rouvrir la dernière recette consultée
-- À chaque changement de recette dans la fenêtre des métiers moderne
-- (ProfessionsFrame), on mémorise la recette, par personnage et par métier.
-- À la réouverture du métier, on la resélectionne une fois la liste chargée.
-- Réglages et données dans EF.db.metiers.derniereRecette (voir Core.lua).

local ADDON_NAME, EF = ...

local DR = {}
EF.DerniereRecette = DR

------------------------------------------------------------------------
-- Journal de diagnostic (affiché par /efdebug) : toute la session depuis le
-- dernier /reload, seules les TRACE_MAX dernières lignes sont gardées.
-- Temps relatifs à la dernière ouverture de la fenêtre.
------------------------------------------------------------------------

local TRACE_MAX = 120
DR.trace = {}
DR.blizzardDefaults = {} -- recettes affichées par Blizzard à l'ouverture

function DR:Log(fmt, ...)
    local t = GetTime() - (self.traceStart or GetTime())
    table.insert(self.trace, string.format("%6.2fs  ", t) .. string.format(fmt, ...))
    if #self.trace > TRACE_MAX then table.remove(self.trace, 1) end
end

function DR:StartTraceSection()
    self.traceStart = GetTime()
    self:Log("===== ouverture de la fenêtre =====")
end

-- Ligne de code appelante (pour savoir qui a sélectionné une recette) :
-- premier fichier de la pile qui n'est pas cet addon, sous la forme "Fichier.lua:123"
local function Caller()
    local stack = debugstack and debugstack(2, 8, 0) or ""
    for line in stack:gmatch("[^\n]+") do
        if not line:find(ADDON_NAME, 1, true) then
            local file, num = line:match("([^/\\\"%[]+%.lua)\"?%]?:(%d+)")
            if file then return file .. ":" .. num end
        end
    end
    return "?"
end

local function Cfg()
    return EF.db.metiers.derniereRecette
end

local function GetCraftingPage()
    return ProfessionsFrame and ProfessionsFrame.CraftingPage
end

-- Clé du personnage (les recettes connues diffèrent d'un perso à l'autre)
local function CharKey()
    return (UnitName("player") or "?") .. "-" .. (GetRealmName() or "?")
end

-- Identifiant du métier ouvert (métier de base, commun à toutes les extensions :
-- 197 couture, 185 cuisine, 129 secourisme, 356 pêche...). Pas de repli sur
-- le sous-métier (extension) : sa valeur est différente et mélangerait les clés.
-- nil tant que l'information n'est pas disponible.
local function ProfessionKey()
    if not C_TradeSkillUI then return nil end
    if C_TradeSkillUI.GetBaseProfessionInfo then
        local info = C_TradeSkillUI.GetBaseProfessionInfo()
        local id = info and info.professionID
        return (id and id ~= 0) and id or nil
    end
    local info = C_TradeSkillUI.GetChildProfessionInfo and C_TradeSkillUI.GetChildProfessionInfo()
    return info and info.professionID
end

-- Métier auquel appartient une recette (nil si l'API ne le dit pas)
local function RecipeProfession(recipeID)
    if not C_TradeSkillUI.GetTradeSkillLineForRecipe then return nil end
    local skillLineID, _, parentSkillLineID = C_TradeSkillUI.GetTradeSkillLineForRecipe(recipeID)
    if parentSkillLineID and parentSkillLineID ~= 0 then return parentSkillLineID end
    return skillLineID
end

-- Faux si la recette est connue pour appartenir à un autre métier que prof
-- (on accepte aussi le sous-métier ouvert, selon ce que renvoie le client)
local function RecipeMatchesProfession(recipeID, prof)
    local recipeProf = RecipeProfession(recipeID)
    if not recipeProf or recipeProf == prof then return true end
    local child = C_TradeSkillUI.GetChildProfessionInfo and C_TradeSkillUI.GetChildProfessionInfo()
    return child ~= nil and (recipeProf == child.professionID or recipeProf == child.parentProfessionID)
end

-- Les données du métier ouvert sont-elles cohérentes ? Pendant un changement de
-- métier, le métier détecté et la liste des recettes ne basculent pas en même
-- temps : on vérifie que la liste appartient bien au métier détecté.
local function IsDataConsistent(prof)
    if not prof then return false end
    if not C_TradeSkillUI.GetAllRecipeIDs then return true end
    local ids = C_TradeSkillUI.GetAllRecipeIDs() or {}
    for i = 1, math.min(3, #ids) do
        if not RecipeMatchesProfession(ids[i], prof) then return false end
    end
    return true -- liste vide (pêche...) : rien à restaurer, mais cohérent
end

-- Faux si on regarde le métier d'un autre (lien, guilde, artisan PNJ)
local function IsOwnProfession()
    local T = C_TradeSkillUI
    if T.IsTradeSkillLinked and T.IsTradeSkillLinked() then return false end
    if T.IsTradeSkillGuild and T.IsTradeSkillGuild() then return false end
    if T.IsNPCCrafting and T.IsNPCCrafting() then return false end
    return true
end

local function IsReady()
    return not C_TradeSkillUI.IsTradeSkillReady or C_TradeSkillUI.IsTradeSkillReady()
end

-- La recette fait-elle partie du métier ouvert ?
local function IsInOpenProfession(recipeID)
    if not C_TradeSkillUI.GetAllRecipeIDs then return true end
    for _, id in ipairs(C_TradeSkillUI.GetAllRecipeIDs() or {}) do
        if id == recipeID then return true end
    end
    return false
end

-- La recette fait-elle partie du métier ouvert et est-elle apprise ?
local function IsRecipeAvailable(recipeID)
    if not IsInOpenProfession(recipeID) then return false end
    local info = C_TradeSkillUI.GetRecipeInfo(recipeID)
    return info and info.learned and info or nil
end

------------------------------------------------------------------------
-- Mémorisation
------------------------------------------------------------------------

function DR:Save(recipeInfo)
    if not (EF.db and Cfg().enabled) then return end
    if not (recipeInfo and recipeInfo.recipeID) then return end
    local id = recipeInfo.recipeID
    -- Changement de métier sans fermer la fenêtre : comme une nouvelle ouverture
    self:CheckProfessionSwitch()
    -- Fenêtre en cours d'ouverture, avant notre sélection : c'est la recette
    -- par défaut de Blizzard (la première), affichée parfois avant même qu'on
    -- reçoive TRADE_SKILL_SHOW. On la retient pour la reconnaître ensuite.
    if not self.userReady and not self.target then
        self.blizzardDefaults[id] = true
        self:Log("recette par défaut de Blizzard : %d (pas mémorisée)", id)
        return
    end
    -- Après notre sélection : seule la recette par défaut de Blizzard est
    -- corrigée ; toute autre recette est un clic du joueur.
    if self.restorePending and self.target then
        if id == self.target.recipeID then return end
        if self.blizzardDefaults[id] then
            self:Log("Blizzard remet sa recette par défaut -> correction")
            self:ScheduleTry()
            return
        end
        self:StopRestore("choix du joueur")
    end
    if not self.userReady then return end
    if not IsOwnProfession() then
        self:Log("pas mémorisée (métier d'un autre)")
        return
    end
    local prof = ProfessionKey()
    if not prof then
        self:Log("pas mémorisée (métier inconnu)")
        return
    end
    -- Pendant un changement de métier, la liste peut encore être celle de
    -- l'ancien : ne jamais ranger une recette sous le mauvais métier.
    if not IsInOpenProfession(id) or not RecipeMatchesProfession(id, prof) then
        self:Log("pas mémorisée (%d appartient au métier %s, métier ouvert %s)",
            id, tostring(RecipeProfession(id)), tostring(prof))
        return
    end
    self.currentProf = prof
    local recipes = Cfg().recipes
    local char = CharKey()
    recipes[char] = recipes[char] or {}
    recipes[char][prof] = recipeInfo.recipeID
    self:Log("mémorisée %d (métier %s)", recipeInfo.recipeID, tostring(prof))
end

-- Supprime les entrées invalides (métier 0, laissées par une ancienne version)
function DR:Cleanup()
    for _, profs in pairs(Cfg().recipes) do
        profs[0] = nil
    end
end

function DR:GetSaved()
    local prof = ProfessionKey()
    local char = Cfg().recipes[CharKey()]
    return prof and char and char[prof], prof
end

------------------------------------------------------------------------
-- Restauration
------------------------------------------------------------------------
-- À l'ouverture, Blizzard sélectionne une recette par défaut (la première).
-- Pendant une courte période après notre sélection, si Blizzard la remet, on
-- corrige ; un clic du joueur sur une autre recette arrête la période (DR:Save).

local SETTLE_DELAY = 1   -- secondes de surveillance après la sélection
local MAX_DELAY = 3      -- durée maximale de la période de restauration

-- Sélectionne la recette dans la fenêtre ; renvoie la méthode utilisée
local function SelectRecipe(recipeInfo)
    local page = GetCraftingPage()
    if not page then return nil end
    if page.SelectRecipe then
        page:SelectRecipe(recipeInfo)
        return "CraftingPage:SelectRecipe"
    end
    if page.RecipeList and page.RecipeList.SelectRecipe then
        page.RecipeList:SelectRecipe(recipeInfo, true)
        return "RecipeList:SelectRecipe"
    end
    return nil
end

function DR:StopRestore(reason)
    if self.restorePending then self:Log("fin de la restauration (%s)", reason or "?") end
    self.restorePending = false
    self.target = nil
    -- Désormais, les changements de recette sont des choix du joueur
    self.userReady = true
    self.currentProf = ProfessionKey()
end

-- Nouvelle ouverture (fenêtre ouverte ou changement de métier) : on annule
-- toute restauration en cours et on coupe la mémorisation jusqu'à la suivante.
function DR:BeginOpening()
    self.restoreToken = (self.restoreToken or 0) + 1
    self.settleToken = (self.settleToken or 0) + 1
    self.restorePending = false
    self.target = nil
    self.userReady = false
end

-- Détecte un changement de métier sans fermeture de la fenêtre
function DR:CheckProfessionSwitch()
    if not (self.userReady and self.currentProf) then return false end
    local prof = ProfessionKey()
    if not prof or prof == self.currentProf then return false end
    self:StartTraceSection()
    self:Log("changement de métier %s -> %s", tostring(self.currentProf), tostring(prof))
    self:BeginOpening()
    wipe(self.blizzardDefaults)
    self.currentProf = prof
    C_Timer.After(0, function() self:StartRestore() end)
    return true
end

-- (Re)lance la surveillance : fin SETTLE_DELAY après la dernière correction
function DR:ArmSettle()
    self.settleToken = (self.settleToken or 0) + 1
    local token, restoreToken = self.settleToken, self.restoreToken
    C_Timer.After(SETTLE_DELAY, function()
        if self.settleToken == token and self.restoreToken == restoreToken then
            self:StopRestore("stable")
        end
    end)
end

-- Tente la restauration ; renvoie vrai si la période doit s'arrêter,
-- "retry" pour réessayer un peu plus tard (données pas encore prêtes)
function DR:TryRestore()
    if not IsReady() then
        self:Log("essai : liste pas prête")
        return "retry"
    end
    if not self.target then
        if not IsOwnProfession() then
            self:Log("essai : métier d'un autre, abandon")
            return true
        end
        if not IsDataConsistent(ProfessionKey()) then
            self:Log("essai : métier %s pas encore chargé", tostring(ProfessionKey()))
            return "retry"
        end
        local recipeID, prof = self:GetSaved()
        local info = recipeID and IsRecipeAvailable(recipeID)
        if not info then
            self:Log("essai : métier %s, recette mémorisée %s indisponible", tostring(prof), tostring(recipeID))
            return true
        end
        self.target = info
        self:Log("essai : métier %s, cible %d", tostring(prof), recipeID)
    end

    -- Garde-fou : jamais sélectionner une recette d'un autre métier
    if not IsInOpenProfession(self.target.recipeID) then
        self:Log("cible %d hors du métier ouvert, abandon", self.target.recipeID)
        return true
    end

    local form = self.form
    local current = form and form.GetRecipeInfo and form:GetRecipeInfo()
    local method = SelectRecipe(self.target)
    if not method then
        self.lastError = "aucune méthode pour sélectionner une recette"
        return true
    end
    self:Log("sélection de %d via %s (affichée avant : %s)", self.target.recipeID, method,
        tostring(current and current.recipeID))
    self.lastMethod = method
    self.lastRestored = self.target.recipeID
    self:ArmSettle()
    return false
end

-- Lance une période de restauration après ouverture de la fenêtre
function DR:StartRestore()
    if not (EF.db and Cfg().enabled) then return end
    -- Déjà en cours ou déjà faite pour cette ouverture
    if self.restorePending or self.userReady then return end
    self.restorePending = true
    self.target = nil
    self.restoreToken = (self.restoreToken or 0) + 1
    local token = self.restoreToken
    C_Timer.After(MAX_DELAY, function()
        if self.restoreToken == token then self:StopRestore("délai max") end
    end)
    self:ScheduleTry()
end

-- Essai différé (laisse d'abord Blizzard faire sa propre sélection)
function DR:ScheduleTry()
    if not self.restorePending or self.tryScheduled then return end
    self.tryScheduled = true
    C_Timer.After(0.1, function()
        self.tryScheduled = false
        if not self.restorePending then return end
        local ok, stop = pcall(self.TryRestore, self)
        if not ok then
            self.lastError = tostring(stop)
            stop = true
        end
        if stop == "retry" then
            C_Timer.After(0.1, function() self:ScheduleTry() end)
        elseif stop then
            self:StopRestore("abandon")
        end
    end)
end

------------------------------------------------------------------------
-- Initialisation (la fenêtre des métiers est chargée à la demande)
------------------------------------------------------------------------

function DR:Init()
    if self.form then return true end
    local page = GetCraftingPage()
    local form = page and page.SchematicForm
    if not (form and form.Init) then return false end
    self.form = form
    hooksecurefunc(form, "Init", function(_, recipeInfo)
        DR:Log("SchematicForm:Init(%s) appelé par %s",
            tostring(recipeInfo and recipeInfo.recipeID), Caller())
        local ok, err = pcall(DR.Save, DR, recipeInfo)
        if not ok then DR.lastError = tostring(err) end
    end)
    -- Pour le diagnostic : qui sélectionne quoi
    if page.SelectRecipe then
        hooksecurefunc(page, "SelectRecipe", function(_, info)
            DR:Log("CraftingPage:SelectRecipe(%s) appelé par %s",
                tostring(info and info.recipeID), Caller())
        end)
    end
    if page.RecipeList and page.RecipeList.SelectRecipe then
        hooksecurefunc(page.RecipeList, "SelectRecipe", function(_, info)
            DR:Log("RecipeList:SelectRecipe(%s) appelé par %s",
                tostring(info and info.recipeID), Caller())
        end)
    end
    if ProfessionsFrame then
        ProfessionsFrame:HookScript("OnShow", function() DR:Log("ProfessionsFrame affichée") end)
        ProfessionsFrame:HookScript("OnHide", function()
            DR:Log("ProfessionsFrame fermée")
            DR:StopRestore("fermeture")
            DR:BeginOpening()
            DR.currentProf = nil
            wipe(DR.blizzardDefaults)
        end)
    end
    return true
end

local eventFrame = CreateFrame("Frame")
DR.unknownEvents = EF:SafeRegisterEvents(eventFrame, {
    "TRADE_SKILL_SHOW",
    "TRADE_SKILL_LIST_UPDATE",
})
eventFrame:SetScript("OnEvent", function(_, event)
    if not EF.db then return end
    if not DR.cleaned then
        DR.cleaned = true
        DR:Cleanup()
    end
    if event == "TRADE_SKILL_SHOW" then DR:StartTraceSection() end
    DR:Log("événement %s", event)
    if event == "TRADE_SKILL_SHOW" then
        -- Aussi reçu en changeant de métier sans fermer la fenêtre, y compris
        -- pendant la restauration du métier précédent (changement rapide) :
        -- on repart toujours de zéro pour ne pas garder l'ancienne cible.
        if DR.userReady or DR.restorePending then
            DR:Log("nouvelle ouverture sans fermeture (changement de métier ?)")
        end
        DR:BeginOpening()
        C_Timer.After(0, function()
            DR:Init()
            DR:StartRestore()
        end)
    elseif DR.restorePending then
        DR:ScheduleTry()
    else
        DR:CheckProfessionSwitch()
    end
end)
