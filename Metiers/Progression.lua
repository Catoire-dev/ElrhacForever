-- ElrhacForever - Métiers : chance de progresser (idée reprise de SkillUpForever,
-- UI/RecipeList.lua + UI/DetailsBar.lua, lus avec la permission de l'utilisateur ;
-- code réécrit).
--
--  - Liste des recettes : « 45 % » à droite de chaque recette (couleur de sa
--    difficulté), si la place le permet sans couper le nom.
--  - Détail de la recette : barre orange / jaune / vert / gris sous le nom,
--    seuils écrits dessous et repère à la compétence du joueur (« Vous : 31 »).
--
-- Seuils : EF.SeuilsData[recipeID] = { orange, jaune, vert, gris } (généré par
-- Outils/generer_seuils.py) ; le gris donné par le jeu (maxTrivialLevel), s'il
-- existe, remplace celui de la table (vert recalculé).
-- Chance (règle classique) : 100 % sous le jaune, 0 % à partir du gris, entre
-- les deux (gris - compétence) / (gris - jaune). 0 % au maximum du métier.
-- Compétence = rang + bonus (raciaux...) ; maximum comparé au rang seul.
--
-- Désactivé tant que SkillUpForever est chargé (il affiche déjà la même chose).
-- Réglages : EF.db.metiers.progression = { liste, barre }.
-- Diagnostic : /ef debug progression.

local ADDON_NAME, EF = ...

local P = {}
EF.Progression = P

local BAR_WIDTH = 240
local BAR_HEIGHT = 8
local BAR_GAP = 6          -- écart sous le nom de la recette
local LABEL_GAP = 16       -- écart minimal entre deux seuils écrits
local BAR_TOTAL = BAR_HEIGHT + 30   -- barre + seuils + « Vous : n »

local COLORS = {
    orange = { 1, 0.5, 0.25 },
    yellow = { 1, 1, 0 },
    green  = { 0.25, 0.75, 0.25 },
    grey   = { 0.5, 0.5, 0.5 },
}
local BANDS = { "orange", "yellow", "green", "grey" }

local function Cfg()
    return EF.db.metiers.progression
end

local function OtherAddon()
    local f = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
    return f and f("SkillUpForever") and true or false
end

---------------------------------------------------------------------------
-- Calculs
---------------------------------------------------------------------------

-- Compétence du métier affiché
function P:Skill()
    local info = Professions and Professions.GetProfessionInfo and Professions.GetProfessionInfo()
    if not (info and info.skillLevel) then
        info = C_TradeSkillUI.GetChildProfessionInfo and C_TradeSkillUI.GetChildProfessionInfo()
        if not (info and info.maxSkillLevel and info.maxSkillLevel > 0) then
            info = C_TradeSkillUI.GetBaseProfessionInfo and C_TradeSkillUI.GetBaseProfessionInfo()
        end
    end
    if not (info and info.skillLevel) then return nil end
    local skill = info.skillLevel + (info.skillModifier or 0)
    local capped = info.maxSkillLevel and info.maxSkillLevel > 0
        and info.skillLevel >= info.maxSkillLevel
    return skill, capped
end

-- Seuils d'une recette, gris du jeu prioritaire
function P:Thresholds(recipeID, info)
    local t = EF.SeuilsData and EF.SeuilsData[recipeID]
    if not t then return nil end
    local grey = info and info.maxTrivialLevel
    if grey and grey > 0 and grey ~= t[4] and grey >= t[2] then
        return { t[1], t[2], math.floor((t[2] + grey) / 2), grey }
    end
    return t
end

-- (fonctions exposées : utilisées aussi par Metiers\Entraineur.lua)
local function ChanceOf(t, skill)
    if skill < t[1] then return nil end
    if skill < t[2] then return 1 end
    if skill >= t[4] then return 0 end
    return math.min(1, (t[4] - skill) / (t[4] - t[2]))
end

local function BandOf(t, skill)
    if skill < t[2] then return "orange" end
    if skill < t[3] then return "yellow" end
    if skill < t[4] then return "green" end
    return "grey"
end

P.ChanceOf, P.BandOf, P.COLORS, P.OtherAddon = ChanceOf, BandOf, COLORS, OtherAddon

local LIVE_BAND = {}
if Enum and Enum.TradeskillRelativeDifficulty then
    local d = Enum.TradeskillRelativeDifficulty
    if d.Optimal then LIVE_BAND[d.Optimal] = "orange" end
    if d.Medium then LIVE_BAND[d.Medium] = "yellow" end
    if d.Easy then LIVE_BAND[d.Easy] = "green" end
    if d.Trivial then LIVE_BAND[d.Trivial] = "grey" end
