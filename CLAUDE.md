# ElrhacForever

Addon World of Warcraft personnel ("à mes goûts et besoins") pour la version **WoW Forever**.

## Règles importantes

- **Ne jamais agir en dehors de ce dossier** (`Interface/AddOns/ElrhacForever`) sans la permission explicite de l'utilisateur — y compris lire/modifier les autres addons, les WTF/SavedVariables, etc.
- Langue de travail : français (commentaires, textes affichés, échanges).
- Pas de dépôt git pour l'instant.
- **À chaque modification du `.toc`, avertir explicitement l'utilisateur qu'il doit relancer complètement le jeu** (`/reload` ne suffit pas).

## Environnement

- Client : WoW "Forever" (`World of Warcraft/_forever_/`).
- Numéro `## Interface` du .toc : **16001** (vérifié en jeu via `/dump select(4, GetBuildInfo())` le 2026-12-07). À revérifier après un patch du client.
- Les options utilisent l'API `Settings` moderne (Dragonflight+), avec repli sur `InterfaceOptions_AddCategory` si absente.

## Structure

- `ElrhacForever.toc` — manifeste ; ne charge que `Load.xml`. **Ne pas y ajouter de fichiers.**
- `Load.xml` — liste et ordre de chargement de tous les fichiers Lua (`<Script file="..."/>`). Le jeu relit ce XML à chaque `/reload`, alors qu'il ne lit le .toc qu'au lancement : ajouter un fichier ici ne nécessite donc pas de relancer le jeu.
- `Core.lua` — namespace `EF` (aussi `_G.ElrhacForever`), SavedVariable `ElrhacForeverDB` (`EF.db`), valeurs par défaut `EF.defaults`, événements, commandes `/ef` et `/elrhac`.
- `Options/Options.lua` — enregistre la catégorie "Elrhac Forever" dans Options → AddOns et ses sous-onglets. API : `EF:RegisterOptionsPage(key, title, buildFn)`, `EF:OpenOptions([key])` (sans clé : onglet principal ; avec clé : ce sous-onglet). Le contenu de l'onglet principal est dans `EF:BuildMainPanel(main)` : il crée automatiquement un bouton par sous-onglet enregistré (grille de 3 colonnes, ordre de `Load.xml`), rien à faire à la main.
- `Options/Global.lua` — sous-onglet "Global" (données : `EF.db.global`).
- `Options/Metiers.lua` — sous-onglet "Métiers" (données : `EF.db.metiers`).
- `Metiers/Prix.lua` — `EF.Prix` : prix des composants (manuel > appris chez un marchand > cache marchand d'Auctionator > HDV via l'API d'Auctionator ; les objets de `Prix.VENDOR_ITEMS` (liste d'IDs, sans prix) ou forcés "vendor" n'utilisent jamais l'HDV : sans prix appris, ils affichent "prix non appris" en rouge), apprentissage des prix marchands, formatage/saisie des montants.
- `Metiers/CoutCraft.lua` — `EF.CoutCraft` : coût / gain dans la fenêtre des métiers **moderne** (`ProfessionsFrame.CraftingPage.SchematicForm`, API `C_TradeSkillUI` ; l'ancienne API `TradeSkillFrame`/`GetTradeSkill*` n'existe PAS sur ce client). Rafraîchi via `hooksecurefunc(SchematicForm, "Init")`. Case + prix à droite de chaque emplacement de composant, résumé sous les composants (sous `AuctionatorCraftingInfoProfessionsFrame` s'il est visible). Composants ignorés par recette (clé `r<recipeID>`). Diagnostic : `/efdebug` (fenêtre copiable, `CopyWindow.lua`).
- `.vscode/settings.json` — config LuaLS (extensions VS Code « Lua » de sumneko + « WoW API » de Ketho). Toute nouvelle globale créée par l'addon doit être ajoutée à `Lua.diagnostics.globals`.

## Conventions

- Chaque fichier commence par `local ADDON_NAME, EF = ...` pour partager le namespace.
- Un fichier par fonctionnalité ; chaque nouveau fichier est déclaré dans `Load.xml`.
- Ajouter un sous-onglet : créer `Options/<Nom>.lua` qui appelle `EF:RegisterOptionsPage(...)`, l'ajouter dans `Load.xml` **après** `Options\Options.lua`, et ajouter sa sous-table dans `EF.defaults`.
- Le contenu d'un panneau est construit paresseusement (à la première ouverture) ; les widgets s'ancrent sous `frame.header`.
- Test en jeu : `/reload` suffit pour toute modification de `.lua` ou de `Load.xml`. Relancer le jeu seulement si le `.toc` change.
