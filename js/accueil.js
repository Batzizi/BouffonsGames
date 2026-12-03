// Accueil : bandeau des amis à droite (en ligne, dans quel jeu, ou vu il y a combien de temps).
// À charger après compte.js et amis.js.
(function () {
  const zone = document.getElementById("bandeau-amis");
  if (!zone) return;

  const NOM_JEU = { rap: "Roland Gamos", cinema: "Casting", films: "Casting", undercover: "Undercover" };
  const COULEURS = ["#FF6A2B", "#E5484D", "#8E4EC6", "#2E6BFF", "#12A594", "#D9822B", "#0A0A0A"];
  const PARTIE_ACTIVE_MS = 10 * 60 * 1000;   // une partie qui a bougé dans les 10 dernières minutes

  const echapper = (s) => String(s ?? "").replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]));
  const couleur = (p) => { let h = 0; for (const c of String(p)) h = (h * 31 + c.codePointAt(0)) >>> 0; return COULEURS[h % COULEURS.length]; };
  const avatar = (p, statut) =>
    `<span class="avatar" style="--c:${couleur(p)}">${echapper((p || "?")[0].toUpperCase())}${statut ? '<i class="statut"></i>' : ""}</span>`;

  function vuIlYa(date) {
    if (!date) return "Hors ligne";
    const min = Math.floor((Date.now() - new Date(date).getTime()) / 60000);
    if (min < 60) return `Vu il y a ${Math.max(min, 1)} min`;
    const h = Math.floor(min / 60);
    if (h < 24) return `Vu il y a ${h} h`;
    const j = Math.floor(h / 24);
    return j < 7 ? `Vu il y a ${j} j` : "Hors ligne";
  }

  const iconeAjouter = '<svg width="17" height="17" viewBox="0 0 16 16" fill="none"><circle cx="6.5" cy="5" r="2.8" stroke="currentColor" stroke-width="1.5"/><path d="M1.5 14c.5-2.8 2.5-4.3 5-4.3 1 0 1.9.2 2.6.7M12.5 9v5M10 11.5h5" stroke="currentColor" stroke-width="1.5" stroke-linecap="round"/></svg>';

  // ---------------------------------------------------------------- Affichage

  function rendreInvite() {
    zone.innerHTML =
      `<div class="ba-titre"><h2>Amis</h2></div>
       <p class="ba-vide">Choisis un pseudo pour voir tes amis en ligne et les inviter en un clic.</p>
       <button type="button" class="ba-bouton" id="ba-pseudo">Choisir mon pseudo</button>`;
    document.getElementById("ba-pseudo").addEventListener("click", () => BG.ouvrirPseudo());
  }

  function ligne(a) {
    const classe = a.jeu ? "en-jeu" : a.enLigne ? "en-ligne" : "absent";
    const statut = a.jeu ? `Joue à ${NOM_JEU[a.jeu] || a.jeu}` : a.enLigne ? "En ligne" : vuIlYa(a.vu_le);
    return `<div class="ba-ami ${classe}">${avatar(a.pseudo, a.enLigne)}
      <span class="qui"><strong>${echapper(a.pseudo)}</strong><small>${echapper(statut)}</small></span></div>`;
  }

  function rendre({ amis, recues }) {
    const presents = amis.filter((a) => a.enLigne).sort((a, b) => (!!b.jeu - !!a.jeu) || a.pseudo.localeCompare(b.pseudo));
    const absents = amis.filter((a) => !a.enLigne)
      .sort((a, b) => new Date(b.vu_le || 0) - new Date(a.vu_le || 0));

    const demandes = recues.length
      ? `<a class="ba-demandes" href="./amis/"><span class="pastille-nb">${recues.length}</span>
          ${recues.length > 1 ? "demandes d'ami" : `${echapper(recues[0].pseudo)} t'ajoute`} →</a>`
      : "";

    const liste = amis.length
      ? (presents.length ? `<div class="ba-section">En ligne — ${presents.length}</div>${presents.map(ligne).join("")}` : "") +
        (absents.length ? `<div class="ba-section">Hors ligne — ${absents.length}</div>${absents.map(ligne).join("")}` : "")
      : `<p class="ba-vide">Pas encore d'amis ici. <a href="./amis/">Ajoute-les par pseudo</a>.</p>`;

    zone.innerHTML =
      `<div class="ba-titre"><h2>Amis</h2>
         <span class="ba-titre-droite">${amis.length ? `<span class="compteur"><i></i>${presents.length}</span>` : ""}
         <a class="ba-ajouter" href="./amis/" title="Ajouter un ami" aria-label="Ajouter un ami">${iconeAjouter}</a></span></div>
       ${demandes}${liste}
       ${amis.length ? '<a class="ba-pied" href="./amis/">Gérer mes amis →</a>' : ""}`;
  }

  // ---------------------------------------------------------------- Données

  // Pour chaque ami en ligne : le jeu de la partie (non finie, active récemment) où il se trouve.
  async function jeuxDesAmis() {
    const depuis = new Date(Date.now() - PARTIE_ACTIVE_MS).toISOString();
    const [chaine, uc] = await Promise.all([
      BG.sb.from("rg_parties").select("jeu, joueurs, maj_le").neq("statut", "finie").gte("maj_le", depuis),
      BG.sb.from("uc_parties").select("joueurs, maj_le").neq("statut", "finie").gte("maj_le", depuis),
    ]);
    const parties = [...(chaine.data || []), ...(uc.data || []).map((p) => ({ ...p, jeu: "undercover" }))]
      .sort((a, b) => new Date(a.maj_le) - new Date(b.maj_le));   // la plus récente gagne
    const ou = {};
    for (const p of parties) for (const j of p.joueurs || []) if (j?.id) ou[j.id] = p.jeu;
    return ou;
  }

  let enCours = false;
  async function charger() {
    if (!BG.joueur) { rendreInvite(); return; }
    if (!BG.amis?.lister || enCours) return;
    enCours = true;
    try {
      const [{ amis, recues }, ou] = await Promise.all([BG.amis.lister(), jeuxDesAmis().catch(() => ({}))]);
      amis.forEach((a) => { a.jeu = a.enLigne ? ou[a.id] || null : null; });
      rendre({ amis, recues });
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
  setInterval(() => { if (!document.hidden) charger(); }, 30 * 1000);
})();
