# Chrono Mots

Jeu de devinettes vocales pour deux joueurs en coopération ou quatre joueurs en deux équipes. Ouvrir `jeux/chrono-mots/` depuis la racine du site statique. Le jeu réutilise les comptes et les invitations de Bouffons Games.

## Règles des tours

Chaque tour dure 60 secondes à partir du démarrage par l’un des deux joueurs concernés. En duo, les rôles s’inversent à chaque tour. En 2v2, les équipes alternent et, dans chaque équipe, les rôles s’inversent à chaque passage. Si la dernière carte est trouvée avant la sonnerie, le point est attribué, le tour se termine immédiatement et la rotation normale s’applique. La deuxième manche remélange le paquet initial. En fin de partie, le score additionne les deux manches. L’hôte peut relancer avec la même composition et les mêmes réglages en tirant un nouveau paquet.

Une carte passée revient en fin de pile. Quand il en reste une seule, le bouton Passer est désactivé. Les réponses exactes après normalisation ou présentes dans les alias valent un point. La saisie se valide automatiquement après une courte pause. Le respect des indices vocaux relève des joueurs sur Discord.

Après 30 secondes sans actualisation, un joueur est marqué absent. Il peut revenir via le même lien avec le même compte. Le tour en cours se termine à l’heure prévue. En 2v2, l’équipe opposée peut passer le tour d’une équipe incomplète à la transition. En duo, la transition attend le partenaire. Un départ explicite remet les joueurs restants au salon et transfère l’hébergement au besoin. L’hôte peut retirer un joueur absent pendant l’attente dans le salon.

## Supabase et publication

Appliquer `supabase/19_chrono_mots.sql` avec un rôle d’administration sur le projet Bouffons Games. La migration transactionnelle suppose que les migrations existantes des joueurs et des invitations sont installées et que la publication `supabase_realtime` existe. Elle ajoute le schéma privé, le jeu de cartes, le RPC authentifié, le signal Realtime filtré par RLS et la prise en charge du jeu dans les invitations. Aucune Edge Function supplémentaire n’est nécessaire.

Le serveur contrôle le rôle, l’échéance et la version de carte avant de modifier le score. Seul le guide reçoit le mot courant. Les signaux Realtime exposent le code et la version aux membres du salon. Les clients relisent alors leur état individuel. En cas d’indisponibilité de Realtime, ils continuent de le consulter périodiquement.

Après application de la migration, vérifier sur le projet hébergé avec des comptes de test distincts la connexion, les invitations, les événements Realtime, la reconnexion et les vues du guide, du répondant et des spectateurs. Une fois la branche fusionnée et GitHub Pages actualisé, le jeu sera disponible à l’adresse `https://batzizi.github.io/BouffonsGames/jeux/chrono-mots/`.

Chrono Mots est accessible depuis la grille des jeux. Son intégration à l’enchaînement et au classement des sessions multijeux reste distincte.
