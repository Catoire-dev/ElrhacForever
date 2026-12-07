-- ElrhacForever - Redimensionnement des fenêtres (mécanisme commun)
-- Les fenêtres Blizzard ont une mise en page fixe : chaque fenêtre est donc
-- traitée au cas par cas. Seules les fenêtres déclarées avec
-- EF.Fenetres:RegisterAdapter(nomFenêtre, adaptation) reçoivent une poignée
-- dans leur coin bas-droit :
--   - glisser : change la largeur et/ou la hauteur selon le mouvement de la
--     souris (jamais sous la taille Blizzard), puis l'adaptation étire le
--     contenu ;
--   - Maj + glisser (ou adaptation inactive) : zoom proportionnel ;
--   - clic droit : taille et zoom d'origine.
--
-- Adaptation :
--   Settings()            -> table de réglages de la fenêtre (dans EF.db) :
--                            enabled, size = { dw, dh } ou nil, scale ou nil
--   Layout(frame, dw, dh) étire le contenu (dw, dh >= 0 : agrandissement par
--                         rapport à la taille Blizzard ; 0, 0 = d'origine)
--   IsActive(frame)       facultatif : false = zoom seul pour l'instant
--   Setup(frame)          facultatif : appelé une fois (hooks de changement de
--                         mode -> appeler EF.Fenetres:Apply(frame))
--   MinDelta(frame)       facultatif : agrandissement minimal (dw, dh) imposé
--                         à la poignée du coin (ex. place prise par une autre
--                         poignée de l'adaptation)
--   OnReset()             facultatif : appelé par F:Reset (réglages propres à
--                         l'adaptation)
--   Describe(frame, describe, lines) facultatif : détails pour le diagnostic
--
-- Une adaptation peut avoir ses propres poignées : voir F:AnchorTopLeft,
-- F:GetDelta, F:SetDelta et F:SaveSize.
--
-- On mémorise un ÉCART à la taille Blizzard et non une taille absolue :
-- certaines fenêtres changent elles-mêmes de taille selon leur mode ; on suit
-- ces changements (hooks de SetWidth/SetHeight/SetSize) et on y ajoute l'écart.

local ADDON_NAME, EF = ...

local F = {}
EF.Fenetres = F

F.MIN_SCALE = 0.5
F.MAX_SCALE = 2.0

F.adapters = {}   -- [nom de fenêtre] = adaptation

function F:RegisterAdapter(name, adapter)
    self.adapters[name] = adapter
    if EF.db then self:Attach(_G[name]) end
end

local grips = {}         -- [frame] = poignée
local native = {}        -- [frame] = { w, h } taille voulue par Blizzard
local appliedScale = {}  -- [frame] = true si l'addon a changé le zoom
local appliedSize = {}   -- [frame] = true si l'addon a changé la taille
local busy = {}          -- [frame] = true pendant nos propres SetSize
local pending = {}       -- [frame] = true : à traiter à la sortie du combat
local layoutErrors = {}  -- [nom] = true : erreur d'adaptation déjà signalée

---------------------------------------------------------------------------
-- Journal de diagnostic (/ef debug metiers fenetre) : un changement de taille n'est
-- noté qu'une fois par (élément, méthode, origine), avec un compteur ; nos
-- propres appels ne sont pas notés.
---------------------------------------------------------------------------
F.tracing = false
F.log = {}
F.logByKey = {}

-- Pile de l'appelant, sans les lignes C : qui a demandé le changement.
-- Niveaux sautés : Caller, TraceCall, gestionnaire, hook.
function F:Caller()
    local stack = debugstack and debugstack(5, 6, 0) or ""
    local lines = {}
    for line in stack:gmatch("[^\n]+") do
        if not line:find("^%[C%]") then
            table.insert(lines, (line:gsub("Interface/AddOns/", "")))
        end
        if #lines >= 3 then break end
    end
    return table.concat(lines, " | ")
end

function F:TraceCall(name, method, sizeText)
    if not self.tracing then return end
    local caller = self:Caller()
    if caller:find("^%[?ElrhacForever/") then return end   -- appel de l'addon
    local key = name .. " " .. method .. " " .. caller
    local e = self.logByKey[key]
    if not e then
        if #self.log >= 60 then return end
        e = { name = name, method = method, caller = caller, count = 0, first = sizeText }
        self.logByKey[key] = e
        table.insert(self.log, e)
    end
    e.count = e.count + 1
    e.last = sizeText
end

---------------------------------------------------------------------------
-- Outils
---------------------------------------------------------------------------

local function Adapter(frame)
    local grip = grips[frame]
    return grip and F.adapters[grip.key]
end

local function Settings(frame)
    return Adapter(frame).Settings()
end

-- Vrai si on ne peut pas toucher à la fenêtre maintenant (protégée + combat)
local function Locked(frame)
    return InCombatLockdown() and frame:IsProtected()
end

local function ClampScale(scale)
    scale = math.floor(scale * 100 + 0.5) / 100
    return math.max(F.MIN_SCALE, math.min(F.MAX_SCALE, scale))
end

-- Vrai si la fenêtre peut être redimensionnée en largeur/hauteur maintenant
local function SizeMode(frame)
    local adapter = Adapter(frame)
    if not adapter then return false end
    if not adapter.IsActive then return true end
    local ok, active = pcall(adapter.IsActive, frame)
    return ok and active and true or false
end

-- Agrandissement minimal imposé par l'adaptation
local function MinDelta(frame)
    local adapter = Adapter(frame)
    if adapter and adapter.MinDelta then
        local ok, w, h = pcall(adapter.MinDelta, frame)
        if ok then return math.max(0, w or 0), math.max(0, h or 0) end
    end
    return 0, 0
end

local function SetSizeRaw(frame, w, h)
    busy[frame] = true
    frame:SetSize(w, h)
    busy[frame] = nil
end

-- Demande à l'adaptation d'étirer le contenu selon la taille actuelle
local function Relayout(frame)
    local grip = grips[frame]
    local n = native[frame]
    local dw = math.max(0, frame:GetWidth() - n.w)
    local dh = math.max(0, frame:GetHeight() - n.h)
    local ok, err = pcall(Adapter(frame).Layout, frame, dw, dh)
    if not ok and not layoutErrors[grip.key] then
        layoutErrors[grip.key] = true
        EF:Print("|cffff4040Erreur d'adaptation de " .. grip.key .. " :|r " .. tostring(err))
    end
end

-- Ancre la fenêtre par son coin haut-gauche à sa position actuelle à l'écran,
-- pour qu'un changement de taille ou de zoom ne la déplace pas
local function AnchorTopLeft(frame, oldEff)
    local left, top = frame:GetLeft(), frame:GetTop()
    if not left or not top then return false end
    oldEff = oldEff or frame:GetEffectiveScale()
    local eff = frame:GetEffectiveScale()
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left * oldEff / eff, top * oldEff / eff)
    return true
end

-- Suivi de la taille voulue par Blizzard pour un élément d'une fenêtre, et
-- agrandissement de cet élément (utilisé par les adaptations)
local tracked = setmetatable({}, { __mode = "k" })

local function Track(region)
    local t = tracked[region]
    if t then return t end
    t = { w = region:GetWidth(), h = region:GetHeight(), dw = 0, dh = 0 }
    tracked[region] = t
    local function OnSet(r, axis)
        if F.tracing then
            F:TraceCall(r.GetDebugName and r:GetDebugName() or "?",
                axis == "w" and "SetWidth" or axis == "h" and "SetHeight" or "SetSize",
                string.format("%.0f x %.0f, origine %.0f x %.0f, ajout %d / %d",
                    r:GetWidth(), r:GetHeight(), t.w, t.h, t.dw, t.dh))
        end
        if t.busy then return end
        if axis ~= "h" then t.w = r:GetWidth() end
        if axis ~= "w" then t.h = r:GetHeight() end
        if t.dw ~= 0 or t.dh ~= 0 then
            t.busy = true
            if t.dh == 0 then r:SetWidth(t.w + t.dw) else r:SetSize(t.w + t.dw, t.h + t.dh) end
            t.busy = nil
        end
    end
    hooksecurefunc(region, "SetWidth", function(r) OnSet(r, "w") end)
    hooksecurefunc(region, "SetHeight", function(r) OnSet(r, "h") end)
    hooksecurefunc(region, "SetSize", function(r) OnSet(r) end)
    return t
end

-- Taille voulue par Blizzard pour `region` (sans notre agrandissement)
function F.BaseSize(region)
    local t = tracked[region]
    if t then return t.w, t.h end
    return region:GetWidth(), region:GetHeight()
end

-- Agrandit `region` de dw x dh par rapport à la taille voulue par Blizzard.
-- Sans effet sur un axe où l'élément est déjà étiré par ses ancrages.
-- Avec dh = 0, seule la largeur est imposée (la hauteur d'un texte sur
-- plusieurs lignes reste libre de s'adapter).
function F.Grow(region, dw, dh)
    if not region then return end
    if not tracked[region] and dw == 0 and dh == 0 then return end  -- jamais touché
    local t = Track(region)
    if t.dw == dw and t.dh == dh then return end
    local widthOnly = dh == 0 and t.dh == 0
    t.dw, t.dh = dw, dh
    t.busy = true
    if widthOnly then region:SetWidth(t.w + dw) else region:SetSize(t.w + dw, t.h + dh) end
    t.busy = nil
end

---------------------------------------------------------------------------
-- Application des réglages
---------------------------------------------------------------------------

-- Applique la taille et le zoom mémorisés (ou ceux d'origine si désactivé)
function F:Apply(frame)
    local grip = grips[frame]
    if not grip then return end
    if Locked(frame) then pending[frame] = true; return end

    local s = Settings(frame)
    local on = s.enabled

    local scale = on and s.scale or nil
    if scale then
        if math.abs(frame:GetScale() - scale) > 0.001 then frame:SetScale(scale) end
        appliedScale[frame] = true
    elseif appliedScale[frame] then
        frame:SetScale(1)
        appliedScale[frame] = nil
    end

    local size = on and SizeMode(frame) and s.size or nil
    local n = native[frame]
    if size then
        local minW, minH = MinDelta(frame)
        SetSizeRaw(frame, n.w + math.max(size.dw, minW), n.h + math.max(size.dh, minH))
        appliedSize[frame] = true
    elseif appliedSize[frame] then
        SetSizeRaw(frame, n.w, n.h)
        appliedSize[frame] = nil
    end
    Relayout(frame)

    grip:SetShown(on and true or false)
    grip:SetFrameLevel(frame:GetFrameLevel() + 100)
end

-- Réapplique les réglages de la fenêtre `name` (si elle existe déjà)
function F:ApplyByName(name)
    local frame = _G[name]
    if frame and grips[frame] then self:Apply(frame) end
end

-- Blizzard a changé la taille de la fenêtre : nouvelle taille d'origine
local function OnNativeResize(frame, axis)
    if F.tracing and native[frame] then
        F:TraceCall(grips[frame].key, axis == "w" and "SetWidth" or axis == "h" and "SetHeight" or "SetSize",
            string.format("%.0f x %.0f (pendant un appel de l'addon : %s)",
                frame:GetWidth(), frame:GetHeight(), tostring(busy[frame] or false)))
    end
    if busy[frame] or not native[frame] then return end
    if axis ~= "h" then native[frame].w = frame:GetWidth() end
    if axis ~= "w" then native[frame].h = frame:GetHeight() end
    if appliedSize[frame] or Settings(frame).size then F:Apply(frame) end
end

-- Mémorise le zoom ("zoom"), la taille ("size") ou les deux (nil)
local function Save(grip, what)
    local frame = grip.target
    local s = Settings(frame)

    if what ~= "size" then
        local scale = frame:GetScale()
        if math.abs(scale - 1) < 0.005 then
            s.scale = nil
            appliedScale[frame] = nil
        else
            s.scale = scale
            appliedScale[frame] = true
        end
    end

    if what ~= "zoom" then
        local n = native[frame]
        local dw = math.max(0, math.floor(frame:GetWidth() - n.w + 0.5))
        local dh = math.max(0, math.floor(frame:GetHeight() - n.h + 0.5))
        if dw == 0 and dh == 0 then
            s.size = nil
            appliedSize[frame] = nil
        else
            s.size = { dw = dw, dh = dh }
            appliedSize[frame] = true
        end
    end

    if EF.RefreshMetiersOptions then EF:RefreshMetiersOptions() end
end

-- Remet la fenêtre `name` à sa taille et son zoom d'origine (réglages effacés)
function F:Reset(name)
    local adapter = self.adapters[name]
    if not adapter then return end
    local s = adapter.Settings()
    s.size, s.scale = nil, nil
    if adapter.OnReset then pcall(adapter.OnReset) end
    local frame = _G[name]
    if frame and grips[frame] and not Locked(frame) then
        local oldEff = frame:GetEffectiveScale()
        frame:SetScale(1)
        SetSizeRaw(frame, native[frame].w, native[frame].h)
        if frame:IsShown() then AnchorTopLeft(frame, oldEff) end
        appliedScale[frame], appliedSize[frame] = nil, nil
        self:Apply(frame)
    end
end

---------------------------------------------------------------------------
-- Outils pour les poignées propres à une adaptation
---------------------------------------------------------------------------

-- À appeler au début d'un glissement : la fenêtre ne bougera pas à l'écran
function F:AnchorTopLeft(frame)
    return AnchorTopLeft(frame)
end

-- Agrandissement actuel de la fenêtre par rapport à la taille Blizzard
function F:GetDelta(frame)
    local n = native[frame]
    if not n then return 0, 0 end
    return math.max(0, frame:GetWidth() - n.w), math.max(0, frame:GetHeight() - n.h)
end

-- Change l'agrandissement de la fenêtre et réorganise son contenu
function F:SetDelta(frame, dw, dh)
    local n = native[frame]
    if not n or Locked(frame) then return end
    SetSizeRaw(frame, n.w + math.max(0, dw), n.h + math.max(0, dh))
    Relayout(frame)
end

-- Mémorise la taille actuelle (fin de glissement)
function F:SaveSize(frame)
    if grips[frame] then Save(grips[frame], "size") end
end

-- Vrai si la fenêtre est en mode taille (réglage actif, adaptation active)
function F:IsSizeMode(frame)
    return grips[frame] and Settings(frame).enabled and SizeMode(frame) or false
end

---------------------------------------------------------------------------
-- Poignée
---------------------------------------------------------------------------

local function ShowGripTooltip(grip)
    local frame = grip.target
    GameTooltip:SetOwner(grip, "ANCHOR_RIGHT")
    if SizeMode(frame) then
        GameTooltip:AddLine(string.format("Taille : %d x %d  -  zoom : %d %%",
            frame:GetWidth() + 0.5, frame:GetHeight() + 0.5, frame:GetScale() * 100 + 0.5))
        GameTooltip:AddLine("Glisser : largeur / hauteur", 1, 1, 1)
        GameTooltip:AddLine("Maj + glisser : zoom", 1, 1, 1)
    else
        GameTooltip:AddLine(string.format("Zoom : %d %%", frame:GetScale() * 100 + 0.5))
        GameTooltip:AddLine("Glisser : zoom", 1, 1, 1)
    end
    GameTooltip:AddLine("Clic droit : taille d'origine", 1, 1, 1)
    GameTooltip:Show()
end

local function OnDragUpdate(grip)
    local d = grip.drag
    local frame = grip.target
    local cx, cy = GetCursorPosition()

    if d.zoom then
        local ratio = math.max((cx - d.leftPx) / d.width, (d.topPx - cy) / d.height)
        local scale = ClampScale(d.scale * ratio)
        if math.abs(frame:GetScale() - scale) < 0.001 then return end
        frame:SetScale(scale)
        local eff = frame:GetEffectiveScale()
        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", d.leftPx / eff, d.topPx / eff)
    else
        -- Jamais plus petit que la taille Blizzard : le contenu serait coupé
        local n = native[frame]
        local minW, minH = MinDelta(frame)
        local w = math.max(n.w + minW, math.floor(d.w + (cx - d.cx) / d.eff + 0.5))
        local h = math.max(n.h + minH, math.floor(d.h + (d.cy - cy) / d.eff + 0.5))
        if w == d.lastW and h == d.lastH then return end
        d.lastW, d.lastH = w, h
        SetSizeRaw(frame, w, h)
        Relayout(frame)
        if F.tracing then
            F.lastDrag = string.format("voulu %d x %d, obtenu %.0f x %.0f", w, h, frame:GetWidth(), frame:GetHeight())
        end
    end
    ShowGripTooltip(grip)
end

local function OnGripMouseDown(grip, button)
    local frame = grip.target
    if Locked(frame) then
        EF:Print("Impossible de redimensionner cette fenêtre en combat.")
        return
    end

    if button == "RightButton" then
        F:Reset(grip.key)
        if EF.RefreshMetiersOptions then EF:RefreshMetiersOptions() end
        ShowGripTooltip(grip)
        return
    end
    if button ~= "LeftButton" then return end
    if not AnchorTopLeft(frame) then return end

    local eff = frame:GetEffectiveScale()
    local cx, cy = GetCursorPosition()
    local d = {
        zoom = IsShiftKeyDown() or not SizeMode(frame),
        cx = cx, cy = cy, eff = eff,
        w = frame:GetWidth(), h = frame:GetHeight(),
        scale = frame:GetScale(),
        leftPx = frame:GetLeft() * eff,
        topPx = frame:GetTop() * eff,
    }
    d.width = math.max(1, cx - d.leftPx)
    d.height = math.max(1, d.topPx - cy)
    grip.drag = d
    grip:SetButtonState("PUSHED", true)
    grip:SetScript("OnUpdate", OnDragUpdate)
end

local function OnGripMouseUp(grip)
    local d = grip.drag
    if not d then return end
    grip.drag = nil
    grip:SetScript("OnUpdate", nil)
    grip:SetButtonState("NORMAL", false)
    Save(grip, d.zoom and "zoom" or "size")
end

local function CreateGrip(frame, key)
    local grip = CreateFrame("Button", nil, frame)
    grip:SetSize(16, 16)
    grip:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -3, 3)
    grip:SetFrameLevel(frame:GetFrameLevel() + 100)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    grip.target = frame
    grip.key = key
    grip:SetScript("OnMouseDown", OnGripMouseDown)
    grip:SetScript("OnMouseUp", OnGripMouseUp)
    grip:SetScript("OnHide", OnGripMouseUp)
    grip:SetScript("OnEnter", ShowGripTooltip)
    grip:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return grip
end

---------------------------------------------------------------------------
-- Équipement des fenêtres déclarées
---------------------------------------------------------------------------

-- Équipe une fenêtre déclarée d'une poignée (une seule fois par fenêtre)
function F:Attach(frame)
    if type(frame) ~= "table" or type(frame.GetObjectType) ~= "function" then return end
    if grips[frame] then return end
    if frame.IsForbidden and frame:IsForbidden() then return end
    local key = frame:GetName()
    local adapter = key and self.adapters[key]
    if not adapter then return end
    if Locked(frame) then pending[frame] = true; return end

    native[frame] = { w = frame:GetWidth(), h = frame:GetHeight() }
    grips[frame] = CreateGrip(frame, key)
    hooksecurefunc(frame, "SetWidth", function(f) OnNativeResize(f, "w") end)
    hooksecurefunc(frame, "SetHeight", function(f) OnNativeResize(f, "h") end)
    hooksecurefunc(frame, "SetSize", function(f) OnNativeResize(f) end)
    frame:HookScript("OnShow", function(f) F:Apply(f) end)

    if adapter.Setup then
        local ok, err = pcall(adapter.Setup, frame)
        if not ok then EF:Print("|cffff4040Erreur d'adaptation de " .. key .. " :|r " .. tostring(err)) end
    end
    self:Apply(frame)
end

-- Équipe les fenêtres déclarées déjà créées (Blizzard en charge certaines à
-- la demande : on relance la recherche à chaque ADDON_LOADED)
function F:Scan()
    if not EF.db then return end
    for name in pairs(self.adapters) do self:Attach(_G[name]) end
end

---------------------------------------------------------------------------
-- Diagnostic : /ef debug metiers fenetre (1er appel = démarre l'enregistrement,
-- 2e = affiche le rapport)
---------------------------------------------------------------------------

local function Describe(lines, label, region)
    if not region then
        table.insert(lines, label .. " : absent")
        return
    end
    table.insert(lines, string.format("%s : %.0f x %.0f, zoom %.2f, %s",
        label, region:GetWidth(), region:GetHeight(), region:GetScale(),
        region:IsShown() and "affiché" or "caché"))
    for i = 1, region:GetNumPoints() do
        local point, rel, relPoint, x, y = region:GetPoint(i)
        local relName = rel and (rel.GetDebugName and rel:GetDebugName() or rel:GetName()) or "?"
        table.insert(lines, string.format("    %s -> %s %s (%.0f, %.0f)",
            point, tostring(relName), tostring(relPoint), x or 0, y or 0))
    end
end

function F:ToggleTrace()
    if not self.tracing then
        wipe(self.log)
        wipe(self.logByKey)
        self.lastDrag = nil
        self.tracing = true
        EF:Print("Diagnostic des fenêtres : enregistrement démarré. Redimensionne la fenêtre, "
            .. "puis retape |cffffd100/ef debug metiers fenetre|r.")
        return
    end
    self.tracing = false

    local lines = { "== Fenêtres redimensionnables ==" }
    for name, adapter in pairs(self.adapters) do
        local frame = _G[name]
        local s = adapter.Settings()
        table.insert(lines, string.format("%s : activé %s, équipée %s, mémorisé %s, zoom %s",
            name, tostring(s.enabled), tostring(frame and grips[frame] and true or false),
            s.size and (s.size.dw .. " / " .. s.size.dh) or "-", tostring(s.scale or "-")))
        if frame and grips[frame] then
            table.insert(lines, string.format("    origine %.0f x %.0f, mode %s",
                native[frame].w, native[frame].h, SizeMode(frame) and "taille" or "zoom"))
        end
        if adapter.Describe then
            pcall(adapter.Describe, frame, function(label, region) Describe(lines, label, region) end, lines)
        end
    end

    table.insert(lines, "")
    table.insert(lines, "Dernier glissement : " .. (self.lastDrag or "-"))
    table.insert(lines, "")
    table.insert(lines, "== Changements de taille hors addon (" .. #self.log .. " différents) ==")
    for _, e in ipairs(self.log) do
        table.insert(lines, string.format("%s:%s  x%d  (1er : %s ; dernier : %s)",
            e.name, e.method, e.count, e.first, e.last))
        table.insert(lines, "    " .. e.caller)
    end
    EF:ShowCopyWindow("Diagnostic des fenêtres", table.concat(lines, "\n"))
end

---------------------------------------------------------------------------
-- Événements
---------------------------------------------------------------------------

-- Fenêtres affichées via le panneau d'interface (les autres : Scan)
if hooksecurefunc and ShowUIPanel then
    hooksecurefunc("ShowUIPanel", function(frame)
        if EF.db then F:Attach(frame) end
    end)
end

local events = CreateFrame("Frame")
EF:SafeRegisterEvents(events, { "PLAYER_LOGIN", "ADDON_LOADED", "PLAYER_REGEN_ENABLED" })
events:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_ENABLED" then
        local list = pending
        pending = {}
        for frame in pairs(list) do
            if grips[frame] then F:Apply(frame) else F:Attach(frame) end
        end
    else
        F:Scan()
    end
end)
