-- ElrhacForever - Global : automatisations à l'ouverture d'un marchand
--   * vente automatique des objets camelote (qualité médiocre, grise) ;
--   * vente des objets marqués « à vendre au prochain marchand » (un exemplaire / une pile)
--     (raccourci réglable sur l'objet des sacs survolé, Alt + clic gauche par défaut) ;
--   * réparation automatique de l'équipement si le marchand le permet.
-- Réglages : EF.db.global.marchand

local ADDON_NAME, EF = ...

local M = {}
EF.Marchand = M

local GetItemInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
local POOR = (Enum and Enum.ItemQuality and Enum.ItemQuality.Poor) or 0
local NUM_BAGS = 4          -- sac à dos (0) + 4 sacs
local SELL_INTERVAL = 0.2   -- secondes entre deux ventes (le serveur refuse les ventes trop rapides)

local function Settings()
    return EF.db and EF.db.global.marchand
end

local function Money(copper)
    if EF.Prix and EF.Prix.FormatMoney then return EF.Prix.FormatMoney(copper) end
    return copper .. "c"
end

local function CharKey()
    return (UnitName("player") or "?") .. "-" .. (GetRealmName() or "?")
end

local function ItemLink(itemID)
    local _, link = GetItemInfo(itemID)
    return link or ("objet #" .. itemID)
end

---------------------------------------------------------------------------
-- Objets marqués « à vendre » : par personnage, par EXEMPLAIRE (objet ou pile)
-- Clé = GUID de l'objet (C_Item.GetItemGUID) : il suit l'objet quand on le
-- déplace ou qu'on trie les sacs ; les autres exemplaires du même objet ne
-- sont pas concernés. Repli sans GUID : "sac:emplacement".
---------------------------------------------------------------------------

-- Clé d'un emplacement de sac (ou nil s'il est vide)
local function SlotKey(bag, slot)
    if not bag or not slot or slot == 0 then return nil end
    if not C_Container.GetContainerItemID(bag, slot) then return nil end
    if ItemLocation and C_Item and C_Item.GetItemGUID then
        local loc = ItemLocation:CreateFromBagAndSlot(bag, slot)
        local ok, guid = pcall(C_Item.GetItemGUID, loc)
        if ok and guid then return guid end
    end
    return bag .. ":" .. slot
end
M.SlotKey = SlotKey

-- Table des marques du personnage : [clé] = itemID (créée si create)
function M:Marks(create)
    local s = Settings()
    if not s then return nil end
    local char = CharKey()
    local marks = s.aVendre[char]
    if marks then
        -- Ancien format (clé = itemID, tous les exemplaires) : abandonné
        for k in pairs(marks) do
            if type(k) ~= "string" then marks[k] = nil end
        end
    end
    if create and not marks then
        marks = {}
        s.aVendre[char] = marks
    end
    return marks
end

function M:IsMarkedSlot(bag, slot)
    local marks = self:Marks()
    local key = marks and SlotKey(bag, slot)
    return (key and marks[key]) and true or false
end

function M:CountMarks()
    local n = 0
    for _ in pairs(self:Marks() or {}) do n = n + 1 end
    return n
end

function M:ClearMarks()
    local s = Settings()
    if s then s.aVendre[CharKey()] = nil end
    self:OnMarksChanged()
end

-- Après tout changement de marque : options + repère sur les icônes des sacs
function M:OnMarksChanged()
    if EF.RefreshGlobalOptions then EF:RefreshGlobalOptions() end
    self:RequestBagRefresh()
end

function M:ToggleMarkSlot(bag, slot)
    local key = SlotKey(bag, slot)
    local marks = key and self:Marks(true)
    if not marks then return end
    local itemID = C_Container.GetContainerItemID(bag, slot)
    local link = C_Container.GetContainerItemLink(bag, slot) or ItemLink(itemID)
    if marks[key] then
        marks[key] = nil
        if not next(marks) then self:ClearMarks() end
        EF:Print(link .. " : |cffffd100n'est plus à vendre.|r")
    else
        local info = C_Container.GetContainerItemInfo(bag, slot)
        local sellPrice = select(11, GetItemInfo(itemID))
        if (info and info.hasNoValue) or sellPrice == 0 then
            EF:Print(link .. " : |cffff4040ne peut pas être vendu à un marchand.|r")
            return
        end
        marks[key] = itemID
        EF:Print(link .. " : |cff40ff40sera vendu au prochain marchand.|r")
    end
    self:OnMarksChanged()
end

