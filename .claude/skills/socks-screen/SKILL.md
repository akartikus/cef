---
name: socks-screen
description: À utiliser pour créer ou modifier un écran, un composant ou une animation de Chaussettes en fuite dans Godot, avec les images du kit et les maquettes.
---

# Faire un écran ou une animation

## Avant

1. Ouvrir et regarder la maquette de l'écran dans `mockups/`. S'il n'y en a pas, lire sa description dans la partie 7 de `README-AGENT.md`.
2. Chercher les images dans `images/`. Ne pas en dessiner ni en générer : s'il en manque une, le dire à l'auteur.
3. Lire les parties 2, 4 et 5 de `GODOT-AND-SERVER.md`.

## Construire

- Table calme : fond crème, une seule couleur d'accent (la personne qui joue), boutons neutres avec icône, dos de chaussette à leur couleur d'origine avec un léger bord blanc, blocs adverses sans cadre. Un seul endroit pour les messages : le milieu. Les seules couleurs vives sont les cartes retournées et les familles.
- C'est la version application d'un vrai jeu de cartes physique : on retourne, on pose, on joue sans bouton « Valider », et une bonne paire reste face visible à sa place.
- Chaque joueur, moi compris, a un bloc de couleur unie (sans cadre dessiné), avec de l'air autour des cartes et le prénom sous l'avatar.
- Réutiliser les composants existants avant d'en créer.
- Textes depuis `data/texts-fr.json`, couleurs et durées depuis `data/style.json`.
- Afficher seulement ce que contient la vue du joueur.
- Garder l'écran simple : pas de cadre, d'image ou de texte en plus de la maquette. L'auteur n'aime pas les écrans surchargés.
- Aucun bouton ni police standard de Godot visible.

## Animer

- Suivre le tableau des animations, partie 9 de `README-AGENT.md`.
- Jouer les animations l'une après l'autre, puis replacer tout d'après la dernière vue.
- Prévoir la version sans animation (fondu).
- Vérifier qu'aucune image de l'animation ne montre à un joueur sa chaussette cachée.

## Vérifier

1. Faire une capture de l'écran en 390 × 844 et la regarder à côté de la maquette.
2. Corriger ce qui n'est pas en place, puis le dire à l'auteur. Pas d'autres tests.
