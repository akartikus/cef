# Suivi

## Étape en cours

Étapes 1 à 6 validées (étape 6 le 30/12/2026). Étape 7 : pas de publication pour le moment (30/12/2026) ; on allège et on optimise. Aucune mise en ligne sans accord.

Serveur en local : `cd server && npm run dev` (port 8787, visible sur le Wi-Fi). Adresse utilisée par le jeu : `project/server.json` (`test`, puis `public` après mise en ligne). 

Étape 6 : l'auteur a essayé la partie en ligne (téléphone et tablette), « tout semble fonctionner » (30/12/2026). L'adresse publique n'est pas créée (avec accord).

Serveur de test en ligne (30/12/2026) : `socks-server-test`, `wss://socks-server-test.sitraka-b65.workers.dev`, mis à jour par `cd server && npm run deploy:test` (avec accord). Pour rejouer en local, remettre `ws://<adresse du PC>:8787` dans `test` de `project/server.json`.

APK de test : `godot --headless --path project --export-debug Android ../build/socks.apk`

## Décisions de l'auteur (29/12/2026)

- Qui commence : tirage au sort.
- Antivol : 10 secondes, puis « Laisser faire ».
- Cible sans Antivol : les autres voient la même attente courte.
- Temps par tour : 30 secondes, en ligne comme en local ; à la fin, le tour est passé (30/12/2026).
- Demande ou Vol adverse mis en évidence : chaussettes agrandies et entourées, flèche pour le Vol, titre au milieu (30/12/2026).
- Blocage : plus aucune paire possible dans aucune ligne, et plus aucun Vol en main.
- Égalité lors d'un blocage : victoire partagée.
- Joueur déconnecté : tours passés après 30 secondes, un Vol contre lui réussit après 10 secondes, il peut revenir.
- Pas de partie à plusieurs sur un seul téléphone : soit en ligne, soit seul en local contre des robots.
- On peut redemander une famille déjà marquée, et une chaussette peut porter plusieurs marqueurs.
- Plus de tests automatiques, de simulations ni de parties entre robots. On vérifie seulement que tout est en place. Les scripts de test ont été retirés (copie dans `../cef-backup-2026-12-29/removed-tests/`).
- Plus d'essai sur l'émulateur à chaque étape : on teste dans Godot. L'essai sur téléphone se fait à la fin.
- Règles précisées par l'auteur dans `RULES.md` : toutes les chaussettes sont face cachée. Les adversaires ne les voient que lors d'une question ou d'une paire proposée. Personne ne regarde lors d'un Vol.
- Tout est nommé en anglais : code, données, images, fichiers et dossiers, kit compris. Les textes affichés restent en français.

- Mise en page de la table revue à la demande de l'auteur (références `docs/screen/`) : menu tout en haut, un bloc encadré par joueur (bleu à son tour), chaussette montrée en grand au centre. Elle remplace les maquettes 3 à 5.
- C'est un vrai jeu de cartes physique : pas de « Valider », marqueur posé tout seul, bonne paire retournée à sa place, pas de compteur de paires.
- Un bloc de couleur unie par joueur, le mien compris. Prénom sous l'avatar.
- Table allégée à la demande de l'auteur : fond crème, boutons neutres sur une ligne, plus de rangée de cartes Action (leur nombre est sur les boutons et à côté du prénom), messages au milieu.

- Une couleur par action, partout (bouton, message, contour, flèche) : `colors.action` et `colors.action_strong` dans `data/style.json`. Jaune : toi, ton tour, ta sélection. Crème : neutre (30/12/2026).
- Les cartes Action sont une main de cartes en bas à droite, comme à table : toucher un Vol ou le Clin d'œil le joue ; une carte jouée quitte la main. « Demander » et « Proposer une paire » restent des boutons (30/12/2026).

- Revue d'ergonomie (30/12/2026) : nombre de cartes en main à côté de chaque adversaire ; « Quitter » pose la question et met la partie en pause ; « Jouer seul » en tête de l'accueil ; message quand une carte ne peut pas être jouée.

- Messages et fenêtres : un seul composant (`project/scenes/components/sheet.gd`), mêmes marges, tailles 28 / 24 / 20 / 16. Surfaces et boutons crème, un bouton jaune par fenêtre ; la couleur ne sert qu'au contour de l'action en cours et à la famille demandée. Cela remplace la couleur par action sur les boutons et les messages (30/12/2026).

- En ligne : seulement entre amis, pas de robots aux places libres ; le code se copie (pas de menu de partage) (30/12/2026).

## Tutoriel (ajouté le 30/12/2026, à valider)

- « Tutoriel » sur l'accueil : partie guidée contre Léa sur la vraie table, donne et coups écrits d'avance dans `project/referee/tutorial_referee.gd`, textes `tutorial_*` dans `texts-fr.json`. Sans limite de temps, seul le coup demandé est accepté. Une flèche inclinée et un contour corail montrent quoi toucher (`project/images/interface/guide-*.png`, dessinés pour le jeu dans le style des boutons, absents du kit).

## Cartes Action (changement du 30/12/2026)

- Chacun : 3 Vols, 1 Antivol, 1 Clin d'œil, puis 3 cartes piochées dans 8 Vols, 8 Antivols et 2 Clins d'œil (26, 14 et 8 au total ; 97 cartes). Valeurs dans `data/cards.json` (`copies`, `in_draw`, `drawn_per_player`).
- Serveur de test en ligne mis à jour avec la nouvelle donne (30/12/2026).
- Les repères de durée de `README-AGENT.md` (simulations) datent de l'ancienne donne.

