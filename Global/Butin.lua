-- ElrhacForever - Global : butin rapide (« fast loot »)
-- Quand le butin automatique est actif (option du jeu, inversée par la touche
-- de butin auto, Maj par défaut), tous les emplacements du butin sont ramassés
-- d'un coup dès LOOT_READY, au lieu d'attendre que le jeu les prenne un par un.
-- Même principe que Leatrix Plus / FasterLoot.
-- Réglages : EF.db.global.butin (rapide)

local _, EF = ...

local B = {}
EF.Butin = B

-- LOOT_READY peut arriver plusieurs fois pour le même butin : pas de nouveau
-- passage avant ce délai (s)
local DELAY = 0.3
local last = 0

local function Settings()
    return EF.db and EF.db.global.butin
end

-- Le jeu ferait-il le butin automatique ? (option du jeu XOR touche enfoncée)
local function AutoLootActive()
    local cvar = GetCVarBool and GetCVarBool("autoLootDefault")
    local toggle = IsModifiedClick and IsModifiedClick("AUTOLOOTTOGGLE")
    return (cvar and true or false) ~= (toggle and true or false)
end

function B:LootAll()
    local now = GetTime()
    if now - last < DELAY then return end
    last = now
    -- De la fin vers le début : ramasser un emplacement ne décale pas les autres
    for i = GetNumLootItems(), 1, -1 do
        local locked = select(6, GetLootSlotInfo(i))
        if not locked then LootSlot(i) end
    end
end

local frame = CreateFrame("Frame")
EF:SafeRegisterEvents(frame, { "LOOT_READY" })
frame:SetScript("OnEvent", function(_, _, autoLoot)
    local s = Settings()
    if not (s and s.rapide) then return end
    -- autoLoot (argument de LOOT_READY) si fourni, sinon on le calcule
    if autoLoot == nil then autoLoot = AutoLootActive() end
    if not autoLoot then return end
    local ok, err = pcall(B.LootAll, B)
    if not ok then EF:Print("|cffff4040Erreur (butin rapide) :|r " .. tostring(err)) end
end)
