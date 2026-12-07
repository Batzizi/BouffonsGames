// Loup-garou : affichage et actions. Rôles secrets, nuits et votes : fonctions SQL public.loup_garou() et public.loup_garou_moi().
(function () {
  const ROLES = {
    loup: { nom: "Loup-garou", ico: "🐺", camp: "loups", texte: "Chaque nuit, mets-toi d'accord avec les autres loups pour dévorer un villageois. Le jour, fais-toi passer pour un innocent." },
    voyante: { nom: "Voyante", ico: "🔮", camp: "village", texte: "Chaque nuit, découvre le vrai rôle d'un joueur. Aide le village… sans te faire repérer par les loups." },
    sorciere: { nom: "Sorcière", ico: "🧪", camp: "village", texte: "Une potion pour sauver la victime des loups, une potion pour empoisonner quelqu'un. Une seule fois chacune." },
    villageois: { nom: "Villageois", ico: "🧑‍🌾", camp: "village", texte: "Pas de pouvoir, mais ta voix compte : débats, observe, et vote pour éliminer les loups." },
  };
  const PHASES = {
    loups: { ciel: "nuit", titre: "Les loups-garous choisissent leur victime", total: 45000 },
    voyante: { ciel: "nuit", titre: "La voyante sonde un joueur", total: 25000 },
    sorciere: { ciel: "nuit", titre: "La sorcière prépare ses potions", total: 25000 },
    jour: { ciel: "jour", titre: "Débat et vote du village", total: 120000 },
    verdict: { ciel: "jour", titre: "Le village a voté", total: 7000 },
  };
  let secret = null, secretDe = null, chargement = false, cibleSorciere = null;

  const jeu = BG.partieCommune({
    rpc: "loup_garou", table: "lg_parties", minJoueurs: 4,
    rendu: { salon: renduSalon, jeu: renduJeu, fin: renduFin },
    avantRendu(p, avant) {
      if (avant && avant.statut !== p.statut) {
        if (p.statut === "loups") BG.son(196, 0.6, "sine", 0.12);
        if (p.statut === "jour") { BG.son(660, 0.15); setTimeout(() => BG.son(880, 0.25), 140); }
        cibleSorciere = null;
      }
      chargerSecret(p);
    },
    tic(p, t) {
      const total = p.statut === "jour" ? (p.reglages?.secondes || 120) * 1000 : PHASES[p.statut]?.total || 30000;
      jeu.chrono(p, t, total);
    },
  });
  const { $, echapper, initiale } = jeu;
  const moiJ = () => jeu.partie?.joueurs.find((j) => j.id === jeu.moi.id) || {};

  // Ce que je sais en secret : on le redemande à chaque changement de la partie.
  async function chargerSecret(p) {
    if (p.statut === "salon") { secret = null; return; }
    const cle = `${p.id}:${p.version}`;
    if (secretDe === cle || chargement) return;
    chargement = true;
    try {
      const { data } = await BG.sb.rpc("loup_garou_moi", { p_id: p.id });
      secret = data; secretDe = cle;
    } finally { chargement = false; }
    if (jeu.partie?.id === p.id) jeu.rendu();
    if (jeu.partie && jeu.partie.version !== p.version) chargerSecret(jeu.partie);
  }

  // ------------------------------------------------------------ Salon
  function renduSalon(p) {
    const r = p.reglages || {}, hote = p.hote === jeu.moi.id, n = p.joueurs.length;
    const pastilles = (sel, valeurs, actuelle, cle, texte) => jeu.poser(sel, valeurs.map((v) =>
      `<button type="button" class="pastille${actuelle === v ? " actif" : ""}" data-cle="${cle}" data-v="${v}" ${hote ? "" : "disabled"}>${texte(v)}</button>`).join(""));
    pastilles("#reglage-voyante", [true, false], r.voyante !== false, "voyante", (v) => (v ? "Oui" : "Non"));
    pastilles("#reglage-sorciere", [true, false], r.sorciere !== false, "sorciere", (v) => (v ? "Oui" : "Non"));
    pastilles("#reglage-secondes", [60, 120, 180, 240], r.secondes || 120, "secondes", (v) => (v >= 120 ? v / 60 + " min" : v + " s"));
    const loups = n <= 6 ? 1 : n <= 10 ? 2 : 3;
    const speciaux = (r.voyante !== false ? 1 : 0) + (r.sorciere !== false && n >= 5 ? 1 : 0);
    jeu.poser("#compo", `<div><strong>🐺 ${loups}</strong> loup${loups > 1 ? "s" : ""}</div>` +
      (r.voyante !== false ? `<div><strong>🔮 1</strong> voyante</div>` : "") + (r.sorciere !== false && n >= 5 ? `<div><strong>🧪 1</strong> sorcière</div>` : "") +
      `<div><strong>🧑‍🌾 ${Math.max(0, n - loups - speciaux)}</strong> villageois</div>`);
  }
  document.querySelector("#vue-salon").addEventListener("click", async (e) => {
    const b = e.target.closest("[data-cle]"); if (!b || b.disabled) return;
    const r = jeu.partie.reglages || {};
    const v = b.dataset.cle === "secondes" ? Number(b.dataset.v) : b.dataset.v === "true";
    try { jeu.recevoir(await jeu.appel("configurer", { ...r, [b.dataset.cle]: v })); } catch (err) { $("#erreur-salon").textContent = err.message; }
  });

  // ------------------------------------------------------------ Partie
  function renduJeu(p) {
    const ph = PHASES[p.statut] || {};
    const moi = moiJ(), vivant = moi.vivant, role = secret?.role;
    document.body.dataset.ciel = ph.ciel || "nuit";
    const nuit = ph.ciel === "nuit";
    jeu.poser("#ciel", `<div class="astre">${nuit ? "🌙" : "☀️"}</div><div><div class="petit-titre">${nuit ? "Nuit" : "Jour"} ${p.nuit}</div>` +
      `<h2>${ph.titre || ""}</h2></div>`);
    $("#phase").textContent = p.dernier_evenement || "";

    // Ma carte de rôle
    const R = ROLES[role];
    jeu.poser("#carte-role", R ? `<div class="petit-titre">Ton rôle</div><div class="role-ico">${R.ico}</div><div class="role-nom ${R.camp}">${R.nom}</div>` +
      `<p>${R.texte}</p>` + (role === "loup" && secret.loups?.length > 1 ? `<div class="complices">Avec toi : ${secret.loups.filter((id) => id !== jeu.moi.id).map((id) => `<b>${echapper(jeu.pseudo(id))}</b>`).join(", ")}</div>` : "") +
      (role === "sorciere" ? `<div class="potions"><span class="${secret.vie ? "" : "vide"}">💚 Vie</span><span class="${secret.mort ? "" : "vide"}">💀 Mort</span></div>` : "") +
      (role === "voyante" && secret.vus?.length ? `<div class="vus">${secret.vus.map((v) => `<div>${echapper(jeu.pseudo(v.id))} : <b>${ROLES[v.role]?.ico} ${ROLES[v.role]?.nom}</b></div>`).join("")}</div>` : "") +
      (!vivant ? `<div class="mort-texte">💀 Tu es mort. Tu regardes la partie en silence.</div>` : "")
      : `<div class="petit-titre">Ton rôle</div><div class="vide">…</div>`);

    // Ce que je peux faire maintenant
    const jeJoue = vivant && ((p.statut === "loups" && role === "loup") || (p.statut === "voyante" && role === "voyante" && !secret?.a_vu) ||
      (p.statut === "sorciere" && role === "sorciere") || p.statut === "jour");
    let action = "";
    if (!vivant) action = `<div class="dors">Les morts ne parlent pas… 🤫</div>`;
    else if (p.statut === "loups") action = role === "loup" ? `<b>Choisis ta victime.</b> Les autres loups voient ton choix ; mettez-vous d'accord.` : `<div class="dors">Ferme les yeux… 😴</div>`;
    else if (p.statut === "voyante") action = role === "voyante" ? (secret?.a_vu ? `<b>Vision reçue.</b> Regarde ta carte à droite.` : `<b>Choisis un joueur</b> pour découvrir son rôle.`) : `<div class="dors">Ferme les yeux… 😴</div>`;
    else if (p.statut === "sorciere") {
      if (role === "sorciere") {
        const victime = secret?.victime;
        action = (victime ? `Les loups ont attaqué <b>${echapper(jeu.pseudo(victime))}</b>.` : `Les loups n'ont attaqué personne.`) +
          `<div class="boutons-sorciere">` +
          (victime && secret.vie && !secret.sauvee ? `<button class="bouton plein petit" data-potion="vie">💚 Le sauver</button>` : "") +
          (secret.sauvee ? `<span class="etat vert">Sauvé ✓</span>` : "") +
          (secret.mort && !secret.tuee ? `<button class="bouton leger petit" data-potion="mort" ${cibleSorciere ? "" : "disabled"}>💀 Empoisonner ${cibleSorciere ? echapper(jeu.pseudo(cibleSorciere)) : "(choisis un joueur)"}</button>` : "") +
          (secret.tuee ? `<span class="etat rouge">${echapper(jeu.pseudo(secret.tuee))} empoisonné</span>` : "") +
          `<button class="bouton lien" data-potion="fini">Terminer</button></div>`;
      } else action = `<div class="dors">Ferme les yeux… 😴</div>`;
    } else if (p.statut === "jour") {
      const morts = p.morts_nuit || [];
      action = (morts.length ? morts.map((m) => `<div class="annonce-mort">💀 <b>${echapper(jeu.pseudo(m.id))}</b> est mort cette nuit. C'était ${roleTexte(m.role)}.</div>`).join("")
        : `<div class="annonce-mort calme">🌅 Personne n'est mort cette nuit.</div>`) + `<b>Votez</b> pour éliminer un suspect.`;
    } else if (p.statut === "verdict") {
      action = p.elimine ? `<div class="annonce-mort">⚖️ <b>${echapper(jeu.pseudo(p.elimine.id))}</b> est éliminé (${p.elimine.voix} voix). C'était ${roleTexte(p.elimine.role)}.</div>`
        : `<div class="annonce-mort calme">⚖️ Égalité : personne n'est éliminé.</div>`;
    }
    jeu.poser("#action", action);

    // Le village : une tuile par joueur
    const votes = p.statut === "jour" || p.statut === "verdict" ? p.votes || {} : role === "loup" && p.statut === "loups" ? secret?.votes_loups || {} : {};
    const compte = {}; for (const c of Object.values(votes)) compte[c] = (compte[c] || 0) + 1;
    const monChoix = p.statut === "sorciere" ? cibleSorciere : votes[jeu.moi.id];
    const loups = new Set(role === "loup" ? secret?.loups || [] : []);
    jeu.poser("#village", p.joueurs.map((j) => {
      const visable = jeJoue && j.vivant && j.id !== jeu.moi.id && !(p.statut === "loups" && loups.has(j.id));
      const qui = Object.entries(votes).filter(([, c]) => c === j.id).map(([v]) => `<i title="${echapper(jeu.pseudo(v))}">${initiale(jeu.pseudo(v))}</i>`).join("");
      return `<button type="button" class="habitant${j.vivant ? "" : " mort"}${j.id === jeu.moi.id ? " moi" : ""}${monChoix === j.id ? " choisi" : ""}${loups.has(j.id) ? " complice" : ""}"` +
        ` data-id="${j.id}" data-joueur="${j.id}" ${visable ? "" : "disabled"}>` +
        `<span class="tete-hab">${j.vivant ? initiale(j.pseudo) : "💀"}</span><span class="nom-hab">${echapper(j.pseudo)}</span>` +
        (j.role ? `<span class="role-hab">${ROLES[j.role]?.ico} ${ROLES[j.role]?.nom}</span>` : loups.has(j.id) ? `<span class="role-hab">🐺 Loup</span>` : "") +
        (compte[j.id] ? `<span class="voix">${compte[j.id]}</span>` : "") + (qui ? `<span class="votants">${qui}</span>` : "") + `</button>`;
    }).join(""));
    $("#village").classList.toggle("actif", jeJoue);

    // Composition et journal
    const rp = p.roles_partie || {};
    const morts = {}; for (const j of p.joueurs) if (!j.vivant && j.role) morts[j.role] = (morts[j.role] || 0) + 1;
    jeu.poser("#compo-jeu", Object.keys(ROLES).filter((r) => rp[r]).map((r) =>
      `<div class="ligne-compo"><span>${ROLES[r].ico} ${ROLES[r].nom}</span><b>${rp[r] - (morts[r] || 0)}<small>/${rp[r]}</small></b></div>`).join(""));
    jeu.poser("#journal", (p.journal || []).length ? [...p.journal].reverse().map((l) => `<div>${echapper(l.texte)}</div>`).join("") : `<div class="vide">La première nuit commence…</div>`);
  }
  const roleTexte = (r) => r === "loup" ? "un <b>loup-garou</b> 🐺" : r === "voyante" ? "la <b>voyante</b> 🔮" : r === "sorciere" ? "la <b>sorcière</b> 🧪" : "un <b>villageois</b> 🧑‍🌾";

  async function agir(options) {
    $("#erreur-jeu").textContent = "";
    try { jeu.recevoir(await jeu.appel("agir", options)); secretDe = null; chargerSecret(jeu.partie); }
    catch (err) { $("#erreur-jeu").textContent = err.message; }
  }
  $("#village").addEventListener("click", (e) => {
    const b = e.target.closest(".habitant"); if (!b || b.disabled) return;
    const p = jeu.partie, id = b.dataset.id;
    BG.son(440, 0.06);
    if (p.statut === "sorciere") { cibleSorciere = cibleSorciere === id ? null : id; return jeu.rendu(); }
    const actuel = p.statut === "jour" ? p.votes?.[jeu.moi.id] : secret?.votes_loups?.[jeu.moi.id];
    agir({ cible: actuel === id && p.statut !== "voyante" ? "" : id });
  });
  $("#action").addEventListener("click", (e) => {
    const b = e.target.closest("[data-potion]"); if (!b || b.disabled) return;
    agir({ potion: b.dataset.potion, cible: b.dataset.potion === "mort" ? cibleSorciere : "" });
  });

  // ------------------------------------------------------------ Fin
  function renduFin(p) {
    document.body.dataset.ciel = "jour";
    const village = p.vainqueur === "village";
    $("#fin-titre").textContent = village ? "Le village gagne ! 🧑‍🌾" : "Les loups gagnent ! 🐺";
    $("#fin-detail").textContent = `${p.nuit} nuit${p.nuit > 1 ? "s" : ""}`;
    jeu.poser("#roles-fin", p.joueurs.map((j) => `<div class="role-fin ${ROLES[j.role]?.camp || ""}${j.vivant ? "" : " mort"}"><span>${ROLES[j.role]?.ico || "?"}</span>` +
      `<b>${echapper(j.pseudo)}</b><small>${ROLES[j.role]?.nom || ""}${j.vivant ? "" : " · mort"}</small></div>`).join(""));
    BG.classementFin($("#fin-classement"), p.joueurs.map((j) => ({
      id: j.id, nom: j.pseudo, rang: j.gagne ? 1 : 2, statut: j.gagne ? "Gagné" : "Perdu", detail: ROLES[j.role]?.nom || "", moi: j.id === jeu.moi.id,
    })), { sansScore: true });
  }
})();
