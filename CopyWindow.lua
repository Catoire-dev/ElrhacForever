-- ElrhacForever - Fenêtre de texte copiable
-- EF:ShowCopyWindow(titre, texte) : affiche le texte dans une zone de saisie
-- multiligne, déjà sélectionnée (Ctrl+C pour copier). Échap ou X pour fermer.

local ADDON_NAME, EF = ...

local WIDTH, HEIGHT = 600, 400

local function CreateCopyWindow()
    local f = CreateFrame("Frame", "ElrhacForeverCopyFrame", UIParent,
        BackdropTemplateMixin and "BackdropTemplate" or nil)
    f:SetSize(WIDTH, HEIGHT)
    f:SetPoint("CENTER")
    f:SetFrameStrata("DIALOG")
    f:SetToplevel(true)
    f:SetBackdrop({
        bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
        edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
        tile = true, tileSize = 32, edgeSize = 32,
        insets = { left = 11, right = 12, top = 12, bottom = 11 },
    })
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:Hide()

    -- Échap ferme la fenêtre
    table.insert(UISpecialFrames, "ElrhacForeverCopyFrame")

    f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.title:SetPoint("TOP", 0, -18)

    local hint = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    hint:SetPoint("BOTTOM", 0, 18)
    hint:SetText("Texte déjà sélectionné : Ctrl+C pour copier, Échap pour fermer.")

    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -6, -6)

    local scroll = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 20, -42)
    scroll:SetPoint("BOTTOMRIGHT", -38, 38)

    local edit = CreateFrame("EditBox", nil, scroll)
    edit:SetMultiLine(true)
    edit:SetAutoFocus(false)
    edit:SetFontObject(ChatFontNormal)
    edit:SetWidth(WIDTH - 60)
    edit:SetScript("OnEscapePressed", function() f:Hide() end)
    -- Lecture seule : toute frappe remet le texte d'origine
    edit:SetScript("OnTextChanged", function(self, userInput)
        if userInput then
            self:SetText(f.originalText or "")
            self:HighlightText()
        end
    end)
    scroll:SetScrollChild(edit)
    f.edit = edit

    return f
end

function EF:ShowCopyWindow(title, text)
    self.copyFrame = self.copyFrame or CreateCopyWindow()
    local f = self.copyFrame
    f.title:SetText(title or "Elrhac Forever")
    f.originalText = text or ""
    f.edit:SetText(f.originalText)
    f:Show()
    f.edit:SetFocus()
    f.edit:HighlightText()
    f.edit:SetCursorPosition(0)
    f.edit:HighlightText()
end
