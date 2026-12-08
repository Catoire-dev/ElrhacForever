-- ElrhacForever - Mode déplacement
-- Mécanisme commun pour déplacer TOUS les éléments déplaçables de l'addon,
-- dans l'esprit du mode édition du jeu (et du mode « Unlock » de NaowhForever) :
-- en mode déplacement, chaque élément enregistré est recouvert d'un cadre bleu
-- portant son nom ; on le glisse à la souris, clic droit = position d'origine.
-- Une barre d'outils (en haut de l'écran) : grille aimantée, tout remettre à
-- l'origine, terminer (Échap aussi).
--
-- Enregistrer un élément :
--   EF.Deplacement:Register(cle, frame, {
--       label   = "Nom affiché",
--       default = { point = "CENTER", relPoint = "CENTER", x = 0, y = 0 },
--       onEnter = function() ... end,   -- facultatif : montrer des exemples
--       onExit  = function() ... end,   -- facultatif : les retirer
--       isActive = function() ... end,  -- facultatif : faux = pas de cadre bleu
--   })
-- Positions : EF.db.deplacement.positions[cle] = { point, relPoint, x, y }
-- (relatives à UIParent). Réglages : EF.db.deplacement (grille, suivreEditMode)

local _, EF = ...

local D = {}
EF.Deplacement = D

