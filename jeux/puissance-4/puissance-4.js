// Puissance 4 : affichage et actions. Règles, tours, manches et victoire : fonction SQL public.puissance_4().
(function () {
  const COULEUR = { R: "r", J: "j" };
  const NOM_COULEUR = { R: "Rouge", J: "Jaune" };
  const jeton = (k, extra = "") => `<span class="jeton ${COULEUR[k] || ""}${extra}"></span>`;
  // Photo de profil (ou initiale) avec le jeton de sa couleur en médaillon. La photo et le cadre
  // sont posés tout seuls par js/perso.js grâce à data-joueur sur l'élément parent.
  const identite = (j, k) => `<span class="p4-identite ${COULEUR[k] || ""}"><span class="initiale p4-pp">${echapper((j.pseudo || "?")[0].toUpperCase())}</span>${jeton(k, " p4-medaillon")}</span>`;

  let jetons = new Map();       // case -> élément du jeton affiché
  let grilleAffichee = null;    // grille actuellement dessinée
  let partieAffichee = null;    // id:numero:manche, pour savoir quand repartir de zéro
  let enCours = null;           // coup envoyé au serveur, pas encore confirmé {i, k}
  let colonneSurvol = 3;
  let vidage = null;

  const jeu = BG.partieCommune({
    rpc: "puissance_4", table: "p4_parties", minJoueurs: 2, salonJoueursPerso: true,
    rendu: { salon: renduSalon, jeu: renduJeu, fin: renduFin },
    tic,
  });
  const { $, echapper } = jeu;
  const monJoueur = () => jeu.partie?.joueurs.find((j) => j.id === jeu.moi.id) || {};
  const joueurDe = (p, k) => p.joueurs.find((j) => j.couleur === k);

  // ------------------------------------------------------------ Plateau (dessiné une fois)
  (function construirePlateau() {
    const C = 100, B = 22, L = 7 * C + 2 * B, H = 6 * C + 2 * B;
    let trous = "";
    for (let l = 0; l < 6; l++) for (let c = 0; c < 7; c++) trous += `<circle cx="${B + C / 2 + c * C}" cy="${B + C / 2 + l * C}" r="40"/>`;
    $(".p4-facade").innerHTML = `<svg viewBox="0 0 ${L} ${H}" preserveAspectRatio="none" aria-hidden="true">
      <defs>
        <linearGradient id="p4-bleu" x1="0" y1="0" x2="0.35" y2="1"><stop offset="0" stop-color="#3F6FD1"/><stop offset=".55" stop-color="#2A52B4"/><stop offset="1" stop-color="#1D3B8A"/></linearGradient>
        <radialGradient id="p4-reflet" cx=".5" cy="-.05" r=".75"><stop offset="0" stop-color="#fff" stop-opacity=".2"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></radialGradient>
        <mask id="p4-masque"><rect width="${L}" height="${H}" fill="#fff"/><g fill="#000">${trous}</g></mask>
      </defs>
      <g mask="url(#p4-masque)">
        <rect width="${L}" height="${H}" rx="36" fill="url(#p4-bleu)"/>
        <rect width="${L}" height="${H}" rx="36" fill="url(#p4-reflet)"/>
        <rect x="1.5" y="1.5" width="${L - 3}" height="${H - 3}" rx="34.5" fill="none" stroke="#fff" stroke-opacity=".28" stroke-width="3"/>
      </g>
    </svg>`;
    $("#p4-trous").innerHTML = "<i></i>".repeat(42);
    $("#p4-colonnes").innerHTML = Array.from({ length: 7 }, (_, c) => `<button type="button" data-c="${c}" aria-label="Colonne ${c + 1}"></button>`).join("");
  })();

  // ------------------------------------------------------------ Salon
  function renduSalon(p) {
    const hote = p.hote === jeu.moi.id;
    const [a, b] = p.joueurs;
    const siege = (j, k) => j
      ? `<div class="siege${j.id === jeu.moi.id ? " moi" : ""}" data-joueur="${j.id}" data-garder-couleurs>${identite(j, k)}<b>${echapper(j.pseudo)}</b><small>${j.id === jeu.moi.id ? "Toi · " : ""}${NOM_COULEUR[k]}</small></div>`
      : `<div class="siege vide" data-garder-couleurs>${jeton(k)}<b>En attente…</b><small>Invite un ami</small></div>`;
    jeu.poser("#duel-salon", siege(a, "R") + `<span class="vs">VS</span>` + siege(b, "J"));
    const file = p.joueurs.slice(2);
    jeu.poser("#file-salon", file.length ? `<div class="petit-titre">Ils regardent et jouent ensuite</div><div class="file">` +
      file.map((j, i) => `<div class="attendant"><span class="rang">${i + 1}</span><span>${echapper(j.pseudo)}${j.id === jeu.moi.id ? " (toi)" : ""}</span>` +
        (hote ? `<button type="button" class="bouton leger" data-faire-jouer="${j.id}">Faire jouer</button>` : "") + `</div>`).join("") + `</div>` : "");
    if (p.joueurs.length < 2) $("#salon-info").textContent = "Il faut un adversaire pour lancer.";
  }
  $("#file-salon").addEventListener("click", async (e) => {
    const b = e.target.closest("[data-faire-jouer]"); if (!b) return;
    try { jeu.recevoir(await jeu.appel("echanger", { id: b.dataset.faireJouer })); } catch (err) { $("#erreur-salon").textContent = err.message; }
  });

  // ------------------------------------------------------------ Partie
  function bandeau(p) {
    const boite = $("#p4-duel");
    const R = joueurDe(p, "R") || {}, J = joueurDe(p, "J") || {};
    const cle = `${R.id}|${J.id}|${R.pseudo}|${J.pseudo}`;
    // On ne reconstruit les cartes que si les joueurs changent : sinon seules les classes bougent,
    // ce qui laisse les transitions CSS animer le passage d'un tour à l'autre.
    if (boite.dataset.cle !== cle) {
      const carte = (k, j, cote) => `<div class="joueur-p4 ${COULEUR[k]} ${cote}" data-k="${k}" data-joueur="${j.id || ""}" data-garder-couleurs>${identite(j, k)}<div class="qui">` +
        `<b>${echapper(j.pseudo || "?")}</b><small>${j.id === jeu.moi.id ? "Toi · " : ""}${NOM_COULEUR[k]}</small>` +
        `</div><span class="chrono" data-k="${k}"></span></div>`;
      boite.innerHTML = carte("R", R, "gauche") + `<div class="p4-vs">VS</div>` + carte("J", J, "droite");
      boite.dataset.cle = cle;
    }
    boite.querySelectorAll(".joueur-p4").forEach((c) => c.classList.toggle("actif", p.phase === "coup" && p.tour === c.dataset.k));
    boite.classList.toggle("fini", p.phase !== "coup");
  }


  function texteEtat(p) {
    const m = monJoueur();
    if (p.phase === "fin_manche") {
      if (p.vainqueur === "nul") return { html: "Grille pleine : <b>match nul</b>, on rejoue." };
      const j = joueurDe(p, p.vainqueur);
      return { html: j?.id === jeu.moi.id ? "<b>Bien joué, tu as aligné 4 jetons !</b>" : `<b>${echapper(j?.pseudo)}</b> aligne 4 jetons.` };
    }
    const hasard = p.dernier?.hasard ? `<span>Temps écoulé, jeton joué au hasard. </span>`
      : p.coups === 0 && p.manche === 1 ? `<span>🎲 Tiré au sort · </span>` : "";
    if (m.couleur && m.couleur === p.tour) return { html: `${hasard}${jeton(p.tour, " pastille-tour")}<b>À toi de jouer</b><span class="secondes" id="secondes"></span>`, aToi: true };
    return { html: `${hasard}${jeton(p.tour, " pastille-tour")}Au tour de <b>${echapper(joueurDe(p, p.tour)?.pseudo)}</b><span class="secondes" id="secondes"></span>` };
  }

  function renduJeu(p) {
    const m = monJoueur();
    bandeau(p);
    const etat = texteEtat(p);
    jeu.poser("#p4-etat", etat.html);
    $("#p4-etat").classList.toggle("a-toi", !!etat.aToi);

    const monTour = m.couleur && m.couleur === p.tour && p.phase === "coup";
    $(".p4-zone").classList.toggle("mon-tour", !!monTour);
    $("#p4-fantome").className = "p4-fantome " + (COULEUR[m.couleur] || "");
    $("#p4-fantome").style.setProperty("--col", colonneSurvol);
    document.querySelectorAll("#p4-colonnes button").forEach((b) => { b.disabled = !monTour || p.grille[+b.dataset.c] !== "."; });

    dessinerGrille(p);
    if ($(".p4-zone").classList.contains("survol")) apercu(colonneSurvol);

    const specs = p.joueurs.filter((j) => !j.couleur);
    $("#p4-spectateurs").innerHTML = specs.length
      ? (specs.length === 1 ? `👀 <b>${echapper(specs[0].pseudo)}</b> regarde et joue la partie suivante`
        : `👀 ${specs.map((j) => `<b>${echapper(j.pseudo)}</b>`).join(", ")} regardent · prochain : <b>${echapper(specs[0].pseudo)}</b>`) : "";
    // Les joueurs peuvent abandonner, les spectateurs quitter.
    const ab = $("#abandonner");
    if (!m.couleur) { ab.dataset.mode = "quitter"; ab.textContent = "Quitter"; }
    else { ab.dataset.mode = "abandon"; if (!ab.classList.contains("confirmer")) ab.textContent = "Abandonner"; }
  }

  // Dessine les jetons : n'anime que ceux qui viennent d'arriver.
  function dessinerGrille(p) {
    const cle = `${p.id}:${p.numero}:${p.manche}`;
    const boite = $("#p4-jetons");
    if (partieAffichee !== cle) {
      // Nouvelle manche : si des jetons sont là, la grille se vide par le bas avant de repartir.
      const ancien = partieAffichee; partieAffichee = cle;
      if (ancien && ancien.split(":").slice(0, 2).join(":") === cle.split(":").slice(0, 2).join(":") && jetons.size) {
        boite.classList.add("vidage");
        clearTimeout(vidage);
        vidage = setTimeout(() => { boite.innerHTML = ""; boite.classList.remove("vidage"); jetons = new Map(); grilleAffichee = null; dessinerGrille(jeu.partie || p); }, 750);
        return;
      }
      boite.innerHTML = ""; jetons = new Map(); grilleAffichee = null;
    }
    if (boite.classList.contains("vidage")) return;
    const premierDessin = grilleAffichee === null;
    for (let i = 0; i < 42; i++) {
      const k = p.grille[i];
      if (k === ".") {
        if (jetons.has(i) && !(enCours && enCours.i === i)) { jetons.get(i).remove(); jetons.delete(i); }
        continue;
      }
      if (jetons.has(i)) { jetons.get(i).className = jetons.get(i).className.replace(/\b[rj]\b/, COULEUR[k]); continue; }
      poserJeton(i, k, !premierDessin);
    }
    grilleAffichee = p.grille;
    jetons.forEach((el, i) => el.classList.toggle("gagnant", (p.gagnantes || []).includes(i)));
    // Les rebords des trous passent devant la façade : c'est là qu'on marque le dernier jeton et la ligne gagnante.
    document.querySelectorAll("#p4-trous i").forEach((t, i) => {
      t.className = (p.phase === "coup" && p.dernier?.i === i ? "dernier" : "") +
        ((p.gagnantes || []).includes(i) ? " gagnant " + (COULEUR[p.grille[i]] || "") : "");
    });
    boite.classList.toggle("fin", p.phase === "fin_manche" && p.vainqueur !== "nul");
  }

  function poserJeton(i, k, animer) {
    const l = Math.floor(i / 7), c = i % 7;
    const el = document.createElement("span");
    el.className = "jeton " + COULEUR[k];
    el.style.setProperty("--c", c); el.style.setProperty("--l", l);
    if (animer) {
      const duree = 0.22 + Math.sqrt(l + 1) * 0.13;
      el.style.setProperty("--depuis", `calc(${-(l + 1.15)} * var(--case))`);
      el.style.setProperty("--duree", duree + "s");
      el.classList.add("tombe");
      // Animation finie : on retire la classe, sinon elle bloquerait l'effet « estompé » de fin de manche.
      el.addEventListener("animationend", (e) => { if (e.animationName === "p4-rebond") el.classList.remove("tombe"); });
      setTimeout(() => sonJeton(l), duree * 1000);
    }
    $("#p4-jetons").appendChild(el);
    jetons.set(i, el);
    return el;
  }

  // ------------------------------------------------------------ Son du jeton qui tombe
  // Un « clac » de jeton : petit choc (bruit très court), tintement aigu, puis un second clac plus doux au rebond.
  let ctx = null;
  function sonJeton(l) {
    try {
      ctx = ctx || new (window.AudioContext || window.webkitAudioContext)();
      if (ctx.state === "suspended") ctx.resume();
      const t0 = ctx.currentTime;
      const sortie = ctx.createGain(); sortie.gain.value = 0.9; sortie.connect(ctx.destination);
      const clac = (t, force) => {
        // Choc : bruit filtré très court
        const n = ctx.createBuffer(1, Math.floor(ctx.sampleRate * 0.03), ctx.sampleRate), d = n.getChannelData(0);
        for (let i = 0; i < d.length; i++) d[i] = (Math.random() * 2 - 1) * Math.pow(1 - i / d.length, 3);
        const src = ctx.createBufferSource(); src.buffer = n;
        const filtre = ctx.createBiquadFilter(); filtre.type = "bandpass"; filtre.frequency.value = 3200; filtre.Q.value = 0.9;
        const gb = ctx.createGain(); gb.gain.value = 0.55 * force;
        src.connect(filtre).connect(gb).connect(sortie); src.start(t);
        // Tintement : deux notes aiguës qui s'éteignent vite (plus aigu quand le jeton tombe moins bas)
        const base = 1650 + (5 - l) * 70;
        [[base, 0.22], [base * 1.52, 0.12], [base * 2.31, 0.06]].forEach(([f, v]) => {
          const o = ctx.createOscillator(), g = ctx.createGain();
          o.type = "sine"; o.frequency.setValueAtTime(f, t);
          g.gain.setValueAtTime(v * force, t); g.gain.exponentialRampToValueAtTime(0.0001, t + 0.16);
          o.connect(g).connect(sortie); o.start(t); o.stop(t + 0.18);
        });
        // Petit corps grave, très court
        const o = ctx.createOscillator(), g = ctx.createGain();
        o.type = "triangle"; o.frequency.setValueAtTime(320, t); o.frequency.exponentialRampToValueAtTime(140, t + 0.06);
        g.gain.setValueAtTime(0.25 * force, t); g.gain.exponentialRampToValueAtTime(0.0001, t + 0.08);
        o.connect(g).connect(sortie); o.start(t); o.stop(t + 0.1);
      };
      clac(t0, 1);
      clac(t0 + 0.11, 0.35);
    } catch { /* pas de son */ }
  }

  // ------------------------------------------------------------ Jouer
  async function jouer(c) {
    const p = jeu.partie, m = monJoueur();
    if (!p || enCours || p.phase !== "coup" || !m.couleur || m.couleur !== p.tour) return;
    let i = -1;
    for (let l = 5; l >= 0; l--) if (p.grille[l * 7 + c] === ".") { i = l * 7 + c; break; }
    if (i < 0) return;
    // On fait tomber le jeton tout de suite, sans attendre la réponse du serveur.
    enCours = { i, k: m.couleur };
    poserJeton(i, m.couleur, true);
    $(".p4-zone").classList.remove("mon-tour");
    $("#erreur-jeu").textContent = "";
    try { const r = await jeu.appel("jouer", { colonne: c }); enCours = null; jeu.recevoir(r); }
    catch (err) {
      const el = jetons.get(i); enCours = null;
      if (el && jeu.partie?.grille[i] === ".") { el.remove(); jetons.delete(i); }
      $("#erreur-jeu").textContent = err.message; jeu.rendu();
    }
  }
  // Aperçu au survol : jeton au-dessus de la colonne et case d'arrivée marquée (souris et clavier seulement ;
  // au doigt, un appui joue directement, sans aperçu qui gênerait).
  function apercu(c) {
    colonneSurvol = c;
    $("#p4-fantome").style.setProperty("--col", c);
    $(".p4-zone").classList.add("survol");
    const p = jeu.partie, m = monJoueur();
    let cible = -1;
    if (p && p.phase === "coup" && m.couleur === p.tour && !enCours)
      for (let l = 5; l >= 0; l--) if (p.grille[l * 7 + c] === ".") { cible = l * 7 + c; break; }
    document.querySelectorAll("#p4-trous i").forEach((t, i) => t.classList.toggle("cible", i === cible));
    $("#p4-trous").className = "p4-trous " + (COULEUR[m.couleur] || "");
  }
  function finApercu() {
    $(".p4-zone").classList.remove("survol");
    document.querySelectorAll("#p4-trous i.cible").forEach((t) => t.classList.remove("cible"));
  }
  $("#p4-colonnes").addEventListener("click", (e) => { const b = e.target.closest("button[data-c]"); if (b && !b.disabled) { finApercu(); jouer(+b.dataset.c); } });
  $("#p4-colonnes").addEventListener("pointerover", (e) => {
    const b = e.target.closest("button[data-c]"); if (!b || e.pointerType === "touch") return;
    apercu(+b.dataset.c);
  });
  $("#p4-colonnes").addEventListener("pointerleave", finApercu);
  // Clavier : flèches pour choisir la colonne, Entrée ou Espace pour jouer, ou directement 1 à 7.
  document.addEventListener("keydown", (e) => {
    if (document.body.dataset.vue !== "jeu" || e.target.closest("input, textarea")) return;
    if (/^[1-7]$/.test(e.key)) { finApercu(); jouer(+e.key - 1); return; }
    if (e.key === "ArrowLeft" || e.key === "ArrowRight") {
      apercu(Math.max(0, Math.min(6, colonneSurvol + (e.key === "ArrowLeft" ? -1 : 1)))); e.preventDefault();
    } else if ((e.key === "Enter" || e.key === " ") && $(".p4-zone").classList.contains("survol")) { const c = colonneSurvol; finApercu(); jouer(c); e.preventDefault(); }
  });

  // Abandon en deux clics (pas de fenêtre de confirmation)
  let delaiAbandon = null;
  $("#abandonner").addEventListener("click", async (e) => {
    const b = e.currentTarget;
    if (b.dataset.mode === "quitter") { try { await jeu.appel("quitter"); location.href = location.pathname; } catch (err) { $("#erreur-jeu").textContent = err.message; } return; }
    if (!b.classList.contains("confirmer")) {
      b.classList.add("confirmer"); b.textContent = "Sûr ? Clique encore pour abandonner";
      clearTimeout(delaiAbandon); delaiAbandon = setTimeout(() => { b.classList.remove("confirmer"); b.textContent = "Abandonner"; }, 3500);
      return;
    }
    clearTimeout(delaiAbandon); b.classList.remove("confirmer"); b.textContent = "Abandonner";
    try { jeu.recevoir(await jeu.appel("abandonner")); } catch (err) { $("#erreur-jeu").textContent = err.message; }
  });

  // ------------------------------------------------------------ Chrono : barre sous le joueur actif
  function tic(p, t) {
    if (p.phase !== "coup" || !p.fin_phase) { document.querySelectorAll(".joueur-p4 .chrono").forEach((c) => { c.style.transform = "scaleX(0)"; }); return; }
    const reste = Math.max(0, new Date(p.fin_phase).getTime() - t);
    document.querySelectorAll(".joueur-p4 .chrono").forEach((c) => {
      const actif = c.dataset.k === p.tour;
      c.style.transform = `scaleX(${actif ? Math.min(1, reste / 30000) : 0})`;
      c.classList.toggle("urgent", actif && reste < 8000);
    });
    const s = $("#secondes");
    if (s) { s.textContent = Math.ceil(reste / 1000) + " s"; s.classList.toggle("urgent", reste < 8000); }
  }

  // ------------------------------------------------------------ Fin et sons
  function renduFin(p) {
    const gagnant = p.joueurs.find((j) => j.id === p.gagnant);
    const moiGagne = gagnant?.id === jeu.moi.id;
    jeu.poser("#fin-jeton", `${jeton(gagnant?.couleur || "R")}<span class="couronne">👑</span>`);
    $("#fin-titre").textContent = moiGagne ? "Tu as gagné !" : `${gagnant?.pseudo || "?"} gagne !`;
    const R = joueurDe(p, "R"), J = joueurDe(p, "J");
    $("#fin-detail").textContent = p.raison === "abandon" ? "Victoire par abandon."
      : p.raison === "absent" ? "L'adversaire ne jouait plus : victoire par forfait." : "4 jetons alignés.";
    const cote = (j) => j ? `<div class="cote${j.id === p.gagnant ? " gagne" : ""}" data-joueur="${j.id}" data-garder-couleurs>${identite(j, j.couleur)}<span>${echapper(j.pseudo)}</span>${j.id === p.gagnant ? "<em>🏆</em>" : ""}</div>` : "";
    jeu.poser("#fin-score", cote(R) + `<span class="vs">VS</span>` + cote(J));
    // Qui joue la suivante : le premier qui attendait (sinon le perdant) contre le gagnant.
    const perdant = p.joueurs.find((j) => j.couleur && j.id !== p.gagnant);
    const suivant = p.joueurs.find((j) => !j.couleur) || perdant;
    $("#fin-suite").textContent = gagnant && suivant
      ? `Partie suivante : ${suivant.pseudo} contre ${gagnant.pseudo}.` + (p.hote === jeu.moi.id ? "" : " En attente de l'hôte…") : "";
  }

  let dejaFete = null;
  const fete = () => [523, 659, 784, 1046].forEach((f, i) => setTimeout(() => BG.son(f, 0.16, "triangle", 0.09), i * 110));
  // Petite fanfare quand une manche est gagnée (une fois par manche).
  setInterval(() => {
    const p = jeu.partie; if (!p) return;
    const cle = `${p.id}:${p.numero}:${p.manche}`;
    if (p.phase === "fin_manche" && p.vainqueur && p.vainqueur !== "nul" && dejaFete !== cle) { dejaFete = cle; setTimeout(fete, 450); }
  }, 250);
})();
