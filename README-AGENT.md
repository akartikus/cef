# Chaussettes en fuite : document de référence pour l'application mobile

Ce document s'adresse à l'agent (ou au développeur) qui réalisera l'application. Le kit contient toutes les images, la police, les données des cartes et des maquettes. Il ne contient aucun code.

**Outils choisis :** Godot 4 pour l'application, Cloudflare pour le jeu en ligne. Le détail est dans `GODOT-AND-SERVER.md`, à lire après ce document.

**Ta mission :** réaliser un jeu mobile iOS et Android, en français, en portrait, fidèle aux règles et aux images de ce kit.

**C'est un vrai jeu de cartes physique.** L'application en est la version mobile : on joue comme autour d'une table, sans bouton de validation ni compteur qui n'existerait pas sur la table.

**Ordre de priorité en cas de doute :** `RULES.md` (les règles de l'auteur, qui remplacent tout ce qui les contredit, maquettes comprises), puis ce document, puis `data/`, puis les maquettes. Si une règle manque, regarde la partie 10, puis demande à l'auteur. N'invente pas de règle.

## 1. Le jeu en bref

- 2 à 6 joueurs. Chacun a 6 chaussettes devant lui, face cachée pour tout le monde, lui compris. On ne voit une chaussette que lorsque son propriétaire la montre.
- On pose des questions fermées (« Est-ce une chaussette à fleurs ? ») et on note les réponses avec des marqueurs.
- Le premier qui pose 2 paires gagne.
- Ton du jeu : drôle, léger, chaleureux. Phrases courtes. Pas d'emoji.

## 2. Le matériel

Données exactes dans `data/cards.json`. Total : 97 cartes.

| Cartes | Nombre | Détail |
|---|---|---|
| Familles | 30 | 6 de chaque : À rayures, À fleurs, De nuit, À croquer, De sport |
| Passepartout | 3 | appartient aux 5 familles |
| À trous | 6 | n'appartient à aucune famille |
| Double face | 10 | une par combinaison de 2 familles |
| Vol | 26 | carte Action |
| Double nœud | 14 | carte Action |
| Courant d'air | 8 | carte Action |

Marqueurs : 5 familles, 2 faces (OUI ou NON). Quantité illimitée dans l'application.

Le champ `families` suffit pour calculer toutes les réponses :

- **Réponse à une question sur la famille F :** OUI si F est dans `families`, sinon NON.
- **Paire valide :** les deux chaussettes ont au moins une famille en commun.

Cette seule formule couvre tous les cas : deux Passepartout font une paire, une À trous n'en fait jamais.

## 3. Mise en place

1. Mélanger les 49 chaussettes. En donner 6 à chaque joueur, en ligne, face cachée pour tout le monde.
2. Écarter les chaussettes restantes. Personne ne les voit et elles ne servent plus.
3. Donner à chaque joueur 3 Vols, 1 Double nœud et 1 Courant d'air.
4. Mélanger 18 cartes : 8 Vols, 8 Doubles nœuds et 2 Courants d'air. Chaque joueur en pioche 3, en secret.
5. Écarter le reste. Il n'y a plus de pioche en cours de partie.

## 4. Le tour de jeu

Le joueur fait **une seule** des 4 possibilités, puis c'est au joueur suivant.

### Demander

1. Il choisit une de ses chaussettes, puis une famille. La chaussette est montrée en grand à tous les autres, pas à lui, pendant la question, puis elle se cache. L'application ne la réaffiche jamais.
2. L'application répond toute seule OUI ou NON, sans erreur possible.
3. Un marqueur de cette famille se pose sur la chaussette, côté OUI ou côté NON (barré). Tout le monde le voit.

Une chaussette peut porter plusieurs marqueurs.

### Proposer une paire

1. Il choisit deux de ses chaussettes. Les autres les voient, pas lui.
2. **Paire valide :** les deux cartes se posent devant lui, visibles par tous. Elles restent face visible à leurs places jusqu'à la fin, et ne servent plus.
3. **Paire fausse :** les cartes reviennent à leur place, cachées pour tous. Il passe 2 tours la 1re fois, 3 tours la 2e fois, puis 4 tours à chaque nouvelle erreur. Le compte est propre à chaque joueur.

### Voler

1. Il joue une carte Vol, choisit une de ses chaussettes et une chaussette d'un adversaire.
2. L'adversaire visé peut annuler avec un Double nœud (voir plus bas).
3. Sinon, les deux chaussettes échangent leur place, sans que personne les regarde. **Les marqueurs suivent leur chaussette.**

On ne peut pas viser une place vide ni une paire déjà posée. On peut voler un joueur qui passe ses tours.

### Espionner

1. Il joue un Courant d'air et regarde en secret une de ses chaussettes.
2. Il peut ensuite la marquer ou ne rien dire. S'il la marque, le marqueur doit être vrai : l'application ne propose que des marqueurs vrais.
3. Les autres voient quelle place a été regardée, mais pas le résultat.

### Double nœud

- Ce n'est pas une action de tour. Il se joue uniquement en réponse à un Vol qui te vise, même quand tu passes tes tours.
- Le Vol est annulé. Les deux cartes sont dépensées et rien ne bouge.
- On ne peut pas contrer un Double nœud.

### Cartes Action utilisées

Chaque carte sert une seule fois. Elle reste ensuite visible devant son joueur : tout le monde sait ce qui a été dépensé.

## 5. Fin de partie

- Le premier joueur qui pose sa **2e paire** gagne tout de suite.
- **Blocage :** si plus personne ne peut faire de paire, le joueur qui a le plus de paires gagne.
- Un joueur qui n'a plus de carte Action continue à jouer : il peut toujours demander ou proposer une paire.

## 6. Qui voit quoi (point le plus important)

| Information | Son propriétaire | Les adversaires |
|---|---|---|
| Ses chaussettes en jeu | **Jamais** | **Seulement quand il les montre** (question ou paire proposée) |
| Marqueurs | Oui | Oui |
| Paires posées, tours à passer | Oui | Oui |
| Ses cartes Action en main | Oui | Seulement leur nombre |
| Cartes Action utilisées | Oui | Oui |
| Chaussettes écartées | Non | Non |

- **En ligne, l'appareil d'un joueur ne doit jamais recevoir l'identité de ses propres chaussettes,** et ne reçoit celle d'une chaussette adverse qu'au moment où elle est montrée. Le serveur garde l'état complet, calcule les réponses et envoie à chacun seulement ce qu'il a le droit de voir.
- Quand un Vol aboutit, personne ne voit les chaussettes. À chacun de se souvenir de ce qui lui a été montré et de suivre la chaussette.
- Ne jamais afficher un historique qui rappelle l'identité d'une chaussette.
- Les réactions des joueurs ne doivent pas donner d'indice : pas de discussion libre pendant la partie.
- **Animation de réponse identique dans tous les cas.** Une Passepartout et une chaussette de famille qui répondent OUI ne doivent pas se distinguer, ni par l'image, ni par le son, ni par la durée.

## 7. Écrans

Les 7 maquettes sont dans `mockups/` (1170 × 2532 px, soit 390 × 844 points). Elles montrent la disposition voulue avec 3 joueurs.

| Maquette | Contenu |
|---|---|
| `1-home` | logo, Jouer, Jouer seul, Règles du jeu, réglages |
| `2-lobby` | code de partie, joueurs présents, Inviter, Commencer |
| `3-your-turn` | table de jeu, les 4 boutons d'action |
| `4-ask` | carte choisie, choix de la famille |
| `5-answer` | bulle OUI ou NON, marqueur posé |
| `6-steal` | alerte de Vol, Double nœud ou Laisser faire, temps restant |
| `7-end` | résultat, les 2 paires, Rejouer, Quitter |

Écrans sans maquette, à composer avec les mêmes éléments :

- **Proposer une paire :** comme `4-ask`, avec 2 cartes choisies et sans les familles.
- **Voler, côté voleur :** il choisit sa chaussette, puis celle d'un adversaire. Contour jaune sur les deux.
- **Espionner :** la carte se retourne en grand au centre, puis « Marquer » ou « Ne rien dire ».
- **Règles du jeu :** texte des parties 3 à 5, dans des `interface/panel.png` avec des étiquettes de couleur.
- **Réglages :** son, musique, vibrations.

Disposition de la table :

- Adversaires en haut, une ligne de 6 cartes chacun. Au-delà de 3 adversaires, réduire les lignes ou les faire défiler. Un appui agrandit la ligne d'un joueur.
- Tes 6 chaussettes en bas, toujours sur une ligne et toujours dans le même ordre.
- Une action impossible garde sa place, avec l'image `disabled`.
- Pas de bouton « Valider » : l'action est jouée dès que le choix est complet. « Annuler » reste possible tant qu'il manque une carte ou une famille.

## 8. Images

Toutes les images sont en PNG avec fond transparent, sauf les cartes, les fonds et l'icône. Elles sont en haute définition : les réduire à l'écran, ne jamais les agrandir.

| Dossier | Contenu |
|---|---|
| `images/cards/` | 20 faces, 2 dos et 2 cartes de rappel, 630 × 880 px (WebP). À utiliser dans l'application. |
| `images/cards/large/` | les mêmes en 1260 × 1760 px, pour l'affichage en grand |
| `images/socks/` | 20 personnages détourés, pour les animations |
| `images/markers/` | 5 familles en `-yes` et `-no`, écussons Passepartout et À trous |
| `images/avatars/` | 8 portraits ronds pour les joueurs |
| `images/buttons/` | boutons `action-`, `family-`, `round-`, textes courants, et `blank-` sans texte |
| `images/icons/` | les mêmes symboles, sans bouton |
| `images/interface/` | bulles, panneaux, étiquettes, bannières, contours, compteurs, chronomètre, interrupteurs |
| `images/backgrounds/` | 4 papiers qui se répètent sans raccord visible (1260 × 1760 px) |
| `images/logo/` | logo complet, titre seul, voleur en fuite |
| `images/app-icon/` | icône iOS 1024 px, fond et avant-plan Android |

Règles d'utilisation :

- **États des boutons :** `-normal`, `-pressed` (le bouton s'enfonce), `-disabled`. Les boutons ronds et `blank-` de couleur n'ont pas d'état inactif : utiliser `blank-disabled` ou une opacité de 45 %.
- **Texte des boutons :** il est dessiné dans l'image, en français. Pour un autre texte ou une autre langue, utiliser un bouton `blank-` et écrire par-dessus avec la police.
- **Étirer un cadre :** `panel`, `label-`, `text-field` et `blank-` peuvent être découpés en 9 zones (coins fixes). Marge conseillée : 90 px pour les panneaux, 80 px pour les autres.
- **Chronomètre :** superposer `timer-full` sur `timer` et le rogner par la droite.
- **Coins des cartes :** les images ont des coins droits. Arrondir dans l'application, rayon 5,5 % de la largeur.
- **Dos :** `back-sock` pour les chaussettes, `back-action` pour les cartes Action.
- **Langue :** les noms et les effets sont écrits sur les cartes. Une version étrangère demandera de nouvelles faces.

## 9. Style

Valeurs exactes dans `data/style.json`. Textes dans `data/texts-fr.json`.

- **Dessin :** croquis à l'encre, colorié au crayon. Traits un peu irréguliers.
- **Police :** Atkinson Hyperlegible Bold partout (`fonts/`, licence libre jointe), choisie par l'auteur le 30/12/2026 pour la lisibilité. Les textes dessinés dans les images gardent Gochi Hand. Taille minimale : 16 points.
- **Encre :** brun foncé `#3B2A20`, jamais de noir pur.
- **À éviter :** dégradés, ombres floues, effets brillants, boutons standards du système, mains ou bras sur les chaussettes, écrans surchargés.
- **Accessibilité :** chaque famille se reconnaît à son motif, pas seulement à sa couleur. Garder les libellés pour les lecteurs d'écran. Cibles tactiles d'au moins 44 points.

### Animations

Le kit ne contient pas de fichiers d'animation. Tout se fait en déplaçant, tournant ou agrandissant les images fournies. Les personnages sont des images d'une seule pièce : pas de clignement des yeux ni de bouche qui bouge.

Style : vif, un peu maladroit, avec un léger rebond à l'arrivée. Durées de départ dans `data/style.json`.

| Moment | Ce qu'on voit | Durée | Images |
|---|---|---|---|
| Distribution | les cartes glissent une par une vers chaque joueur, face cachée | 80 ms entre deux cartes | `cards/` |
| Début de ton tour | « À TOI ! » arrive en grossissant, puis reste en place | 300 ms | `interface/your-turn` |
| Bouton touché | l'image passe de `normal` à `pressed`, puis revient | 100 ms | `buttons/` |
| Chaussette choisie | la carte monte un peu, le contour jaune apparaît | 150 ms | `interface/selection-outline` |
| Réponse OUI ou NON | la bulle grossit, reste, puis disparaît | 1200 ms | `interface/bubble-yes`, `bubble-no` |
| Marqueur posé | il tombe sur la carte avec un petit rebond | 250 ms | `markers/` |
| Paire réussie | les deux cartes se retournent face visible et restent à leur place | 1200 ms | `cards/` |
| Paire fausse | les deux cartes, montrées aux autres, reviennent face cachée et tremblent, puis le compteur de tours apparaît | 500 ms | `interface/turns-to-skip-` |
| Tour passé | le compteur fait un petit saut et baisse de 1 | 300 ms | `interface/turns-to-skip-` |
| Vol annoncé | le voleur traverse l'écran en courant, puis l'alerte s'ouvre chez la cible | 700 ms | `logo/runaway`, `interface/panel` |
| Vol réussi | les deux cartes se croisent avec leurs marqueurs | 600 ms | `cards/` |
| Double nœud | le nœud tombe sur la carte Vol, qui tremble puis va avec les cartes utilisées | 700 ms | `icons/double-knot`, `cards/steal` |
| Espionner | la carte grandit au centre, se retourne, reste visible, puis se cache | 350 ms, 3 s de regard (4 s en solo), 350 ms | `cards/large/` |
| Chaussette montrée | la carte d'un adversaire s'affiche en grand avec la question, puis se cache | 4 s | `cards/large/` |
| Victoire | la bannière descend, les 4 cartes gagnantes arrivent en sautillant | 1000 ms | `interface/banner-won` |
| Défaite ou égalité | la bannière descend doucement | 600 ms | `interface/banner-lost`, `banner-draw` |
| Accueil | les chaussettes du logo se balancent lentement | en boucle, 2 s | `logo/title-only`, `socks/` |

**Les animations ne doivent rien révéler :**

- **Vol réussi :** les deux cartes voyagent face cachée.
- **Espionner :** les autres joueurs voient seulement la carte se soulever, face cachée.
- **Paire fausse et question :** ne jamais montrer les faces à leur propriétaire.
- **Réponse :** même mouvement et même durée pour toutes les chaussettes.

**Confort :** un appui accélère les animations, sauf le temps pour réagir à un Vol. Si le téléphone demande de réduire les animations, les remplacer par un simple fondu.

**Sons :** le kit n'en contient pas. À prévoir : carte retournée, marqueur posé, OUI, NON, Vol, Double nœud, paire, victoire, défaite, musique légère.

## 10. Choix à confirmer avec l'auteur

Les règles du jeu de cartes ne disent rien sur ces points. La colonne du milieu donne une valeur de départ raisonnable, pas une décision de l'auteur.

| Point | Valeur de départ | Pourquoi |
|---|---|---|
| Qui commence | tirage au sort | juste et rapide |
| Temps pour jouer un Double nœud | 10 secondes, puis « Laisser faire » | évite de bloquer la partie |
| Alerte de Vol si la cible n'a plus de Double nœud | afficher la même attente courte aux autres | sinon ils devinent sa main |
| Temps pour jouer son tour | 30 secondes, en ligne comme en local ; à la fin, le tour est passé | rythme |
| Blocage | plus aucune paire possible dans la ligne d'aucun joueur, et plus aucun Vol en main | un Vol peut encore créer une paire |
| Égalité lors d'un blocage | victoire partagée | la règle ne tranche pas |
| Joueur déconnecté en ligne | ses tours sont passés après 30 secondes, et un Vol contre lui réussit après 10 secondes ; il peut revenir à tout moment | simple, et la partie continue |
| Partie sur un seul téléphone | « Passe le téléphone à... » entre les tours | l'écran de chacun est secret |

## 11. Robots pour « Jouer seul »

Un robot ne doit utiliser que ce qu'un joueur aurait le droit de voir (partie 6).

Principe qui a bien fonctionné en simulation :

1. Retenir les chaussettes qu'on lui a montrées et les suivre quand elles changent de place. Pour les autres, garder la liste des cartes possibles d'après les marqueurs.
2. Calculer la chance de réussite de chaque paire.
3. Si une paire atteint environ 70 %, la proposer.
4. Sinon, si un Vol donne environ 70 % de chances de faire ensuite une paire, voler.
5. Sinon, utiliser le Courant d'air sur la chaussette la plus incertaine.
6. Sinon, poser la question qui apprend le plus.

Le niveau se règle avec le seuil : un robot facile propose dès 40 % et oublie des informations.

Repères de ces simulations, entre robots seulement, faites avec 6 cartes Action par joueur (la donne est passée à 8 le 30/12/2026, ils ne valent donc plus) :

| Joueurs | Tours par joueur | Vols tentés | Vols contrés |
|---|---|---|---|
| 2 | 13 | 4 | 58 % |
| 3 | 9 | 7 | 54 % |
| 4 | 8 à 9 | 10 | 51 % |
| 5 | 8 | 13 | 49 % |
| 6 | 8 | 16 | 47 % |

Le jeu n'a pas encore été testé avec de vrais joueurs : garder les réglages (durées, pénalités, nombre de cartes) faciles à modifier.

## 12. Ordre de réalisation conseillé

1. Règles seules, sans image.
2. Table de jeu et partie contre des robots.
3. Accueil, règles du jeu, fin de partie, sons.
4. Tests avec de vrais joueurs.
5. Partie en ligne avec un code, puis publication.

Le découpage précis, avec les validations, est dans la partie 9 de `GODOT-AND-SERVER.md`.

Ne pas ajouter sans demander : publicité, achats, comptes obligatoires, classement, nouvelles cartes.

## 13. Vérifications attendues

Ces points décrivent le comportement voulu. Décision de l'auteur : ne pas les transformer en tests automatiques.

Les réponses et les paires attendues sont aussi dans `data/test-cases.json`.

- 49 chaussettes et 48 cartes Action au départ, jamais de doublon ni de perte.
- Chaque joueur a 8 cartes Action : 3 à 6 Vols, 1 à 4 Doubles nœuds et 1 à 3 Courants d'air.
- Passepartout : OUI aux 5 questions. À trous : NON aux 5 questions. Double face : OUI à 2 questions sur 5.
- Paires valides : À fleurs + À fleurs, Passepartout + Passepartout, Passepartout + De nuit, À fleurs + Double face À fleurs / De nuit, deux Double face avec une famille commune.
- Paires refusées : À fleurs + De nuit, À trous + À trous, À trous + Passepartout, deux Double face sans famille commune.
- Aucune animation ne montre à un joueur la face de ses chaussettes, sauf Espionner et une paire réussie. Les chaussettes des autres ne se voient que pendant une question ou une paire proposée.
- Trois erreurs, puis une quatrième : 2, 3, 4 et 4 tours à passer.
- Après un Vol, chaque marqueur est encore sur sa chaussette d'origine.
- Un joueur qui passe ses tours peut quand même jouer un Double nœud.
- Les données envoyées à l'appareil d'un joueur ne contiennent jamais ses chaussettes cachées.

## 14. À savoir avant de publier

- Les illustrations ont été faites avec l'aide d'une IA. Vérifier les règles de déclaration de chaque boutique.
- La police Atkinson Hyperlegible a sa propre licence : garder `fonts/LICENSE-AtkinsonHyperlegible.txt` dans l'application.
- Vérifier que le nom « Chaussettes en fuite » est libre avant la publication.
