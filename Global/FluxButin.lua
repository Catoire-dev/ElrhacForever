-- ElrhacForever - Global : affichage des objets ramassés (« loot feed »)
-- Inspiré du « Loot Feed » de NaowhForever (NaowhForever_QoL/Loot/LootFeed.lua) :
-- une ligne par objet ramassé (icône, nom coloré selon la qualité, quantité,
-- nombre possédé sur l'icône, valeur marchande à droite) et une ligne pour
-- l'argent. Une ligne déjà affichée pour le même objet est cumulée. Chaque
-- ligne disparaît en fondu après quelques secondes ; la plus récente est en bas,
-- les anciennes montent.
-- Sources : messages du chat CHAT_MSG_LOOT (objets reçus par SOI, motifs
-- LOOT_ITEM_SELF*/LOOT_ITEM_PUSHED_SELF*) et CHAT_MSG_MONEY.
-- Réglages : EF.db.global.butin (flux, fluxArgent, fluxCamelote, fluxDuree,
-- fluxMax). Position : mode déplacement commun (Deplacement.lua, clé "fluxButin").

local _, EF = ...

local FB = {}
EF.FluxButin = FB

local WIDTH, HEIGHT = 340, 36
local ICON_INSET = 1
local NAME_GAP, VALUE_INSET = 10, 8
local APPEAR_TIME, FADE_TIME = 0.15, 0.4
local COIN_ICON = "Interface\\Icons\\INV_Misc_Coin_02"
-- Position par défaut (centre de la zone des lignes) : celle de NaowhForever
local DEFAULT_POS = { point = "CENTER", relPoint = "CENTER", x = -508, y = 410 }

local function Settings()
    return EF.db and EF.db.global.butin
end

local function On()
    local s = Settings()
    return s and s.flux
end

------------------------------------------------------------------------
-- Lecture des messages du chat
------------------------------------------------------------------------

-- Format du jeu (« Vous recevez le butin : %s x%d. ») -> motif Lua
local function ToPattern(fmt)
    local p = fmt:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1")
    p = p:gsub("%%%%s", "(.+)"):gsub("%%%%d", "(%%d+)")
    return "^" .. p .. "$"
end

local LOOT_PATTERNS = {}
for _, fmt in ipairs({ LOOT_ITEM_SELF_MULTIPLE, LOOT_ITEM_SELF,
                       LOOT_ITEM_PUSHED_SELF_MULTIPLE, LOOT_ITEM_PUSHED_SELF }) do
    if fmt then table.insert(LOOT_PATTERNS, ToPattern(fmt)) end
end

local GOLD = (GOLD_AMOUNT or "%d Gold"):gsub("%%d", "(%%d+)")
local SILVER = (SILVER_AMOUNT or "%d Silver"):gsub("%%d", "(%%d+)")
local COPPER = (COPPER_AMOUNT or "%d Copper"):gsub("%%d", "(%%d+)")

------------------------------------------------------------------------
-- Cadre et lignes
------------------------------------------------------------------------

local feed
local rows, pool = {}, {}
local coinRow

-- Le cadre couvre toute la zone des lignes (la plus récente en bas)
local function SizeFeed()
    local s = Settings()
    local max = (s and s.fluxMax) or 6
    feed:SetSize(WIDTH, max * (HEIGHT - 1) + 1)
end

-- La plus récente en bas, les autres au-dessus (bordures superposées d'1 px)
local function Layout()
    for i, row in ipairs(rows) do
        row:ClearAllPoints()
        row:SetPoint("BOTTOM", feed, "BOTTOM", 0, (i - 1) * (HEIGHT - 1))
    end
end

local function Release(row)
    row.anim:Stop()
    row:Hide()
    row.link, row.count, row.worth, row.copper = nil, nil, nil, nil
    if row == coinRow then coinRow = nil end
    for i = #rows, 1, -1 do
        if rows[i] == row then table.remove(rows, i) end
    end
    table.insert(pool, row)
    Layout()
end

local function NewRow()
    local row = CreateFrame("Frame", nil, feed, "BackdropTemplate")
    row:SetSize(WIDTH, HEIGHT)
    row:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
    row:SetBackdropColor(0.05, 0.05, 0.06, 0.8)
    row:SetBackdropBorderColor(0, 0, 0, 1)

    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetPoint("LEFT", ICON_INSET, 0)
    row.icon:SetSize(HEIGHT - 2 * ICON_INSET, HEIGHT - 2 * ICON_INSET)
    row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    -- Nombre possédé (sacs + banque), en bas à gauche de l'icône
    row.bags = row:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    row.bags:SetPoint("BOTTOMLEFT", row.icon, "BOTTOMLEFT", 2, 2)

    row.value = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.value:SetPoint("RIGHT", -VALUE_INSET, 0)

    row.name = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    row.name:SetPoint("LEFT", row.icon, "RIGHT", NAME_GAP, 0)
    row.name:SetPoint("RIGHT", row.value, "LEFT", -8, 0)
    row.name:SetJustifyH("LEFT")
    row.name:SetWordWrap(false)

    -- Apparition puis, après le délai, fondu et libération
    row.anim = row:CreateAnimationGroup()
    row.appear = row.anim:CreateAnimation("Alpha")
    row.appear:SetToAlpha(1)
    row.appear:SetDuration(APPEAR_TIME)
    row.fade = row.anim:CreateAnimation("Alpha")
    row.fade:SetFromAlpha(1)
    row.fade:SetToAlpha(0)
    row.fade:SetDuration(FADE_TIME)
    row.fade:SetOrder(2)
    row.anim:SetScript("OnFinished", function() Release(row) end)

    -- Infobulle de l'objet au survol
    row:SetScript("OnEnter", function(self)
        if not self.link then return end
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetHyperlink(self.link)
        GameTooltip:Show()
    end)
    row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return row
end

local function Money(copper)
    if not copper or copper <= 0 then return "" end
    return EF.Prix and EF.Prix.FormatMoney(copper) or GetMoneyString(copper, true)
end

-- (Re)lance l'animation : fromAlpha = 0 pour une nouvelle ligne, 1 pour un cumul
local function Restart(row, fromAlpha)
    local s = Settings()
    row.appear:SetFromAlpha(fromAlpha)
    row.fade:SetStartDelay((s and s.fluxDuree) or 5)
    row.anim:Restart()
end

local function Fill(row, icon, name, value, bags)
    row.icon:SetTexture(icon)
    row.name:SetText(name)
    row.value:SetText(value or "")
    row.bags:SetText(bags or "")
end

local function Push(icon, name, value, bags, link)
    local row = table.remove(pool) or NewRow()
    Fill(row, icon, name, value, bags)
    row.link = link
    row:EnableMouse(link ~= nil)
    row:SetAlpha(1)
    row:Show()
    table.insert(rows, 1, row)
    local s = Settings()
    local max = (s and s.fluxMax) or 6
    while #rows > max do Release(rows[#rows]) end
    Restart(row, 0)
    Layout()
    return row
end

------------------------------------------------------------------------
-- Objets et argent
------------------------------------------------------------------------

local function Owned(link)
    local n = C_Item.GetItemCount(link, true) or 0
    return n > 0 and n or nil
end

local function ItemName(hex, name, count)
    return ("|c%s%s|r |cff20ff20x%d|r"):format(hex, name, count)
end

local function OnItem(link, count)
    local item = Item:CreateFromItemLink(link)
    if item:IsItemEmpty() then return end
    item:ContinueOnItemLoad(function()
        local s = Settings()
        local _, _, quality, _, _, _, _, _, _, texture, sellPrice = C_Item.GetItemInfo(link)
        if not quality then return end
        if quality == Enum.ItemQuality.Poor and not s.fluxCamelote then return end
        local hex = select(4, C_Item.GetItemQualityColor(quality)) or "ffffffff"
        local worth = (sellPrice or 0) * count

        -- Même objet déjà affiché : cumuler
        for _, row in ipairs(rows) do
            if row.link == link then
                row.count, row.worth = row.count + count, row.worth + worth
                Fill(row, texture, ItemName(hex, item:GetItemName(), row.count), Money(row.worth), Owned(link))
                Restart(row, 1)
                return
            end
        end
        local row = Push(texture, ItemName(hex, item:GetItemName(), count), Money(worth), Owned(link), link)
        row.count, row.worth = count, worth
    end)
end

local function OnMoney(copper)
    if not Settings().fluxArgent then return end
    if coinRow then
        coinRow.copper = coinRow.copper + copper
        coinRow.value:SetText(Money(coinRow.copper))
        Restart(coinRow, 1)
        return
    end
    coinRow = Push(COIN_ICON, "|cffffd100Argent|r", Money(copper))
    coinRow.copper = copper
end

local function LootMessage(text)
    for _, pattern in ipairs(LOOT_PATTERNS) do
        local link, count = text:match(pattern)
        if link then
            OnItem(link, tonumber(count) or 1)
            return
        end
    end
end

local function MoneyMessage(text)
    local copper = (tonumber(text:match(GOLD)) or 0) * 10000
        + (tonumber(text:match(SILVER)) or 0) * 100
        + (tonumber(text:match(COPPER)) or 0)
    if copper > 0 then OnMoney(copper) end
end

local function RefreshBags()
    for _, row in ipairs(rows) do
        if row.link then row.bags:SetText(Owned(row.link) or "") end
    end
end

------------------------------------------------------------------------
-- Cadre et mode déplacement
------------------------------------------------------------------------

-- Exemples affichés en mode déplacement, pour voir la place prise
local function ShowSamples()
    if not On() then return end
    Push(COIN_ICON, "|cffffd100Argent|r", Money(31250))
    Push("Interface\\Icons\\INV_Pants_04", ItemName("ff1eff00", "Pantalon de compagnon", 1), Money(94), 1)
end

local function CreateFeed()
    feed = CreateFrame("Frame", nil, UIParent)
    feed:SetFrameStrata("MEDIUM")
    feed:SetClampedToScreen(true)
    SizeFeed()
    EF.Deplacement:Register("fluxButin", feed, {
        label = "Objets ramassés",
        default = DEFAULT_POS,
        onEnter = ShowSamples,
        isActive = On,
    })
end

------------------------------------------------------------------------
-- Événements
------------------------------------------------------------------------

local frame = CreateFrame("Frame")
EF:SafeRegisterEvents(frame, { "CHAT_MSG_LOOT", "CHAT_MSG_MONEY", "BAG_UPDATE_DELAYED", "PLAYER_LOGIN" })
frame:SetScript("OnEvent", function(_, event, text)
    if event == "PLAYER_LOGIN" then
        if not feed then CreateFeed() end
        return
    end
    if not (On() and feed) then return end
    if event == "BAG_UPDATE_DELAYED" then
        RefreshBags()
        return
    end
    if type(text) ~= "string" or (issecretvalue and issecretvalue(text)) then return end
    local ok, err = pcall(event == "CHAT_MSG_LOOT" and LootMessage or MoneyMessage, text)
    if not ok then EF:Print("|cffff4040Erreur (butin ramassé) :|r " .. tostring(err)) end
end)

-- Désactivation : vider l'affichage
function FB:Apply()
    if not feed then return end
    if not On() then
        for i = #rows, 1, -1 do Release(rows[i]) end
    end
end
