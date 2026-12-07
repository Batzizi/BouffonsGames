import { normaliser, nouvellePartie, jouer, passer } from "./moteur.js?v=1";

const $ = s => document.querySelector(s);
const echapper = s => String(s ?? "").replace(/[&<>"']/g, c => ({ "&":"&amp;", "<":"&lt;", ">":"&gt;", '"':"&quot;", "'":"&#39;" }[c]));
let catalogue, jeu, partieLocale = null, envoi = false, matchAffiche = null;
let celluleChoisie = null, versionChoisie = null, selection = null, propositions = [], indexSuggestion = -1;
const dialog = $("#dialog-joueur");
const champ = $("#champ-joueur");
const etat = () => partieLocale || jeu?.partie;
const monTour = p => !!partieLocale || p.joueurs[p.tour]?.id === jeu?.moi?.id;
const clubs = new Map(), pays = new Map();

function poser(sel, html) {
  const cible = $(sel);
  if (cible.dataset.rendu !== html) {
    cible.innerHTML = html;
    cible.dataset.rendu = html;
  }
}

function rendrePartie(p) {
  jeu.montrer("jeu");
  const cle = p.id + ":" + p.numero;
  if (matchAffiche !== cle) { matchAffiche = cle; window.scrollTo({ top: 0, behavior: "instant" }); }
  const fini = p.statut === "finie";
  if (dialog.open && (fini || versionChoisie !== p.version || !monTour(p))) dialog.close();
  $("#mode-partie").textContent = partieLocale ? "Deux joueurs · Même écran" : "Duel en ligne";
  $("#code-match").textContent = p.code ? "Salon " + p.code : "Match " + p.numero;
  poser("#tableau-score", p.joueurs.map((j,i) =>
    '<div class="equipe equipe-' + i + (!fini && p.tour === i ? ' active' : '') + '" data-joueur="' + echapper(j.id) + '">' +
    '<span class="symbole" aria-label="' + (i ? 'Ronds' : 'Croix') + '">' + (i ? "○" : "×") + '</span>' +
    '<span class="identite"><span class="pseudo">' + echapper(j.pseudo) + '</span><small>' +
    (!partieLocale && j.id === jeu.moi?.id ? 'Toi · ' : '') + (i ? 'Ronds' : 'Croix') + '</small></span>' +
    '<strong class="score" aria-label="' + (p.scores[i] || 0) + ' victoire(s)">' + (p.scores[i] || 0) + '</strong></div>'
  ).join(""));
  $("#tour").textContent = fini
    ? p.gagnant === null ? "Match nul" : p.joueurs[p.gagnant].pseudo + " gagne le match !"
    : monTour(p) ? (partieLocale ? p.joueurs[p.tour].pseudo + ", choisis une case." : "À toi de jouer. Choisis une case.")
      : "À " + p.joueurs[p.tour].pseudo + " de jouer…";
  const active = !fini && monTour(p) && !envoi;
  let grille = '<div class="coin-grille" aria-hidden="true">↘</div>';
  for (const id of p.clubs) {
    const club = clubs.get(id);
    grille += '<div class="critere-club"><span class="ecusson" style="--club:' + club.couleur + '" aria-hidden="true">' +
      club.court + '</span><span class="nom-club">' + echapper(club.nom) + '</span></div>';
  }
  for (let ligne = 0; ligne < 3; ligne++) {
    const nation = pays.get(p.pays[ligne]);
    grille += '<div class="critere-pays"><span class="drapeau" aria-hidden="true">' + nation.drapeau + '</span>' + nation.nom + '</div>';
    for (let colonne = 0; colonne < 3; colonne++) {
      const i = ligne * 3 + colonne, prise = p.cases[i], club = clubs.get(p.clubs[colonne]);
      const libelle = club.nom + " · " + nation.nom + (prise ? " : " + prise.nom + ", " + (prise.equipe ? "rond" : "croix") : " : case libre");
      grille += '<button type="button" class="case-foot' + (p.ligne?.includes(i) ? ' gagnante' : '') + '" data-case="' + i + '"' +
        (prise ? ' data-equipe="' + prise.equipe + '"' : '') + ' aria-label="' + echapper(libelle) + '"' +
        (!active || prise ? ' disabled' : '') + '>' +
        (prise ? '<span class="symbole" aria-hidden="true">' + (prise.equipe ? "○" : "×") + '</span><span class="nom-footballeur">' +
          echapper(prise.nom) + '</span>' : '<span class="plus" aria-hidden="true">+</span>') + '</button>';
    }
  }
  poser("#grille", grille);
  $("#evenement").textContent = p.dernier_evenement || "";
  $("#passer").hidden = fini;
  $("#passer").disabled = !active;
  $("#passer").textContent = partieLocale ? "Passer le tour" : "Passer mon tour";
  $("#revanche").hidden = !fini || (!partieLocale && p.hote !== jeu.moi?.id);
  $("#revanche").disabled = envoi;
  $("#sortir-local").hidden = !partieLocale;
  $("#retour-en-ligne").hidden = !!partieLocale || !fini;
  if (fini && !partieLocale && p.hote !== jeu.moi?.id) $("#tour").textContent += " En attente de la revanche.";
}

function rendreSalon(p) {
  $("#salon-info").textContent = p.joueurs.length < 2 ? "En attente de ton adversaire…"
    : p.hote === jeu.moi.id ? "Les deux joueurs sont prêts." : "L’hôte va lancer le match.";
}

function afficherSuggestions() {
  const texte = normaliser(champ.value);
  selection = null;
  indexSuggestion = -1;
  champ.removeAttribute("aria-activedescendant");
  propositions = texte.length < 2 ? [] : catalogue.joueurs.filter(j =>
    normaliser(j.nom + " " + j.alias).includes(texte)).slice(0, 7);
  const zone = $("#suggestions");
  zone.hidden = propositions.length === 0;
  champ.setAttribute("aria-expanded", String(!zone.hidden));
  zone.innerHTML = propositions.map((j,i) => '<button class="suggestion-foot" id="suggestion-' + i + '" type="button" role="option" aria-selected="false" tabindex="-1" data-suggestion="' + i + '">' + echapper(j.nom) + '</button>').join("");
  $("#aide-recherche").textContent = texte.length < 2 ? "Tape au moins deux lettres."
    : propositions.length ? "Choisis ton joueur dans la liste." : "Ce nom manque au répertoire. Essaie un autre joueur.";
  $("#erreur-reponse").textContent = "";
}

function choisirSuggestion(index) {
  const joueur = propositions[index];
  if (!joueur) return;
  selection = joueur;
  champ.value = joueur.nom;
  $("#suggestions").hidden = true;
  champ.setAttribute("aria-expanded", "false");
  champ.removeAttribute("aria-activedescendant");
  $("#aide-recherche").textContent = joueur.nom + " est sélectionné.";
  $("#valider-joueur").focus();
}

function ouvrirCase(i) {
  const p = etat();
  if (!p || p.statut !== "jeu" || !monTour(p) || p.cases[i] || envoi) return;
  celluleChoisie = i;
  versionChoisie = p.version;
  selection = null;
  champ.value = "";
  $("#erreur-reponse").textContent = "";
  $("#aide-recherche").textContent = "Tape au moins deux lettres.";
  $("#suggestions").hidden = true;
  champ.setAttribute("aria-expanded", "false");
  champ.removeAttribute("aria-activedescendant");
  $("#critere-case").textContent = clubs.get(p.clubs[i % 3]).nom + " × " + pays.get(p.pays[Math.floor(i / 3)]).nom;
  dialog.showModal();
  champ.focus();
}

async function actionMatch(action, options = {}) {
  const p = etat();
  if (!p || envoi) return;
  envoi = true;
  $("#erreur-jeu").textContent = "";
  $("#valider-joueur").disabled = true;
  rendrePartie(p);
  try {
    if (partieLocale) {
      if (action === "jouer") partieLocale = jouer(partieLocale, options.case, catalogue.joueurs.find(j => j.id === options.joueur));
      if (action === "passer") partieLocale = passer(partieLocale);
      if (action === "rejouer") partieLocale = nouvellePartie(catalogue, partieLocale.joueurs, partieLocale);
      if (dialog.open) dialog.close();
      rendrePartie(partieLocale);
    } else {
      const reponse = await jeu.appel(action, { ...options, version: p.version });
      if (dialog.open) dialog.close();
      jeu.recevoir(reponse);
    }
  } catch (err) {
    const zone = dialog.open ? "#erreur-reponse" : "#erreur-jeu";
    $(zone).textContent = err.message || "Connexion interrompue. Réessaie.";
  } finally {
    envoi = false;
    $("#valider-joueur").disabled = false;
    if (etat()) rendrePartie(etat());
  }
}

$("#grille").addEventListener("click", e => {
  const bouton = e.target.closest("[data-case]");
  if (bouton) ouvrirCase(Number(bouton.dataset.case));
});
$("#fermer-case").addEventListener("click", () => dialog.close());
dialog.addEventListener("click", e => { if (e.target === dialog) {
  const rectangle = dialog.getBoundingClientRect();
  if (e.clientX < rectangle.left || e.clientX > rectangle.right || e.clientY < rectangle.top || e.clientY > rectangle.bottom) dialog.close();
}});
champ.addEventListener("input", afficherSuggestions);
$("#suggestions").addEventListener("click", e => {
  const bouton = e.target.closest("[data-suggestion]");
  if (bouton) choisirSuggestion(Number(bouton.dataset.suggestion));
});
champ.addEventListener("keydown", e => {
  if ((e.key === "ArrowDown" || e.key === "ArrowUp") && propositions.length && !$("#suggestions").hidden) {
    e.preventDefault();
    indexSuggestion = indexSuggestion < 0 ? (e.key === "ArrowDown" ? 0 : propositions.length - 1)
      : (indexSuggestion + (e.key === "ArrowDown" ? 1 : -1) + propositions.length) % propositions.length;
    $("#suggestions").querySelectorAll("[role=option]").forEach((el,i) => el.setAttribute("aria-selected", String(i === indexSuggestion)));
    champ.setAttribute("aria-activedescendant", "suggestion-" + indexSuggestion);
  }
  if (e.key === "Enter" && indexSuggestion >= 0 && !$("#suggestions").hidden) {
    e.preventDefault(); choisirSuggestion(indexSuggestion);
  }
});
$("#form-joueur").addEventListener("submit", e => {
  e.preventDefault();
  if (!selection) {
    const saisie = normaliser(champ.value);
    const exacts = catalogue.joueurs.filter(j => normaliser(j.nom) === saisie);
    const noms = exacts.length ? exacts : catalogue.joueurs.filter(j =>
      saisie.length >= 3 && (normaliser(j.nom).endsWith(" " + saisie) || normaliser(j.alias).split(" ").includes(saisie)));
    if (noms.length === 1) selection = noms[0];
  }
  if (!selection) {
    $("#erreur-reponse").textContent = "Choisis un joueur dans la liste pour valider.";
    return;
  }
  actionMatch("jouer", { case: celluleChoisie, joueur: selection.id });
});
$("#passer").addEventListener("click", () => actionMatch("passer"));
$("#revanche").addEventListener("click", () => actionMatch("rejouer"));
$("#meme-ecran").addEventListener("click", () => {
  const formulaire = $("#form-local");
  formulaire.hidden = !formulaire.hidden;
  $("#meme-ecran").setAttribute("aria-expanded", String(!formulaire.hidden));
  if (!formulaire.hidden) $("#nom-croix").focus();
});
$("#form-local").addEventListener("submit", e => {
  e.preventDefault();
  if (!catalogue || !jeu) return;
  const joueurs = [$("#nom-croix").value, $("#nom-rond").value].map((nom,i) => ({ id: "local-" + i, pseudo: nom.trim() || "Joueur " + (i + 1) }));
  partieLocale = nouvellePartie(catalogue, joueurs);
  rendrePartie(partieLocale);
});
$("#sortir-local").addEventListener("click", () => {
  partieLocale = null;
  matchAffiche = null;
  dialog.close();
  jeu.montrer("accueil");
});
document.addEventListener("bg:joueur", () => { if (partieLocale) queueMicrotask(() => rendrePartie(partieLocale)); });

async function demarrer() {
  $("#creer").disabled = $("#lancer-local").disabled = true;
  try {
    const reponse = await fetch(new URL("catalogue.json?v=1", import.meta.url));
    if (!reponse.ok) throw new Error("Chargement du répertoire impossible. Recharge la page.");
    catalogue = await reponse.json();
    catalogue.clubs.forEach(c => clubs.set(c.id, c));
    catalogue.pays.forEach(p => pays.set(p.id, p));
    $("#taille-catalogue").textContent = catalogue.joueurs.length + " joueurs dans ce premier répertoire.";
    jeu = BG.partieCommune({
      rpc: "morpion_foot", table: "mf_parties", minJoueurs: 2,
      rendu: { salon: rendreSalon, jeu: rendrePartie, fin: rendrePartie }
    });
    $("#creer").disabled = $("#lancer-local").disabled = $("#rejoindre").disabled = $("#meme-ecran").disabled = false;
    if (new URLSearchParams(location.search).has("code") && !BG.joueur) BG.ouvrirPseudo();
  } catch (err) {
    $("#erreur-accueil").textContent = err.message || "Le jeu n’a pas pu charger. Recharge la page.";
  }
}
demarrer();
