# Réaliser l'application avec Godot et Cloudflare

Ce document complète `README-AGENT.md`, à lire en premier. L'autre document dit **quoi** faire. Celui-ci dit **comment**.

## 1. Choix techniques

| Sujet | Choix |
|---|---|
| Application | Godot 4, dernière version stable, édition standard |
| Langage | GDScript, avec types indiqués partout |
| Rendu | Compatibility (2D, vieux téléphones et web) |
| Première version | Android, partie contre des robots, sans internet |
| Ensuite | jeu en ligne, iPhone, puis web |
| Serveur | Cloudflare Workers et Durable Objects, en TypeScript |

L'auteur a déjà un compte Cloudflare. Il est seul sur le projet : préférer la solution la plus simple, sans module payant ni extension inutile.

Ce guide n'a pas été essayé dans Godot. En cas de différence, la documentation officielle de la version installée a raison.

## 2. Réglages du projet Godot

| Réglage | Valeur | Raison |
|---|---|---|
| `display/window/size/viewport_width` et `viewport_height` | 390 et 844 | 1 unité = 1 point des maquettes |
| `display/window/stretch/mode` | `canvas_items` | images et textes nets sur tous les écrans |
| `display/window/stretch/aspect` | `expand` | s'adapte aux écrans longs et aux tablettes |
| `display/window/handheld/orientation` | portrait | |
| `rendering/renderer/rendering_method` et sa variante `.mobile` | `gl_compatibility` | |
| `rendering/textures/canvas_textures/default_texture_filter` | Linear Mipmap | les images sont grandes et affichées en petit |
| `rendering/textures/vram_compression/import_etc2_astc` | activé | demandé pour l'export mobile |

- **Import des images :** compression Lossless et **Mipmaps activés**. Sans eux, les traits au crayon scintillent quand la carte est petite.
- **Zone sûre :** décaler le haut et le bas selon `DisplayServer.get_display_safe_area()`, en convertissant les pixels de l'écran en unités du jeu. Les fonds, eux, vont jusqu'aux bords.
- **Tablette :** garder le contenu centré, 480 unités de large au maximum.

## 3. Organisation du projet

Créer `project/` (Godot) et `server/` (Cloudflare) dans le dossier du kit, à côté des images d'origine.

```
project/
  images/  data/  fonts/     copiés depuis le kit, sans renommer
  sounds/
  rules/                        logique pure, aucun nœud, aucune image
    game.gd                    état complet et règles
    player_view.gd                ce qu'un joueur a le droit de voir
    robot.gd                     reçoit une view, rend une action
  referee/
    local_referee.gd             contre des robots, sur le téléphone
    online_referee.gd          parle au serveur
  scenes/
    home, lobby, table, end, rules, settings
    components/ card, marker, player_line, button, bubble, steal_alert
  theme/socks.tres
```

**La règle d'architecture à respecter :** la table de jeu ne connaît jamais l'état complet. Elle envoie des intentions à un arbitre et reçoit des vues filtrées et des événements. Les deux arbitres ont la même interface. Ainsi :

- passer au jeu en ligne ne change pas les écrans ;
- un robot ne peut pas tricher ;
- aucune chaussette cachée ne s'affiche par erreur.

Pour `game.gd`, passer la graine du hasard en paramètre : une partie peut être rejouée à l'identique pendant les tests.

## 4. Construire l'interface

| Élément | Nœud Godot | Remarque |
|---|---|---|
| Boutons du kit | `TextureButton` | `-normal`, `-pressed` et `-disabled` vont dans normal, pressed et disabled. Activer `ignore_texture_size`, et garder les proportions |
| Cartes, bulles, avatars | `TextureRect` | taille fixée par la scène, proportions gardées |
| Panneaux étirés | `NinePatchRect` | voir ci-dessous |
| Fonds | `TextureRect` en mode répétition (tile) | un carreau mesure 315 × 440 unités à l'écran |
| Textes | `Label` avec le thème | police `AtkinsonHyperlegible-Bold.ttf`, encre `#3B2A20` |
| Chronomètre | `TextureProgressBar` | `timer` dessous, `timer-full` dessus |

- **Panneaux étirés :** `NinePatchRect` dessine les coins à la taille de l'image, donc beaucoup trop gros. Donner au nœud 3 fois la taille voulue et une échelle de 0,33. Les marges du document principal sont en pixels de l'image.
- **Fonds répétés :** même méthode, l'image fait 4 fois la taille affichée. Donner au nœud 4 fois la taille voulue et une échelle de 0,25.
- **Coins arrondis des cartes :** un petit shader `canvas_item` partagé par toutes les cartes, rayon 5,5 % de la largeur.
- **Bouton retour d'Android :** gérer `NOTIFICATION_WM_GO_BACK_REQUEST`. En pleine partie, demander confirmation.
- **Accessibilité :** remplir le nom d'accessibilité des boutons dessinés, si la version de Godot le permet. Sinon, garder un vrai texte caché.
- **Données :** lire `cards.json`, `texts-fr.json` et `style.json`. Ne pas recopier les valeurs dans le code. Ajouter `*.json` au filtre des fichiers à exporter, puis vérifier sur un vrai téléphone.

## 5. Animations

La liste, les durées et les règles de secret sont dans la partie 9 du document principal. Pour les réaliser :

- **Déplacer, grossir, trembler :** `create_tween()`. Rebond à l'arrivée avec `TRANS_BACK` et `EASE_OUT`.
- **Retourner une carte :** réduire `scale.x` jusqu'à 0, changer l'image, revenir à 1. Placer le pivot au centre de la carte.
- **File d'événements :** jouer les animations l'une après l'autre, dans l'ordre reçu. Ne pas accepter d'action avant la fin de la file.
- **État final :** après chaque animation, replacer les éléments d'après la dernière vue reçue. Une animation coupée ne doit rien laisser de travers.
- **Animations réduites :** ajouter un interrupteur dans les réglages, qui les remplace par un fondu.
- **Vibration :** `Input.vibrate_handheld()`, courte, pour un Vol et une paire. Désactivable.

