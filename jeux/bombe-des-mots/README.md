# La Bombe des Mots

Jeu de mots pour 2 à 8 joueurs. Crée un salon et partage son code ou son lien. Tous les joueurs commencent avec trois vies. À son tour, le porteur tape un mot français qui commence par le groupe de lettres affiché. Un mot accepté transmet la bombe au joueur suivant. Un mot ne peut être joué qu’une fois par partie. Les accents n’influencent pas la validation.

Le serveur tire une durée cachée de 18 à 34 secondes à chaque allumage. Une transmission garde la même échéance. À l’explosion, le porteur perd une vie et le joueur vivant suivant récupère une bombe fraîche. Le dernier joueur en vie gagne.

Chaque joueur commence avec les mêmes dix lettres. Les mots acceptés cochent les lettres qu’ils contiennent. Après dix lettres, le joueur gagne une vie et reçoit une nouvelle série. La vie bonus peut dépasser les trois vies de départ.

## Installation sur Bouffons Games

Appliquer la migration transactionnelle `supabase/24_bombe_des_mots.sql` au projet Supabase existant avant de publier le jeu sur GitHub Pages. Elle s’appuie sur les tables existantes des joueurs et des invitations et la publication `supabase_realtime`. Elle installe le RPC authentifié, les tables privées, les signaux Realtime réservés aux membres du salon et le lexique dérivé de `jeux/motus/mots.txt`. Aucune Edge Function supplémentaire n’est requise.

Pour vérifier avant publication, ouvrir la page avec deux comptes distincts. Créer le salon, rejoindre, lancer, passer la bombe avec un mot valide et vérifier que seul le porteur peut jouer. Laisser une mèche expirer, vérifier les vies sur les deux écrans puis recharger une session pour vérifier la reprise. La consultation périodique maintient la synchronisation quand Realtime est indisponible.
