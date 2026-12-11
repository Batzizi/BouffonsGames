# Morpion Foot

Deux joueurs alignent trois footballeurs qui croisent un club en colonne et un critère en ligne. Le mode Classique utilise les sélections ; Mix Foot ajoute clubs, entraîneurs, championnats et vainqueurs de la C1.

Le catalogue contient 257 joueurs, 449 grilles classiques et 720 grilles Mix. Chaque grille admet neuf réponses distinctes, y compris toutes les combinaisons de trois sélections d'une grille classique. Les carrières, prêts inclus, concernent les équipes premières ; le répertoire est volontairement fini et peut être enrichi. Les critères supplémentaires sont des faits positifs vérifiés, pas une liste exhaustive de toutes les carrières possibles.

Le mode sur le même écran utilise `moteur.js` et conserve le match dans la session du navigateur. Les salons en ligne utilisent la fonction Supabase `morpion_foot`, avec contrôle d'appartenance, verrou de ligne, vérification de version et calcul du score côté serveur. Les anciens salons restent compatibles ; les nouveaux appliquent un joueur par grille. La migration additive et les données associées figurent dans `supabase/49_morpion_foot_refonte.sql`.

Les visuels WebP sont servis avec le jeu. Les écussons proviennent de football-data.org, les drapeaux de FlagCDN et les portraits de Wikimedia. Les sources, auteurs et licences sont conservés dans `credits.json` et affichés sur `credits.html`. Huit joueurs sans portrait disponible utilisent une silhouette.

Validation du moteur, des tirages et des références de médias, avec Node.js 22 ou plus récent :

```sh
node jeux/morpion-foot/tests/moteur.test.mjs
```

L'interface respecte la préférence de réduction des animations, propose une recherche au clavier, des fenêtres natives, des libellés accessibles, des sons facultatifs et une disposition adaptée au mobile.
