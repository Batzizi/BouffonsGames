# Île-de-Fortune

Jeu multijoueur de gestion immobilière de Bouffons Games. L’accueil, les profils et les styles de dés réutilisent le site existant. Les faces 3D lisent le skin du lanceur via `BG.perso`.

## Installation et vérification

Sur une base Supabase de test ayant les migrations de Bouffons Games, appliquer dans l’ordre `supabase/35_ile_de_fortune.sql` et `supabase/36_ile_de_fortune_cron.sql`. La première installe le catalogue, les salons privés, le moteur transactionnel et le signal Realtime filtré par RLS. La seconde programme les échéances toutes les cinq secondes, y compris sans navigateur connecté. Vérifier la disponibilité de `pg_cron`, le job `ile-de-fortune-echeances` et une échéance réellement traitée sans onglet avant publication.

Servir le dépôt avec `python3 -m http.server 3000` puis ouvrir `jeux/ile-de-fortune/`. Utiliser une base de test et au moins deux comptes distincts. `tests/moteur.sql` exécute et annule des scénarios isolés de moteur. Les tests locaux avec PGlite simulent uniquement le contexte Auth et la publication Supabase. Les tests navigateur locaux utilisent de vraies transitions SQL avec des profils de test et le rafraîchissement périodique. Vérifier sur Supabase hébergé les accès RLS, la réception Realtime, l’ordonnanceur et les parcours complets avant toute fusion.

## Choix proposés pour validation

- Dette après lancer par vente ou hypothèque. Les contributions d’anniversaire sont traitées successivement.
- Une seule négociation ouverte. Une contre-offre repart pour 20 secondes. Une enchère se termine au départ des autres enchérisseurs ou à la fin globale. Déconnexion constatée après 45 secondes.
- À la fin globale, les offres et enchères en cours sont annulées. Les dettes déjà établies entrent dans le patrimoine.
- Intérêts d’hypothèque arrondis au M supérieur. Un titre transféré conserve son hypothèque. Les titres hypothéqués comptent pour la taille d’un groupe de gares ou de compagnies, avec loyer nul sur le titre visité.
- La revente d’un hôtel exige quatre maisons en stock. En faillite, liquidation du groupe à la moitié du coût de construction et restitution des bâtiments. Abandon hors tour : enchères bancaires à la prochaine transition.
- Taxes, amendes et sorties payées alimentent La Planque. Les frais et travaux sont versés à la banque. Deux tours complets sans action valide entraînent l’exclusion, avec remise en vente libre des titres.
- L’illustration d’accueil et les six pions sont des créations originales. La partie mobile utilise un plateau à défilement horizontal. Le catalogue est défini dans la migration 35 et desservi par le RPC de lecture, commun au moteur et à l’interface.