end

-- Recette à évaluer : la plus haute version apprise (recettes à rangs)
local function EffectiveInfo(info)
    if info and Professions and Professions.GetHighestLearnedRecipe then
        local ok, best = pcall(Professions.GetHighestLearnedRecipe, info)
        if ok and best then return best end
    end
    return info
end

-- { thresholds, chance (nil = pas encore accessible), band, skill }
function P:Describe(info)
    info = EffectiveInfo(info)
    if not (info and info.recipeID) then return nil end
    local t = self:Thresholds(info.recipeID, info)
    local skill, capped = self:Skill()
    if not (t and skill) then return nil end
    local chance = ChanceOf(t, skill)
    if chance and (capped or (info.learned and info.canSkillUp == false)) then
        chance = 0
    end
    return {
        thresholds = t,
        chance = chance,
        band = LIVE_BAND[info.relativeDifficulty] or BandOf(t, skill),
        skill = skill,
    }
end

---------------------------------------------------------------------------
-- Liste des recettes
---------------------------------------------------------------------------

-- Textes rangés à part (table faible) plutôt que dans un champ de la ligne :
-- la ligne est le cadre cliqué par le joueur (risque de contamination « taint »)
local rowTexts = setmetatable({}, { __mode = "k" })

local function Page()
    return ProfessionsFrame and ProfessionsFrame.CraftingPage
end

local function Enabled(key)
    return EF.db and Cfg()[key] and not OtherAddon()
end

local function RowInfo(row)
    local node = row.GetElementData and row:GetElementData()
    local data = node and (node.GetData and node:GetData() or node.data)
    return data and data.recipeInfo
end

-- Place le texte à droite de la ligne seulement s'il tient sans couper le nom
local function FitRowText(row, text, str, band)
    local anchor, inset, right = row, 4, row:GetRight()
    if row.LockedIcon and row.LockedIcon:IsShown() then
        anchor, inset, right = row.LockedIcon, 2, row.LockedIcon:GetLeft()
    end
    local label = row.Label
    local left = label and label:GetLeft()
    if not (left and right) then text:Hide(); return false end
    local nameW = math.min(label:GetUnboundedStringWidth(), label:GetWidth())
    local count = (row.Count and row.Count:IsShown()) and row.Count:GetStringWidth() or 0
    text:SetText(str)
    local room = right - inset - left - nameW - count - 4
    if text:GetUnboundedStringWidth() > room then text:Hide(); return true end
    text:ClearAllPoints()
    text:SetPoint("RIGHT", anchor, anchor == row and "RIGHT" or "LEFT", -inset, 0)
    local c = COLORS[band] or COLORS.grey
    text:SetTextColor(c[1], c[2], c[3])
    text:Show()
    return true
end

local function DecorateRow(row)
    local text = rowTexts[row]
    local info = RowInfo(row)
    if not Enabled("liste") or not info then
        if text then text:Hide() end
        return
    end
    local d = P:Describe(info)
    if not (d and d.chance) then
        if text then text:Hide() end
        return
    end
    if not text then
        text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        text:SetJustifyH("RIGHT")
        rowTexts[row] = text
    end
    local str = string.format("%d %%", math.floor(d.chance * 100 + 0.5))
    if not FitRowText(row, text, str, d.band) then
        -- Ligne pas encore placée : réessai à l'image suivante
        C_Timer.After(0, function()
            if rowTexts[row] == text and RowInfo(row) == info then
                FitRowText(row, text, str, d.band)
            end
        end)
    end
end

function P:RefreshRows()
    local page = Page()
    local sb = page and page.RecipeList and page.RecipeList.ScrollBox
    if not (sb and sb.ForEachFrame) or not sb:IsVisible() then return end
    sb:ForEachFrame(function(row) pcall(DecorateRow, row) end)
end

---------------------------------------------------------------------------
-- Barre sous le nom de la recette
---------------------------------------------------------------------------

local bar          -- cadre de la barre (enfant de SchematicForm)
local currentInfo  -- recette affichée
local lastState = "pas encore affichée"

