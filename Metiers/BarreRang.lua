-- ElrhacForever - Barres de progression des métiers
-- Remplace les barres de rang Blizzard de la fenêtre des métiers (peu lisibles,
-- et celle de l'onglet Recettes ne suit pas l'élargissement de la fenêtre) par
-- des barres simples : fond sombre, couleur unie propre au métier, texte
-- « Métier : niveau / maximum » lisible.
--   - onglet Recettes (CraftingPage.RankBar) : notre barre est accrochée à la
--     page (LEFT_OFFSET, TOP_OFFSET), jusqu'à RIGHT_MARGIN du bord droit, donc
--     suit l'élargissement ; le bouton de lien du métier (LinkButton) est
--     déplacé à sa droite ; données : C_TradeSkillUI ;
--   - autres onglets (onglet général...) : chaque barre Blizzard du même modèle
--     (repérée par .Fill et .Rank.Text) est recouverte par la nôtre, à la même
--     taille ; données : texte de la barre Blizzard (« Couture : 153/225 »).
-- Les barres Blizzard sont rendues invisibles (SetAlpha(0), pas Hide, pour ne
-- pas gêner leur code).
-- Texte : blanc ou noir selon le contraste avec la couleur du métier (règles
-- WCAG 2) ; il est découpé à la limite du remplissage : la partie sur le
-- remplissage prend cette couleur, la partie sur le fond sombre reste blanche.
-- Réglage : EF.db.metiers.barreRang.enabled.

local ADDON_NAME, EF = ...

local BR = {}
EF.BarreRang = BR

local HEIGHT = 18
local LEFT_OFFSET, TOP_OFFSET = 70, -40   -- juste après le portrait du métier
local RIGHT_MARGIN = 55    -- place laissée à droite pour le bouton de lien
local LEVEL_ABOVE = 100    -- au-dessus de tous les éléments de la page
local SCAN_DEPTH = 6       -- profondeur de recherche des barres Blizzard

-- Couleur unie du remplissage par métier (identifiant du métier de base =
-- skillLine), d'après la teinte des barres Blizzard
local DEFAULT_COLOR = { 0.25, 0.55, 1.00 }   -- métier absent du tableau
local COLORS = {
    [197] = { 0.55, 0.35, 0.85 },   -- Couture : violet
    [171] = { 0.30, 0.75, 0.30 },   -- Alchimie : vert
    [164] = { 0.85, 0.40, 0.15 },   -- Forge : orange braise
    [333] = { 0.80, 0.40, 0.90 },   -- Enchantement : mauve
    [202] = { 0.90, 0.65, 0.15 },   -- Ingénierie : orange doré
    [182] = { 0.45, 0.80, 0.25 },   -- Herboristerie : vert clair
    [773] = { 0.30, 0.50, 0.90 },   -- Calligraphie : bleu
    [755] = { 0.20, 0.75, 0.80 },   -- Joaillerie : turquoise
    [165] = { 0.65, 0.42, 0.22 },   -- Travail du cuir : brun
    [186] = { 0.70, 0.50, 0.30 },   -- Minage : cuivre
    [393] = { 0.75, 0.60, 0.40 },   -- Dépeçage : fauve
    [185] = { 0.90, 0.50, 0.20 },   -- Cuisine : orange
    [356] = { 0.25, 0.60, 0.85 },   -- Pêche : bleu océan
    [129] = { 0.85, 0.20, 0.20 },   -- Secourisme : rouge
    [794] = { 0.80, 0.70, 0.45 },   -- Archéologie : sable
}

local function Cfg()
    return EF.db.metiers.barreRang
end

local function Page()
    return ProfessionsFrame and ProfessionsFrame.CraftingPage
end

---------------------------------------------------------------------------
-- Contraste (WCAG 2) : luminance relative et choix du texte blanc ou noir
---------------------------------------------------------------------------

local function Linear(c)
    return c <= 0.03928 and c / 12.92 or ((c + 0.055) / 1.055) ^ 2.4
end

local function Luminance(r, g, b)
    return 0.2126 * Linear(r) + 0.7152 * Linear(g) + 0.0722 * Linear(b)
end

-- Couleur du texte la plus lisible sur `color` (blanc ou noir) et son contraste
local function TextColorFor(color)
    local l = Luminance(color[1], color[2], color[3])
    local onWhite = 1.05 / (l + 0.05)      -- contraste du texte blanc
    local onBlack = (l + 0.05) / 0.05      -- contraste du texte noir
    if onWhite >= onBlack then return true, onWhite end
    return false, onBlack