---------------------------------------------------------------------------
-- Raccourci de marquage
-- Même format que les raccourcis du jeu / d'AceGUI : "ALT-CTRL-SHIFT-<touche>",
-- "" = aucun. Touche du clavier ou bouton de souris (BUTTON1 = clic gauche,
-- BUTTON2 = clic droit, BUTTON3..5). Il s'applique à l'objet des sacs SOUS LA
-- SOURIS ; l'action normale de la touche ou du clic a lieu aussi.
---------------------------------------------------------------------------

M.DEFAULT_BIND = "ALT-BUTTON1"

local MOUSE_KEYS = {
    LeftButton = "BUTTON1", RightButton = "BUTTON2", MiddleButton = "BUTTON3",
    Button4 = "BUTTON4", Button5 = "BUTTON5",
}
M.MOUSE_KEYS = MOUSE_KEYS

-- Touches qui ne sont jamais un raccourci à elles seules
local MODIFIER_KEYS = {
    LSHIFT = true, LCTRL = true, LALT = true, RSHIFT = true, RCTRL = true, RALT = true,
    UNKNOWN = true,
}
M.MODIFIER_KEYS = MODIFIER_KEYS

-- Ajoute les modificateurs enfoncés (même ordre qu'AceGUI : ALT-CTRL-SHIFT-)
function M.WithModifiers(key)
    if IsShiftKeyDown() then key = "SHIFT-" .. key end
    if IsControlKeyDown() then key = "CTRL-" .. key end
    if IsAltKeyDown() then key = "ALT-" .. key end
    return key
end

function M:GetBind()
    local s = Settings()
    if not s then return "" end
    -- Ancien format (table { button, alt, ctrl, shift }) : retour au défaut
    if type(s.raccourci) ~= "string" then s.raccourci = M.DEFAULT_BIND end
    return s.raccourci
end

-- Sac et emplacement d'un bouton d'objet (Bagnon : GetBag ; Blizzard : GetBagID)
local function ButtonBagSlot(button)
    if not button or not button.GetID then return nil end
    local bag
    for _, method in ipairs({ "GetBag", "GetBagID" }) do
        if not bag and type(button[method]) == "function" then
            local ok, b = pcall(button[method], button)
            if ok and type(b) == "number" then bag = b end
        end
    end
    local slot = button:GetID()
    if not bag or not slot or slot == 0 then return nil end
    return bag, slot
end

-- Emplacement d'un objet des sacs d'après sa clé (GUID)
local function FindSlotByKey(key)
    for bag = 0, NUM_BAGS do
        for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
            if SlotKey(bag, slot) == key then return bag, slot end
        end
    end
    return nil
end

-- Objet des sacs sous la souris : sac, emplacement (ou nil)
local function HoveredBagSlot()
    local focus
    if GetMouseFoci then
        focus = GetMouseFoci()[1]
    elseif GetMouseFocus then
        focus = GetMouseFocus()
    end
    if not focus then return nil end
    -- Boutons des sacs Blizzard et Bagnon
    local bag, slot = ButtonBagSlot(focus)
    if bag and C_Container.GetContainerItemID(bag, slot) then return bag, slot end
    -- Repli (autres addons de sacs) : objet de l'infobulle de ce cadre, retrouvé par son GUID
    if GameTooltip:IsShown() and GameTooltip:GetOwner() == focus and GameTooltip.GetTooltipData then
        local data = GameTooltip:GetTooltipData()
        if data and data.guid then return FindSlotByKey(data.guid) end
    end
    return nil
end

local function OnBindPressed(key)
    if M.capturing then return end   -- choix du raccourci en cours dans les options
    local bind = M:GetBind()
    if bind == "" or M.WithModifiers(key) ~= bind then return end
    local bag, slot = HoveredBagSlot()
    if bag then M:ToggleMarkSlot(bag, slot) end
end

-- Clics : événement global, n'empêche pas l'action normale du clic
local mouseFrame = CreateFrame("Frame")
EF:SafeRegisterEvents(mouseFrame, { "GLOBAL_MOUSE_DOWN" })
mouseFrame:SetScript("OnEvent", function(_, _, button)
    local key = MOUSE_KEYS[button]
    if key then OnBindPressed(key) end
end)

-- Clavier : la touche est transmise au jeu (propagation réglée une fois,
-- hors combat, au chargement)
local keyFrame = CreateFrame("Frame", nil, UIParent)
keyFrame:EnableKeyboard(true)
keyFrame:SetPropagateKeyboardInput(true)
keyFrame:SetScript("OnKeyDown", function(_, key)
    if not MODIFIER_KEYS[key] then OnBindPressed(key) end
end)

-- Ligne dans l'infobulle des exemplaires marqués (GUID de l'infobulle, sinon
-- emplacement du bouton qui l'affiche)
local function AddTooltipLine(tooltip, data)
    local marks = M:Marks()
    if not marks or not next(marks) then return end
    local key = data and data.guid
    if not key and tooltip.GetOwner then
        local bag, slot = ButtonBagSlot(tooltip:GetOwner())
        key = bag and SlotKey(bag, slot)
    end
    if key and marks[key] then
        tooltip:AddLine("Vente au prochain marchand", 1, 0.82, 0)
    end
end

if TooltipDataProcessor and Enum.TooltipDataType then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, AddTooltipLine)
else
    GameTooltip:HookScript("OnTooltipSetItem", AddTooltipLine)
