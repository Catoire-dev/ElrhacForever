-- ElrhacForever - Métiers : sources de prix des composants
-- Détermine le prix unitaire d'un objet selon cette priorité :
--   1. prix marchand saisi à la main            (EF.db.metiers.vendorManual)
--   2. prix marchand appris en ouvrant un PNJ   (EF.db.metiers.vendorLearned)
--   3. prix marchand appris par Auctionator     (AUCTIONATOR_VENDOR_PRICE_CACHE)
--   4. prix HDV d'Auctionator, sauf pour les objets marchands (Prix.VENDOR_ITEMS ou
--      source forcée "vendor") : sans prix appris, ils sont signalés "prix non appris"
-- L'utilisateur peut forcer la source d'un objet (EF.db.metiers.sourceForced) :
--   "vendor" = toujours traité comme objet marchand, "ah" = toujours prix HDV.

local ADDON_NAME, EF = ...

local Prix = {}
EF.Prix = Prix

-- Part touchée sur une vente à l'HDV (commission de 5 %)
Prix.AH_CUT = 0.95

local GetItemInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo

-- Composants vendus par les marchands (fournitures d'artisanat, etc.).
-- Aucun prix ici : sert seulement à savoir qu'un objet s'achète chez un PNJ,
-- pour ne pas prendre son prix HDV tant que le prix marchand n'est pas appris.
Prix.VENDOR_ITEMS = {
    -- Fils
    [2320] = true,  -- Fil grossier
    [2321] = true,  -- Fil fin
    [4291] = true,  -- Fil de soie
    [8343] = true,  -- Fil de soie épais
    [14341] = true, -- Fil runique
    -- Teintures
    [2324] = true,  -- Javelisant
    [2325] = true,  -- Teinture noire
    [2604] = true,  -- Teinture rouge
    [2605] = true,  -- Teinture verte
    [4340] = true,  -- Teinture grise
    [4341] = true,  -- Teinture jaune
    [4342] = true,  -- Teinture violette
    [6260] = true,  -- Teinture bleue
    [10290] = true, -- Teinture rose
    -- Travail du cuir
    [4289] = true,  -- Sel
    -- Alchimie
    [3371] = true,  -- Fiole vide
    [3372] = true,  -- Fiole plombée
    [8925] = true,  -- Fiole de cristal
    [18256] = true, -- Fiole imprégnée
    -- Forge
    [2880] = true,  -- Fondant faible
    [3466] = true,  -- Fondant puissant
    -- Cuisine
    [159] = true,   -- Eau de source rafraîchissante
    [1179] = true,  -- Lait glacé
    [2678] = true,  -- Epices douces
    [2692] = true,  -- Epices fortes
    [3713] = true,  -- Epices apaisantes
    -- Ingénierie
    [4399] = true,  -- Crosse en bois
    [4400] = true,  -- Crosse lourde
    [10647] = true, -- Encre d'ingénieur
    [10648] = true, -- Parchemin vierge
    -- Enchantement
    [4470] = true,  -- Bois simple
    [6217] = true,  -- Bâtonnet en cuivre
    [11291] = true, -- Bois étoilé
}

local function DB()
    return EF.db.metiers
end

function Prix.ItemIDFromLink(link)
    if not link then return nil end
    return tonumber(link:match("item:(%d+)"))
end

-- Appelle une fonction de l'API d'Auctionator si elle existe (sans planter sinon)
local function AuctionatorCall(funcName, ...)
    local api = Auctionator and Auctionator.API and Auctionator.API.v1
    local fn = api and api[funcName]
    if not fn then return nil end
    local ok, result = pcall(fn, ADDON_NAME, ...)
    if ok then return result end
end

function Prix.HasAuctionator()
    return Auctionator ~= nil and Auctionator.API ~= nil
end

-- Prix HDV (par unité) connu d'Auctionator
function Prix.GetAHPrice(itemID)
    local p = AuctionatorCall("GetAuctionPriceByItemID", itemID)
    if p and p > 0 then return p end
end

-- Âge (en jours) du prix HDV d'Auctionator
function Prix.GetAHAge(itemID)
    return AuctionatorCall("GetAuctionAgeByItemID", itemID)
end

-- Prix de revente de l'objet à un marchand
function Prix.GetSellPrice(itemID)
    local sell = select(11, GetItemInfo(itemID))
    if sell and sell > 0 then return sell end
end

-- Prix marchand exact (manuel ou appris). Renvoie prix, source.
function Prix.GetVendorPrice(itemID)
    local db = DB()
    if db.vendorManual[itemID] then
        return db.vendorManual[itemID], "manuel"
    end
    if db.vendorLearned[itemID] then
        return db.vendorLearned[itemID], "marchand"
    end
    local p = AuctionatorCall("GetVendorPriceByItemID", itemID)
    if p and p > 0 then
        return p, "marchand"
    end
end

-- Cache des prix marchands d'Auctionator (SavedVariable de cet addon).
-- La clé "__dbversion" est sa version de format, pas un prix.
local function AuctionatorVendorCache()
    local cache = AUCTIONATOR_VENDOR_PRICE_CACHE
    return type(cache) == "table" and cache or nil
end

-- Nombre de prix marchands connus d'Auctionator (nil si Auctionator absent)
function Prix.CountAuctionatorVendorPrices()
    local cache = AuctionatorVendorCache()
    if not cache then return nil end
    local n = 0
    for key in pairs(cache) do
        if key ~= "__dbversion" then n = n + 1 end
    end
    return n
end

-- Efface les prix marchands appris par Auctionator (en gardant sa version de format)
function Prix.WipeAuctionatorVendorPrices()
    local cache = AuctionatorVendorCache()
    if not cache then return end
    local version = cache["__dbversion"]
    wipe(cache)
    cache["__dbversion"] = version
    Prix.Changed()
end

-- Source forcée par l'utilisateur : nil (auto), "vendor" ou "ah"
function Prix.GetForcedSource(itemID)
    return DB().sourceForced[itemID]
end

-- Fait tourner la source forcée : auto -> marchand -> HDV -> auto
function Prix.CycleForcedSource(itemID)
    local forced = DB().sourceForced
    if forced[itemID] == nil then
        forced[itemID] = "vendor"
    elseif forced[itemID] == "vendor" then
        forced[itemID] = "ah"
    else
        forced[itemID] = nil
    end
    Prix.Changed()
end

-- Prix unitaire d'un composant.
-- Renvoie : prix (ou nil), source ("manuel" | "marchand" | "hdv").
-- Un objet marchand dont le prix n'a pas encore été appris renvoie nil, "marchand" :
-- on n'utilise pas le prix HDV à la place (il fausserait le calcul).
function Prix.GetReagentUnitPrice(itemID)
    local forced = DB().sourceForced[itemID]

    if forced ~= "ah" then
        local price, source = Prix.GetVendorPrice(itemID)
        if price then
            return price, source
        end
        if forced == "vendor" or Prix.VENDOR_ITEMS[itemID] then
            return nil, "marchand"
        end
    end

    return Prix.GetAHPrice(itemID), "hdv"
end

-- Enregistre (ou efface si copper == nil) un prix marchand manuel
function Prix.SetManualPrice(itemID, copper)
    local db = DB()
    db.vendorManual[itemID] = copper
    if copper and db.sourceForced[itemID] == "ah" then
        db.sourceForced[itemID] = nil
    end
    Prix.Changed()
end

-- Oublie tous les réglages propres à un objet (prix manuel + source forcée)
function Prix.ResetItem(itemID)
    local db = DB()
    db.vendorManual[itemID] = nil
    db.sourceForced[itemID] = nil
    Prix.Changed()
end

-- Prévient les affichages qu'un prix a changé
function Prix.Changed()
    if EF.CoutCraft then EF.CoutCraft:RequestUpdate() end
    if EF.RefreshMetiersOptions then EF:RefreshMetiersOptions() end
end

------------------------------------------------------------------------
-- Argent : formatage et saisie
------------------------------------------------------------------------

-- Texte avec icônes de pièces (accepte les montants négatifs)
function Prix.FormatMoney(copper)
    copper = math.floor(copper + 0.5)
    if copper < 0 then
        return "-" .. GetMoneyString(-copper, true)
    end
    return GetMoneyString(copper, true)
end

-- Texte simple, ressaisissable : "1g20s5c"
function Prix.FormatPlain(copper)
    copper = math.floor(copper + 0.5)
    local g = math.floor(copper / 10000)
    local s = math.floor(copper / 100) % 100
    local c = copper % 100
    local out = ""
    if g > 0 then out = out .. g .. "g" end
    if s > 0 then out = out .. s .. "s" end
    if c > 0 or out == "" then out = out .. c .. "c" end
    return out
end

-- Lit un montant saisi : "1g20s", "35s", "50c", "1po 20pa", "50" (= cuivre).
-- Renvoie le montant en cuivre, nil si le texte est vide, false s'il est invalide.
function Prix.ParseMoney(text)
    text = (text or ""):lower():gsub("%s+", "")
    if text == "" then return nil end

    local total, matched = 0, ""
    for num, unit in text:gmatch("(%d+)(%a*)") do
        local n = tonumber(num)
        if unit == "g" or unit == "po" or unit == "o" then
            total = total + n * 10000
        elseif unit == "s" or unit == "pa" or unit == "a" then
            total = total + n * 100
        elseif unit == "c" or unit == "pc" or unit == "" then
            total = total + n
        else
            return false
        end
        matched = matched .. num .. unit
    end
    if matched ~= text then return false end
    return total
end

------------------------------------------------------------------------
-- Apprentissage des prix chez les marchands
------------------------------------------------------------------------

local GetMerchantItemInfoCompat = GetMerchantItemInfo or function(index)
    local info = C_MerchantFrame.GetItemInfo(index)
    if info then
        return info.name, info.texture, info.price, info.stackCount, info.numAvailable,
            info.isPurchasable, info.isUsable, info.hasExtendedCost
    end
end

function Prix.LearnMerchantPrices()
    local learned = DB().vendorLearned
    local changed = false

    for i = 1, GetMerchantNumItems() do
        local itemID = (GetMerchantItemID and GetMerchantItemID(i))
            or Prix.ItemIDFromLink(GetMerchantItemLink(i))
        if itemID then
            local _, _, price, quantity, numAvailable, _, _, extendedCost = GetMerchantItemInfoCompat(i)
            -- On ne retient que les objets en stock illimité, payés en or
            if price and price > 0 and numAvailable == -1 and not extendedCost then
                local unit = price / math.max(quantity or 1, 1)
                if learned[itemID] ~= unit then
                    learned[itemID] = unit
                    changed = true
                end
            end
        end
    end

    if changed then Prix.Changed() end
end

local merchantFrame = CreateFrame("Frame")
EF:SafeRegisterEvents(merchantFrame, { "MERCHANT_SHOW", "MERCHANT_UPDATE" })
merchantFrame:SetScript("OnEvent", function()
    if EF.db then Prix.LearnMerchantPrices() end
end)
