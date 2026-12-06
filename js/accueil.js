// Accueil : bandeau des amis à droite (en ligne, dans quel jeu, ou vu il y a combien de temps).
// À charger après compte.js et amis.js.
(function () {
  const zone = document.getElementById("bandeau-amis");
  if (!zone) return;

  const NOM_JEU = { rap: "Roland Gamos", cinema: "Casting", films: "Casting", undercover: "Undercover", "blind-test": "Blind Test", "plus-ou-moins": "Plus ou moins", gribouille: "Gribouille" };
  const PAGE_JEU = { rap: "roland-gamos", cinema: "casting", films: "casting", undercover: "undercover", "blind-test": "blind-test", "plus-ou-moins": "plus-ou-moins", gribouille: "gribouille" };
  const COULEURS = ["#FF6A2B", "#E5484D", "#8E4EC6", "#2E6BFF", "#12A594", "#D9822B", "#0A0A0A"];
  const PARTIE_ACTIVE_MS = 10 * 60 * 1000;   // une partie qui a bougé dans les 10 dernières minutes
  const SALON_ACTIF_MS = 30 * 60 * 1000;     // un salon en attente reste rejoignable 30 minutes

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
       <a class="ba-session" href="./session/"><span>🏆</span><b>Créer une session</b><small>Plusieurs jeux, un classement commun</small></a>
       <button type="button" class="ba-bouton" id="ba-pseudo">Choisir mon pseudo</button>`;
    document.getElementById("ba-pseudo").addEventListener("click", () => BG.ouvrirPseudo());
  }

  const iconeRejoindre = '<svg width="16" height="16" viewBox="0 0 16 16" fill="none"><path d="M3 8h10M9 4l4 4-4 4" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round"/></svg>';

  function ligne(a) {
    const p = a.partie;
    const classe = p ? "en-jeu" : a.enLigne ? "en-ligne" : "absent";
    const nom = p ? NOM_JEU[p.jeu] || p.jeu : "";
    const statut = p ? (p.salon ? `Salon ${nom}` : `Joue à ${nom}`) : a.enLigne ? "En ligne" : vuIlYa(a.vu_le);
    // Salon ouvert, pas plein, et je n'y suis pas déjà : bouton pour rejoindre directement.
    const rejoindre = p && p.salon && !p.moiDedans && p.nb < p.max
      ? `<a class="ba-rejoindre" href="./jeux/${PAGE_JEU[p.jeu]}/?code=${encodeURIComponent(p.code)}"
           title="Rejoindre ${echapper(a.pseudo)} sur ${echapper(nom)} (${p.nb}/${p.max} joueurs)" aria-label="Rejoindre ${echapper(a.pseudo)}">${iconeRejoindre}</a>`
      : "";
    return `<div class="ba-ami ${classe}">${avatar(a.pseudo, a.enLigne)}
      <span class="qui"><strong>${echapper(a.pseudo)}</strong><small>${echapper(statut)}</small></span>${rejoindre}</div>`;
  }

  function rendre({ amis, recues }) {
    // Salons ouverts en premier, puis parties en cours, puis simplement en ligne.
    const rang = (a) => (a.partie?.salon ? 2 : a.partie ? 1 : 0);
    const presents = amis.filter((a) => a.enLigne).sort((a, b) => (rang(b) - rang(a)) || a.pseudo.localeCompare(b.pseudo));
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
       <a class="ba-session" href="./session/"><span>🏆</span><b>Créer une session</b><small>Plusieurs jeux, un classement commun</small></a>
       ${demandes}${liste}
       ${amis.length ? '<a class="ba-pied" href="./amis/">Gérer mes amis →</a>' : ""}`;
  }

  // ---------------------------------------------------------------- Données

  // Pour chaque joueur : la partie (non finie, active récemment) où il se trouve.
  // Un salon reste ouvert tant que personne ne l'a lancé, même s'il n'a pas bougé depuis un moment.
  async function partiesDesAmis() {
    const depuis = new Date(Date.now() - PARTIE_ACTIVE_MS).toISOString();
    const depuisSalon = new Date(Date.now() - SALON_ACTIF_MS).toISOString();
    const cols = "code, statut, joueurs, maj_le";
    const [chaine, uc, bt, pm, gb] = await Promise.all([
      BG.sb.from("rg_parties").select(cols + ", jeu").neq("statut", "finie").gte("maj_le", depuisSalon),
      BG.sb.from("uc_parties").select(cols).neq("statut", "finie").gte("maj_le", depuisSalon),
      BG.sb.from("bt_parties").select(cols).neq("statut", "finie").gte("maj_le", depuisSalon),
      BG.sb.from("pm_parties").select(cols).neq("statut", "finie").gte("maj_le", depuisSalon),
      BG.sb.from("gb_parties").select(cols).neq("statut", "finie").gte("maj_le", depuisSalon),
    ]);
    const parties = [
      ...(chaine.data || []).map((p) => ({ ...p, max: 8 })),
      ...(uc.data || []).map((p) => ({ ...p, jeu: "undercover", max: 12 })),
      ...(bt.data || []).map((p) => ({ ...p, jeu: "blind-test", max: 12 })),
      ...(pm.data || []).map((p) => ({ ...p, jeu: "plus-ou-moins", max: 12 })),
      ...(gb.data || []).map((p) => ({ ...p, jeu: "gribouille", max: 12 })),
    ].filter((p) => p.statut === "salon" || p.maj_le >= depuis)     // partie lancée : active dans les 10 dernières min
     .sort((a, b) => new Date(a.maj_le) - new Date(b.maj_le));   // la plus récente gagne
    const ou = {};
    for (const p of parties) {
      const ids = (p.joueurs || []).map((j) => j?.id).filter(Boolean);
      const infos = { jeu: p.jeu, code: p.code, salon: p.statut === "salon", nb: ids.length, max: p.max,
        moiDedans: ids.includes(BG.joueur.id) };
      for (const id of ids) ou[id] = infos;
    }
    return ou;
  }

  // Dernier bandeau affiché, gardé sur cet ordinateur : il s'affiche instantanément à la visite suivante.
  const CLE_CACHE = "bg_bandeau";
  function garder(donnees) {
    try {
      const amis = donnees.amis.map((a) => ({ id: a.id, pseudo: a.pseudo, enLigne: a.enLigne, vu_le: a.vu_le, partie: null }));
      localStorage.setItem(CLE_CACHE, JSON.stringify({ moi: BG.joueur?.id, amis, recues: donnees.recues }));
    } catch {}
  }
  function depuisCache() {
    try {
      const c = JSON.parse(localStorage.getItem(CLE_CACHE) || "null");
      if (c && c.moi && c.moi === BG.joueur?.id) { rendre(c); return true; }
    } catch {}
    return false;
  }

  let enCours = false, aRefaire = false, dernier = null;
  async function charger() {
    if (!BG.joueur) { rendreInvite(); return; }
    if (!BG.amis?.lister) return;
    if (enCours) { aRefaire = true; return; }   // une mise à jour arrive pendant le chargement : on recharge juste après
    enCours = true;
    try {
      const [{ amis, recues }, ou] = await Promise.all([BG.amis.lister(), partiesDesAmis().catch(() => ({}))]);
      amis.forEach((a) => { a.partie = a.enLigne ? ou[a.id] || null : null; });
      dernier = { amis, recues };
      rendre(dernier);
      garder(dernier);
    } catch (e) {
      // Serveur injoignable : on garde l'affichage précédent.
    } finally {
      enCours = false;
      if (aRefaire) { aRefaire = false; charger(); }
    }
  }

  // Un salon vient d'être créé, rejoint ou lancé : on ne recharge que les parties (la liste d'amis ne change pas).
  let enCoursParties = false, partiesARefaire = false;
  async function rafraichirParties() {
    if (!dernier) return charger();
    if (enCoursParties) { partiesARefaire = true; return; }
    enCoursParties = true;
    try {
      const ou = await partiesDesAmis();
      const maintenantEnLigne = (a) => a.enLigne || !!ou[a.id];   // dans une partie toute fraîche = forcément en ligne
      dernier.amis.forEach((a) => { a.enLigne = maintenantEnLigne(a); a.partie = a.enLigne ? ou[a.id] || null : null; });
      rendre(dernier);
    } catch (e) {} finally {
      enCoursParties = false;
      if (partiesARefaire) { partiesARefaire = false; rafraichirParties(); }
    }
  }

  // Écoute en direct les tables des parties : dès qu'un ami crée un salon, la flèche « Rejoindre » apparaît (au lieu d'attendre 15 s).
  let minuterie = null, ecoute = false;
  const bientot = () => { clearTimeout(minuterie); minuterie = setTimeout(rafraichirParties, 150); };
  function ecouterParties() {
    if (ecoute || !BG.joueur) return;
    ecoute = true;
    let canal = BG.sb.channel("accueil-parties");
    for (const table of ["rg_parties", "uc_parties", "bt_parties", "pm_parties", "gb_parties"]) {
      canal = canal
        .on("postgres_changes", { event: "INSERT", schema: "public", table }, bientot)
        .on("postgres_changes", { event: "UPDATE", schema: "public", table, filter: "statut=eq.salon" }, bientot)
        .on("postgres_changes", { event: "DELETE", schema: "public", table }, bientot);
    }
    canal.subscribe();
  }

  BG.accueil = { rendre, rendreInvite, charger };
  const demarrerDirect = () => { if (BG.joueur) ecouterParties(); };
  if (!document.body.classList.contains("connecte")) rendreInvite();
  else if (BG.joueur) { depuisCache(); charger(); }
  document.addEventListener("bg:joueur", () => { charger(); demarrerDirect(); });
  document.addEventListener("bg:amis-pret", charger);
  document.addEventListener("bg:amis", charger);
  BG.pret.then(() => { charger(); demarrerDirect(); });
  setInterval(() => { if (!document.hidden) charger(); }, 15 * 1000);
  document.addEventListener("visibilitychange", () => { if (!document.hidden) charger(); });
})();