local function CreateBar(form)
    local f = CreateFrame("Frame", nil, form)
    f:SetSize(BAR_WIDTH, BAR_TOTAL)
    f:SetFrameLevel(form:GetFrameLevel() + 20)

    local track = CreateFrame("Frame", nil, f)
    track:SetPoint("TOPLEFT")
    track:SetSize(BAR_WIDTH, BAR_HEIGHT)
    f.track = track

    local bg = track:CreateTexture(nil, "BACKGROUND")
    bg:SetPoint("TOPLEFT", -1, 1)
    bg:SetPoint("BOTTOMRIGHT", 1, -1)
    bg:SetColorTexture(0, 0, 0, 0.8)

    f.segments = {}
    for i, band in ipairs(BANDS) do
        local seg = track:CreateTexture(nil, "ARTWORK")
        seg:SetTexture("Interface\\Buttons\\WHITE8x8")
        seg:SetVertexColor(unpack(COLORS[band]))
        seg:SetHeight(BAR_HEIGHT)
        f.segments[i] = seg
    end

    -- Repère de la compétence : trait blanc cerné de noir
    local mBorder = track:CreateTexture(nil, "OVERLAY", nil, 6)
    mBorder:SetColorTexture(0, 0, 0, 1)
    mBorder:SetSize(4, BAR_HEIGHT + 6)
    local marker = track:CreateTexture(nil, "OVERLAY", nil, 7)
    marker:SetColorTexture(1, 1, 1, 1)
    marker:SetSize(2, BAR_HEIGHT + 4)
    f.marker, f.markerBorder = marker, mBorder

    f.labels = {}
    for i = 1, 4 do
        f.labels[i] = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    end
    f.you = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f:Hide()
    return f
end

local function LayoutBar(f, t, skill)
    local lo = t[1]
    -- Queue après le gris : la bande grise reste visible et le repère y a sa place
    local hi = t[4] + math.max(3, math.floor((t[4] - t[1]) * 0.12 + 0.5))
    local function X(v)
        return (math.min(math.max(v, lo), hi) - lo) / (hi - lo) * BAR_WIDTH
    end
    local edges = { t[1], t[2], t[3], t[4], hi }
    for i, seg in ipairs(f.segments) do
        local l, r = X(edges[i]), X(edges[i + 1])
        seg:ClearAllPoints()
        seg:SetPoint("TOPLEFT", f.track, "TOPLEFT", l, 0)
        seg:SetWidth(math.max(r - l, 0.1))
        seg:SetShown(r > l)
    end

    local lastX = -math.huge
    for i, label in ipairs(f.labels) do
        local x = X(t[i])
        label:SetText(tostring(t[i]))
        label:ClearAllPoints()
        if i == 1 then
            label:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -BAR_HEIGHT - 3)
        else
            label:SetPoint("TOP", f, "TOPLEFT", x, -BAR_HEIGHT - 3)
        end
        label:SetShown(x - lastX >= LABEL_GAP)
        if label:IsShown() then lastX = x end
    end

    local mx = X(skill)
    f.marker:ClearAllPoints()
    f.marker:SetPoint("CENTER", f.track, "LEFT", mx, 0)
    f.markerBorder:ClearAllPoints()
    f.markerBorder:SetPoint("CENTER", f.marker, "CENTER")
    f.you:SetText(string.format("Vous : %d", skill))
    f.you:ClearAllPoints()
    f.you:SetPoint("TOP", f, "TOPLEFT", math.min(math.max(mx, 24), BAR_WIDTH - 24), -BAR_HEIGHT - 16)
end

local function Shown(region)
    return region and region.IsShown and region:IsShown()
end

-- Cadre du jeu sous lequel placer la barre : description (si elle a un texte),
-- sinon outils requis, sinon nom de la recette
local function BarAnchor(form)
    local desc = form.Description
    if Shown(desc) and desc.GetText and (desc:GetText() or "") ~= "" then return desc, "Description" end
    if Shown(form.RequiredTools) then return form.RequiredTools, "RequiredTools" end
    return form.OutputText, "OutputText"
end

-- La barre n'est affichée que si le jeu laisse la place au-dessus des composants
local function HasRoom(form, anchor)
    if not Shown(form.Reagents) then return true end
    local bottom, top = anchor:GetBottom(), form.Reagents:GetTop()
    if not (bottom and top) then return true end
    return bottom - top >= BAR_TOTAL + BAR_GAP
end

function P:RefreshBar()
    local page = Page()
    local form = page and page.SchematicForm
    if not form then return end
    if not bar then bar = CreateBar(form) end
    if not Enabled("barre") then
        lastState = OtherAddon() and "désactivée (SkillUpForever chargé)" or "désactivée (option)"
        bar:Hide(); return
    end
    if not form:IsVisible() then lastState = "fenêtre cachée"; bar:Hide(); return end
    local d = P:Describe(currentInfo)
    if not d then
        lastState = "pas de seuils pour cette recette"
        bar:Hide(); return
    end
    local anchor, name = BarAnchor(form)
    if not anchor then lastState = "pas de point d'ancrage"; bar:Hide(); return end
    if not HasRoom(form, anchor) then
        lastState = "pas la place sous " .. name
        bar:Hide(); return
    end
    LayoutBar(bar, d.thresholds, d.skill)
    bar:ClearAllPoints()
    bar:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -BAR_GAP)
    bar:Show()
    lastState = "affichée sous " .. name
