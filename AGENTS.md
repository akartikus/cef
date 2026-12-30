# Chaussettes en fuite

C'est un vrai jeu de cartes physique, et on développe sa version application : en cas de doute, faire comme autour d'une vraie table (on retourne, on pose, on joue sans valider) et ne rien ajouter qui n'existe pas sur la table.

Jeu de cartes mobile. Godot 4 (GDScript) dans `project/`, serveur Cloudflare (TypeScript) dans `server/`. Le reste du dossier est le kit d'origine : ne pas le modifier.

## À lire avant de commencer

0. `RULES.md` : les règles de l'auteur. Elles remplacent tout ce qui les contredit, maquettes comprises.
1. `README-AGENT.md` : règles, écrans, images, animations.
2. `GODOT-AND-SERVER.md` : technique, étapes, tests.

## Toujours

- Répondre à l'auteur en français, simplement et brièvement, sans emoji.
- Une seule étape à la fois, validée par l'auteur avant la suivante.
- Ne pas inventer de règle : poser la question.
- Un joueur ne voit jamais ses propres chaussettes cachées, ni à l'écran, ni dans les données reçues, ni dans les journaux. Il ne voit celles des autres que lorsqu'elles sont montrées.
- Lire les valeurs dans `data/`, ne pas les recopier dans le code.
- Demander avant de mettre en ligne, de publier, de dépenser ou d'ajouter une extension.
- Ne jamais demander ni enregistrer un mot de passe ou une clé.
- Dire clairement ce qui n'a pas été testé.
- Code et commentaire toujours en anglais simple et claire
- Noms de fichiers, dossiers, images, champs de données et messages en anglais. Seuls les textes affichés sont en français.
- On développe le jeu, on ne le teste pas : pas de tests unitaires, pas de simulations, pas de parties automatiques entre robots, pas de recherche de parties sans fin ou de fuites par des scripts. Cette règle remplace les demandes de tests des autres documents.
- La seule vérification : tout est bien en place. Le projet s'ouvre et se lance sans erreur, et l'écran modifié a la bonne allure (une capture si utile).
- Pas d'émulateur : l'essai sur téléphone se fait à la fin.

## Skills

- `socks-step` : commencer, terminer ou reprendre une étape.
- `socks-secrecy` : après tout changement des règles, des vues, des robots ou du serveur.
- `socks-screen` : créer ou modifier un écran ou une animation.
