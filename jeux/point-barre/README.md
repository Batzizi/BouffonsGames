# Point Barre

Jeu de bluff et de déduction : **2 à 5 joueurs + 1 arbitre** (choisi par l'hôte dans le salon).

## Règles

1. Chaque manche, chaque joueur reçoit en secret un perso tiré au sort dans le thème choisi (Mélange, Anime, Super-héros, Jeux vidéo, Dessins animés, Films & séries). Deux persos « leurres » sont ajoutés à la liste des persos en jeu.
2. À tour de rôle, chaque joueur affirme quelque chose sur son perso : « Je suis le plus rapide. »
3. L'arbitre, qui voit tous les persos, donne le point au(x) joueur(s) dont le perso correspond le mieux (ou à personne).
4. En fin de manche, chaque joueur devine le perso des autres : +1 point par bonne réponse. Puis tout est révélé.
5. Le plus de points après la dernière manche gagne. L'arbitre ne compte pas dans le classement.

Réglages : thème, 1 à 3 manches, 1 à 3 affirmations par joueur et par manche, 30 / 45 / 60 s pour affirmer.

## Technique

- Serveur : `supabase/46_point_barre_refonte.sql` (table `ptb_parties`, RPC `point_barre` et `point_barre_secret`). Les persos attribués et les devinettes restent dans le schéma privé `ptb_prive` : un joueur ne reçoit que son perso, l'arbitre reçoit tous les persos.
- Page : `index.html`, `point-barre.js`, `point-barre.css`, sur `js/partie-commune.js` comme les autres jeux.
- L'ancienne version (table `tj_parties`, mode IA) n'est plus utilisée par la page.
