# Bouffons Games

Hub de mini-jeux en ligne entre potes.

- **Roland Gamos** (`jeux/roland-gamos/`) : chaîne de feats rap, vérifiés via Deezer, vote des joueurs sinon.
- **Casting** (`jeux/casting/`) : chaîne d'acteurs ayant joué ensemble, vérifiée via Wikidata, vote sinon.

## Structure
- `index.html` : page d accueil (grille des jeux)
- `css/commun.css`, `js/config.js`, `js/compte.js` : style et comptes partagés
- `js/chaine.js`, `css/chaine.css` : moteur commun des jeux en chaîne (chaque page fixe `window.CHAINE`)
- `jeux/<jeu>/` : un dossier par jeu
- `supabase/` : schéma SQL et fonctions serveur (déjà déployés sur le projet Supabase)