end

---------------------------------------------------------------------------
-- Notre barre
---------------------------------------------------------------------------

local function SetTextStyle(fs, white)
    if white then
        fs:SetTextColor(1, 1, 1)
        fs:SetShadowColor(0, 0, 0, 1)
        fs:SetShadowOffset(1, -1)
    else
        fs:SetTextColor(0, 0, 0)
        fs:SetShadowOffset(0, 0)
    end
end

-- Zone découpée (clip) contenant un exemplaire du texte, centré sur la barre
local function CreateClippedText(bar)
    local clip = CreateFrame("Frame", nil, bar)
    clip:SetClipsChildren(true)
    local fs = clip:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    fs:SetPoint("CENTER", bar, "CENTER", 0, 0)
    return clip, fs
end

local function CreateBar(parent)
    local bar = CreateFrame("StatusBar", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8x8")   -- couleur unie
    bar:SetStatusBarColor(unpack(DEFAULT_COLOR))

    local bg = bar:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0, 0, 0, 0.7)

    if bar.SetBackdrop then
        bar:SetBackdrop({
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            edgeSize = 10,
            insets = { left = 2, right = 2, top = 2, bottom = 2 },
        })
        bar:SetBackdropBorderColor(0.6, 0.6, 0.6, 1)
    end

    -- Texte en deux exemplaires : sur le remplissage / sur le fond sombre
    local fillTex = bar:GetStatusBarTexture()
    local fillClip, fillText = CreateClippedText(bar)
    fillClip:SetPoint("TOPLEFT", bar, "TOPLEFT")
    fillClip:SetPoint("BOTTOMRIGHT", fillTex, "BOTTOMRIGHT")
    local emptyClip, emptyText = CreateClippedText(bar)
    emptyClip:SetPoint("TOPLEFT", fillTex, "TOPRIGHT")
    emptyClip:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT")
    SetTextStyle(emptyText, true)
    bar.fillText, bar.emptyText = fillText, emptyText
    return bar
end

-- Affiche `text`, la progression `value / max` et la couleur `color`
local function SetBarData(bar, text, value, max, color)
    color = color or DEFAULT_COLOR
    bar:SetMinMaxValues(0, math.max(1, max))
    bar:SetValue(math.max(0, math.min(value, max)))
    bar:SetStatusBarColor(color[1], color[2], color[3])
    local white, ratio = TextColorFor(color)
    SetTextStyle(bar.fillText, white)
    bar.fillText:SetText(text)
    bar.emptyText:SetText(text)
    bar.contrast = ratio
end

---------------------------------------------------------------------------
-- Identifiant du métier (couleur)
---------------------------------------------------------------------------

