# ElrhacForever

Addon World of Warcraft personnel, multi-usage, fait à mes goûts et besoins pour le client **WoW Forever**.

> Projet personnel : il évolue au fil de mes besoins, sans garantie de compatibilité avec d'autres clients ou versions.

## Fonctionnalités

### Marchands (Global)

À l'ouverture d'un PNJ marchand :

- **Vente de la camelote** : tous les objets de qualité médiocre (gris) des sacs sont vendus ; le nombre d'objets et le total sont affichés dans le chat.
- **Objets marqués « à vendre au prochain marchand »** : avec la souris sur un objet des sacs, le raccourci (**Alt + clic gauche** par défaut ; touche du clavier ou clic, réglable) marque ou démarque **cet exemplaire seulement** (cet objet ou cette pile : les autres exemplaires du même objet ne sont pas concernés ; la marque le suit si on le déplace ou qu'on trie les sacs). Repères : dans les sacs (Blizzard ou **Bagnon**), l'icône de l'objet est voilée de rouge avec une pièce d'or dans le coin ; ligne « Vente au prochain marchand » dans l'infobulle ; message dans le chat. Au prochain marchand, les objets et piles marqués sont vendus (même si la vente de la camelote est désactivée), puis la marque est retirée. Marques propres à chaque personnage (les anciennes marques, qui portaient sur tous les exemplaires, ont été abandonnées) ; les objets invendables ne peuvent pas être marqués.
- **Réparation** : si le marchand sait réparer, tout l'équipement est réparé (coût affiché dans le chat). Si l'argent manque, la réparation est retentée après la vente de la camelote.

Chaque automatisation est désactivable dans les options (onglet Global).

### Dialogue des PNJ (Global)

En parlant à un PNJ (dialogue classique ou accueil d'un PNJ qui n'a que des quêtes) :

- les quêtes en cours **pas encore accomplies** (point d'interrogation gris) ne comptent jamais comme un choix ;
- **quête accomplie à rendre** : elle est choisie en priorité, même s'il y a d'autres choix (s'il y en a plusieurs, elles sont rendues l'une après l'autre) ;
- sinon, **un seul choix** (boutique, entraîneur, option de dialogue, quête à prendre…) : il est choisi directement ;
- sinon (plusieurs choix), le dialogue reste affiché normalement.

**Maj** enfoncée en parlant au PNJ : rien d'automatique. Un même choix n'est jamais refait automatiquement dans les 3 secondes (pas de boucle si une option réaffiche le même dialogue). Les deux comportements (choix unique, quêtes à rendre) sont désactivables séparément dans les options (onglet Global).

### Butin rapide (Global)

Quand le **butin automatique** est actif (option du jeu, ou touche de butin automatique enfoncée — Maj par défaut), tout le butin est ramassé **d'un coup** dès l'ouverture, au lieu d'être pris objet par objet par le jeu (« fast loot », comme Leatrix Plus ou FasterLoot). Sans butin automatique, rien ne change. Désactivable dans les options (onglet Global).

### Objets ramassés (Global)

Inspiré de l'affichage du butin de **NaowhForever** : chaque objet ramassé (ou reçu : quête, artisanat…) apparaît sur une ligne à l'écran — icône, nom coloré selon la qualité, quantité, nombre possédé (sacs + banque) sur l'icône, valeur chez un marchand à droite. Un deuxième ramassage du même objet s'ajoute à la ligne existante. Une ligne pour l'argent ramassé (facultative). Chaque ligne disparaît en fondu après 5 secondes (6 lignes au plus, la plus récente en bas). Survoler une ligne affiche l'infobulle de l'objet.

Options (onglet Global, section Butin) : activation, argent, camelote (cachée par défaut). La position se règle avec le **mode déplacement** (ci-dessous).

### Rerolls sur la boîte aux lettres (Global)

Repris de **NaowhForever** : un bouton **Rerolls** à côté de l'onglet Envoyer de la boîte aux lettres ouvre la liste de tes autres personnages **du même royaume et de la même faction** (couleur de classe, niveau, or), avec l'or total du royaume en tête. **Cliquer sur un nom remplit le destinataire.** **Clic droit** : retirer le personnage de la liste (personnage supprimé ou transféré ; il revient à sa prochaine connexion). « Ajouter un personnage (autre compte)… » permet de saisir à la main un personnage d'un autre compte.

Un personnage apparaît dans la liste après sa première connexion avec l'addon (niveau et or mis à jour à chaque connexion). Désactivable dans les options (onglet Global, section Courrier).

### Recherche d'icônes des macros et du gestionnaire d'équipement (Global)

Dans la fenêtre de choix d'icône d'une macro (création ou « Modifier Nom/Icône ») et dans celle du **gestionnaire d'équipement** (création ou modification d'un ensemble d'objets, fiche du personnage), un **panneau « Recherche d'icône »** s'ouvre à sa droite et filtre la grille (en plus du menu « Toutes les icônes » du jeu). La **zone de recherche** permet de chercher :

- par **nom de sort** (en français) : « bouclier divin », « charge »… Les sorts du jeu sont analysés en arrière-plan à la première ouverture de la fenêtre (quelques secondes, progression affichée à côté de la zone) ;
- par **couleur** dominante : rouge, orange, jaune (ou doré), vert, cyan, bleu, violet, rose, marron, noir, blanc, gris ;
- par **forme ou objet** : crâne, croix, épée, flamme, bouclier, potion, étoile… en français ou en anglais (d'après le nom du fichier de l'icône).

Plusieurs mots : l'icône doit correspondre à tous (« crâne vert »). Sous la zone, le nombre d'icônes trouvées.

Filtres (cliquer à nouveau sur un filtre choisi le retire ; « Tout effacer » remet tout à zéro ; tout est remis à zéro à la fermeture de la fenêtre) :

- **Classe** : icônes des sorts de la classe (sorts de base, de spécialisation, talents, talents JcJ ; d'après les tables de données du jeu), plus pour ton personnage celles de son grimoire et de ses talents, et les icônes dont le nom de fichier désigne la classe. Une icône utilisée par plusieurs classes apparaît pour chacune ;
- **Couleur** : icônes où cette couleur domine.

En bas du panneau, **l'icône choisie** et ses mots-clés connus (fichier, couleurs, classe, sorts) ; le bouton « Mots-clés perso… » permet de lui ajouter **tes propres mots-clés**. Désactivable dans les options (onglet Global, section Macros).

Les noms de fichiers, les couleurs et les classes viennent de `Global/IconesData.lua`, généré hors du jeu par `Outils/generer_icones.py` (voir Développement). Le dictionnaire français → anglais est dans `Global/IconesDico.lua` (entrées à compléter librement).

### Bouton du menu du jeu

Dans le menu du jeu (Échap), le bouton **« Boutique »** est remplacé par un bouton **« Elrhac Forever »** (texte jaune doré, contour noir) qui ouvre les options de l'addon. Désactivable dans l'onglet **Interface** (le bouton « Boutique » revient à la prochaine ouverture du menu).

### Barre d'expérience (Barre d'XP)

Reprise de la barre d'XP de **NaowhForever**, à la place de celle de Blizzard (qui est rendue invisible sans décaler les barres d'action ; option pour la garder) :

- **sur la barre** : remplissage en dégradé bleu, puis à sa suite l'**XP des quêtes accomplies** (orange), en option celle des **quêtes en cours** (orange pâle), puis l'**XP de repos** (bleu) ; trois textes (gauche, centre, droite : niveau, XP actuelle / maximum, pourcentage d'XP ou de repos) ;
- **autour de la barre** : huit emplacements (en haut, en bas, sur les côtés) au choix : temps de jeu (total et ce niveau, demandé au jeu sans message dans le chat), durée de session, quêtes accomplies (% ou XP), XP de repos, XP par heure, temps avant le niveau, rythme de progression, XP du familier. Un même texte ne s'affiche qu'à un endroit ; si la place manque, la police rétrécit ;
- **effets** (facultatifs) : brillance, graduations tous les 10 %, pulsation à la remise d'une quête, lueur + étoile quand les quêtes accomplies suffisent pour monter de niveau, flash doré au passage de niveau, détail au survol (XP restante, quêtes, repos, nombre approximatif de monstres à tuer) ;
- textes visibles seulement au survol (ceux autour, ou tous), cachée en combat, affichée ou non au niveau maximum (cachée en champ de bataille / arène), XP du familier de chasseur en fine ligne verte ;
- **session** : reprise après un `/reload` (sauf option) ; **Ctrl + clic droit** sur la barre (ou bouton dans les options) pour en démarrer une nouvelle.

- **apparence** : 7 couleurs réglables (remplissage, quêtes accomplies, quêtes en cours, repos, familier, fond, bordure ; clic droit sur une pastille = couleur par défaut), police, contour des textes (aucun, ombre, contour, contour épais) et texture de la barre (polices et textures de LibSharedMedia proposées si un autre addon la fournit) ;
- **réglages par défaut** : ceux de la barre d'XP que j'utilisais dans NaowhForever (remplissage vert, quêtes accomplies vert foncé, quêtes en cours rouge foncé, repos bleu ; position au centre de l'écran, un peu sous le milieu), recréés ici pour pouvoir supprimer NaowhForever.

Options : onglet **Barre d'XP** ; la case d'activation est aussi dans l'onglet **Interface**. Position : **mode déplacement**. Non repris de NaowhForever : aperçu interactif, rayures sur le repos.

### Mode déplacement

Tous les éléments déplaçables de l'addon (affichage des objets ramassés, barre d'expérience) se déplacent au même endroit, comme avec le mode édition du jeu :

- chaque élément est recouvert d'un **cadre bleu** à son nom : **glisser** pour le déplacer, **clic droit** pour le remettre à sa position d'origine ;
- une **barre d'outils** en haut de l'écran : **grille aimantée** (case à cocher ; les éléments s'alignent sur la grille), **Tout à l'origine**, **Terminer** (ou **Échap**) ; si le mode édition du jeu est ouvert (et suivi), il est fermé aussi.

Pour l'activer : `/ef deplacer`, bouton **Mode déplacement** dans les options (onglet principal, ou section Butin de l'onglet Global), ou automatiquement en ouvrant le **mode édition du jeu** (désactivable dans l'onglet principal des options). Les positions sont communes à tous les personnages.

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

### Fenêtre des métiers redimensionnable (Métiers)

Une **poignée** apparaît dans le coin bas-droit de la fenêtre des métiers :

Dans l'onglet Recettes (mode non réduit), deux poignées :

- **coin bas-droit** : glisser change la **largeur du détail de la recette** (partie droite) et/ou la **hauteur** (liste et détail) selon le sens du mouvement de la souris. **Maj + glisser** : **zoom** proportionnel (de 50 % à 200 %). **Clic droit** : taille et zoom d'origine ;
- **poignée intermédiaire** (trait vertical entre la liste et la recette) : glisser change la **largeur de la liste des recettes** ; la fenêtre s'élargit d'autant et le détail de la recette garde sa largeur. **Clic droit** : largeur d'origine de la liste.

Le contenu suit : les noms de la liste s'affichent en entier dès qu'il y a la place ; dans le détail de la recette, les composants s'élargissent juste assez pour afficher le nom le plus long (cases et prix de l'addon restent alignés en colonne juste après les noms), le nom de la recette s'affiche en entier et la description utilise toute la largeur ; la barres de progression des métiers, en haut, s'élargit avec la fenêtre.

La fenêtre ne peut pas devenir plus petite que sa taille d'origine. Sur les autres onglets et en mode réduit, la poignée du coin ne fait que zoomer.

Le coin haut-gauche reste en place ; taille et zoom sont mémorisés (pour tous les personnages). **Incompatibilité** : l'onglet ajouté par **SkillUpForever** (via la bibliothèque ForeverCore) impose une largeur fixe à la fenêtre ; avec lui, seule la hauteur et le zoom fonctionnent.

Le redimensionnement est traité **fenêtre par fenêtre** (les fenêtres Blizzard ont une mise en page fixe) : seule la fenêtre des métiers est concernée pour l'instant.

### Barres de progression des métiers (Métiers)

Les barres de progression Blizzard de la fenêtre des métiers (onglet Recettes et onglet général) sont remplacées par des barres simples : fond sombre, remplissage d'une couleur unie propre au métier (d'après la teinte des barres Blizzard ; bleu à défaut), texte « Métier : niveau / maximum ».

- **Lisibilité** : le texte est blanc ou noir selon le contraste avec la couleur du métier (règles d'accessibilité WCAG 2) ; sur la partie vide (fond sombre), il reste blanc.
- **Onglet Recettes** : la barre s'étend sur toute la largeur de la fenêtre (elle suit donc l'élargissement), le bouton de lien du métier (bulle de dialogue) restant à sa droite.
- **Onglet général** : chaque barre garde la taille et la place de la barre Blizzard.

Désactivable dans les options (les barres Blizzard reviennent).

### Chance de progresser (Métiers)

Idée reprise de l'addon SkillUpForever :

- **Liste des recettes** : à droite de chaque recette, le % de chance de gagner un point de compétence en la fabriquant, à la couleur de sa difficulté (orange, jaune, vert, gris). Affiché seulement s'il y a la place sans couper le nom.
- **Détail de la recette** : sous le nom, une barre orange / jaune / vert / gris avec les seuils de la recette écrits dessous et un repère à ta compétence (« Vous : 31 »). Affichée seulement si le jeu laisse la place au-dessus des composants.
- **Entraîneur de métier** : le même % en bas à droite de chaque recette proposée, à ta compétence actuelle (à côté de « Requiert : … »).

Règle utilisée : 100 % sous le seuil jaune, 0 % à partir du gris (et au maximum du métier), entre les deux (gris − compétence) / (gris − jaune). La compétence compte les bonus (raciaux…). Les seuils viennent des données du jeu (`Metiers/SeuilsData.lua`, voir Développement) ; le seuil gris donné par le jeu le remplace s'il existe. Le bonus du talent « Working Overtime » n'est pas compté.

Les trois affichages se désactivent séparément dans les options, et sont inactifs tant que **SkillUpForever** est chargé (il affiche déjà la même chose).

### Compréhension des mages (Métiers)

Dans l'infobulle d'un parchemin de mage, la ligne « Compréhension (15) requis » prend la couleur de sa difficulté à ta compétence et le % de chance de gagner un point est écrit à côté (« Compréhension (15) requis - 60 % ») :

- **rouge** : compétence insuffisante, parchemin pas encore lisible ;
- **orange / jaune / vert** : gain possible (100 % en orange, puis de moins en moins) ;
- **gris** : plus aucun gain.

Seuils (compétence requise → jaune / gris) : 1 → 15 / 30, 15 → 50 / 75, 50 → 100 / 200, 175 → 250 / 300 (données du jeu, sorts « Comprehend Scroll » ; le vert est au milieu du jaune et du gris). Même règle de chance que pour les métiers. Ta compétence est lue comme sur la page « Compétences » du personnage ; à défaut, dans le message du chat « Votre compétence en Compréhension augmente jusqu'à N » (mémorisé par personnage, bonus temporaires non comptés).

### Dépeçage dans l'infobulle des PNJ (Métiers)

Avant de tuer une bête, son infobulle indique si elle est dépeçable et la compétence de Dépeçage requise :

- « Dépeçable : Dépeçage 185 - 60 % » : à la couleur de la difficulté (orange, jaune, vert, gris) avec ta chance de gagner un point ;
- « Dépeçable : Dépeçage 185 requis (vous : 150) » en **rouge** : compétence insuffisante ;
- « Non dépeçable » en gris : bête ou draconien qu'on ne peut pas dépecer (araignées…) ;
- le jeu ne dit qu'après la mort si un corps est dépeçable : l'addon s'appuie sur une liste des créatures dépeçables tirée de la base communautaire cMaNGOS (Classic). Pour une créature absente de la liste (nouveauté Forever), il devine d'après le type : « Probablement dépeçable » pour une bête, « Peut-être dépeçable » pour un draconien, rien pour les autres ;
- sur un cadavre, la ligne « Dépeçable » du jeu est remplacée par la nôtre (pas de doublon) ; un cadavre sans cette ligne (pas dépeçable ou déjà dépecé) n'affiche rien.

Compétence requise selon le niveau du PNJ : 1 jusqu'au niveau 10, (niveau − 10) × 10 du niveau 11 au 20, niveau × 5 au-delà. Couleurs : orange jusqu'à requis + 25, jaune jusqu'à + 50, vert jusqu'à + 100, puis gris (règle Classic, non vérifiée sur Forever). Désactivable dans les options (onglet Métiers) ; indépendant de SkillUpForever. Option « seulement si j'ai le métier » (cochée par défaut) : rien sans le Dépeçage.

### Herbes et minerais : compétence requise (Métiers)

Au-dessus de l'herbe ou du minerai le plus proche (sous son nom), et dans l'infobulle au survol, la compétence requise est indiquée :

- « Herboristerie 150 - 60 % » / « Minage 175 - 100 % » : à la couleur de la difficulté (orange, jaune, vert, gris) avec ta chance de gagner un point ;
- « Minage 175 requis (vous : 120) » en **rouge** : compétence insuffisante (« non appris » si tu n'as pas le métier, quand l'option « seulement si j'ai le métier » est décochée).

- **Au-dessus de l'objet** (principe du « Glimmer » de NaowhForever) : l'addon active l'interaction douce du jeu (réglages `SoftTargetInteract` = 3, portée 15 m, tout autour du personnage) ; l'objet que la touche d'interaction prendrait reçoit une barre de nom, sous laquelle le texte s'affiche. Un seul objet à la fois. Tes réglages d'origine sont remis quand l'option est décochée. Rien en combat ; inactif tant que le « Glimmer » de NaowhForever est actif.
- **Dans l'infobulle** : si le jeu y écrit déjà sa ligne de compétence requise, elle est remplacée par la nôtre (pas de doublon) ; sinon la compétence vient d'une table des herbes et minerais Classic (noms français et anglais).

Compétence requise d'un objet : liste des herbes et filons par ID d'objet (`Metiers/RecolteData.lua`, générée), à défaut son nom. Couleurs : orange jusqu'à requis + 25, jaune jusqu'à + 50, vert jusqu'à + 100, puis gris (règle Classic). Les deux affichages se désactivent séparément dans les options (onglet Métiers).

**Seulement si j'ai le métier** (option de l'onglet Métiers, cochée par défaut) : les informations de dépeçage, d'herboristerie et de minage ne s'affichent que pour un métier que le personnage a appris (sur un cadavre, la ligne « Dépeçable » du jeu reste alors telle quelle). Décochée : elles s'affichent toujours.

### Buffs traqués (Sorts et compétences)

Rappel des buffs de classe à entretenir : une **icône** s'affiche à l'écran quand un buff traqué est **absent** (bord rouge, l'icône grandit et rétrécit légèrement en boucle) ou **expire dans moins d'une minute** (bord doré, temps restant). Survol = infobulle du sort. **Clic gauche** sur l'icône : lance le sort sur soi. **Clic droit** : ignore ce buff pour ce personnage pendant une durée réglable (60 minutes par défaut, de 1 à 1440 ; option dans l'onglet Sorts et compétences) : plus de rappel. L'oubli s'arrête plus tôt dès que tu lances le buff (ou qu'il revient en bon état, par exemple lancé par un autre joueur) : le rappel reprend alors normalement. L'état « ignoré n min » apparaît dans la fenêtre de configuration, un clic dessus annule. En combat, le jeu interdit d'ajouter, retirer ou changer ces icônes : seuls leurs textes sont mis à jour (« OK » quand le buff est remis) et elles sont rangées à la fin du combat. Rien quand le personnage est mort, en taxi ou en véhicule. En combat et en champ de bataille, le jeu peut interdire la lecture des auras : l'addon se fie alors aux sorts que tu lances (un buff lancé est considéré comme présent pendant sa durée, apprise quand les auras étaient lisibles ; durée inconnue = jusqu'à ce que les auras redeviennent lisibles) ; un buff retiré pendant ce temps n'est pas vu. Position : **mode déplacement**.

- **Buffs traqués par défaut** (seulement des buffs qu'on lance soi-même, pas de buff passif qui se déclenche tout seul) : Marque du fauve (druide), Intelligence des Arcanes et armure (givre, glace, mage ; mage), Endurance et Feu intérieur (prêtre), Peau / Armure démoniaque (démoniste), une bénédiction et une aura (paladin), un aspect et Aura de précision (chasseur), Bouclier de foudre / d'eau (chaman). Pour un buff à plusieurs sorts (rangs, version de groupe comme Don du fauve, armures exclusives), un seul suffit.
- Un buff de classe n'est surveillé que si le personnage **connaît** l'un de ses sorts (la liste est commune à tous les personnages). Un buff **global**, sans classe (par exemple « Bien nourri » de la nourriture), est surveillé sur tous les personnages ; son icône ne lance rien au clic gauche (il ne vient pas d'un sort qu'on lance). Un buff est reconnu par l'ID ou le **nom** du sort (tous les rangs comptent).
- **Fenêtre de configuration** (bouton « Configurer les buffs traqués » ou `/ef buffs`) : liste des buffs traqués, **triée par classe puis par ordre alphabétique**, les buffs globaux à la fin (case = surveillé ou non, croix = supprimer, classe ou « Global » et « connu » / « non connu » / « surveillé » pour ce personnage) ; case **« Ma classe uniquement »** (cochée par défaut) : seuls les buffs de la classe du personnage connecté et les buffs globaux sont listés, et la recherche ne propose que les sorts de sa classe (sorts de son grimoire, appris ou non, et sorts dont l'icône est celle d'un sort de la classe) et les sorts sans classe ; un sort lié par Maj + clic ou un n° de sort tapé est toujours proposé. Les résultats de la recherche sont triés par classe (la tienne d'abord, « Global » à la fin) puis par ordre alphabétique, avec leur classe affichée ; un buff ajouté prend cette classe (aucune = buff global) ; **ajout** par recherche (nom ou n° de sort : sorts du grimoire d'abord, puis tous les sorts du jeu, analysés en arrière-plan) ou par **Maj + clic sur un sort du grimoire** (ou en glissant le sort sur la zone de recherche) pendant que la fenêtre est ouverte : le sort apparaît en tête des résultats, bouton « Ajouter ». « Rétablir les buffs par défaut » remet ceux qui ont été supprimés (tes ajouts sont gardés).

Désactivable dans les options (onglet Sorts et compétences, « Traquer les buffs de classe », coché par défaut). Pas de buff de guerrier (Cri de guerre ne dure que 2 minutes en combat) ni de voleur (poisons = enchantements d'arme, pas des buffs).

### Options

Accessibles dans **Options → AddOns → Elrhac Forever** :

- **Global** : vente automatique de la camelote, réparation automatique, raccourci de marquage des objets à vendre (même fonctionnement que les raccourcis des options d'addons comme GatherMate2 : cliquer sur le bouton, puis appuyer sur la touche voulue, avec Alt/Ctrl/Maj si besoin ; Alt/Ctrl/Maj + clic gauche ou droit est aussi accepté ; Échap efface le raccourci, cliquer à nouveau annule), nombre d'objets marqués et bouton « Tout démarquer ». Le raccourci ne remplace pas l'action normale de la touche : un avertissement s'affiche si elle en a déjà une (y compris Alt + clic gauche avec Bagnon, qui fait clignoter les objets identiques si son option « Activer Résultat Éclair » est cochée). Section **Dialogue des PNJ** : choix unique automatique, quêtes accomplies rendues en priorité. Section **Butin** : butin rapide, affichage des objets ramassés (argent, camelote, mode déplacement). Section **Courrier** : bouton « Rerolls » de la boîte aux lettres. Section **Macros** : panneau de recherche dans le choix d'icône (macros et gestionnaire d'équipement).
- **Interface** : activation de la barre d'expérience (et bouton vers ses réglages) ; bouton « Elrhac Forever » dans le menu du jeu.
- **Barre d'XP** : tous les réglages de la barre d'expérience (activation, affichage, effets, taille, apparence et couleurs, textes sur et autour de la barre, mode déplacement, nouvelle session).
- **Onglet principal** : boutons vers chaque onglet, bouton **Mode déplacement**, case « Activer aussi avec le mode édition du jeu ».
- **Sorts et compétences** : « Traquer les buffs de classe », bouton « Configurer les buffs traqués » (fenêtre de la liste), bouton **Mode déplacement**, durée de l'oubli d'un buff (clic droit sur son icône, en minutes).
- **Métiers** : activation du coût/gain, déduction des sacs, réouverture de la dernière recette, fenêtre redimensionnable (et retour à la taille d'origine), barres de progression des métiers, chance de progresser (liste, barre des seuils, entraîneur), Compréhension des mages (infobulle des parchemins), dépeçage (infobulle des PNJ), herbes et minerais (au-dessus de l'objet, infobulle), « seulement si j'ai le métier », liste des prix manuels et des sources forcées, remise à zéro des prix appris et des composants ignorés, bouton de diagnostic.

## Commandes

| Commande | Effet |
|---|---|
| `/ef` ou `/elrhac` | Ouvre les options |
| `/ef debug` ou `/efdebug` | Diagnostic de l'affichage coût / gain (fenêtre de texte copiable) |
| `/ef debug pnj` | Affiche (fenêtre de texte copiable) les choix du dernier dialogue de PNJ, celui qui a été fait automatiquement ou la raison pour laquelle rien ne l'a été |
| `/ef debug courrier` | Affiche (fenêtre de texte copiable) le royaume, la faction et le nom retenus pour la liste des rerolls, et tous les personnages enregistrés |
| `/ef metiers` | Ouvre les options sur l'onglet Métiers |
| `/ef deplacer` (ou `/ef move`) | Active / termine le mode déplacement |
| `/ef buffs` | Ouvre la fenêtre de configuration des buffs traqués |
| `/ef debug buffs` | Diagnostic des buffs traqués (fenêtre copiable) : état de chaque buff (connu, présent, temps restant), grimoire, auras du joueur |
| `/ef debug icones` | Diagnostic de la recherche d'icônes (fenêtre copiable) : données chargées, analyse des sorts, structure des fenêtres (macros, gestionnaire d'équipement), premières icônes et leurs mots-clés |
| `/ef debug progression` | Diagnostic de la chance de progresser (fenêtre copiable) : compétence, seuils et chance de la recette affichée, état de la barre, recettes apprises du métier ouvert sans seuils |
| `/ef debug comprehension` | Diagnostic de la Compréhension des mages (fenêtre copiable) : compétence lue et sa source, seuils et chance par palier de parchemin, dernière infobulle traitée, niveaux mémorisés, fonctions « skill » du jeu et textes affichés contenant « Compréhension » |
| `/ef debug depecage` | Diagnostic du dépeçage (fenêtre copiable) : compétence lue et sa source, compétence requise par niveau, calcul pour le PNJ ciblé |
| `/ef debug recolte` | Diagnostic des herbes et minerais (fenêtre copiable) : compétences d'Herboristerie et de Minage lues et leur source, dernier objet reconnu (requis, source, ligne du jeu, notre ligne), affichage au-dessus des objets (réglages SoftTarget, dernière cible), lignes de l'infobulle affichée |
| `/ef debug metiers fenetre` | Diagnostic du redimensionnement de la fenêtre des métiers : 1er appel = démarre l'enregistrement, 2e appel = affiche le rapport (fenêtre copiable) |

## Installation

1. Copier le dossier `ElrhacForever` dans `World of Warcraft/_forever_/Interface/AddOns/`.
2. Lancer (ou relancer) le jeu et activer l'addon dans la liste des addons.

## Dépendances

- **Auctionator** (facultatif mais recommandé) : fournit les prix HDV et son cache de prix marchands. Sans lui, seuls les prix marchands (appris ou saisis) sont disponibles.

## Développement

- `ElrhacForever.toc` ne charge que `Load.xml`, qui liste tous les fichiers Lua dans leur ordre de chargement.
  - Modifier un `.lua` ou `Load.xml` : un `/reload` suffit.
  - Modifier le `.toc` : il faut relancer complètement le jeu.
- Données des icônes (`Global/IconesData.lua`) : générées par `Outils/generer_icones.py` (Python 3 + Pillow) à partir de la liste communautaire des fichiers du jeu (https://github.com/wowdev/wow-listfile/releases, `community-listfile.csv`), des images d'icônes de Wowhead (couleurs dominantes) et de tables de données du jeu exportées par wago.tools (https://wago.tools/db2, classes des sorts : `SkillLineAbility`, `SpellMisc`, `SpecializationSpells`, `ChrSpecialization`, `PvpTalent` et tables des talents `Trait*`). Usage : `python Outils/generer_icones.py <community-listfile.csv> <dossier de cache> Global/IconesData.lua`. Le cache garde les couleurs calculées : une nouvelle exécution ne télécharge que les nouvelles icônes.
- Seuils de difficulté des recettes (`Metiers/SeuilsData.lua`) : générés par `Outils/generer_seuils.py` (Python 3, sans dépendance) à partir de la table `SkillLineAbility` de la version Forever exportée par wago.tools (`https://wago.tools/db2/SkillLineAbility/csv?build=1.60.1.71309`). Usage : `python Outils/generer_seuils.py <SkillLineAbility.csv> Metiers/SeuilsData.lua`. À refaire après un patch du client.
- Créatures dépeçables (`Metiers/DepecageData.lua`) : générées par `Outils/generer_depecage.py` (Python 3, sans dépendance) à partir du dump SQL de la base communautaire cMaNGOS classic-db (https://github.com/cmangos/classic-db, `Full_DB/ClassicDB_1_12_1_z2815.sql.gz`, table `creature_template` : `SkinningLootId`, `CreatureTypeFlags`). Usage : `python Outils/generer_depecage.py <ClassicDB.sql.gz> Metiers/DepecageData.lua`.
- Herbes et filons (`Metiers/RecolteData.lua`) : générés par `Outils/generer_recolte.py` (Python 3, sans dépendance) à partir de la même base cMaNGOS (table `gameobject_template` : verrou de l'objet) et de la table `Lock` du client Forever (https://wago.tools/db2/Lock/csv?build=1.60.1.71309 : compétence requise), plus les nœuds propres à Forever relevés dans NaowhForever. Usage : `python Outils/generer_recolte.py <ClassicDB.sql.gz> <Lock.csv> Metiers/RecolteData.lua`.
- Configuration VS Code fournie (`.vscode/settings.json`) pour les extensions **Lua** (sumneko) et **WoW API** (Ketho).

```
ElrhacForever/
├── ElrhacForever.toc     manifeste (charge Load.xml)
├── Load.xml              ordre de chargement des fichiers
├── Core.lua              namespace, SavedVariable, événements, commandes
├── CopyWindow.lua        fenêtre de texte copiable (diagnostic)
├── Fenetres.lua          redimensionnement des fenêtres (mécanisme commun)
├── Deplacement.lua       mode déplacement des éléments (mécanisme commun)
├── Options/
│   ├── Options.lua       catégorie d'options et sous-onglets
│   ├── Global.lua        onglet "Global"
│   ├── Interface.lua     onglet "Interface"
│   ├── BarreXP.lua       onglet "Barre d'XP"
│   ├── Metiers.lua       onglet "Métiers"
│   └── Sorts.lua         onglet "Sorts et compétences"
├── Interface/
│   ├── BarreXP.lua       barre d'expérience
│   └── MenuJeu.lua       bouton des options dans le menu du jeu (Échap)
├── Global/
│   ├── Marchand.lua      vente de la camelote et réparation chez les marchands
│   ├── Dialogue.lua      choix automatique dans le dialogue des PNJ
│   ├── Butin.lua         butin rapide (fast loot)
│   ├── FluxButin.lua     affichage des objets ramassés
│   ├── Courrier.lua      bouton « Rerolls » de la boîte aux lettres
│   ├── IconesData.lua    noms de fichiers et couleurs des icônes (généré)
│   ├── IconesDico.lua    dictionnaire français -> anglais de la recherche d'icônes
│   └── Icones.lua        recherche d'icônes (macros, gestionnaire d'équipement)
├── Sorts/
│   ├── Buffs.lua         buffs traqués : surveillance et icônes
│   └── BuffsConfig.lua   fenêtre de configuration des buffs traqués
├── Outils/
│   ├── generer_icones.py génère Global/IconesData.lua (hors jeu)
│   ├── generer_seuils.py génère Metiers/SeuilsData.lua (hors jeu)
│   ├── generer_depecage.py génère Metiers/DepecageData.lua (hors jeu)
│   └── generer_recolte.py  génère Metiers/RecolteData.lua (hors jeu)
└── Metiers/
    ├── Prix.lua          sources et formatage des prix
    ├── CoutCraft.lua     coût / gain dans la fenêtre des métiers
    ├── DerniereRecette.lua  rouvre la dernière recette consultée
    ├── Fenetre.lua       fenêtre des métiers redimensionnable
    ├── BarreRang.lua     barres de progression des métiers
    ├── SeuilsData.lua    seuils de difficulté des recettes (généré)
    ├── Progression.lua   chance de progresser (liste + barre des seuils)
    ├── Entraineur.lua    chance de progresser chez l'entraîneur de métier
    ├── Comprehension.lua Compréhension des mages : infobulle des parchemins
    ├── DepecageData.lua  créatures dépeçables ou non (généré)
    ├── Depecage.lua      dépeçage : infobulle des PNJ
    ├── RecolteData.lua   herbes et filons : compétence requise (généré)
    └── Recolte.lua       herbes et minerais : au-dessus de l'objet + infobulle
```
