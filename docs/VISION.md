# RELAY — vision 2 (1er janvier 2027)

> Rédigée à la demande de l'utilisateur, relue par une seconde session, et retenue le 1er janvier 2027. L'ancienne vision du 9 juin 2026 reste lisible dans
> l'historique git : `git show 2e5f880:docs/VISION.md`. Les renvois « VISION §… » des autres documents visent cette ancienne version.

## La réponse courte
**Garder le cœur, resserrer la promesse.** RELAY a été écrit pour des modèles qui oubliaient tout. Les modèles et leurs outils savent maintenant relire
un projet et garder une mémoire. Ils ne savent toujours pas, seuls, **respecter dans la durée ce qu'un humain a décidé, ni prouver ce qu'ils affirment**.

## La promesse
> **Vos décisions survivent aux séances, aux modèles et aux versions.**
> RELAY les note avec leur raison, les remet sous les yeux de l'IA avant qu'elle propose, et vérifie ce qui peut l'être avant chaque commit.

On ne promet pas d'« empêcher » l'IA d'oublier : RELAY ne contrôle pas ce qu'elle fait entre deux commits.

## Ce qu'on garde
Décision → Documentation → Validation → Transmission → Reprise · ancrage métier · des fichiers texte dans git, sans serveur · gardes qui bloquent les
secrets et les motifs interdits · aucune règle ajoutée sans en peser le coût.

## Ce que nos séances ont appris
| Constat | Ce qu'on en fait |
|---|---|
| La reprise a grossi jusqu'à 107 Ko : RELAY coûtait les tokens qu'il devait économiser | Elle est pesée. **Le poids lu à l'ouverture devient la première mesure** |
| Une décision codée manquait dans la version en ligne | Une décision a un état : décidée, codée, en ligne |
| Un bouclier est resté éteint sans que personne le voie | Chaque contrôle a un cas qui doit échouer et un cas qui doit passer |
| Deux sessions d'IA travaillent ensemble | Une demi-page de règles, pas un système (`REGLES_A_PLUSIEURS.md`) |

## En pause
Nouveaux rôles (dette, accueil, version, conformité), notes des rôles sur 10, site web, communauté, autres adaptateurs. Rien n'est supprimé.

## À corriger dans l'ancien texte
- « 20 / 45 / 65 % » et « 8,5 à 9 sur 10 » : des estimations de l'auteur, à présenter comme telles.
- « Aucune alternative n'existe » : jamais vérifié, à retirer.
- Un hash prouve qu'un commit existe, pas que l'affirmation est vraie. La preuve, c'est le résultat vu en marche.

## Les trois prochains pas
1. **1.27.0** : alléger et rendre les alertes justes (prête).
2. **Un petit plugin** : noter une décision, prévenir avant d'aller contre, préparer la reprise. Rien d'autre.
3. **La preuve qui manque** : une personne extérieure, cinq séances, sans aide. Pas de lancement avant.

## Comment savoir si on a tort
Après cinq séances de cette personne : a-t-elle repris sans réexpliquer ? RELAY a-t-il arrêté au moins une contradiction réelle ? Si les deux réponses
sont non, RELAY reste notre outil interne et on n'investit plus dans sa diffusion.