end

---------------------------------------------------------------------------
-- Repère visuel sur les icônes des sacs (sacs Blizzard et Bagnon)
-- Voile rouge sur l'icône + pièce d'or dans le coin haut-gauche. Les boutons
-- des sacs sont réutilisés : chaque mise à jour affiche OU cache le repère.
---------------------------------------------------------------------------

local MARK_TINT = { 0.9, 0.1, 0.1, 0.40 }
local MARK_COIN = "Interface\\MoneyFrame\\UI-GoldIcon"

local function SetButtonMark(button, marked)
    if not marked then
        if button.efSellTint then
            button.efSellTint:Hide()
            button.efSellCoin:Hide()
        end
        return
    end
    if not button.efSellTint then
        local icon = button.icon or button.Icon or button
        local tint = button:CreateTexture(nil, "OVERLAY", nil, 6)
        tint:SetAllPoints(icon)
        tint:SetColorTexture(unpack(MARK_TINT))
        button.efSellTint = tint
        local coin = button:CreateTexture(nil, "OVERLAY", nil, 7)
        coin:SetTexture(MARK_COIN)
        coin:SetSize(14, 14)
        coin:SetPoint("TOPLEFT", icon, "TOPLEFT", 1, -1)
        button.efSellCoin = coin
    end
    button.efSellTint:Show()
    button.efSellCoin:Show()
end

-- Cadres de sacs Blizzard (sacs séparés + sac combiné)
local function EachContainerFrame(fn)
    for i = 1, 13 do
        local f = _G["ContainerFrame" .. i]
        if f then fn(f) end
    end
    if _G.ContainerFrameCombinedBags then fn(_G.ContainerFrameCombinedBags) end
end

-- Boutons d'objet d'un cadre de sac
local function EachItemButton(frame, fn)
    if frame.EnumerateValidItems then
        for _, button in frame:EnumerateValidItems() do fn(button) end
    elseif frame.Items then
        for _, button in ipairs(frame.Items) do fn(button) end
    else
        local name = frame:GetName()
        for j = 1, 40 do
            local button = name and _G[name .. "Item" .. j]
            if not button then break end
            fn(button)
        end
    end
end

---------------------------------------------------------------------------
-- Bagnon (BagBrother) : ses boutons d'objet (_G.Bagnon.Item, classes à
-- métatable) passent tous par Item:UpdateBorder (Update, UpdateLocked,
-- UpdateSearch) : on s'y accroche (emplacement via button:GetBag() / GetID()).
-- Boutons vus mémorisés (table faible) pour les rafraîchir quand une marque change.
---------------------------------------------------------------------------

local bagnonButtons = setmetatable({}, { __mode = "k" })

local function UpdateBagnonButton(button)
    bagnonButtons[button] = true
    local cached = button.IsCached and button:IsCached()   -- sacs d'un autre perso / hors ligne
    local bag, slot
    if not cached then bag, slot = ButtonBagSlot(button) end
    SetButtonMark(button, bag and M:IsMarkedSlot(bag, slot) or false)
end

local function HookBagnon()
    local bagnon = _G.Bagnon
    if M.bagnonHooked or type(bagnon) ~= "table" or type(bagnon.Item) ~= "table"
        or not bagnon.Item.UpdateBorder then
        return
    end
    M.bagnonHooked = true
    hooksecurefunc(bagnon.Item, "UpdateBorder", UpdateBagnonButton)
end
M.HookBagnon = HookBagnon

function M:RefreshBagMarks()
    for button in pairs(bagnonButtons) do UpdateBagnonButton(button) end
    EachContainerFrame(function(frame)
        if not frame:IsShown() then return end
        EachItemButton(frame, function(button)
            local bag, slot = ButtonBagSlot(button)
            SetButtonMark(button, bag and M:IsMarkedSlot(bag, slot) or false)
        end)
    end)
end

-- Regroupe les demandes d'une même image (plusieurs sacs, plusieurs événements)
function M:RequestBagRefresh()
    if self.bagRefreshPending then return end
    self.bagRefreshPending = true
    C_Timer.After(0, function()
        M.bagRefreshPending = false
        M:RefreshBagMarks()
    end)
end

