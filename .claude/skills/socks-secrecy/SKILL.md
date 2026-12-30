---
name: socks-secrecy
description: À utiliser après un changement des règles, des vues, des robots, des messages ou du serveur de Chaussettes en fuite, pour relire qu'aucune carte cachée n'est envoyée ou affichée. Sans tests.
---

# Garder les cartes secrètes

Références : `RULES.md` et la partie 6 de `README-AGENT.md`. Relire le code modifié, sans écrire de test ni lancer de simulation.

- Une vue ne nomme aucune chaussette en jeu : toutes valent `hidden`.
- `cards_shown` part vers tous les joueurs sauf le propriétaire, `card_seen` vers l'espion seulement.
- Les cartes Action des autres : seulement leur nombre. Les chaussettes écartées ne sortent jamais.
- Un robot reçoit sa vue et ses événements, jamais l'état complet.
- Réponse OUI ou NON et attente après un Vol : même durée dans tous les cas.