## Revue des écrans (30/12/2026, à valider)

- Accueil : « Jouer seul » et « Jouer en ligne », puis Tutoriel, Règles et Réglages en boutons ronds en bas. La roue en haut a disparu.
- Un seul style de bouton principal (crème teinté jaune) ; le niveau des robots se choisit sur des tuiles plates, les boutons dessinés restent pour les actions.
- Règles sur des panneaux plats ; onglet de l'aide actif en jaune ; « ou rejoins tes amis » en ligne ; la main pleine reste dans la marge.

## Police (30/12/2026)

- Atkinson Hyperlegible Bold partout, à la place de Gochi Hand (trop dessinée pour l'auteur). Les textes dessinés dans les images (titre, bannières, noms sur les cartes) gardent l'ancienne.
- Les pages d'aide « Les paires » et « Ton tour » sont du texte (`help_pages` dans `texts-fr.json`), plus des images.

## Dernière repasse des écrans (30/12/2026)

- Messages : lignes équilibrées, sans mot seul en fin (`sheet.gd`). « Cartes jouées » dégagé des chaussettes en surbrillance, marges égales dans les règles et l'aide, ligne agrandie sans vide en bas.

## Cartes Action redessinées (30/12/2026)

- Double nœud devient Antivol, Courant d'air devient Clin d'œil (textes, règles, code : `antitheft`, `wink`). Images découpées dans `images/cards/cartes-action.png`, icône cadenas tirée de la nouvelle carte.
- L'avatar chaussette `double-knot` garde son nom : ce n'est pas la carte.
- Le serveur de test doit être remis en ligne avant de rejouer en ligne avec cette version.

## Consignes du tutoriel en images (30/12/2026)

- Chaque consigne : une phrase courte, puis les touches à faire en images, numérotées par leur ordre (bouton ou carte dans sa couleur, place sur une mini-ligne, famille illustrée). L'étape en cours est surlignée (`components/tutorial_steps.gd`).

## Problèmes connus

- En ligne : ni l'aide ni « Quitter » ne mettent la partie en pause. Si le créateur ferme l'application dans le salon, personne ne peut lancer tant qu'il n'est pas revenu.
- Les règles existent maintenant deux fois, `project/rules/` et `server/src/` : les changer ensemble.
- Le serveur n'a pas de vérification des types (TypeScript n'est pas installé).

- Les petits boutons ont leur propre dessin (`project/images/buttons/*-narrow.png`, absent du kit) : découper le grand dessin laissait une ligne blanche sur le téléphone.
- Essayé sur un seul téléphone (Samsung SM-S931B) : l'auteur n'a rien signalé. Autres tailles d'écran non essayées sur appareil.
- Les maquettes montrent encore les cartes adverses face visible : ne plus les suivre sur ce point.
- Niveaux des robots dans `data/robots.json` (seuil, oubli, Antivol) : valeurs à ajuster en jouant. Le niveau difficile n'oublie rien.
- Durée d'affichage d'une chaussette montrée : 4 s (`shown_card` dans `data/style.json`). Après un Espionner adverse, aucune carte n'est montrée : un message le dit.
- APK de test : environ 40 Mo, pour les appareils 64 bits seulement (`arm64-v8a` ; le 32 bits est retiré avec l'accord de l'auteur) (30/12/2026, avant : 160 Mo). Dans `project/`, les images inutilisées sont retirées (les originaux restent dans `images/`), les autres sont compressées avec perte (0,9) et certaines réduites (`process/size_limit` des fichiers `.import`, jamais sur les cadres étirés). Une image ajoutée depuis le kit suit la compression par défaut. Le jeu est limité à 60 images par seconde. Le logo Godot au démarrage est retiré. L'écran n'est redessiné que lorsque quelque chose change (`run/low_processor_mode`) : fluidité à confirmer sur appareil.
- Nom de paquet provisoire `com.example.socksontherun`, à choisir avant publication.
- Les règles complètes s'ouvrent depuis l'accueil. À la table, le bouton « ? » montre l'aide (cartes de rappel et cartes) et met le jeu en pause ; en ligne, la pause ne sera pas possible (étape 6).
- Sons et musique provisoires, fabriqués pour le jeu (`sounds/`). Réglages (bouton rond sur l'accueil) : sons, musique, vibrations, animations réduites.
- À la fermeture, Godot signale que la musique est encore chargée. Sans effet en jeu.
- À partir de 3 adversaires, les lignes sont plus petites ; un appui sur une ligne l'agrandit (et permet d'y choisir la chaussette à voler).
- Prénoms ajoutés pour les robots : Zoé, Max, Nina.
- Permission Android « vibrer » ajoutée.
- `project/data/` est une copie de `data/`. Les garder identiques.
- Le dossier n'est pas un dépôt git : aucun historique. Copie d'avant le renommage : `../cef-backup-2026-12-29/`.

## Choix d'affichage à confirmer

- Une famille demandée plusieurs fois n'affiche qu'un seul marqueur sur la chaussette.
- Cartes Action utilisées : petites icônes à côté du prénom (absentes des maquettes).
- Prénoms et avatars des robots : ceux des maquettes (Léa, Hugo).

## Environnement

- Godot 4.8 stable et Node 22 installés.
