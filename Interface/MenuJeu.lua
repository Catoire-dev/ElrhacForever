-- ElrhacForever - Interface : bouton du menu du jeu (Échap)
-- Remplace le bouton « Boutique » du menu du jeu par un raccourci vers les
-- options de l'addon (EF:OpenOptions()).
-- Menu moderne (GameMenuFrame:InitButtons, boutons tirés d'un pool et recréés
-- à chaque ouverture) : on repère le bouton dont le texte est BLIZZARD_STORE
-- après chaque InitButtons. Option coupée = rien à défaire : le jeu remet
-- lui-même le bouton à la prochaine ouverture.
-- Repli ancien menu : bouton nommé GameMenuButtonStore (script d'origine
-- gardé pour le remettre).
-- Réglage : EF.db.interface.menuJeu

local ADDON_NAME, EF = ...

local MJ = {}
EF.MenuJeu = MJ

MJ.TEXT = "Elrhac Forever"

function MJ.Enabled()
    return EF.db and EF.db.interface and EF.db.interface.menuJeu ~= false
end

local function OnClick()
    if SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION then
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION)
    end
    HideUIPanel(GameMenuFrame)
    EF:OpenOptions()
end

-- Texte jaune doré avec contour noir : police à part (copie de celle du
-- bouton + contour), posée comme police normale / survol / désactivé.
-- Les boutons du pool sont réutilisés : polices d'origine gardées par bouton
-- et remises sur les autres boutons à chaque ouverture (Restore).
MJ.COLOR = { 1, 0.82, 0 }
local saved = setmetatable({}, { __mode = "k" })

local function GoldFont(base)
    if not MJ.font then
        MJ.font = CreateFont("ElrhacForeverMenuFont")
        MJ.font:CopyFontObject(base or GameFontHighlightMedium or GameFontNormal)
        local file, size = MJ.font:GetFont()
        if file then MJ.font:SetFont(file, size, "OUTLINE") end
        MJ.font:SetTextColor(unpack(MJ.COLOR))
        MJ.font:SetShadowOffset(0, 0)
    end
    return MJ.font
end

local function Restore(button)
    local o = saved[button]
    if not o then return end
    if o.normal then button:SetNormalFontObject(o.normal) end
    if o.highlight then button:SetHighlightFontObject(o.highlight) end
    if o.disabled then button:SetDisabledFontObject(o.disabled) end
    saved[button] = nil
end

local function Convert(button)
    if not saved[button] then
        saved[button] = {
            normal = button:GetNormalFontObject(),
            highlight = button:GetHighlightFontObject(),
            disabled = button:GetDisabledFontObject(),
        }
    end
    local font = GoldFont(saved[button].normal)
    button:SetNormalFontObject(font)
    button:SetHighlightFontObject(font)
    button:SetDisabledFontObject(font)
    button:SetText(MJ.TEXT)
    button:SetScript("OnClick", OnClick)
    button:SetEnabled(true)
end

-- Menu moderne : bouton « Boutique » parmi les boutons actifs du pool
local function FindStoreButton(frame)
    local pool = frame.buttonPool
    if not (pool and pool.EnumerateActive) then return nil end
    local storeText = BLIZZARD_STORE or "Boutique"
    for button in pool:EnumerateActive() do
        if button.GetText and button:GetText() == storeText then
            return button
        end
    end
end

function MJ:OnInitButtons(frame)
    if frame.buttonPool and frame.buttonPool.EnumerateActive then
        for b in frame.buttonPool:EnumerateActive() do Restore(b) end
    end
    if not self.Enabled() then return end
    local button = FindStoreButton(frame)
    if button then Convert(button) end
end

-- Ancien menu : bouton nommé
function MJ:UpdateLegacy()
    local button = _G.GameMenuButtonStore
    if not button then return end
    if not self.legacyOrig then
        self.legacyOrig = { text = button:GetText(), click = button:GetScript("OnClick") }
    end
    if self.Enabled() then
        Convert(button)
        button:Show()
    else
        Restore(button)
        button:SetText(self.legacyOrig.text)
        button:SetScript("OnClick", self.legacyOrig.click)
    end
end

-- Appelé par la case des options
function MJ:Apply()
    if GameMenuFrame and GameMenuFrame:IsShown() and not GameMenuFrame.InitButtons then
        self:UpdateLegacy()
    end
    -- Menu moderne : pris en compte à la prochaine ouverture du menu.
end

if GameMenuFrame then
    if GameMenuFrame.InitButtons then
        hooksecurefunc(GameMenuFrame, "InitButtons", function(frame) MJ:OnInitButtons(frame) end)
    else
        GameMenuFrame:HookScript("OnShow", function() MJ:UpdateLegacy() end)
    end
end