-- Métier de base par son nom affiché (barres de l'onglet général) : tableau
-- fixe, noms français et anglais, comparés en minuscules
local ID_BY_NAME = {}
for id, names in pairs({
    [197] = { "Couture", "Tailoring" },
    [171] = { "Alchimie", "Alchemy" },
    [164] = { "Forge", "Blacksmithing" },
    [333] = { "Enchantement", "Enchanting" },
    [202] = { "Ingénierie", "Engineering" },
    [182] = { "Herboristerie", "Herbalism" },
    [773] = { "Calligraphie", "Inscription" },
    [755] = { "Joaillerie", "Jewelcrafting" },
    [165] = { "Travail du cuir", "Leatherworking" },
    [186] = { "Minage", "Mining" },
    [393] = { "Dépeçage", "Skinning" },
    [185] = { "Cuisine", "Cooking" },
    [356] = { "Pêche", "Fishing" },
    [129] = { "Secourisme", "Premiers soins", "First Aid" },
    [794] = { "Archéologie", "Archaeology" },
}) do
    for _, n in ipairs(names) do ID_BY_NAME[n:lower()] = id end
end

-- Espaces insécables (typographie française : « Couture : ») -> espaces
local function NormalizeSpaces(s)
    return (s:gsub("\194\160", " "):gsub("\226\128\175", " "))
end

local function ProfessionIDByName(name)
    return name and ID_BY_NAME[strtrim(NormalizeSpaces(name)):lower()]
end
BR.ProfessionIDByName = ProfessionIDByName   -- diagnostic

---------------------------------------------------------------------------
-- Onglet Recettes : barre accrochée à la page, données de C_TradeSkillUI
---------------------------------------------------------------------------

-- Niveau du métier affiché : sous-métier (extension) s'il a un maximum, sinon
-- métier de base
local function Info()
    local api = C_TradeSkillUI
    if not api then return nil end
    local info = api.GetChildProfessionInfo and api.GetChildProfessionInfo()
    if not (info and info.maxSkillLevel and info.maxSkillLevel > 0) then
        info = api.GetBaseProfessionInfo and api.GetBaseProfessionInfo()
    end
    if info and info.maxSkillLevel and info.maxSkillLevel > 0 then return info end
    return nil
end

-- Bouton de lien du métier : à droite de notre barre, ou à sa place d'origine
local linkOrigin   -- ancrages d'origine du bouton

local function PlaceLinkButton(page, onOurBar)
    local link = page.LinkButton
    if not link then return end
    if not linkOrigin then
        linkOrigin = {}
        for i = 1, link:GetNumPoints() do linkOrigin[i] = { link:GetPoint(i) } end
    end
    link:ClearAllPoints()
    if onOurBar then
        link:SetPoint("LEFT", BR.bar, "RIGHT", 4, 0)
        link:SetFrameLevel(BR.bar:GetFrameLevel() + 1)
    else
        for _, pt in ipairs(linkOrigin) do link:SetPoint(unpack(pt)) end
    end
end

local function CreateCraftingBar(page)
    local bar = CreateBar(page)
    bar:SetHeight(HEIGHT)
    bar:SetPoint("TOPLEFT", page, "TOPLEFT", LEFT_OFFSET, TOP_OFFSET)
    bar:SetPoint("TOPRIGHT", page, "TOPRIGHT", -RIGHT_MARGIN, TOP_OFFSET)
    page:HookScript("OnShow", function() BR:Update() end)
    if type(page.RankBar.Update) == "function" then
        hooksecurefunc(page.RankBar, "Update", function() BR:Update() end)
    end
    return bar
end

function BR:UpdateCrafting()
    local page = Page()
    if not (page and page.RankBar) then return end
    if not self.bar then self.bar = CreateCraftingBar(page) end
    local bar = self.bar

    local info = Cfg().enabled and Info()
    if not info then
        if bar:IsShown() or page.RankBar:GetAlpha() == 0 then
            bar:Hide()
            page.RankBar:SetAlpha(1)
            PlaceLinkButton(page, false)
        end
        return
    end

    page.RankBar:SetAlpha(0)
    bar:SetFrameLevel(page:GetFrameLevel() + LEVEL_ABOVE)
    PlaceLinkButton(page, true)

    local api = C_TradeSkillUI
    local base = api.GetBaseProfessionInfo and api.GetBaseProfessionInfo()
    self.professionID = base and base.professionID

    local level, max = info.skillLevel or 0, info.maxSkillLevel
    local text = string.format("%s : %d / %d", info.professionName or "Métier", level, max)
    local bonus = info.skillModifier or 0
    if bonus > 0 then text = text .. string.format("  (+%d)", bonus) end
    SetBarData(bar, text, level, max, COLORS[self.professionID])
    bar:Show()
end

---------------------------------------------------------------------------
-- Autres onglets (onglet général...) : nos barres par-dessus celles de
-- Blizzard, données lues dans leur texte
---------------------------------------------------------------------------

BR.overlays = {}   -- [barre Blizzard] = notre barre

local function IsRankBar(f)
    return type(f) == "table" and f.GetObjectType and f.Fill and type(f.Rank) == "table"
        and f.Rank.Text and f.Rank.Text.GetText
end

local function FindRankBars(root, depth, out)
    for _, child in ipairs({ root:GetChildren() }) do
        if IsRankBar(child) then
            table.insert(out, child)
        elseif depth > 0 then
            FindRankBars(child, depth - 1, out)
        end
    end
    return out
end

-- « Couture : 153/225 » -> "Couture", 153, 225
local function ParseRankText(text)
    if not text then return nil end
    text = NormalizeSpaces(text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
    local name, value, max = text:match("^%s*(.-)%s*:%s*(%d+)[^/]*/%s*(%d+)")
    if not name then return nil end
    return name, tonumber(value), tonumber(max)
end

local function HasSize(r)
    return r and r.GetWidth and r:GetWidth() > 20 and r:GetHeight() > 4
end

-- Élément dont notre barre prend la place : la barre Blizzard si elle a une
-- taille propre, sinon sa bordure / son fond / sa zone de texte
local function OverlayAnchor(blizz)
    for _, r in ipairs({ blizz, blizz.Border, blizz.Background, blizz.Rank }) do
        if HasSize(r) then return r end
    end
    return blizz
end

function BR:UpdateOverlay(blizz)
    local ov = self.overlays[blizz]
    if not ov then return end
    local anchor = OverlayAnchor(blizz)
    if ov.anchor ~= anchor then
        ov:ClearAllPoints()
        ov:SetAllPoints(anchor)
        ov.anchor = anchor
    end
    local name, value, max = ParseRankText(blizz.Rank.Text:GetText())
    -- Notre barre doit avoir une vraie taille, sinon on garde celle de Blizzard
    local usable = ov:GetWidth() > 20 and ov:GetHeight() > 4
    if not (Cfg().enabled and name and max and max > 0 and usable) then
        ov:Hide()
        blizz:SetAlpha(1)
        return
    end
    blizz:SetAlpha(0)
    -- Bien au-dessus : la page recouvre sinon notre barre (comme dans Recettes)
    ov:SetFrameLevel(blizz:GetFrameLevel() + LEVEL_ABOVE)
    SetBarData(ov, string.format("%s : %d / %d", name, value, max), value, max,
        COLORS[ProfessionIDByName(name)])
    ov:SetShown(blizz:IsShown())
end

local function AttachOverlay(blizz)
    if BR.overlays[blizz] then return end
    local ov = CreateBar(blizz:GetParent())
    BR.overlays[blizz] = ov
    hooksecurefunc(blizz.Rank.Text, "SetText", function() BR:UpdateOverlay(blizz) end)
    blizz:HookScript("OnShow", function() BR:UpdateOverlay(blizz) end)
    blizz:HookScript("OnHide", function() ov:Hide() end)
end

function BR:UpdateOverlays()
    if not ProfessionsFrame then return end
    local page = Page()
    for _, blizz in ipairs(FindRankBars(ProfessionsFrame, SCAN_DEPTH, {})) do
        if not (page and blizz == page.RankBar) then AttachOverlay(blizz) end
    end
    for blizz in pairs(self.overlays) do self:UpdateOverlay(blizz) end
end

---------------------------------------------------------------------------
-- Mise à jour
---------------------------------------------------------------------------

function BR:Update()
    local ok, err = pcall(self.UpdateCrafting, self)
    if not ok then self.lastError = tostring(err) end
    ok, err = pcall(self.UpdateOverlays, self)
    if not ok then self.lastError = tostring(err) end
end

-- Changement d'onglet : les barres de l'onglet général peuvent être créées
-- à sa première ouverture
local hooked = false
local function HookFrame()
    if hooked or not ProfessionsFrame then return end
    hooked = true
    -- Tout de suite puis un peu plus tard (contenu des onglets rempli en retard)
    local function Soon()
        C_Timer.After(0, function() BR:Update() end)
        C_Timer.After(0.3, function() BR:Update() end)
    end
    ProfessionsFrame:HookScript("OnShow", Soon)
    for _, key in ipairs({ "ProfessionsOverviewTab", "Professions1Tab", "Professions2Tab",
            "Professions3Tab", "Professions4Tab" }) do
        local tab = ProfessionsFrame[key]
        if tab and tab.HookScript then tab:HookScript("OnMouseUp", Soon) end
    end
end

-- ADDON_LOADED / PLAYER_LOGIN : accrocher la fenêtre dès qu'elle existe, car
-- l'onglet général s'ouvre sans TRADE_SKILL_SHOW
local events = CreateFrame("Frame")
EF:SafeRegisterEvents(events, {
    "ADDON_LOADED", "PLAYER_LOGIN",
    "TRADE_SKILL_SHOW", "TRADE_SKILL_LIST_UPDATE", "SKILL_LINES_CHANGED", "CHAT_MSG_SKILL",
})
events:SetScript("OnEvent", function(_, event)
    if not EF.db or not ProfessionsFrame then return end
    HookFrame()
    if event == "ADDON_LOADED" or event == "PLAYER_LOGIN" then
        if not ProfessionsFrame:IsShown() then return end
    end
    BR:Update()
end)