-- Après chaque mise à jour Blizzard des sacs (ouverture, déplacement d'objet…)
EachContainerFrame(function(frame)
    if frame.UpdateItems then
        hooksecurefunc(frame, "UpdateItems", function() M:RequestBagRefresh() end)
    end
    frame:HookScript("OnShow", function() M:RequestBagRefresh() end)
end)
if ContainerFrame_Update then
    hooksecurefunc("ContainerFrame_Update", function() M:RequestBagRefresh() end)
end

-- Bagnon chargé avant nous (ordre alphabétique) ou plus tard
HookBagnon()

local bagEvents = CreateFrame("Frame")
EF:SafeRegisterEvents(bagEvents, { "BAG_UPDATE_DELAYED", "PLAYER_LOGIN", "ADDON_LOADED" })
bagEvents:SetScript("OnEvent", function(_, event)
    if event == "ADDON_LOADED" or event == "PLAYER_LOGIN" then HookBagnon() end
    if event ~= "ADDON_LOADED" then M:RequestBagRefresh() end
end)

---------------------------------------------------------------------------
-- Vente : camelote + objets marqués
---------------------------------------------------------------------------

-- Emplacements à vendre : { {bag, slot, valeur, clé si marqué}, ... }
local function FindToSell(junk)
    local list = {}
    local marks = M:Marks() or {}
    for bag = 0, NUM_BAGS do
        for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and not info.hasNoValue and not info.isLocked then
                local key = SlotKey(bag, slot)
                local marked = (key and marks[key]) and key or false
                if marked or (junk and info.quality == POOR) then
                    local sellPrice = select(11, GetItemInfo(info.itemID)) or 0
                    if sellPrice > 0 then
                        table.insert(list, { bag, slot, sellPrice * (info.stackCount or 1), marked })
                    end
                end
            end
        end
    end
    return list
end

M.merchantOpen = false

-- Vend les objets marqués, plus la camelote si junk
function M:Sell(junk)
    local items = FindToSell(junk)
    if #items == 0 then return end

    local total, count, nMarked = 0, #items, 0
    for _, it in ipairs(items) do
        total = total + it[3]
        if it[4] then nMarked = nMarked + 1 end
    end

    -- Vente une par une, espacée : tout envoyer d'un coup fait échouer une partie
    -- des ventes. Arrêt si le marchand est fermé entre-temps.
    local i = 0
    local function SellNext()
        if not M.merchantOpen then return end
        i = i + 1
        local it = items[i]
        if it then
            C_Container.UseContainerItem(it[1], it[2])
            C_Timer.After(SELL_INTERVAL, SellNext)
            return
        end

        local detail = nMarked > 0 and (" dont %d marqué%s"):format(nMarked, nMarked > 1 and "s" or "") or ""
        EF:Print(("Vendu : %d objet%s%s, %s"):format(count, count > 1 and "s" or "", detail, Money(total)))
        -- Marques « au prochain marchand » : retirées une fois l'exemplaire vendu
        -- (gardées s'il est encore dans les sacs, ex. vente refusée)
        local marks = M:Marks()
        if marks then
            for _, sold in ipairs(items) do
                if sold[4] and not FindSlotByKey(sold[4]) then marks[sold[4]] = nil end
            end
            if not next(marks) then M:ClearMarks() end
            M:OnMarksChanged()
        end
        -- L'argent de la vente peut permettre une réparation refusée faute de fonds
        if M.repairPending then M:Repair() end
    end
    SellNext()
end

---------------------------------------------------------------------------
-- Réparation
---------------------------------------------------------------------------

function M:Repair()
    M.repairPending = false
    local s = Settings()
    if not (s and s.reparer) or not CanMerchantRepair or not CanMerchantRepair() then return end

    local cost, canRepair = GetRepairAllCost()
    if not canRepair or not cost or cost <= 0 then return end

    if GetMoney() >= cost then
        RepairAllItems()
        EF:Print("Équipement réparé : " .. Money(cost))
    else
        M.repairPending = true   -- nouvelle tentative après la vente
        EF:Print(("|cffff4040Pas assez d'argent pour réparer|r (%s)."):format(Money(cost)))
    end
end

---------------------------------------------------------------------------
-- Événements
---------------------------------------------------------------------------

local frame = CreateFrame("Frame")
EF:SafeRegisterEvents(frame, { "MERCHANT_SHOW", "MERCHANT_CLOSED" })
frame:SetScript("OnEvent", function(_, event)
    if event == "MERCHANT_CLOSED" then
        M.merchantOpen = false
        M.repairPending = false
        return
    end
    local s = Settings()
    if not s then return end
    M.merchantOpen = true
    -- Réparer d'abord avec l'argent disponible ; si ça ne suffit pas,
    -- nouvel essai une fois la vente terminée.
    M:Repair()
    M:Sell(s.vendreCamelote)
end)
