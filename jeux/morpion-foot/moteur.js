export const LIGNES = [[0,1,2],[3,4,5],[6,7,8],[0,3,6],[1,4,7],[2,5,8],[0,4,8],[2,4,6]];

export function normaliser(texte) {
  return String(texte).normalize("NFD").replace(/\p{M}/gu, "").toLowerCase().replace(/[^a-z0-9]+/g, " ").trim();
}

function melanger(elements) {
  const resultat = [...elements];
  for (let i = resultat.length - 1; i > 0; i--) {
    const j = Math.floor(Math.random() * (i + 1));
    [resultat[i], resultat[j]] = [resultat[j], resultat[i]];
  }
  return resultat;
}

export function nouvellePartie(catalogue, joueurs, precedent = null) {
  const disponibles = catalogue.grilles.filter(g => g.id !== precedent?.grille);
  const grille = disponibles[Math.floor(Math.random() * disponibles.length)];
  if (!grille) throw new Error("Aucune grille disponible.");
  const numero = (precedent?.numero || 0) + 1;
  return {
    id: precedent?.id || "local", code: null, statut: "jeu",
    joueurs, clubs: melanger(grille.clubs), pays: melanger(grille.pays).slice(0, 3),
    grille: grille.id, cases: Array(9).fill(null), tour: (numero - 1) % 2, coups: 0,
    passes: 0, gagnant: null, ligne: [], numero, version: (precedent?.version || 0) + 1,
    scores: precedent?.scores || [0, 0], dernier_evenement: "Le match commence !"
  };
}

export function correspond(joueur, p, cellule) {
  return joueur.pays === p.pays[Math.floor(cellule / 3)] && joueur.clubs.includes(p.clubs[cellule % 3]);
}

export function jouer(p, cellule, joueur) {
  if (p.statut !== "jeu") throw new Error("Le match est terminé.");
  if (!Number.isInteger(cellule) || cellule < 0 || cellule > 8 || p.cases[cellule]) throw new Error("Cette case est déjà prise.");
  const resultat = structuredClone(p);
  const pseudo = p.joueurs[p.tour].pseudo;
  resultat.coups++;
  resultat.version++;
  if (!correspond(joueur, p, cellule)) {
    resultat.tour = 1 - p.tour;
    resultat.passes = 0;
    resultat.dernier_evenement = pseudo + " propose " + joueur.nom + " : les deux critères ne sont pas remplis. Tour suivant.";
    return resultat;
  }
  resultat.cases[cellule] = { equipe: p.tour, id: joueur.id, nom: joueur.nom };
  resultat.passes = 0;
  resultat.dernier_evenement = pseudo + " prend une case avec " + joueur.nom + ".";
  const ligne = LIGNES.find(indices => indices.every(i => resultat.cases[i]?.equipe === p.tour));
  if (ligne) {
    resultat.statut = "finie";
    resultat.gagnant = p.tour;
    resultat.ligne = ligne;
    resultat.scores[p.tour]++;
    resultat.dernier_evenement = pseudo + " aligne trois cases !";
  } else if (resultat.cases.every(Boolean)) {
    resultat.statut = "finie";
    resultat.dernier_evenement = "Match nul, la grille est complète.";
  } else {
    resultat.tour = 1 - p.tour;
  }
  return resultat;
}

export function passer(p) {
  if (p.statut !== "jeu") throw new Error("Le match est terminé.");
  const resultat = structuredClone(p);
  resultat.coups++;
  resultat.version++;
  resultat.passes++;
  resultat.dernier_evenement = p.joueurs[p.tour].pseudo + " passe son tour.";
  resultat.tour = 1 - p.tour;
  if (resultat.passes >= 2) {
    resultat.statut = "finie";
    resultat.dernier_evenement = "Match nul, vous avez passé tous les deux.";
  }
  return resultat;
}
