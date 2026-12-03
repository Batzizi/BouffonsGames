// Accueil : bloc « Ta bande » (amis en ligne, demandes reçues, parties en cours).
// À charger après compte.js et amis.js.
(function () {
  const zone = document.getElementById("bande");
  const resume = document.getElementById("bande-resume");
  if (!zone) return;

  const JEUX = {          // valeur de la colonne "jeu" → page et nom
    rap: { page: "roland-gamos", nom: "Roland Gamos" },
    cinema: { page: "casting", nom: "Casting" },
    films: { page: "casting", nom: "Casting · Films" },
    undercover: { page: "undercover", nom: "Undercover" },
  };
  const COULEURS = ["#FF6A2B", "#E5484D", "#8E4EC6", "#2E6BFF", "#12A594", "#D9822B", "#0A0A0A"];

  const echapper = (s) => String(s ?? "").replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]));
  const couleur = (p) => { let h = 0; for (const c of String(p)) h = (h * 31 + c.codePointAt(0)) >>> 0; return COULEURS[h % COULEURS.length]; };
  const avatar = (p, enLigne) =>
    `<span class="avatar${enLigne ? " en-ligne" : ""}" style="--c:${couleur(p)}">${echapper((p || "?")[0].toUpperCase())}</span>`;

  // ---------------------------------------------------------------- Affichage

  function rendreInvite() {
    resume.textContent = "";
    zone.innerHTML =
      `<div class="panneau invite">
        <div class="pile">${["Mo", "Lé", "Sa", "Yo"].map((p) => avatar(p)).join("")}</div>
        <div class="texte"><strong>Retrouve tes potes ici</strong>
          <span class="sous">Choisis un pseudo pour voir qui est en ligne, recevoir des invitations et reprendre tes parties.</span></div>
        <button type="button" class="bouton noir" id="bande-pseudo">Choisir mon pseudo</button>
      </div>`;
    document.getElementById("bande-pseudo").addEventListener("click", () => BG.ouvrirPseudo());
  }

  function rendre({ amis, recues, parties }) {
    const enLigne = amis.filter((a) => a.enLigne).length;
    resume.textContent = amis.length ? `${amis.length} ami${amis.length > 1 ? "s" : ""} · ${enLigne} en ligne` : "";

    const blocAmis = amis.length
      ? `<div class="amis-liste">${amis.slice(0, 10).map((a) =>
          `<span class="ami-puce${a.enLigne ? "" : " absent"}">${avatar(a.pseudo, a.enLigne)}${echapper(a.pseudo)}</span>`).join("")}
          ${amis.length > 10 ? `<span class="ami-puce absent">+${amis.length - 10}</span>` : ""}</div>`
      : `<p class="vide">Tu n'as pas encore d'amis sur le site. <a href="./amis/">Cherche-les par pseudo</a> pour les inviter en un clic.</p>`;
    const blocDemandes = recues.length
      ? `<a class="alerte" href="./amis/"><span class="pastille-nb">${recues.length}</span>
          ${recues.length > 1 ? "demandes d'ami en attente" : `${echapper(recues[0].pseudo)} veut être ton ami`} →</a>`
      : "";

    const blocParties = parties.length
      ? parties.map((p) => {
          const jeu = JEUX[p.jeu] || JEUX.rap;
          const salon = p.statut === "salon";
          return `<a class="partie" href="./jeux/${jeu.page}/?code=${encodeURIComponent(p.code)}">
            <span class="vignette" data-jeu="${jeu.page}"></span>
            <span class="quoi"><strong>${echapper(jeu.nom)}</strong>
              <small>Code ${echapper(p.code)} · ${p.joueurs.length} joueur${p.joueurs.length > 1 ? "s" : ""}</small></span>
            <span class="etat${salon ? " salon" : ""}">${salon ? "En attente" : "En cours"}</span>
            <span class="reprendre">Reprendre</span></a>`;
        }).join("")
      : `<p class="vide">Aucune partie en cours. <a href="#jeux">Lance un jeu</a> et envoie le lien à ta bande.</p>`;

    zone.innerHTML =
      `<div class="panneau">
        <div class="panneau-titre"><h3>Tes amis</h3>${amis.length ? `<span class="compteur"><i></i>${enLigne} en ligne</span>` : ""}</div>
        ${blocAmis}${blocDemandes}
        <div class="panneau-pied"><a href="./amis/">Gérer mes amis →</a></div>
      </div>
      <div class="panneau">
        <div class="panneau-titre"><h3>Tes parties en cours</h3></div>
        ${blocParties}
      </div>`;
  }

  // ---------------------------------------------------------------- Données

  async function mesParties(moi) {
    const depuis = new Date(Date.now() - 6 * 3600 * 1000).toISOString();
    const avecMoi = JSON.stringify([{ id: moi.id }]);
    const requete = (table, colonnes) => BG.sb.from(table).select(colonnes)
      .neq("statut", "finie").gte("maj_le", depuis).filter("joueurs", "cs", avecMoi)
      .order("maj_le", { ascending: false }).limit(4);
    const [chaine, uc] = await Promise.all([
      requete("rg_parties", "code, jeu, statut, joueurs, maj_le"),
      requete("uc_parties", "code, statut, joueurs, maj_le"),
    ]);
    return [...(chaine.data || []), ...(uc.data || []).map((p) => ({ ...p, jeu: "undercover" }))]
      .sort((a, b) => new Date(b.maj_le) - new Date(a.maj_le)).slice(0, 4);
  }

  let enCours = false;
  async function charger() {
    if (!BG.joueur) { rendreInvite(); return; }
    if (!BG.amis?.lister || enCours) return;
    enCours = true;
    try {
      const [{ amis, recues }, parties] = await Promise.all([BG.amis.lister(), mesParties(BG.joueur)]);
      rendre({ amis, recues, parties });
    } catch (e) {
      // Serveur injoignable : on garde l'affichage précédent.
    } finally { enCours = false; }
  }

  BG.accueil = { rendre, rendreInvite, charger };
  if (!document.body.classList.contains("connecte")) rendreInvite();
  document.addEventListener("bg:joueur", charger);
  document.addEventListener("bg:amis-pret", charger);
  document.addEventListener("bg:amis", charger);
  BG.pret.then(charger);
  setInterval(() => { if (!document.hidden) charger(); }, 60 * 1000);
})();
