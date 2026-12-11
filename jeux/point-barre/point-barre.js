// Point Barre : 2 à 5 joueurs + 1 arbitre. Chaque joueur a un perso secret (même thème pour tous).
// Les affirmations se font à l'oral ; l'arbitre, qui voit tous les persos, donne les points quand il veut,
// puis termine la manche : les persos sont révélés.
(function () {
  const THEMES = [["mix", "Mélange"], ["anime", "Anime"], ["heros", "Super-héros"], ["jeux", "Jeux vidéo"], ["animation", "Dessins animés"], ["films", "Films & séries"]];
  const NOM_THEME = Object.fromEntries(THEMES);
  // Persos qui ont une image dans img/persos/<id>.webp (sinon on affiche leur initiale en couleur).
  const PHOTOS = new Set([]);
  const TEINTES = ["#8E4EC6", "#2E6BFF", "#FF6A2B", "#12A594", "#E5484D", "#E0A21B", "#D6409F", "#0090FF"];

  let secret = null, cleSecret = "", chargementSecret = null;
  let confirmerFin = false, minuteurConfirmer = null;
  const gains = new Map();

  const jeu = BG.partieCommune({
    rpc: "point_barre", table: "ptb_parties", minJoueurs: 3, salonJoueursPerso: true,
    rendu: { salon: renduSalon, jeu: renduJeu, fin: renduFin },
    avantRendu: (p, avant) => {
      if (p.statut === "jeu") chargerSecret(p);
      // Points gagnés depuis la dernière mise à jour : petite animation + son
      if (avant && avant.id === p.id && p.statut === "jeu") {
        p.joueurs.forEach((j) => {
          const a = avant.joueurs.find((x) => x.id === j.id);
          if (a && (j.score || 0) !== (a.score || 0)) gains.set(j.id, (j.score || 0) - (a.score || 0));
        });
      }
      if (avant && avant.phase !== "revelation" && p.phase === "revelation") BG.son(523, 0.25, "sine", 0.06);
      if (avant && p.phase === "manche" && avant.courant && p.courant && avant.courant !== p.courant && p.courant === jeu.moi?.id) setTimeout(() => BG.son(660, 0.12, "sine", 0.05), 250);
    },
  });
  const { $, echapper, initiale, pseudo } = jeu;

  // ------------------------------------------------------------ Outils

  const teinte = (s) => { let h = 0; for (const c of String(s)) h = (h * 31 + c.charCodeAt(0)) >>> 0; return TEINTES[h % TEINTES.length]; };
  const monogramme = (nom) => {
    const mots = String(nom).replace(/^(l'|le |la |les )/i, "").split(/[\s'-]+/).filter((m) => m.length > 1 || /^[A-Z0-9]$/.test(m));
    return echapper(((mots[0] || nom)[0] + (mots[1] ? mots[1][0] : "")).toUpperCase());
  };
  const moiId = () => jeu.moi.id;
  const suisArbitre = (p) => p.arbitre === moiId();
  const suisJoueur = (p) => (p.ordre || []).includes(moiId());
  const joueur = (p, id) => p.joueurs.find((j) => j.id === id) || { id, pseudo: "?", score: 0 };

  const avatar = (id, cls = "") => `<span class="initiale ${cls}">${initiale(pseudo(id))}</span>`;

  async function chargerSecret(p) {
    const cle = `${p.id}:${p.numero}:${p.manche}:${p.arbitre === moiId() ? "a" : "j"}`;
    if (cle === cleSecret || chargementSecret === cle) return;
    chargementSecret = cle;
    try {
      const { data } = await BG.sb.rpc("point_barre_secret", { p_code: p.code });
      if (chargementSecret !== cle) return;
      secret = data; cleSecret = cle;
      jeu.rendu();
      popupManche(jeu.partie);
    } catch { /* réessai au prochain rendu */ } finally { if (chargementSecret === cle) chargementSecret = null; }
  }

  // ------------------------------------------------------------ Salon

  function pastilles(nom, cle, valeurs, actuel, hote) {
    return `<div class="reglage"><span>${nom}</span><div class="pastilles">` + valeurs.map(([v, t]) =>
      `<button type="button" class="pastille${String(actuel) === String(v) ? " actif" : ""}" data-cle="${cle}" data-valeur="${v}"${hote ? "" : " disabled"}>${t}</button>`).join("") + `</div></div>`;
  }

  function renduSalon(p) {
    const hote = p.hote === moiId(), r = p.reglages || {}, arb = r.arbitre || "hasard";
    jeu.poser("#salon-joueurs", jeu.puces(p.joueurs, (j) => (j.id === arb ? `<span class="pb-role">arbitre</span>` : "")));
    const options = `<option value="hasard"${arb === "hasard" ? " selected" : ""}>Aléatoire</option>` +
      p.joueurs.map((j) => `<option value="${j.id}"${arb === j.id ? " selected" : ""}>${echapper(j.pseudo)}</option>`).join("");
    jeu.poser("#reglages",
      pastilles("Thème", "theme", THEMES, r.theme || "mix", hote) +
      pastilles("Manches", "manches", [[1, "1"], [2, "2"], [3, "3"]], r.manches || 2, hote) +
      pastilles("Affirmations par joueur", "affirmations", [[2, "2"], [3, "3"]], r.affirmations || 2, hote) +
      `<label class="reglage"><span>Arbitre</span><span class="pb-select"><select id="choix-arbitre"${hote ? "" : " disabled"}>${options}</select></span></label>`);
    const sel = $("#choix-arbitre"); if (sel && document.activeElement !== sel) sel.value = arb;
    const n = p.joueurs.length - 1;
    $("#salon-info").textContent = n < 2 ? "Il faut 3 personnes minimum : 2 joueurs + 1 arbitre." : n > 5 ? "6 personnes maximum : 5 joueurs + 1 arbitre."
      : !hote ? "En attente de l'hôte…" : `${n} joueurs + 1 arbitre`;
    $("#lancer").disabled = n < 2 || n > 5;
  }

  async function configurer(changement) {
    try { jeu.recevoir(await jeu.appel("configurer", { ...jeu.partie.reglages, ...changement })); } catch (err) { $("#erreur-salon").textContent = err.message; }
  }
  document.addEventListener("change", (e) => { if (e.target.id === "choix-arbitre") configurer({ arbitre: e.target.value }); });

  // ------------------------------------------------------------ Composants partagés

  const ICONE_PLUS = `<svg width="14" height="14" viewBox="0 0 14 14" aria-hidden="true"><path d="M7 2.5v9M2.5 7h9" stroke="currentColor" stroke-width="2" stroke-linecap="round"/></svg>`;
  const ICONE_OK = `<svg width="14" height="14" viewBox="0 0 14 14" aria-hidden="true"><path d="M2.8 7.4l2.7 2.7 5.7-6" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/></svg>`;
  const ICONE_SECRET = `<svg width="13" height="13" viewBox="0 0 14 14" aria-hidden="true"><rect x="2.5" y="6.2" width="9" height="6" rx="1.8" fill="currentColor"/><path d="M4.6 6.2V4.6a2.4 2.4 0 0 1 4.8 0v1.6" fill="none" stroke="currentColor" stroke-width="1.6"/></svg>`;

  // Identité du perso dans une carte joueur : pastille (avec halo), nom, univers
  const identitePerso = (perso) => perso
    ? `<div class="pb-ident" style="--t:${teinte(perso.id)}"><span class="pb-mono">${monogramme(perso.nom)}${PHOTOS.has(perso.id) ? `<img src="../../img/persos/${encodeURIComponent(perso.id)}.webp" alt="" loading="lazy">` : ""}</span>` +
      `<b>${echapper(perso.nom)}</b><span class="pb-univers">${echapper(perso.univers)}</span></div>`
    : `<div class="pb-ident cache"><span class="pb-mono">?</span><b>Perso secret</b><span class="pb-univers">caché</span></div>`;

  // Ligne « joueur → perso » (pop-up de l'arbitre et fin de partie)
  const ligneJoueurPerso = (id, perso, i = 0) => `<div class="pb-lien" style="--i:${i};--t:${perso ? teinte(perso.id) : "#8E4EC6"}" data-joueur="${id}">` +
    `<span class="pb-lien-joueur">${avatar(id)}<b>${echapper(pseudo(id))}</b></span><span class="pb-lien-fleche" aria-hidden="true"></span>` +
    `<span class="pb-lien-perso"><span class="pb-mono">${perso ? monogramme(perso.nom) : "?"}</span><span><b>${echapper(perso?.nom || "?")}</b><small>${echapper(perso?.univers || "")}</small></span></span></div>`;

  // Points gagnés dans la manche en cours (pour la révélation)
  const pointsManche = (p, id) => (p.historique || []).filter((h) => h.manche === p.manche && h.joueur === id).reduce((t, h) => t + (h.delta || 0), 0);

  // ------------------------------------------------------------ Partie

  function renduJeu(p) {
    const total = p.reglages.manches || 2;
    jeu.poser("#reperes",
      `<div class="pb-manche"><small>Manche</small><b>${p.manche}<span>/${total}</span></b>` +
        `<span class="pb-etapes-manche">${Array.from({ length: total }, (_, i) => `<i class="${i + 1 < p.manche ? "fait" : i + 1 === p.manche ? "en-cours" : ""}"></i>`).join("")}</span></div>` +
      `<div class="pb-theme"><small>Thème</small><b>${echapper(NOM_THEME[p.reglages.theme] || "Mélange")}</b></div>` +
      `<div class="pb-qui-arbitre" data-joueur="${p.arbitre}">${avatar(p.arbitre)}<span><small>Arbitre</small><b>${echapper(pseudo(p.arbitre))}</b></span></div>`);
    const cols = $("#colonnes");
    const arbitre = suisArbitre(p), revele = p.phase === "revelation";
    const plateau = $(".pb-plateau");
    plateau.dataset.vue = revele ? "revelation" : arbitre ? "arbitre" : suisJoueur(p) ? "joueur" : "spectateur";

    // En-tête selon le rôle
    jeu.poser("#tete-jeu", revele
      ? `<span class="pb-surtitre">Fin de la manche ${p.manche}</span><h2>Révélation des persos</h2>`
      : arbitre ? `<span class="pb-surtitre">Tu es l'arbitre</span><h2>Donne les points</h2><p>Après chaque affirmation, donne le point au perso qui correspond le mieux. La parole passe ensuite au joueur suivant.</p>`
      : suisJoueur(p) ? `<div class="pb-secret">${carteSecrete(secret?.moi)}</div>` +
        `<p class="pb-chut">${ICONE_SECRET}<span>Ne le dis à personne</span></p><p class="pb-orale">Annonce à l'oral «&nbsp;Je suis le plus…&nbsp;»</p>`
      : `<span class="pb-surtitre">Spectateur</span><h2>${echapper(pseudo(p.arbitre))} arbitre</h2>`);

    // Tour de parole, affiché en grand
    const ordre = p.ordre || [], totalTours = ordre.length * (p.reglages.affirmations || 2);
    jeu.poser("#parole", !revele && p.courant ? `<div class="pb-parole${p.courant === moiId() ? " moi" : ""}" data-joueur="${p.courant}">` +
      `<span class="pb-parole-avatar">${avatar(p.courant)}<i class="pb-ondes" aria-hidden="true"></i></span>` +
      `<span class="pb-parole-texte"><small>${p.courant === moiId() ? "À toi de parler" : "C'est au tour de"}</small><b>${p.courant === moiId() ? "Fais ton affirmation !" : echapper(pseudo(p.courant))}</b></span>` +
      `<span class="pb-parole-compte"><span><b>${Math.min(p.tour + 1, totalTours)}</b>/${totalTours}</span><small>affirmation${totalTours > 1 ? "s" : ""}</small></span></div>` : "");

    // Une carte par joueur
    let meilleur = 0;
    if (revele) ordre.forEach((id) => { meilleur = Math.max(meilleur, pointsManche(p, id)); });
    cols.style.setProperty("--n", ordre.length);
    jeu.poser(cols, ordre.map((id, i) => {
      const j = joueur(p, id);
      const perso = revele ? p.revelation?.find((r) => r.joueur === id)?.perso : arbitre ? secret?.tous?.[id] : null;
      const gagneManche = revele && meilleur > 0 && pointsManche(p, id) === meilleur;
      const avecPerso = revele || arbitre;
      return `<div class="pb-carte-joueur${id === moiId() ? " moi" : ""}${gagneManche ? " gagne" : ""}${!revele && id === p.courant ? " parle" : ""}${avecPerso ? "" : " sans-perso"}" style="--i:${i};${perso ? `--t:${teinte(perso.id)}` : ""}" data-col="${id}">` +
        (gagneManche ? `<span class="pb-badge-manche">Meilleur de la manche</span>` : "") +
        `<div class="pb-cj-joueur" data-joueur="${id}">${avatar(id)}<b>${echapper(j.pseudo)}</b>${!revele && id === p.courant ? `<em class="pb-parle">parle</em>` : id === moiId() ? "<em>toi</em>" : ""}</div>` +
        (avecPerso ? (revele ? `<div class="pb-retourne-perso">${identitePerso(null)}${identitePerso(perso)}</div>` : identitePerso(perso)) : "") +
        `<div class="pb-cj-score"><span class="pb-score" data-score="${id}"></span><small data-unite="${id}"></small>` +
          (revele ? `<span class="pb-gain${pointsManche(p, id) > 0 ? "" : " nul"}">+${Math.max(0, pointsManche(p, id))} cette manche</span>` : "") +
          (arbitre && !revele ? `<button type="button" class="pb-moins" data-retirer="${id}" title="Retirer un point" aria-label="Retirer un point à ${echapper(j.pseudo)}"><svg width="12" height="12" viewBox="0 0 12 12" aria-hidden="true"><path d="M2.5 6h7" stroke="currentColor" stroke-width="2" stroke-linecap="round"/></svg></button>` : "") + `</div>` +
        (arbitre && !revele ? `<button type="button" class="pb-donner" data-point="${id}"><span class="pb-donner-txt">${ICONE_PLUS}Donner le point</span><span class="pb-donner-ok">${ICONE_OK}Point donné</span></button>` : "") +
        `</div>`;
    }).join(""));
    // Scores mis à jour sur place : l'ancien chiffre glisse vers le haut, le nouveau arrive
    ordre.forEach((id) => {
      const s = joueur(p, id).score || 0, el = cols.querySelector(`[data-score="${id}"]`);
      if (el && el.dataset.v !== String(s)) {
        const avant = el.dataset.v;
        el.dataset.v = s;
        if (avant !== undefined && gains.has(id)) {
          el.innerHTML = `<span class="sort">${avant}</span><span class="entre${gains.get(id) < 0 ? " baisse" : ""}">${s}</span>`;
        } else el.innerHTML = `<span>${s}</span>`;
        cols.querySelector(`[data-unite="${id}"]`).textContent = s > 1 ? "points" : "point";
      }
      const r = cols.querySelector(`[data-retirer="${id}"]`); if (r && r.disabled !== (s <= 0)) r.disabled = s <= 0;
    });
    gains.forEach((d, id) => animerPoint(id, d)); gains.clear();

    // Bas : actions
    let html = "";
    if (arbitre && !revele) html = `<button type="button" class="bouton leger pb-terminer" id="passer">Personne ne marque · passer le tour</button>`;
    else if (revele && (arbitre || p.hote === moiId())) html = `<button type="button" class="bouton plein grand" id="suivante">${p.manche >= (p.reglages.manches || 2) ? "Voir le classement" : "Manche suivante"}</button>`;
    else if (revele) html = `<p class="pb-attente">${echapper(pseudo(p.arbitre))} lance la suite…</p>`;
    else html = `<p class="pb-attente">À chaque point donné par l'arbitre, la parole passe au joueur suivant.</p>`;
    jeu.poser("#bas-jeu", html);
    if (revele) requestAnimationFrame(() => requestAnimationFrame(() => cols.querySelectorAll(".pb-retourne-perso").forEach((c) => c.classList.add("ouvert"))));
  }

  // Grande carte du perso secret (écran du joueur et pop-up)
  function carteSecrete(perso) {
    if (!perso) return `<div class="pb-carte-secrete dos"><span class="pb-dos-motif"></span></div>`;
    return `<div class="pb-carte-secrete" style="--t:${teinte(perso.id)}">` +
      `<div class="pb-cs-face"><span class="pb-cs-etiquette">Ton perso secret</span>` +
      `<span class="pb-cs-halo" aria-hidden="true"></span><span class="pb-mono">${monogramme(perso.nom)}${PHOTOS.has(perso.id) ? `<img src="../../img/persos/${encodeURIComponent(perso.id)}.webp" alt="" loading="lazy">` : ""}</span>` +
      `<b class="pb-cs-nom">${echapper(perso.nom)}</b><span class="pb-univers">${echapper(perso.univers)}</span><span class="pb-cs-trait" aria-hidden="true"></span></div>` +
      `<div class="pb-cs-dos" aria-hidden="true"><span class="pb-dos-motif"></span></div></div>`;
  }

  function animerPoint(id, d) {
    const col = document.querySelector(`[data-col="${id}"]`);
    if (!col) return;
    col.classList.remove("marque", "perd"); void col.offsetWidth; col.classList.add(d > 0 ? "marque" : "perd");
    clearTimeout(col._fin); col._fin = setTimeout(() => col.classList.remove("marque", "perd"), 1600);
    if (d > 0) {
      const bulle = document.createElement("span");
      bulle.className = "pb-plus"; bulle.textContent = "+" + d;
      col.appendChild(bulle);
      bulle.addEventListener("animationend", () => bulle.remove());
      BG.son(784, 0.1, "triangle", 0.05); setTimeout(() => BG.son(1047, 0.14, "triangle", 0.045), 80);
    }
  }

  // ------------------------------------------------------------ Pop-up de début de manche

  function popupManche(p) {
    if (!p || p.statut !== "jeu" || p.phase !== "manche") return;
    let contenu, cls;
    if (suisJoueur(p) && secret?.moi) {
      cls = "joueur";
      contenu = `<span class="pb-pop-manche">Manche ${p.manche}</span>${carteSecrete(secret.moi)}` +
        `<p class="pb-chut">${ICONE_SECRET}<span>Ne le dis à personne</span></p><p class="pb-orale">Annonce à l'oral «&nbsp;Je suis le plus…&nbsp;»</p>`;
    } else if (suisArbitre(p) && secret?.tous) {
      cls = "arbitre";
      contenu = `<span class="pb-pop-manche">Manche ${p.manche}</span><h2>Tu es l'arbitre</h2><p class="pb-pop-sous">Toi seul connais les persos. Donne les points au fil des affirmations.</p>` +
        `<div class="pb-pop-liste">${(p.ordre || []).map((id, i) => ligneJoueurPerso(id, secret.tous[id], i)).join("")}</div>`;
    } else return;
    const cle = `pb_vu:${p.id}:${p.numero}:${p.manche}`;
    try { if (sessionStorage.getItem(cle)) return; sessionStorage.setItem(cle, "1"); } catch {}
    document.querySelector(".pb-pop")?.remove();
    const fond = document.createElement("div");
    fond.className = "pb-pop " + cls;
    fond.style.setProperty("--t", secret?.moi ? teinte(secret.moi.id) : "#8E4EC6");
    fond.innerHTML = `<div class="pb-pop-boite" role="dialog" aria-modal="true"><span class="pb-pop-halo" aria-hidden="true"></span>${contenu}<button type="button" class="bouton plein grand pb-cest-parti">C'est parti</button></div>`;
    document.body.appendChild(fond);
    requestAnimationFrame(() => requestAnimationFrame(() => fond.classList.add("visible")));
    const fermer = () => { fond.classList.remove("visible"); fond.classList.add("sortie"); setTimeout(() => fond.remove(), 300); };
    fond.addEventListener("click", (e) => { if (e.target === fond || e.target.closest(".pb-cest-parti")) fermer(); });
    fond.querySelector(".pb-cest-parti").focus({ preventScroll: true });
    [523, 659, 784, 1047].forEach((f, i) => setTimeout(() => BG.son(f, 0.18, "triangle", 0.045), 260 + i * 80));
  }

  // ------------------------------------------------------------ Actions

  async function action(nom, options = {}, bouton) {
    $("#erreur-jeu").textContent = "";
    if (bouton) bouton.disabled = true;
    try { jeu.recevoir(await jeu.appel(nom, options)); } catch (err) { $("#erreur-jeu").textContent = err.message; }
    finally { if (bouton && bouton.isConnected && bouton.id) bouton.disabled = false; }
  }

  document.addEventListener("click", (e) => {
    const b = e.target.closest("#reglages [data-cle]");
    if (b && !b.disabled) return configurer({ [b.dataset.cle]: b.dataset.cle === "theme" ? b.dataset.valeur : Number(b.dataset.valeur) });

    const pt = e.target.closest("[data-point]");
    if (pt) {
      pt.classList.remove("ok"); void pt.offsetWidth; pt.classList.add("ok");
      clearTimeout(pt._ok); pt._ok = setTimeout(() => pt.classList.remove("ok"), 1100);
      return action("point", { id: pt.dataset.point });
    }
    const rt = e.target.closest("[data-retirer]");
    if (rt && !rt.disabled) return action("point", { id: rt.dataset.retirer, delta: -1 });

    const t = e.target.closest("#terminer");
    if (t) {
      if (!confirmerFin) {
        confirmerFin = true; jeu.rendu();
        clearTimeout(minuteurConfirmer); minuteurConfirmer = setTimeout(() => { confirmerFin = false; if (jeu.partie) jeu.rendu(); }, 3500);
        return;
      }
      confirmerFin = false; clearTimeout(minuteurConfirmer);
      return action("terminer", {}, t);
    }
    const ps = e.target.closest("#passer");
    if (ps) return action("passer", {}, ps);
    const s = e.target.closest("#suivante");
    if (s) return action("suivante", {}, s);
  });

  // ------------------------------------------------------------ Fin

  function renduFin(p) {
    const ids = p.ordre || [];
    const gagnants = p.joueurs.filter((j) => j.gagne);
    $("#fin-titre").textContent = gagnants.some((j) => j.id === moiId()) ? (gagnants.length > 1 ? "Égalité, tu gagnes !" : "Tu as gagné !")
      : gagnants.length ? gagnants.map((j) => j.pseudo).join(" et ") + (gagnants.length > 1 ? " gagnent !" : " gagne !") : "Partie terminée";
    $("#fin-detail").textContent = `${p.manche} manche${p.manche > 1 ? "s" : ""} · arbitre : ${pseudo(p.arbitre)}`;
    BG.classementFin($("#fin-scores"), p.joueurs.filter((j) => ids.includes(j.id)).map((j) => ({ id: j.id, nom: j.pseudo, score: j.score || 0, moi: j.id === moiId() })), { unite: "pt" });
    const rev = p.revelation || [];
    jeu.poser("#fin-persos", rev.length ? `<div class="petit-titre">Dernière manche</div><div class="pb-fin-liste">` +
      rev.map((r, i) => ligneJoueurPerso(r.joueur, r.perso, i)).join("") + `</div>` : "");
  }
})();