## 6. Robots

- Ils tournent sur le téléphone, dans `robot.gd`, avec une vue filtrée comme seule entrée.
- Attendre 0,8 à 1,5 seconde avant leur action, pour qu'on puisse suivre.
- Pour un Double nœud, attendre toujours une durée du même ordre, que le robot en ait un ou non.
- Si le calcul ralentit l'image, le faire dans un `WorkerThreadPool`.

## 7. Le serveur Cloudflare

À faire seulement quand la partie contre des robots est validée par l'auteur.

**Principe :** une partie = un Durable Object, retrouvé par son code. Il mélange, garde les cartes secrètes, applique les règles et prévient les joueurs.

- **Un Worker** crée les parties et dirige chaque joueur vers la bonne salle.
- **Un Durable Object** par partie, avec stockage SQLite (`new_sqlite_classes` dans la configuration), nécessaire pour l'offre gratuite.
- **WebSocket avec hibernation** (`ctx.acceptWebSocket`) : la salle ne consomme rien quand personne ne joue.
- **Sauvegarder l'état après chaque action.** Une salle endormie perd sa mémoire.
- **Délais avec les alarmes** (`setAlarm`), pas avec `setTimeout`. Il n'y a qu'une alarme à la fois : programmer la plus proche.
- **Supprimer la partie** une heure après sa fin, ou après 24 heures sans activité.

### Échanges

Format JSON. Chaque message a un champ `type` et un numéro de version du protocole.

| Du téléphone au serveur | Contenu |
|---|---|
| `create` ou `join` | prénom, avatar, code |
| `start` | rien, réservé au créateur |
| `ask` | place 0 à 5, famille |
| `propose_pair` | deux places |
| `steal` | ma place, joueur visé, sa place |
| `answer_steal` | `double_knot` ou `allow` |
| `peek` | place |
| `mark` | famille, ou rien |
| `rejoin` | jeton du joueur, pour se reconnecter |

| Du serveur au téléphone | Contenu |
|---|---|
| `view` | tout ce que ce joueur a le droit de voir, et à qui de jouer |
| `event` | ce qui vient de se passer, pour l'animation |
| `steal_received` | envoyé à la cible seulement : qui, quelles places, heure limite, Double nœud disponible ou non |
| `card_seen` | envoyé à l'espion seulement |
| `error` | code court et texte à afficher |

### Sécurité

- **Le serveur décide de tout.** Il vérifie que c'est le bon joueur, la bonne place et la bonne carte. Un message invalide ne change rien.
- **Une place cachée est envoyée comme `hidden`, sans aucun identifiant.** Un numéro de carte permettrait de la reconnaître après un Vol.
- **Mélange :** hasard sûr (`crypto.getRandomValues`), sans biais.
- **Code de partie :** 6 caractères, sans 0, O, 1 ni I. Limiter les essais.
- **Jeton :** chaque joueur en reçoit un, long et secret, gardé sur le téléphone.
- **Prénoms :** longueur limitée, affichés comme du texte simple.
- **Données personnelles :** seulement le prénom choisi et l'avatar. Pas de compte, pas d'adresse e-mail.

### Côté Godot

- `WebSocketPeer` avec une adresse `wss://`, et `poll()` à chaque image.
- Au retour de l'application (`NOTIFICATION_APPLICATION_RESUMED`), envoyer `rejoin` et redessiner la table depuis la nouvelle vue.
- Sur Android, activer la permission `INTERNET` dans l'export.
- L'adresse du serveur est dans un seul fichier de configuration, avec une adresse de test et une adresse publique.

### Mise en ligne

- Travailler en local avec `wrangler dev` d'abord.
- L'auteur se connecte lui-même avec `wrangler login`. Ne jamais lui demander son mot de passe ni une clé, et ne jamais en écrire dans le projet.
- **Demander l'accord de l'auteur avant chaque mise en ligne** et avant tout passage à une offre payante.
- Vérifier les limites de l'offre gratuite sur le site de Cloudflare avant l'ouverture au public.

## 8. Vérifications

Décision de l'auteur : pas de tests unitaires, pas de simulations. On vérifie seulement que tout est en place : le projet se lance sans erreur et les écrans ont la bonne allure.

## 9. Étapes et validations

L'auteur valide chaque étape avant la suivante.

1. **Règles.** Rien à voir à l'écran.
2. **Table jouable contre 2 robots,** sans animation. À essayer sur un vrai téléphone Android.
3. **Animations, sons, accueil, règles du jeu, fin.**
4. **De 2 à 6 joueurs,** niveaux de robots, réglages.
5. **Essais avec de vrais joueurs.** Ajuster les règles avant de continuer.
6. **Serveur et jeu en ligne.**
7. **iPhone, puis publication.**

## 10. Publication

- **Android :** export AAB signé. La clé de signature appartient à l'auteur : la sauvegarder hors du projet. La perdre complique toutes les mises à jour.
- **iPhone :** il faut un Mac avec Xcode, ou un service qui en loue un, et un compte développeur Apple payant.
- **Icônes :** `images/app-icon/`. Sur Android, utiliser le fond et l'avant-plan séparés.
- **Poids :** ne pas inclure `mockups/`. Charger `cards/large/` seulement quand on agrandit une carte.
- **Boutiques :** prévoir une page de confidentialité, même courte, et vérifier les règles sur les images faites avec l'IA.