end

local function RefreshBarSoon()
    C_Timer.After(0, function() pcall(P.RefreshBar, P) end)
end

---------------------------------------------------------------------------
-- Accroches
---------------------------------------------------------------------------

function P:Refresh()
    self:RefreshRows()
    RefreshBarSoon()
end

local hooked = false
local function Hook()
    local page = Page()
    if hooked or not (page and page.SchematicForm and page.RecipeList) then return end
    hooked = true
    local form = page.SchematicForm
    hooksecurefunc(form, "Init", function(_, info)
        currentInfo = info
        if bar then bar:Hide() end   -- en attendant la mise en page du jeu
        RefreshBarSoon()
    end)
    form:HookScript("OnHide", function()
        currentInfo = nil
        if bar then bar:Hide() end
    end)
    local sb = page.RecipeList.ScrollBox
    if sb and ScrollUtil and ScrollUtil.AddInitializedFrameCallback then
        ScrollUtil.AddInitializedFrameCallback(sb, function(_, row)
            pcall(DecorateRow, row)
        end, P)
    end
end

local queued = false
local events = CreateFrame("Frame")
EF:SafeRegisterEvents(events, {
    "ADDON_LOADED", "PLAYER_LOGIN", "TRADE_SKILL_SHOW", "TRADE_SKILL_LIST_UPDATE",
    "SKILL_LINES_CHANGED", "CHAT_MSG_SKILL",
})
events:SetScript("OnEvent", function(_, event)
    if not EF.db then return end
    Hook()
    if not hooked or event == "ADDON_LOADED" or event == "PLAYER_LOGIN" then return end
    -- Compétence changée : chances et barre à recalculer (une fois par rafale)
    if queued then return end
    queued = true
    C_Timer.After(0.1, function()
        queued = false
        P:Refresh()
    end)
end)

---------------------------------------------------------------------------
-- Diagnostic (/ef debug progression)
---------------------------------------------------------------------------

function P:Debug()
    local lines = {}
    local function add(s) table.insert(lines, s) end
    local n = 0
    for _ in pairs(EF.SeuilsData or {}) do n = n + 1 end
    add("Recettes avec seuils (table) : " .. n)
    add("SkillUpForever chargé : " .. tostring(OtherAddon()))
    add("Options : liste = " .. tostring(Cfg().liste) .. ", barre = " .. tostring(Cfg().barre))
    add("Accroché à la fenêtre : " .. tostring(hooked))
    local skill, capped = self:Skill()
    add("Compétence : " .. tostring(skill) .. (capped and " (maximum atteint)" or ""))
    add("Barre : " .. lastState)
    local info = EffectiveInfo(currentInfo)
    if info and info.recipeID then
        add("")
        add(string.format("Recette affichée : %s (%d)", tostring(info.name), info.recipeID))
        local t = EF.SeuilsData and EF.SeuilsData[info.recipeID]
        add("  seuils table : " .. (t and table.concat(t, " / ") or "aucun"))
        add("  gris du jeu (maxTrivialLevel) : " .. tostring(info.maxTrivialLevel))
        add("  difficulté du jeu (relativeDifficulty) : " .. tostring(info.relativeDifficulty)
            .. " -> " .. tostring(LIVE_BAND[info.relativeDifficulty]))
        add("  canSkillUp : " .. tostring(info.canSkillUp) .. ", learned : " .. tostring(info.learned))
        local d = self:Describe(info)
        if d then
            add(string.format("  utilisés : %s ; chance : %s ; bande : %s",
                table.concat(d.thresholds, " / "),
                d.chance and string.format("%d %%", math.floor(d.chance * 100 + 0.5)) or "pas encore accessible",
                d.band))
        end
    end
    -- Recettes du métier ouvert sans seuils
    local ids = C_TradeSkillUI.GetAllRecipeIDs and C_TradeSkillUI.GetAllRecipeIDs()
    if ids and #ids > 0 then
        local missing = {}
        for _, id in ipairs(ids) do
            local ri = C_TradeSkillUI.GetRecipeInfo(id)
            if ri and ri.learned and not (EF.SeuilsData and EF.SeuilsData[id]) then
                table.insert(missing, string.format("%s (%d)", tostring(ri.name), id))
            end
        end
        add("")
        add(string.format("Métier ouvert : %d recettes, %d apprises sans seuils", #ids, #missing))
        for i = 1, math.min(#missing, 40) do add("  " .. missing[i]) end
    end
    EF:ShowCopyWindow("Diagnostic : chance de progresser", table.concat(lines, "\n"))
end