local GRID = 20          -- espacement de la grille (px, depuis le centre de l'écran)
local MIN_MOVER = 24     -- taille minimale d'un cadre bleu

local items, order = {}, {}
local active = false
local toolbar, grid

local function Settings()
    return EF.db and EF.db.deplacement
end

local function SavedPos(key)
    local s = Settings()
    return s and s.positions[key]
end

------------------------------------------------------------------------
-- Positions
------------------------------------------------------------------------

function D:Apply(key)
    local item = items[key]
    if not item then return end
    if InCombatLockdown() and item.frame:IsProtected() then return end
    local pos = SavedPos(key) or item.default
    item.frame:ClearAllPoints()
    item.frame:SetPoint(pos.point, UIParent, pos.relPoint, pos.x, pos.y)
end

-- Centre du cadre par rapport au centre de l'écran (unités de UIParent)
local function CenterOffset(frame)
    local x, y = frame:GetCenter()
    if not x then return 0, 0 end
    local ratio = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local ux, uy = UIParent:GetCenter()
    return x * ratio - ux, y * ratio - uy
end

local function Save(item)
    local x, y = CenterOffset(item.frame)
    if Settings().grille then
        x = math.floor(x / GRID + 0.5) * GRID
        y = math.floor(y / GRID + 0.5) * GRID
    end
    -- La position est exprimée dans l'échelle du cadre
    local ratio = item.frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
    Settings().positions[item.key] = {
        point = "CENTER", relPoint = "CENTER",
        x = math.floor(x / ratio + 0.5), y = math.floor(y / ratio + 0.5),
    }
    D:Apply(item.key)
end

function D:Reset(key)
    Settings().positions[key] = nil
    self:Apply(key)
end

function D:ResetAll()
    for _, key in ipairs(order) do self:Reset(key) end
end

------------------------------------------------------------------------
-- Cadres bleus
------------------------------------------------------------------------

local function MoverTooltip(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine(self.item.label)
    GameTooltip:AddLine("Glisser : déplacer", 1, 1, 1)
    GameTooltip:AddLine("Clic droit : position d'origine", 1, 1, 1)
    GameTooltip:Show()
end

local function CreateMover(item)
    local m = CreateFrame("Frame", nil, UIParent)
    m.item = item
    m:SetFrameStrata("DIALOG")
    m:SetPoint("CENTER", item.frame, "CENTER")
    m:EnableMouse(true)
    m:RegisterForDrag("LeftButton")

    m.bg = m:CreateTexture(nil, "BACKGROUND")
    m.bg:SetAllPoints()
    m.bg:SetColorTexture(0.1, 0.45, 0.9, 0.45)

    -- Contour
    local function Edge(p1, p2, horiz)
        local t = m:CreateTexture(nil, "BORDER")
        t:SetColorTexture(0.4, 0.75, 1, 0.9)
        t:SetPoint(p1)
        t:SetPoint(p2)
        if horiz then t:SetHeight(1) else t:SetWidth(1) end
    end
    Edge("TOPLEFT", "TOPRIGHT", true)
    Edge("BOTTOMLEFT", "BOTTOMRIGHT", true)
    Edge("TOPLEFT", "BOTTOMLEFT", false)
    Edge("TOPRIGHT", "BOTTOMRIGHT", false)

    m.text = m:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    m.text:SetPoint("CENTER")
    m.text:SetText(item.label)

    m:SetScript("OnEnter", function(self)
        self.bg:SetColorTexture(0.1, 0.45, 0.9, 0.65)
        MoverTooltip(self)
    end)
    m:SetScript("OnLeave", function(self)
        self.bg:SetColorTexture(0.1, 0.45, 0.9, 0.45)
        GameTooltip:Hide()
    end)
    m:SetScript("OnDragStart", function(self)
        if InCombatLockdown() and item.frame:IsProtected() then return end
        item.frame:SetMovable(true)
        item.frame:SetClampedToScreen(true)
        item.frame:StartMoving()
        self.moving = true
    end)
    m:SetScript("OnDragStop", function(self)
        if not self.moving then return end
        self.moving = nil
        item.frame:StopMovingOrSizing()
        Save(item)
    end)
    m:SetScript("OnMouseUp", function(_, button)
        if button == "RightButton" then D:Reset(item.key) end
    end)
    m:Hide()
    item.mover = m
end

-- Taille du cadre bleu = taille de l'élément (au moins MIN_MOVER)
local function SizeMover(item)
    local m = item.mover
    local ratio = item.frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local w, h = item.frame:GetSize()
    m:SetSize(math.max(MIN_MOVER, (w or 0) * ratio), math.max(MIN_MOVER, (h or 0) * ratio))
end

------------------------------------------------------------------------
-- Grille
------------------------------------------------------------------------

local function CreateGrid()
    grid = CreateFrame("Frame", nil, UIParent)
    grid:SetAllPoints()
    grid:SetFrameStrata("BACKGROUND")
    grid.lines = {}
    grid:Hide()
end

local function DrawGrid()
    for _, l in ipairs(grid.lines) do l:Hide() end
    local w, h = UIParent:GetSize()
    local n = 0
    local function Line(vertical, offset)
        n = n + 1
        local l = grid.lines[n] or grid:CreateTexture(nil, "BACKGROUND")
        grid.lines[n] = l
        l:ClearAllPoints()
        local center = offset == 0
        l:SetColorTexture(center and 1 or 0.6, center and 0.3 or 0.6, center and 0.3 or 0.6, center and 0.6 or 0.2)
        if vertical then
            l:SetSize(1, h)
            l:SetPoint("CENTER", grid, "CENTER", offset, 0)
        else
            l:SetSize(w, 1)
            l:SetPoint("CENTER", grid, "CENTER", 0, offset)
        end
        l:Show()
    end
    for x = 0, w / 2, GRID do
        Line(true, x)
        if x > 0 then Line(true, -x) end
    end
    for y = 0, h / 2, GRID do
        Line(false, y)
        if y > 0 then Line(false, -y) end
    end
end

local function RefreshGrid()
    if not grid then CreateGrid() end
    local show = active and Settings().grille
    if show then DrawGrid() end
    grid:SetShown(show)
end

------------------------------------------------------------------------
-- Barre d'outils
------------------------------------------------------------------------

local function CreateToolbar()
    toolbar = CreateFrame("Frame", "ElrhacForeverMoveToolbar", UIParent, "BackdropTemplate")
    toolbar:SetSize(420, 64)
    toolbar:SetPoint("TOP", 0, -60)
    toolbar:SetFrameStrata("FULLSCREEN_DIALOG")
    toolbar:SetBackdrop({
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 16,
        insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
    toolbar:SetBackdropColor(0, 0, 0, 0.9)
    toolbar:EnableMouse(true)
    toolbar:SetMovable(true)
    toolbar:SetClampedToScreen(true)
    toolbar:RegisterForDrag("LeftButton")
    toolbar:SetScript("OnDragStart", toolbar.StartMoving)
    toolbar:SetScript("OnDragStop", toolbar.StopMovingOrSizing)

    local title = toolbar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOP", 0, -10)
    title:SetText("Elrhac Forever : mode déplacement")

    local gridCheck = CreateFrame("CheckButton", nil, toolbar, "UICheckButtonTemplate")
    gridCheck:SetSize(24, 24)
    gridCheck:SetPoint("BOTTOMLEFT", 10, 8)
    gridCheck.label = gridCheck:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    gridCheck.label:SetPoint("LEFT", gridCheck, "RIGHT", 2, 0)
    gridCheck.label:SetText("Grille aimantée")
    gridCheck:SetScript("OnClick", function(self)
        Settings().grille = self:GetChecked() and true or false
        RefreshGrid()
    end)
    toolbar.gridCheck = gridCheck

    local done = CreateFrame("Button", nil, toolbar, "UIPanelButtonTemplate")
    done:SetSize(90, 22)
    done:SetPoint("BOTTOMRIGHT", -10, 10)
    done:SetText("Terminer")
    done:SetScript("OnClick", function() D:SetActive(false) end)

    local reset = CreateFrame("Button", nil, toolbar, "UIPanelButtonTemplate")
    reset:SetSize(150, 22)
    reset:SetPoint("RIGHT", done, "LEFT", -6, 0)
    reset:SetText("Tout à l'origine")
    reset:SetScript("OnClick", function() D:ResetAll() end)

    -- Cacher AVANT d'installer OnHide : sinon ce Hide() initial (pendant
    -- l'activation) terminait aussitôt le mode, et « Terminer » ne faisait
    -- plus rien la première fois.
    toolbar:Hide()

    -- Échap ferme la barre -> fin du mode
    table.insert(UISpecialFrames, "ElrhacForeverMoveToolbar")
    toolbar:SetScript("OnHide", function()
        if active then D:SetActive(false) end
    end)
end

-- Fin du mode déplacement : fermer aussi le mode édition du jeu s'il est
-- ouvert et suivi (comme si on cliquait sur sa croix : le jeu garde la main
-- sur les modifications non enregistrées).
local function CloseEditMode()
    local em = EditModeManagerFrame
    if not (em and em:IsShown() and Settings().suivreEditMode) or InCombatLockdown() then return end
    if em.CloseButton and em.CloseButton:IsShown() then
        em.CloseButton:Click()
    else
        HideUIPanel(em)
    end
end

------------------------------------------------------------------------
-- Activation
------------------------------------------------------------------------

function D:IsActive() return active end

function D:SetActive(on)
    on = on and true or false
    if on == active then return end
    active = on
    if on then
        if not toolbar then CreateToolbar() end
        -- Fermer les options pour voir l'écran
        if SettingsPanel and SettingsPanel:IsShown() and not InCombatLockdown() then
            HideUIPanel(SettingsPanel)
        end
        toolbar.gridCheck:SetChecked(Settings().grille)
        toolbar:Show()
    elseif toolbar then
        toolbar:Hide()
    end
    for _, key in ipairs(order) do
        local item = items[key]
        if on then
            if item.onEnter then pcall(item.onEnter) end
            if not item.isActive or item.isActive() then
                SizeMover(item)
                item.mover:Show()
            end
        else
            item.mover:Hide()
            if item.onExit then pcall(item.onExit) end
        end
    end
    RefreshGrid()
    if EF.RefreshGlobalOptions then EF:RefreshGlobalOptions() end
    if not on then CloseEditMode() end
end

function D:Toggle() self:SetActive(not active) end

function D:Register(key, frame, opts)
    opts = opts or {}
    local item = {
        key = key, frame = frame, label = opts.label or key,
        default = opts.default or { point = "CENTER", relPoint = "CENTER", x = 0, y = 0 },
        onEnter = opts.onEnter, onExit = opts.onExit, isActive = opts.isActive,
    }
    if not items[key] then table.insert(order, key) end
    items[key] = item
    CreateMover(item)
    frame:HookScript("OnSizeChanged", function()
        if item.mover:IsShown() then SizeMover(item) end
    end)
    if EF.db then self:Apply(key) end
    if active then
        if item.onEnter then pcall(item.onEnter) end
        SizeMover(item)
        item.mover:Show()
    end
    return item
end

------------------------------------------------------------------------
-- Suivre le mode édition du jeu
------------------------------------------------------------------------

local function HookEditMode()
    local em = EditModeManagerFrame
    if not em or D.editModeHooked then return end
    D.editModeHooked = true
    em:HookScript("OnShow", function()
        if Settings().suivreEditMode then D:SetActive(true) end
    end)
    em:HookScript("OnHide", function()
        if Settings().suivreEditMode then D:SetActive(false) end
    end)
end

local boot = CreateFrame("Frame")
boot:RegisterEvent("PLAYER_LOGIN")
boot:SetScript("OnEvent", function()
    for _, key in ipairs(order) do D:Apply(key) end
    HookEditMode()
end)
