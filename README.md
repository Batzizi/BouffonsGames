# Bouffons Games

Hub de mini-jeux en ligne entre potes.

- **Roland Gamos** (`jeux/roland-gamos/`) : chaîne de feats rap, vérifiés via Deezer, vote des joueurs sinon.
- **Casting** (`jeux/casting/`) : mode Acteurs (ont joué ensemble) ou Films (acteur commun), vérifié via Wikidata, vote sinon.
- **Undercover** (`jeux/undercover/`) : mots secrets, indices, votes, Mr White en option.
- **Blind Test** (`jeux/blind-test/`) : extraits Deezer de 30 s joués en même temps pour tous, trouver l'artiste et le titre (1 point chacun, +1 au premier). Thèmes Rap FR, Rap US, Hits, Mélange. Jouable seul.
- **Plus ou moins** (`jeux/plus-ou-moins/`) : deux cartes, une question (fans Deezer, âge des stars, population, transferts, prix, box-office). 3 vies, 10 s par question, le dernier en vie gagne. Jouable seul (record). Fonction serveur `plus-ou-moins`, tables `pm_parties` / `pm_secrets`.

## Structure
- `index.html` : page d accueil (grille des jeux)
- `css/commun.css`, `js/config.js`, `js/compte.js` : style et comptes partagés
- `js/chaine.js`, `css/chaine.css` : moteur commun des jeux en chaîne (chaque page fixe `window.CHAINE`)
- `jeux/<jeu>/` : un dossier par jeu
- `supabase/` : schéma SQL et fonctions serveur (déjà déployés sur le projet Supabase)
