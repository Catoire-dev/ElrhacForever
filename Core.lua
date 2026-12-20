-- ElrhacForever - Core
-- Namespace, base de données sauvegardée, événements et commandes slash.

local ADDON_NAME, EF = ...
_G.ElrhacForever = EF

EF.name = ADDON_NAME
EF.version = C_AddOns and C_AddOns.GetAddOnMetadata(ADDON_NAME, "Version")
    or GetAddOnMetadata(ADDON_NAME, "Version")

-- Valeurs par défaut de la SavedVariable (une sous-table par onglet d'options)
EF.defaults = {
    global = {
        marchand = {
            vendreCamelote = true,  -- vendre la camelote (objets gris) chez un marchand
            reparer = true,         -- réparer l'équipement chez un marchand qui le permet
            -- raccourci pour marquer l'objet survolé « à vendre au prochain marchand »
            -- (format des raccourcis du jeu ; "" = aucun)
            raccourci = "ALT-BUTTON1",
            aVendre = {},           -- ["Perso-Royaume"] = { [itemID] = true } objets marqués
        },
        dialogue = {
            choixUnique = true,     -- dialogue de PNJ avec un seul choix : le prendre
            rendreQuetes = true,    -- quête accomplie à rendre : la choisir en priorité
        },
        butin = {
            rapide = true,          -- butin auto : tout ramasser d'un coup (fast loot)
            flux = true,            -- afficher les objets ramassés (loot feed)
            fluxArgent = true,      -- ... et l'argent ramassé
            fluxCamelote = false,   -- ... y compris la camelote (objets gris)
            fluxDuree = 5,          -- secondes avant le fondu d'une ligne
            fluxMax = 6,            -- nombre maximum de lignes
        },
        courrier = {
            rerolls = true,         -- bouton « Rerolls » sur la boîte aux lettres
            persos = {},            -- ["Royaume-Faction"] = { [nom] = { class, level, money } | { autreCompte = true } }
        },
        icones = {
            recherche = true,       -- zone de recherche dans le choix d'icône des macros
            tags = {},              -- [fileID] = "mots-clés perso"
        },
    },
    interface = {
        menuJeu = true,             -- bouton « Elrhac Forever » à la place de « Boutique » (menu Échap)
        barreXP = {
            enabled = true,         -- notre barre d'XP (remplace celle de Blizzard)
            garderBlizzard = false, -- laisser aussi la barre d'XP de Blizzard
            niveauMax = false,      -- afficher au niveau maximum (temps de jeu, session)
            cacherCombat = false,   -- cacher en combat
            quetesEnCours = false,  -- XP des quêtes en cours (segment pâle)
            familier = false,       -- XP du familier de chasseur (ligne en bas)
            sessionReload = false,  -- nouvelle session à chaque /reload
            survol = "around",      -- textes visibles au survol seulement : "off" | "around" | "all"
            largeur = 520,
            hauteur = 26,
            taillePolice = 13,      -- textes autour de la barre
            opaciteFond = 0.85,
            -- apparence (voir EF.BarreXP.COLORS / FontChoices / TextureChoices / OUTLINES)
            couleurs = {},          -- [clé] = { r, g, b } ; absent = couleur par défaut
            police = "",            -- "" = police du jeu
            contour = "OUTLINE",    -- "NONE" | "" (ombre) | "OUTLINE" | "THICKOUTLINE"
            texture = "",           -- "" = unie
            -- effets
            brillance = true,       -- reflet, ombre et étincelle au bout du remplissage
            graduations = true,     -- marques tous les 10 %
            pulsation = false,      -- XP d'une quête rendue : flash + montant qui s'élève
            pretNiveau = false,     -- lueur + étoile quand les quêtes accomplies suffisent
            flashNiveau = false,    -- flash doré au passage de niveau
            detail = false,         -- détail au survol (infobulle)
            -- textes sur la barre (voir EF.BarreXP.INSIDE_CHOICES)
            dans = { gauche = "level", centre = "xp", droite = "percent" },
            -- textes autour de la barre (voir EF.BarreXP.SLOT_CHOICES)
            autour = {
                hautGauche = "played", haut = "none", hautDroite = "none",
                gauche = "none", droite = "none",
                basGauche = "pace", bas = "none", basDroite = "none",
            },
            sessions = {},          -- ["Perso-Royaume"] = { start, xp } (reprise au /reload)
        },
    },
    deplacement = {
        grille = true,            -- mode déplacement : grille aimantée
        suivreEditMode = true,    -- mode déplacement aussi pendant le mode édition du jeu
        positions = {},           -- [clé] = { point, relPoint, x, y }
    },
    metiers = {
        coutCraft = {
            enabled = true,   -- affichage coût / gain dans la fenêtre des métiers
            useBags = true,   -- les composants en sac ne coûtent rien
        },
        ignored = {},         -- [clé de recette] = { [itemID] = true } composants ignorés
        vendorLearned = {},   -- [itemID] = prix unitaire appris chez un marchand (cuivre)
        vendorManual = {},    -- [itemID] = prix unitaire saisi à la main (cuivre)
        sourceForced = {},    -- [itemID] = "vendor" | "ah"
        derniereRecette = {
            enabled = true,   -- rouvrir la dernière recette consultée
            recipes = {},     -- ["Perso-Royaume"] = { [professionID] = recipeID }
        },
        recolteCVars = {},    -- valeurs d'origine des CVars de cible douce (remises si option coupée)
        comprehensionNiveaux = {},  -- ["Perso-Royaume"] = { rang, date } Compréhension (mage), lu dans le chat
        barreRang = {
            enabled = true,   -- notre barre de progression du métier à la place de celle de Blizzard
        },
        progression = {
            liste = true,     -- % de chance de progresser à côté de chaque recette
            barre = true,     -- barre orange / jaune / vert / gris sous le nom de la recette
            entraineur = true, -- % de chance dans la fenêtre de l'entraîneur de métier
            comprehension = true, -- couleur + % dans l'infobulle des parchemins (Compréhension, mage)
            depecage = true,  -- dépeçable / compétence requise / % dans l'infobulle des PNJ
            recolte = true,   -- compétence requise / % dans l'infobulle des herbes et minerais
            recolteTexte = true, -- même texte au-dessus de l'herbe / du minerai le plus proche (cible douce)
            siMetier = true,  -- dépeçage / récolte affichés seulement si le perso a le métier
        },
        fenetre = {
            enabled = true,   -- poignée de redimensionnement de la fenêtre des métiers
            -- size  = { dw, dh } : agrandissement par rapport à la taille Blizzard
            -- scale = zoom (absent = 100 %)
        },
    },
    sorts = {
        buffs = {
            enabled = true,   -- icône quand un buff de classe traqué manque ou expire bientôt
            maClasse = true,  -- fenêtre de configuration : seulement les buffs de ma classe
            dureeIgnore = 60, -- minutes d'oubli d'un buff (clic droit sur son icône)
            durees = {},      -- [nom du buff] = durée en s (0 = sans fin), apprise quand les auras sont lisibles
            ignores = {},     -- ["Perso-Royaume"] = { [cle ou 1er spellID] = time() de fin } (clic droit)
            -- liste = { { sorts = {spellID…}, actif, cle?, classe? } } : créée par
            -- EF.Buffs:List() depuis EF.Buffs.DEFAULTS (pas ici : ApplyDefaults
            -- remettrait les entrées supprimées)
        },
    },
}

-- Copie récursive des valeurs par défaut manquantes dans la table cible
local function ApplyDefaults(target, defaults)
    for k, v in pairs(defaults) do
        if type(v) == "table" then
            if type(target[k]) ~= "table" then target[k] = {} end
            ApplyDefaults(target[k], v)
        elseif target[k] == nil then
            target[k] = v
        end
    end
end

function EF:Print(...)
    print("|cff33ccffElrhacForever|r:", ...)
end

-- Inscrit un cadre aux événements de la liste en ignorant ceux que le client
-- ne connaît pas (sinon RegisterEvent plante et stoppe tout le fichier).
-- Renvoie la liste des événements inconnus.
function EF:SafeRegisterEvents(frame, events)
    local unknown = {}
    for _, event in ipairs(events) do
        if not pcall(frame.RegisterEvent, frame, event) then
            table.insert(unknown, event)
        end
    end
    return unknown
end

-- Gestion des événements
local eventFrame = CreateFrame("Frame")
EF.eventFrame = eventFrame

eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:SetScript("OnEvent", function(self, event, ...)
    if event == "ADDON_LOADED" then
        local loaded = ...
        if loaded ~= ADDON_NAME then return end
        self:UnregisterEvent("ADDON_LOADED")

        ElrhacForeverDB = ElrhacForeverDB or {}
        ApplyDefaults(ElrhacForeverDB, EF.defaults)
        EF.db = ElrhacForeverDB

        -- Ancien emplacement des réglages de redimensionnement (onglet Global)
        local old = EF.db.global.fenetres
        if type(old) == "table" then
            local f = EF.db.metiers.fenetre
            f.enabled = old.enabled ~= false
            f.size = old.sizes and old.sizes.ProfessionsFrame
            f.scale = old.scales and old.scales.ProfessionsFrame
            EF.db.global.fenetres = nil
        end

        -- Anciens réglages (ouverture directe boutique / entraîneur), remplacés
        -- par EF.db.global.dialogue
        EF.db.global.marchand.ouvrirBoutique = nil
        EF.db.global.marchand.ouvrirEntraineur = nil

        -- Ancienne position de l'affichage du butin (remplacée par le mode
        -- déplacement commun ; cadre de taille différente : position abandonnée)
        EF.db.global.butin.fluxPos = nil

        -- Ancien drapeau d'import des réglages de NaowhForever (import retiré :
        -- la config de l'utilisateur est devenue les réglages par défaut)
        EF.db.interface.barreXP.importNaowh = nil

        EF:InitOptions()
    end
end)

