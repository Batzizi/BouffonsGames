# Point Barre

Jeu de déduction pour **trois joueurs et un arbitre humain**. Trois personnages liés par un thème, des affirmations et des points qui servent d’indices. Le catalogue contient 48 trios dans six univers.

## Règles

- Quatre amis rejoignent le salon. L’hôte choisit l’arbitre ; lui seul reçoit les identités.
- À son tour, un joueur propose une affirmation comparative : « Je suis le plus rapide. »
- L’arbitre choisit un ou plusieurs personnages gagnants, ou n’attribue aucun point.
- Chaque verdict gagné rapporte un point. Une bonne identité retrouvée en fin de manche rapporte deux points.
- Trois manches de trois tours par joueur et 45 secondes par tour par défaut. Les réglages permettent 1/3/5 manches, 2/3/4 tours et 30/45/60 secondes.
- Les scores s’additionnent entre manches. Révélations, podium et relance restent dans le même salon. L’arbitre est exclu du classement.

## Interface

- Palette claire : crème, violet, menthe et abricot. Cartes et boutons en relief.
- Illustration dédiée dans `img/jeux/point-barre.webp` : 1200 × 800, optimisée à environ 58 ko ; utilisée sur la liste des jeux et l’accueil.
- Le plateau utilise toute la largeur disponible, jusqu’à 1840 px. L’affirmation, la saisie et les scores sont mis en avant.
- Les indices s’ouvrent dans un panneau latéral à partir de 1100 px ; ils sont repliés par défaut sur les écrans plus petits. Le volet reste accessible dans tous les cas.
- Réglages avancés, rappel des règles et explication facultative de l’arbitre se déplient à la demande.
- Saisie de 24 px sur téléphone, boutons tactiles et animation désactivée lorsque le système demande moins de mouvement.

## Installation et données

1. Appliquer `supabase/45_point_barre.sql`.
2. Servir le site statique ; le jeu est accessible à `/jeux/point-barre/`.

Le mode humain est le réglage serveur par défaut. La page utilise les RPC existantes `triple_jeu` et `triple_jeu_arbitre`. Les identités et les motifs avant révélation restent dans le schéma non exposé `triple_jeu_prive`. L’arbitre obtient ses cartes par la RPC réservée à son compte ; les joueurs ne reçoivent pas les identités secrètes.

La musique est une composition WebAudio originale, jouée après un geste et réglable depuis le contrôle audio.

## Vérification de la refonte

Les contrôles visuels et d’interaction utilisent le vrai HTML, le vrai CSS et les scripts de jeu avec des données simulées sur un serveur local, sans écriture dans la base de production.

Parcours vérifiés : salon incomplet et complet, réglages, envoi d’affirmation, arbitrage et égalité, devinette, révélation, podium et vignette sur la liste des jeux. Mise en page contrôlée à 1440 × 900 et 390 × 844.

Le scénario PostgreSQL existant `tests/serveur.sql` couvre séparément les règles et permissions du serveur dans une transaction annulée.
