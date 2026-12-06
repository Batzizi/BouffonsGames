// Petit Bac Express : affichage et actions. Les règles, les réponses cachées et les points sont gérés par la
// fonction SQL public.petit_bac(action, code, options).
(function () {
  const CATEGORIES = ["Rappeur", "Footballeur", "Perso de manga", "Marque", "Ville ou pays", "Film ou série",
    "YouTubeur ou streamer", "Champion LoL", "Bouffe", "Un truc dans une chambre"];
  const GRACE_MS = 1600;

  const $ = (s) => document.querySelector(s);
  const echapper = (s) => String(s ?? "").replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]));
  const initiale = (p) => echapper((p || "?")[0].toUpperCase());
  const simple = (t) => String(t || "").normalize("NFD").replace(/[̀-ͯ]/g, "").toLowerCase().replace(/œ/g, "oe").replace(/[^a-z0-9]/g, "");
  const sansArticle = (t) => simple(String(t || "").toLowerCase().trim().replace(/^(les |le |la |l'|l’|un |une |des |the )/, ""));
  const bonneLettre = (t, l) => !!simple(t) && (simple(t)[0] === l.toLowerCase() || sansArticle(t)[0] === l.toLowerCase());

  let moi = null, partie = null, canal = null, sondage = null;
  let tempsEnvoye = null, feuilleDe = null, minuteurSauvegarde = null, dernierEnvoi = "";

  // ------------------------------------------------------------ Serveur

  let decalage = 0, meilleurAllerRetour = Infinity;
  const maintenant = () => Date.now() + decalage;

  async function appel(action, options = {}, code = partie?.code) {
    if (!moi) { BG.ouvrirPseudo(); throw new Error("Choisis d'abord ton pseudo."); }
    const t0 = Date.now();
    const { data, error } = await BG.sb.rpc("petit_bac", { action, p_code: code ?? null, options });
    const t1 = Date.now();
    if (error) throw new Error(error.message || "Connexion au serveur impossible. Réessaie.");
    // La partie vient d'être modifiée : maj_le est l'heure du serveur, on cale notre horloge dessus.
    if (data?.maj_le && t1 - t0 < meilleurAllerRetour && (!partie || data.version > partie.version)) {
      meilleurAllerRetour = t1 - t0; decalage = new Date(data.maj_le).getTime() - (t0 + t1) / 2;
    }
    return data;
  }

  function recevoir(nouvelle) {
    if (!nouvelle || !nouvelle.id) return;
    if (partie && nouvelle.id === partie.id && nouvelle.version < partie.version) return;
    partie = nouvelle;
    rendu();
  }

  function suivre(p) {
    arreterSuivi();
    recevoir(p);
    history.replaceState(null, "", "?code=" + p.code);
    canal = BG.sb.channel("pb-" + p.id)
      .on("postgres_changes", { event: "*", schema: "public", table: "pb_parties", filter: "id=eq." + p.id }, (e) => {
        if (e.eventType === "DELETE") return quitterVue();
        recevoir(e.new);
      })
      .subscribe();
    sondage = setInterval(async () => {
      if (!partie) return;
      const { data } = await BG.sb.from("pb_parties").select("*").eq("id", partie.id).maybeSingle();
      if (data) recevoir(data); else quitterVue();
    }, 4000);
  }

  function arreterSuivi() {
    if (canal) BG.sb.removeChannel(canal);
    if (sondage) clearInterval(sondage);
    canal = sondage = null;
  }

  function quitterVue() {
    arreterSuivi();
    partie = null; feuilleDe = null;
    history.replaceState(null, "", location.pathname);
    montrer("accueil");
  }

  // ------------------------------------------------------------ Affichage

  const montrer = (nom) => document.querySelectorAll(".vue").forEach((v) => v.classList.toggle("active", v.id === "vue-" + nom));
  const pseudo = (id) => partie?.joueurs.find((j) => j.id === id)?.pseudo || "?";

  function rendu() {
    if (!partie) return montrer("accueil");
    if (!partie.joueurs.some((j) => j.id === moi.id)) return quitterVue();
    if (partie.statut === "salon") return renduSalon();
    if (partie.statut === "finie") return renduFin();
    renduJeu();
  }

  // ---------- Salon
  function renduSalon() {
    montrer("salon");
    const hote = partie.hote === moi.id;
    const r = partie.reglages || {};
    $("#salon-code").textContent = partie.code;
    $("#salon-joueurs").innerHTML = partie.joueurs.map((j) => `<div class="puce-joueur" data-joueur="${j.id}"><span class="initiale">${initiale(j.pseudo)}</span>${echapper(j.pseudo)}` +
      (j.id === partie.hote ? `<span class="hote">hôte</span>` : "") + `</div>`).join("");
    BG.amis?.blocInviter($("#inviter-amis"), partie.code);

    $("#reglage-manches").innerHTML = [5, 8, 10].map((n) =>
      `<button type="button" class="pastille${r.manches === n ? " actif" : ""}" data-manches="${n}" ${hote ? "" : "disabled"}>${n}</button>`).join("");
    const choisies = new Set(r.categories || []);
    $("#reglage-categories").innerHTML = CATEGORIES.map((c) =>
      `<button type="button" class="categorie${choisies.has(c) ? " actif" : ""}" data-categorie="${echapper(c)}" ${hote ? "" : "disabled"}>${echapper(c)}</button>`).join("");
    const perso = r.perso || [];
    const total = choisies.size + perso.length;
    $("#nb-categories").textContent = `· ${total} choisies, 5 tirées par manche`;
    // Les champs « tes catégories » : on ne les réécrit pas pendant que l'hôte tape dedans.
    const zone = $("#reglage-perso");
    if (!zone.contains(document.activeElement)) {
      zone.innerHTML = hote
        ? [0, 1, 2].map((i) => `<input class="champ-perso" maxlength="30" placeholder="Ex. : Insulte gentille" value="${echapper(perso[i] || "")}">`).join("")
        : (perso.length ? perso.map((c) => `<span class="categorie actif">${echapper(c)}</span>`).join("") : `<span class="vide">Aucune</span>`);
    }
    $("#bloc-perso").style.display = hote || perso.length ? "" : "none";

    const n = partie.joueurs.length;
    $("#salon-info").textContent = !hote ? "En attente que l'hôte lance la partie…"
      : n === 1 ? "Tu peux jouer seul pour t'entraîner, ou envoyer le code à tes potes." : `${n} joueurs · ${r.manches || 5} manches`;
    $("#lancer").style.display = hote ? "" : "none";
  }

  async function configurer(changements) {
    const r = partie.reglages || {};
    const options = { manches: r.manches, categories: r.categories, perso: r.perso, ...changements };
    $("#erreur-salon").textContent = "";
    try { recevoir(await appel("configurer", options)); } catch (err) { $("#erreur-salon").textContent = err.message; renduSalon(); }
  }
  $("#reglage-manches").addEventListener("click", (e) => {
    const b = e.target.closest("[data-manches]"); if (!b || b.disabled) return;
    configurer({ manches: Number(b.dataset.manches) });
  });
  $("#reglage-categories").addEventListener("click", (e) => {
    const b = e.target.closest("[data-categorie]"); if (!b || b.disabled) return;
    const liste = new Set(partie.reglages?.categories || []);
    liste.has(b.dataset.categorie) ? liste.delete(b.dataset.categorie) : liste.add(b.dataset.categorie);
    configurer({ categories: [...liste] });
  });
  $("#reglage-perso").addEventListener("change", () => {
    const perso = [...document.querySelectorAll(".champ-perso")].map((i) => i.value.trim()).filter((v) => v.length >= 2);
    configurer({ perso });
  });

  // ---------- Partie
  function cleFeuille() { return `pb:${partie.id}:${partie.manche}`; }
  function mesReponses() { return [...document.querySelectorAll("#feuille input")].map((i) => i.value); }

  function preparerFeuille() {
    const cle = cleFeuille();
    if (feuilleDe === cle) return;
    feuilleDe = cle; dernierEnvoi = "";
    let gardees = [];
    try { gardees = JSON.parse(sessionStorage.getItem(cle) || "[]"); } catch {}
    $("#feuille").innerHTML = partie.categories.map((c, i) =>
      `<label class="case"><span class="nom-cat">${echapper(c)}</span>` +
      `<input data-i="${i}" maxlength="40" spellcheck="false" autocapitalize="words" value="${echapper(gardees[i] || "")}"><i class="ok" aria-hidden="true"></i></label>`).join("");
    marquerCases();
  }

  function marquerCases() {
    if (!partie?.lettre) return;
    document.querySelectorAll("#feuille .case").forEach((c) => {
      const v = c.querySelector("input").value;
      c.classList.toggle("remplie", !!v.trim() && bonneLettre(v, partie.lettre));
      c.classList.toggle("fausse", !!v.trim() && !bonneLettre(v, partie.lettre));
    });
  }

  function sauvegarder(immediat = false) {
    clearTimeout(minuteurSauvegarde);
    const envoyer = async () => {
      if (!partie || partie.statut !== "ecriture") return;
      const reps = mesReponses();
      const texte = JSON.stringify(reps);
      if (texte === dernierEnvoi) return;
      dernierEnvoi = texte;
      try { const p = await appel("ecrire", { reponses: reps }); if (p?.version > partie.version) recevoir(p); }
      catch (err) { dernierEnvoi = ""; }
    };
    if (immediat) envoyer(); else minuteurSauvegarde = setTimeout(envoyer, 600);
  }

  $("#feuille").addEventListener("input", () => {
    try { sessionStorage.setItem(cleFeuille(), JSON.stringify(mesReponses())); } catch {}
    marquerCases(); majBoutonStop(); sauvegarder();
  });
  $("#feuille").addEventListener("keydown", (e) => {
    if (e.key !== "Enter") return;
    e.preventDefault();
    const champs = [...document.querySelectorAll("#feuille input")];
    const i = champs.indexOf(e.target);
    if (i >= 0 && i < champs.length - 1) champs[i + 1].focus(); else if (!$("#stop").disabled) direStop();
  });

  function majBoutonStop() {
    const p = partie;
    const ecrire = p?.statut === "ecriture" && maintenant() >= new Date(p.debut).getTime() && maintenant() < new Date(p.fin_phase).getTime();
    const plein = mesReponses().length > 0 && mesReponses().every((v) => v.trim() && bonneLettre(v, p.lettre));
    $("#stop").disabled = !ecrire || !!p.stop_par || !plein;
  }

  async function direStop() {
    $("#erreur-jeu").textContent = "";
    $("#stop").disabled = true;
    try { recevoir(await appel("stop", { reponses: mesReponses() })); }
    catch (err) { $("#erreur-jeu").textContent = err.message; majBoutonStop(); }
  }
  $("#stop").addEventListener("click", direStop);

  function renduJeu() {
    montrer("jeu");
    const p = partie;
    const vue = $("#vue-jeu");
    vue.dataset.statut = p.statut;
    $("#titre-manche").textContent = `Manche ${p.manche} sur ${p.reglages?.manches || 5}`;
    $("#lettre span").textContent = p.lettre || "?";
    $("#erreur-jeu").textContent = "";
    $("#evenement").textContent = p.dernier_evenement || "";
    $("#lettres-jouees").innerHTML = (p.lettres_jouees || []).map((l) => `<span class="${l === p.lettre ? "actuelle" : ""}">${l}</span>`).join("");

    // Scores, avec qui a tout rempli pendant l'écriture et qui a fini de vérifier pendant le vote.
    const fini = new Set(p.ont_fini || []);
    const points = p.resultat?.points || {};
    $("#scores").innerHTML = [...p.joueurs].sort((a, b) => b.score - a.score).map((j, i) =>
      `<div class="ligne-score${j.id === moi.id ? " moi" : ""}"><span class="rang">${i + 1}</span><span class="initiale">${initiale(j.pseudo)}</span>` +
      `<span class="nom">${echapper(j.pseudo)}${j.id === moi.id ? " <small>toi</small>" : ""}</span>` +
      (p.statut === "ecriture" && fini.has(j.id) ? `<span class="badge-fini">a tout rempli</span>` : "") +
      (p.statut === "vote" && fini.has(j.id) ? `<span class="badge-fini">a vérifié</span>` : "") +
      (p.statut === "resultats" ? `<span class="gain">+${points[j.id] || 0}</span>` : "") +
      (p.stop_par === j.id && p.statut !== "resultats" ? `<span class="badge-stop">STOP</span>` : "") +
      `<b>${j.score}</b></div>`).join("");

    if (p.statut === "ecriture") {
      preparerFeuille();
      $("#consigne").textContent = "Une réponse par catégorie, qui commence par cette lettre.";
      majBoutonStop();
    } else {
      feuilleDe = null;
    }
    if (p.statut === "vote") renduRevue();
    if (p.statut === "resultats") renduResultat();
  }

  function renduRevue() {
    const p = partie;
    const n = p.joueurs.length;
    $("#consigne").textContent = n > 1 ? "Clique sur une réponse qui ne compte pas pour la contester. Refusée si plus de la moitié des autres la contestent."
      : "Vérifie tes réponses.";
    $("#revue").innerHTML = (p.revue || []).map((cat, ci) => `<div class="revue-cat"><div class="nom-cat">${echapper(cat.nom)}</div>` +
      cat.reponses.map((r) => {
        const contre = p.contestations?.[`${ci}:${r.j}`] || [];
        const refusee = contre.length * 2 > n - 1;
        const etat = !r.r ? "vide" : !r.lettre ? "hors-lettre" : refusee ? "refusee" : "";
        const moiContre = contre.includes(moi.id);
        const peutContester = n > 1 && r.r && r.lettre && r.j !== moi.id;
        return `<div class="revue-ligne ${etat}${r.j === moi.id ? " mienne" : ""}">` +
          `<span class="qui">${echapper(pseudo(r.j))}</span><span class="rep">${r.r ? echapper(r.r) : "—"}</span>` +
          (etat === "hors-lettre" ? `<span class="motif">mauvaise lettre</span>` : "") +
          (peutContester ? `<button type="button" class="contester${moiContre ? " actif" : ""}" data-cat="${ci}" data-joueur="${r.j}">👎 ${contre.length || ""}</button>`
            : contre.length ? `<span class="motif">👎 ${contre.length}</span>` : "") + `</div>`;
      }).join("") + `</div>`).join("");
    const fini = (p.ont_fini || []).includes(moi.id);
    $("#pret").disabled = fini;
    $("#pret").textContent = fini ? "En attente des autres…" : "J'ai fini de vérifier";
  }

  $("#revue").addEventListener("click", async (e) => {
    const b = e.target.closest(".contester"); if (!b) return;
    b.disabled = true;
    try { recevoir(await appel("contester", { cat: Number(b.dataset.cat), joueur: b.dataset.joueur })); }
    catch (err) { $("#erreur-jeu").textContent = err.message; b.disabled = false; }
  });
  $("#pret").addEventListener("click", async () => {
    $("#pret").disabled = true;
    try { recevoir(await appel("pret")); } catch (err) { $("#erreur-jeu").textContent = err.message; $("#pret").disabled = false; }
  });

  function renduResultat() {
    const p = partie, r = p.resultat || {};
    const mes = r.points?.[moi.id] || 0;
    $("#consigne").textContent = p.manche >= (p.reglages?.manches || 5) ? "Dernière manche terminée !" : "Prochaine manche dans quelques secondes…";
    const refus = new Set((r.refusees || []).map((x) => `${x.cat}:${x.j}`));
    const pts = {}; for (const d of r.details || []) pts[`${d.cat}:${d.j}`] = d.pts;
    $("#resultat-manche").innerHTML = `<div class="gros-gain">+${mes}<small>point${mes > 1 ? "s" : ""} pour toi</small></div>` +
      (r.stop ? `<div class="info-stop">${echapper(pseudo(r.stop))} a dit STOP : ${r.stop_bonus ? "+1 bonus 🎯" : "pas de bonus (réponse refusée)"}</div>` : "") +
      `<div class="mes-cases">` + (p.revue || []).map((cat, ci) => {
        const mienne = cat.reponses.find((x) => x.j === moi.id) || {};
        const cle = `${ci}:${moi.id}`;
        const v = pts[cle];
        const motif = !mienne.r ? "vide" : !mienne.lettre ? "mauvaise lettre" : refus.has(cle) ? "refusée" : v === 1 ? "doublon" : "unique";
        return `<div class="ma-case ${v ? "" : "zero"}"><span class="nom-cat">${echapper(cat.nom)}</span><span class="rep">${mienne.r ? echapper(mienne.r) : "—"}</span>` +
          `<span class="motif">${motif}</span><b>+${v || 0}</b></div>`;
      }).join("") + `</div>`;
  }

  // ---------- Fin
  function renduFin() {
    montrer("fin");
    const p = partie;
    const classes = [...p.joueurs].sort((a, b) => b.score - a.score);
    const gagnants = classes.filter((j) => j.gagne);
    $("#fin-titre").textContent = p.joueurs.length === 1 ? `${classes[0].score} points` :
      gagnants.length === 1 ? `${gagnants[0].pseudo} gagne !` : gagnants.length ? `Égalité !` : "Partie terminée";
    const nbM = p.historique?.length || 0;
    $("#fin-detail").textContent = `${nbM} manche${nbM > 1 ? "s" : ""} · lettres ${(p.lettres_jouees || []).join(", ")}`;
    $("#fin-classement").innerHTML = classes.map((j, i) =>
      `<div class="ligne-score${j.id === moi.id ? " moi" : ""}${j.gagne ? " gagne" : ""}"><span class="rang">${j.gagne ? "🏆" : i + 1}</span><span class="initiale">${initiale(j.pseudo)}</span>` +
      `<span class="nom">${echapper(j.pseudo)}</span><b>${j.score}</b></div>`).join("");
    // Meilleure trouvaille : une réponse unique (2 points), jamais contestée, la plus longue de la partie.
    let top = null;
    for (const h of p.historique || []) {
      const pts = {}; for (const d of h.resultat?.details || []) pts[`${d.cat}:${d.j}`] = d.pts;
      (h.revue || []).forEach((cat, ci) => cat.reponses.forEach((r) => {
        if (pts[`${ci}:${r.j}`] === 2 && (!top || r.r.length > top.r.length)) top = { r: r.r, j: r.j, cat: cat.nom, lettre: h.lettre };
      }));
    }
    $("#fin-trouvaille").innerHTML = top
      ? `<div class="petit-titre">Meilleure trouvaille</div><div class="trouvaille-carte"><b>${echapper(top.r)}</b><span>${echapper(top.cat)} en ${top.lettre} · ${echapper(pseudo(top.j))}</span></div>` : "";
    $("#rejouer").style.display = p.hote === moi.id ? "" : "none";
  }

  // ------------------------------------------------------------ Chrono

  setInterval(() => {
    const p = partie;
    if (!p || !["ecriture", "vote", "resultats"].includes(p.statut) || !p.fin_phase) return;
    const t = maintenant();
    const fin = new Date(p.fin_phase).getTime();
    const debut = p.statut === "ecriture" ? new Date(p.debut).getTime() : null;
    const lettre = $("#lettre");

    if (p.statut === "ecriture" && t < debut) {
      // Roulette : les lettres défilent jusqu'à la vraie.
      lettre.classList.add("roule");
      lettre.querySelector("span").textContent = "ABCDEFGHIJLMNOPRSTV"[Math.floor(t / 70) % 19];
      $("#phase").textContent = "Tirage de la lettre…";
      $("#secondes").textContent = "";
      $("#barre").style.width = "100%";
      document.querySelectorAll("#feuille input").forEach((i) => { i.disabled = true; });
      $("#stop").disabled = true;
      return;
    }
    if (lettre.classList.contains("roule")) {
      lettre.classList.remove("roule");
      lettre.querySelector("span").textContent = p.lettre;
      lettre.classList.add("tombe"); setTimeout(() => lettre.classList.remove("tombe"), 600);
      const premier = document.querySelector("#feuille input");
      document.querySelectorAll("#feuille input").forEach((i) => { i.disabled = false; });
      premier?.focus();
    }

    const reste = Math.max(0, fin - t);
    const total = p.statut === "ecriture" ? (p.stop_par ? 5000 : 60000) : p.statut === "vote" ? 45000 : 8000;
    $("#barre").style.width = Math.min(100, (reste / total) * 100) + "%";
    $("#barre").classList.toggle("urgent", p.statut === "ecriture" && (reste < 10000 || !!p.stop_par));
    $("#secondes").textContent = Math.ceil(reste / 1000) + " s";
    $("#phase").textContent = p.statut === "ecriture" ? (p.stop_par ? "Dépêche-toi !" : "À vos stylos !")
      : p.statut === "vote" ? "Vérification des réponses" : "Résultats de la manche";

    if (p.statut === "ecriture") {
      const fige = t >= fin;
      document.querySelectorAll("#feuille input").forEach((i) => { i.disabled = fige; });
      if (fige && !$("#feuille").classList.contains("fige")) { $("#feuille").classList.add("fige"); sauvegarder(true); }
      if (!fige) $("#feuille").classList.remove("fige");
      $("#alerte-stop").textContent = p.stop_par ? `${p.stop_par === moi.id ? "Tu as" : pseudo(p.stop_par) + " a"} dit STOP ! Plus que ${Math.ceil(reste / 1000)} s` : "";
      $("#alerte-stop").classList.toggle("visible", !!p.stop_par);
      majBoutonStop();
    }

    // Fin de phase : on demande au serveur de passer à la suite (une fois par phase).
    const cle = `${p.id}:${p.statut}:${p.manche}:${p.version}`;
    if (t > fin + GRACE_MS && tempsEnvoye !== cle) {
      tempsEnvoye = cle;
      appel("temps").then(recevoir).catch(() => { tempsEnvoye = null; });
    }
  }, 100);

  // ------------------------------------------------------------ Boutons

  function bouton(sel, zoneErreur, action, texteAttente) {
    $(sel).addEventListener("click", async (e) => {
      e.preventDefault();
      const b = e.currentTarget, texte = b.textContent;
      b.disabled = true; $(zoneErreur).textContent = "";
      if (texteAttente) b.textContent = texteAttente;
      try { await action(); } catch (err) { $(zoneErreur).textContent = err.message; }
      finally { b.disabled = false; b.textContent = texte; if (partie?.statut === "salon") renduSalon(); }
    });
  }
  bouton("#creer", "#erreur-accueil", async () => suivre(await appel("creer", {}, null)));
  bouton("#lancer", "#erreur-salon", async () => recevoir(await appel("lancer")));
  bouton("#quitter", "#erreur-salon", async () => { await appel("quitter"); quitterVue(); });
  bouton("#rejouer", "#erreur-fin", async () => recevoir(await appel("rejouer")));

  $("#form-rejoindre").addEventListener("submit", async (e) => {
    e.preventDefault(); $("#erreur-accueil").textContent = "";
    try { suivre(await appel("rejoindre", {}, $("#champ-code").value)); }
    catch (err) { $("#erreur-accueil").textContent = err.message; }
  });
  $("#champ-code").addEventListener("input", (e) => { e.target.value = e.target.value.toUpperCase().replace(/[^A-Z]/g, ""); });

  $("#copier-lien").addEventListener("click", async (e) => {
    const lien = location.origin + location.pathname + "?code=" + partie.code;
    try { await navigator.clipboard.writeText(lien); e.target.textContent = "Lien copié !"; } catch { e.target.textContent = lien; }
    setTimeout(() => { e.target.textContent = "Copier le lien d'invitation"; }, 2500);
  });

  // ------------------------------------------------------------ Démarrage

  async function demarrer(joueur) {
    if (!joueur || moi) return;
    moi = joueur;
    const code = new URLSearchParams(location.search).get("code");
    if (!code) return montrer("accueil");
    try { suivre(await appel("rejoindre", {}, code)); }
    catch (err) { montrer("accueil"); $("#erreur-accueil").textContent = err.message; }
  }
  montrer("accueil");
  document.addEventListener("bg:joueur", (e) => demarrer(e.detail));
  BG.pret.then(() => demarrer(BG.joueur));

  // Pour vérifier l'affichage sans serveur : BG.petitBac.apercu(joueur, partie)
  BG.petitBac = { apercu: (j, p) => { moi = j; partie = null; recevoir(p); } };
})();
