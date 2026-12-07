# La Bombe des mots

Version à la Bomb Party : une syllabe s'affiche sur la bombe, le joueur qui la tient tape un mot qui **contient** cette syllabe.
Mot valide : la bombe passe au suivant avec une nouvelle syllabe. La mèche a une durée cachée (12 à 28 s, au moins 3 s par joueur) ;
si elle explose, celui qui tient la bombe perd une vie. Utiliser toutes les lettres de A à V (sauf K) rapporte une vie. Dernier en vie gagne.

- Serveur : `supabase/31_bombe.sql` (fonction `public.bombe`, tables `bb_*`), dictionnaire de 323 000 mots dans `bb_mots`
  (liste Gutenberg d'OpenLexicon, conjugaisons et pluriels compris) et syllabes jouables dans `bb_syllabes`.
- Page : `index.html`, `bombe-des-mots.js`, `bombe-des-mots.css` (squelette commun `js/partie-commune.js`).
- La saisie du joueur s'affiche en direct chez les autres (Realtime broadcast, rien n'est stocké).
