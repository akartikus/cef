---
name: socks-step
description: À utiliser pour commencer, terminer ou reprendre une étape de réalisation du jeu Chaussettes en fuite, ou pour mettre son serveur en ligne.
---

# Réaliser une étape

Les 7 étapes sont dans la partie 9 de `GODOT-AND-SERVER.md`.

## Commencer

1. Lire `PROGRESS.md` à la racine. S'il n'existe pas, le créer avec : étape en cours, décisions de l'auteur, problèmes connus.
2. Vérifier que l'étape précédente est validée par l'auteur. Sinon, s'arrêter et lui demander.
3. Avant l'étape 1, faire confirmer les points de la partie 10 de `README-AGENT.md`, en une seule liste de questions courtes. Noter les réponses dans `PROGRESS.md`.
4. Annoncer en quelques lignes ce que l'étape va produire.

## Pendant

- Ne rien ajouter qui appartient à une étape suivante.
- Pas de tests automatiques ni de simulations.
- Après un changement des règles, des vues, des robots ou du serveur, suivre `socks-secrecy`.
- Pour un écran ou une animation, suivre `socks-screen`.

## Terminer

1. Vérifier que tout est en place : le projet se lance sans erreur, et les écrans demandés sont là.
2. Mettre `PROGRESS.md` à jour.
3. Dire à l'auteur : ce qui marche, comment l'essayer pas à pas, et la décision attendue.
4. Attendre sa validation.

## Mettre le serveur en ligne

1. Le serveur se lance en local avec `wrangler dev`.
2. Dire ce qui va changer et sur quelle adresse, de test ou publique. Attendre un oui clair.
3. L'auteur se connecte lui-même avec `wrangler login`.
4. Mettre en ligne sur l'adresse de test d'abord, y jouer une partie à deux appareils, puis redemander pour l'adresse publique.
