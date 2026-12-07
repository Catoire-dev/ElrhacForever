# ElrhacForever

Addon World of Warcraft personnel, multi-usage, fait à mes goûts et besoins pour le client **WoW Forever**.

> Projet personnel : il évolue au fil de mes besoins, sans garantie de compatibilité avec d'autres clients ou versions.

## Fonctionnalités

### Coût / gain des crafts (Métiers)

Dans la fenêtre des métiers (interface moderne `ProfessionsFrame`) :

- **À droite de chaque composant** :
  - une **case** pour compter ou ignorer ce composant pour cette recette (mémorisé par recette) ;
  - un bouton de **source du prix** : `Auto` (marchand si connu, sinon HDV), `PNJ` (toujours le prix marchand) ou `HDV` (toujours le prix de l'hôtel des ventes) ;
  - le **prix** du composant. Cliquer dessus permet de saisir un prix marchand à la main (ex. `1g20s`, `35s`, `50c`).
- **Sous les composants**, un résumé :
  - **Coût** du craft (avec, si des composants sont déjà en sac, le coût sans tenir compte des sacs) ;
  - **Vente** (HDV, taxe de 5 % déduite, ou marchand) ;
  - **Gain** (en vert si positif, en rouge sinon) ;
  - une case **Déduire les composants en sac**.

**Priorité des sources de prix :**

1. prix saisi à la main ;
2. prix marchand appris en ouvrant un PNJ qui vend l'objet ;
3. prix marchand mémorisé par Auctionator ;
4. prix HDV via Auctionator.

Les objets connus comme vendus par les marchands (fils, fioles, etc.) n'utilisent jamais le prix HDV : tant que leur prix n'a pas été appris, ils sont signalés en rouge **« prix non appris »**.

### Dernière recette (Métiers)

À l'ouverture d'un métier, la fenêtre se place directement sur la **dernière recette consultée** (mémorisée par personnage et par métier, conservée entre les sessions). Ignoré pour les métiers d'un autre joueur (lien, guilde, artisan PNJ) et si la recette n'est plus disponible. Désactivable dans les options.

### Options

Accessibles dans **Options → AddOns → Elrhac Forever** :

- **Global** : vide pour l'instant.
- **Métiers** : activation du coût/gain, déduction des sacs, réouverture de la dernière recette, liste des prix manuels et des sources forcées, remise à zéro des prix appris et des composants ignorés, bouton de diagnostic.

## Commandes

| Commande | Effet |
|---|---|
| `/ef` ou `/elrhac` | Ouvre les options |
| `/ef debug` ou `/efdebug` | Diagnostic de l'affichage coût / gain (fenêtre de texte copiable) |

## Installation

1. Copier le dossier `ElrhacForever` dans `World of Warcraft/_forever_/Interface/AddOns/`.
2. Lancer (ou relancer) le jeu et activer l'addon dans la liste des addons.

## Dépendances

- **Auctionator** (facultatif mais recommandé) : fournit les prix HDV et son cache de prix marchands. Sans lui, seuls les prix marchands (appris ou saisis) sont disponibles.

## Développement

- `ElrhacForever.toc` ne charge que `Load.xml`, qui liste tous les fichiers Lua dans leur ordre de chargement.
  - Modifier un `.lua` ou `Load.xml` : un `/reload` suffit.
  - Modifier le `.toc` : il faut relancer complètement le jeu.
- Configuration VS Code fournie (`.vscode/settings.json`) pour les extensions **Lua** (sumneko) et **WoW API** (Ketho).

```
ElrhacForever/
├── ElrhacForever.toc     manifeste (charge Load.xml)
├── Load.xml              ordre de chargement des fichiers
├── Core.lua              namespace, SavedVariable, événements, commandes
├── CopyWindow.lua        fenêtre de texte copiable (diagnostic)
├── Options/
│   ├── Options.lua       catégorie d'options et sous-onglets
│   ├── Global.lua        onglet "Global"
│   └── Metiers.lua       onglet "Métiers"
└── Metiers/
    ├── Prix.lua          sources et formatage des prix
    ├── CoutCraft.lua     coût / gain dans la fenêtre des métiers
    └── DerniereRecette.lua  rouvre la dernière recette consultée
```