-- Commandes slash : /ef ou /elrhac -> ouvre les options
--   /ef metiers                -> options, onglet Métiers
--   /ef deplacer (ou move)     -> mode déplacement des éléments de l'addon
--   /ef debug [metiers]        -> diagnostic de l'affichage coût / gain des crafts
--   /ef debug pnj              -> choix du dernier dialogue de PNJ (boutique auto)
--   /ef debug courrier         -> personnages enregistrés pour le bouton « Rerolls »
--   /ef debug icones           -> recherche d'icônes des macros
--   /ef debug progression      -> chance de progresser des recettes de métier
--   /ef debug comprehension    -> compétence Compréhension (parchemins de mage)
--   /ef debug depecage         -> dépeçage du PNJ ciblé
--   /ef debug recolte          -> herbes et minerais (dernière infobulle)
--   /ef debug buffs            -> buffs traqués (état de chaque buff, auras)
--   /ef buffs                  -> fenêtre de configuration des buffs traqués
--   /ef debug metiers fenetre  -> diagnostic du redimensionnement de la fenêtre
--                                 des métiers (2 appels)
SLASH_ELRHACFOREVER1 = "/ef"
SLASH_ELRHACFOREVER2 = "/elrhac"
SlashCmdList.ELRHACFOREVER = function(msg)
    -- Protégé : une erreur ici bloquerait la boîte de chat sans rien afficher
    local ok, err = pcall(function()
        msg = strtrim((msg or ""):lower())
        if msg:find("^debug%s+m[eé]+tiers%s+fen") and EF.Fenetres then
            EF.Fenetres:ToggleTrace()
        elseif msg:find("^debug%s+pnj") and EF.Dialogue then
            EF.Dialogue:Debug()
        elseif msg:find("^debug%s+courrier") and EF.Courrier then
            EF.Courrier:Debug()
        elseif msg:find("^debug%s+ic[oô]+nes?") and EF.Icones then
            EF.Icones:Debug()
        elseif msg:find("^debug%s+d[eé]+pe") and EF.Depecage then
            EF.Depecage:Debug()
        elseif msg:find("^debug%s+r[eé]+colte") and EF.Recolte then
            EF.Recolte:Debug()
        elseif msg:find("^debug%s+compr") and EF.Comprehension then
            EF.Comprehension:Debug()
        elseif msg:find("^debug%s+buff") and EF.Buffs then
            EF.Buffs:Debug()
        elseif msg:find("^debug%s+prog") and EF.Progression then
            EF.Progression:Debug()
        elseif msg:find("^debug") then
            EF:RunDebug()
        elseif (msg:find("^d[eé]+placer") or msg:find("^move")) and EF.Deplacement then
            EF.Deplacement:Toggle()
        elseif msg:find("^buff") and EF.BuffsConfig then
            EF.BuffsConfig:Open()
        elseif msg:find("^m[eé]+tiers") then
            EF:OpenOptions("metiers")
        else
            EF:OpenOptions()
        end
    end)
    if not ok then EF:Print("|cffff4040Erreur :|r " .. tostring(err)) end
end

-- Diagnostic (aussi accessible par /efdebug et par un bouton dans Options -> Métiers)
function EF:RunDebug()
    if not self.CoutCraft then
        self:Print("Module coût des crafts non chargé (erreur au chargement de Metiers\\CoutCraft.lua ?).")
        return
    end
    local ok, err = pcall(self.CoutCraft.Debug, self.CoutCraft)
    if not ok then
        self:Print("|cffff4040Erreur pendant le diagnostic :|r " .. tostring(err))
        if self.ShowCopyWindow then
            self:ShowCopyWindow("Erreur pendant le diagnostic", tostring(err))
        end
    end
end

SLASH_ELRHACFOREVERDEBUG1 = "/efdebug"
SlashCmdList.ELRHACFOREVERDEBUG = function()
    EF:RunDebug()
end
