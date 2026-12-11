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

  // Carte d'un perso : son image si elle existe, sinon son initiale sur une pastille de couleur.
  function carte(perso, taille = "moyenne") {
    if (!perso) return `<div class="pb-perso ${taille} dos"></div>`;
    return `<div class="pb-perso ${taille}" style="--t:${teinte(perso.id)}">` +
      `<span class="pb-mono">${monogramme(perso.nom)}${PHOTOS.has(perso.id) ? `<img src="../../img/persos/${encodeURIComponent(perso.id)}.webp" alt="" loading="lazy">` : ""}</span>` +
      `<span class="pb-perso-texte"><b>${echapper(perso.nom)}</b><small>${echapper(perso.univers)}</small></span></div>`;
  }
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

  // ------------------------------------------------------------ Partie

  function renduJeu(p) {
    jeu.poser("#reperes",
      `<span class="pb-repere fort">Manche ${p.manche}/${p.reglages.manches || 2}</span>` +
      `<span class="pb-repere">${echapper(NOM_THEME[p.reglages.theme] || "Mélange")}</span>` +
      `<span class="pb-repere">Arbitre : ${echapper(pseudo(p.arbitre))}</span>`);
    const cols = $("#colonnes");
    const arbitre = suisArbitre(p), revele = p.phase === "revelation";

    // En-tête : rôle et consigne
    jeu.poser("#tete-jeu", revele
      ? `<small>Fin de la manche ${p.manche}</small><h2>Révélation des persos</h2>`
      : arbitre ? `<small>Tu es l'arbitre</small><h2>Donne les points</h2><p>Écoutez les affirmations à l'oral (« Je suis le plus… »). Donne le point au joueur dont le perso correspond le mieux.</p>`
      : suisJoueur(p) ? `<small>Manche ${p.manche} · ton perso secret</small><div class="pb-moi">${carte(secret?.moi, "grande")}</div><p>Dis à l'oral « Je suis le plus… ». ${echapper(pseudo(p.arbitre))} donne les points.</p>`
      : `<small>Spectateur</small><h2>${echapper(pseudo(p.arbitre))} arbitre</h2>`);

    // Colonnes : une par joueur (J1, J2, J3…)
    const ordre = p.ordre || [];
    cols.style.setProperty("--n", ordre.length);
    jeu.poser(cols, ordre.map((id, i) => {
      const j = joueur(p, id);
      const perso = revele ? p.revelation?.find((r) => r.joueur === id)?.perso : arbitre ? secret?.tous?.[id] : null;
      return `<div class="pb-colonne${id === moiId() ? " moi" : ""}" style="--i:${i}" data-col="${id}">` +
        `<div class="pb-col-tete" data-joueur="${id}">${avatar(id)}<b>${echapper(j.pseudo)}</b>${id === moiId() ? "<em>toi</em>" : ""}</div>` +
        (revele || arbitre ? `<div class="pb-col-perso${revele ? " revele" : ""}">${revele ? `<div class="pb-flip">${carte(null, "colonne")}${carte(perso, "colonne")}</div>` : carte(perso, "colonne")}</div>` : "") +
        `<div class="pb-col-score"><span class="pb-score" data-score="${id}"></span><small></small></div>` +
        (arbitre && !revele ? `<button type="button" class="bouton plein pb-donner" data-point="${id}">Donner le point</button>` +
          `<button type="button" class="pb-retirer" data-retirer="${id}">Retirer un point</button>` : "") +
        `</div>`;
    }).join(""));
    // scores et boutons « retirer » mis à jour sans réécrire les colonnes (les animations ne se relancent pas)
    ordre.forEach((id) => {
      const s = joueur(p, id).score || 0;
      const el = cols.querySelector(`[data-score="${id}"]`);
      if (el && el.textContent !== String(s)) { el.textContent = s; el.nextElementSibling.textContent = s > 1 ? "points" : "point"; }
      const r = cols.querySelector(`[data-retirer="${id}"]`); if (r) r.disabled = s <= 0;
    });
    gains.forEach((d, id) => animerPoint(id, d)); gains.clear();

    // Bas : actions
    let html = "";
    if (arbitre && !revele) html = `<button type="button" class="bouton leger${confirmerFin ? " confirmer" : ""}" id="terminer">${confirmerFin ? "Sûr ? Révéler les persos" : "Terminer la manche"}</button>`;
    else if (revele && (arbitre || p.hote === moiId())) html = `<button type="button" class="bouton plein grand" id="suivante">${p.manche >= (p.reglages.manches || 2) ? "Voir le classement" : "Manche suivante"}</button>`;
    else if (revele) html = `<p class="pb-attente">${echapper(pseudo(p.arbitre))} lance la suite…</p>`;
    else html = `<p class="pb-attente">L'arbitre termine la manche quand tout le monde a parlé.</p>`;
    jeu.poser("#bas-jeu", html);
    if (revele) requestAnimationFrame(() => requestAnimationFrame(() => cols.querySelectorAll(".pb-col-perso.revele").forEach((c) => c.classList.add("ouvert"))));
  }

  function animerPoint(id, d) {
    const col = document.querySelector(`[data-col="${id}"]`);
    if (!col) return;
    const bulle = document.createElement("span");
    bulle.className = "pb-plus" + (d < 0 ? " moins" : "");
    bulle.textContent = (d > 0 ? "+" : "") + d;
    col.appendChild(bulle);
    bulle.addEventListener("animationend", () => bulle.remove());
    col.classList.remove("marque", "perd"); void col.offsetWidth; col.classList.add(d > 0 ? "marque" : "perd");
    if (d > 0) { BG.son(784, 0.12, "triangle", 0.06); setTimeout(() => BG.son(1047, 0.16, "triangle", 0.05), 90); }
  }

  // ------------------------------------------------------------ Pop-up de début de manche

  function popupManche(p) {
    if (!p || p.statut !== "jeu" || p.phase !== "manche") return;
    let contenu;
    if (suisJoueur(p) && secret?.moi) {
      contenu = `<small>Manche ${p.manche} · ton perso secret</small>${carte(secret.moi, "grande")}<p>Ne le dis à personne.<br>Dis « Je suis le plus… » à l'oral.</p>`;
    } else if (suisArbitre(p) && secret?.tous) {
      contenu = `<small>Manche ${p.manche}</small><h2>Tu es l'arbitre</h2><div class="pb-pop-liste">` +
        (p.ordre || []).map((id) => `<div class="pb-pop-ligne" data-joueur="${id}">${avatar(id)}<b>${echapper(pseudo(id))}</b>${carte(secret.tous[id], "mini")}</div>`).join("") +
        `</div><p>Toi seul vois les persos. Donne les points au fil des affirmations.</p>`;
    } else return;
    const cle = `pb_vu:${p.id}:${p.numero}:${p.manche}`;
    try { if (sessionStorage.getItem(cle)) return; sessionStorage.setItem(cle, "1"); } catch {}
    document.querySelector(".pb-pop")?.remove();
    const fond = document.createElement("div");
    fond.className = "pb-pop";
    fond.style.setProperty("--t", secret?.moi ? teinte(secret.moi.id) : "#8E4EC6");
    fond.innerHTML = `<div class="pb-pop-boite"><span class="pb-pop-halo" aria-hidden="true"></span>${contenu}<button type="button" class="bouton plein grand">C'est parti</button></div>`;
    document.body.appendChild(fond);
    requestAnimationFrame(() => requestAnimationFrame(() => fond.classList.add("visible")));
    const fermer = () => { fond.classList.remove("visible"); setTimeout(() => fond.remove(), 350); };
    fond.addEventListener("click", (e) => { if (e.target === fond || e.target.closest("button")) fermer(); });
    [523, 659, 784, 1047].forEach((f, i) => setTimeout(() => BG.son(f, 0.2, "triangle", 0.05), 150 + i * 85));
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
    if (pt) { pt.classList.remove("tape"); void pt.offsetWidth; pt.classList.add("tape"); return action("point", { id: pt.dataset.point }); }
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
      rev.map((r) => `<div class="pb-pop-ligne" data-joueur="${r.joueur}">${avatar(r.joueur)}<b>${echapper(pseudo(r.joueur))}</b>${carte(r.perso, "mini")}</div>`).join("") + `</div>` : "");
  }
})();
