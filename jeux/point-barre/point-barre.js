// Point Barre : 2 à 5 joueurs + 1 arbitre. Chaque joueur a un perso secret tiré au sort ; il affirme « Je suis le plus… »,
// l'arbitre (qui voit tous les persos) donne le point. En fin de manche, chacun devine qui avait quel perso.
(function () {
  const THEMES = [["mix", "Mélange"], ["anime", "Anime"], ["heros", "Super-héros"], ["jeux", "Jeux vidéo"], ["animation", "Dessins animés"], ["films", "Films & séries"]];
  const NOM_THEME = Object.fromEntries(THEMES);
  const IDEES = [
    "Je suis le plus fort.", "Je suis le plus rapide.", "Je suis le plus intelligent.", "Je suis le plus riche.", "Je suis le plus drôle.",
    "Je suis le plus vieux.", "Je suis le plus jeune.", "Je suis le plus grand.", "Je suis le plus petit.", "Je suis le plus célèbre.",
    "Je suis le plus méchant.", "Je suis le plus courageux.", "Je suis le plus peureux.", "Je suis le plus beau.", "Je suis le plus flemmard.",
    "Je suis le plus bavard.", "Je suis le plus stylé.", "Je mange le plus.", "J'ai le plus d'amis.", "Je cuisine le mieux.",
    "Je gagne un combat contre tous les autres.", "Je survis le plus longtemps sur une île déserte.", "J'ai les pires notes à l'école.",
    "Je suis le plus connu des enfants.", "Je suis le plus maladroit.", "J'ai le plus mauvais caractère.", "Je suis le meilleur en sport.",
    "Je suis le plus dangereux.", "J'ai la plus grosse famille.", "Je suis le plus gentil.",
  ];
  const TEINTES = ["#8E4EC6", "#2E6BFF", "#FF6A2B", "#12A594", "#E5484D", "#E0A21B", "#D6409F", "#0090FF"];

  let secret = null, cleSecret = "", chargementSecret = null;
  let choisis = new Set();            // arbitre : joueurs sélectionnés pour le point
  let devinettes = {};                // joueur : {cible: perso_id}
  let persoCache = localStorage.getItem("bg_pb_cache") === "1";
  let derniereCleScene = "", dernierVerdict = "";

  const jeu = BG.partieCommune({
    rpc: "point_barre", table: "ptb_parties", minJoueurs: 3, salonJoueursPerso: true,
    rendu: { salon: renduSalon, jeu: renduJeu, fin: renduFin },
    avantRendu: (p, avant) => {
      if (!avant || avant.manche !== p.manche || avant.numero !== p.numero) { choisis = new Set(); devinettes = {}; }
      if (avant && avant.phase !== p.phase) $("#erreur-jeu").textContent = "";
      if (p.statut === "jeu") chargerSecret(p);
      if (avant && avant.phase === "verdict" && p.phase === "resultat" && (p.gagnants || []).length) BG.son(880, 0.16, "triangle", 0.07);
      if (avant && avant.phase !== "revelation" && p.phase === "revelation") BG.son(523, 0.2, "sine", 0.06);
    },
    tic: (p, t) => {
      const total = p.phase === "affirmation" ? (p.reglages.temps || 45) * 1000 : p.phase === "verdict" ? 60000 : p.phase === "devinettes" ? 75000
        : p.phase === "revelation" ? 40000 : p.phase === "decouverte" ? 7000 : 4000;
      jeu.chrono(p, t, total);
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
  const persoDe = (id) => jeu.partie?.en_jeu?.find((x) => x.id === id);

  // Carte d'un perso. taille : "grande" | "moyenne" | "mini"
  function carte(perso, taille = "moyenne", extra = "") {
    if (!perso) return "";
    return `<div class="pb-perso ${taille}" style="--t:${teinte(perso.id)}" ${extra}>` +
      `<span class="pb-mono">${monogramme(perso.nom)}</span>` +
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
      if (data?.choix && !Object.keys(devinettes).length) devinettes = { ...data.choix };
      jeu.rendu();
    } catch { /* on réessaiera au prochain rendu */ } finally { if (chargementSecret === cle) chargementSecret = null; }
  }

  // ------------------------------------------------------------ Salon

  function reglage(nom, cle, valeurs, actuel, hote) {
    return `<div class="reglage"><span>${nom}</span><div class="pastilles">` + valeurs.map(([v, t]) =>
      `<button type="button" class="pastille${String(actuel) === String(v) ? " actif" : ""}" data-cle="${cle}" data-valeur="${v}"${hote ? "" : " disabled"}>${t}</button>`).join("") + `</div></div>`;
  }

  function renduSalon(p) {
    const hote = p.hote === moiId(), r = p.reglages || {};
    jeu.poser("#salon-joueurs", p.joueurs.map((j) => `<button type="button" class="puce-joueur pb-puce${j.id === p.arbitre ? " arbitre" : ""}" data-joueur="${j.id}" data-choisir="${j.id}"${hote ? "" : " disabled"}>` +
      `<span class="initiale">${initiale(j.pseudo)}</span>${echapper(j.pseudo)}` +
      (j.id === p.arbitre ? `<span class="pb-role">arbitre</span>` : j.id === p.hote ? `<span class="hote">hôte</span>` : "") + `</button>`).join(""));
    $("#aide-arbitre").textContent = hote ? "Touche un joueur pour le nommer arbitre." : `${pseudo(p.arbitre)} sera l'arbitre.`;
    jeu.poser("#reglages",
      reglage("Thème", "theme", THEMES, r.theme || "mix", hote) +
      reglage("Manches", "manches", [[1, "1"], [2, "2"], [3, "3"]], r.manches || 2, hote) +
      reglage("Affirmations par joueur", "tours", [[1, "1"], [2, "2"], [3, "3"]], r.tours || 2, hote) +
      reglage("Temps pour affirmer", "temps", [[30, "30 s"], [45, "45 s"], [60, "60 s"]], r.temps || 45, hote));
    const n = p.joueurs.length - 1;
    $("#salon-info").textContent = n < 2 ? "Il faut 2 joueurs minimum en plus de l'arbitre." : n > 5 ? "5 joueurs maximum en plus de l'arbitre."
      : !hote ? "En attente de l'hôte…" : `${n} joueurs + 1 arbitre`;
    $("#lancer").disabled = n < 2 || n > 5;
  }

  document.addEventListener("click", async (e) => {
    const b = e.target.closest("#reglages [data-cle]");
    if (b && !b.disabled) {
      const p = jeu.partie, val = b.dataset.cle === "theme" ? b.dataset.valeur : Number(b.dataset.valeur);
      try { jeu.recevoir(await jeu.appel("configurer", { ...p.reglages, [b.dataset.cle]: val })); } catch (err) { $("#erreur-salon").textContent = err.message; }
      return;
    }
    const a = e.target.closest("#salon-joueurs [data-choisir]");
    if (a && !a.disabled && jeu.partie?.arbitre !== a.dataset.choisir) {
      try { jeu.recevoir(await jeu.appel("arbitre", { id: a.dataset.choisir })); } catch (err) { $("#erreur-salon").textContent = err.message; }
    }
  });

  // ------------------------------------------------------------ Partie

  function renduJeu(p) {
    const n = (p.ordre || []).length, total = n * (p.reglages.tours || 2);
    jeu.poser("#reperes",
      `<span class="pb-repere fort">Manche ${p.manche}/${p.reglages.manches || 2}</span>` +
      (["affirmation", "verdict", "resultat"].includes(p.phase) ? `<span class="pb-repere">Affirmation ${Math.min(p.tour + 1, total)}/${total}</span>` : "") +
      `<span class="pb-repere">${echapper(NOM_THEME[p.reglages.theme] || "Mélange")}</span>`);
    renduScene(p);
    renduPerso(p);
    renduScores(p);
    renduPool(p);
    renduHistorique(p);
  }

  function renduScene(p) {
    const scene = $("#scene");
    const cle = `${p.numero}:${p.manche}:${p.phase}:${p.tour}`;
    if (cle !== derniereCleScene) { scene.dataset.html = ""; derniereCleScene = cle; }
    scene.dataset.phase = p.phase;
    const html = ({ decouverte: sceneDecouverte, affirmation: sceneAffirmation, verdict: sceneVerdict, resultat: sceneResultat,
      devinettes: sceneDevinettes, revelation: sceneRevelation })[p.phase]?.(p) || "";
    const avant = scene.dataset.html;
    jeu.poser(scene, html);
    jeu.poser("#scene-pied", piedScene(p));
    syncChoix(p);
    if (avant !== html) apresScene(p);
  }

  // Bas de scène : compteurs et boutons qui changent souvent (sans relancer les animations de la scène)
  function piedScene(p) {
    if (p.phase === "devinettes") {
      const fait = (p.devines || []).length, n = (p.ordre || []).length;
      const jeDevine = suisJoueur(p) && !(p.devines || []).includes(moiId());
      return (jeDevine ? `<button class="bouton plein grand" id="envoyer-devinettes" type="button">Valider mes devinettes</button>` : "") +
        `<p class="pb-progression"><b>${fait}/${n}</b> joueur${n > 1 ? "s ont" : " a"} répondu</p>`;
    }
    if (p.phase === "revelation") {
      const prets = (p.pret || []).length, n = (p.ordre || []).length + 1;
      const peutPret = suisJoueur(p) || suisArbitre(p), dejaPret = (p.pret || []).includes(moiId());
      return (peutPret ? `<button class="bouton plein grand" id="pret" type="button"${dejaPret ? " disabled" : ""}>${dejaPret ? "En attente des autres" : p.manche >= (p.reglages.manches || 2) ? "Voir le classement" : "Manche suivante"}</button>` : "") +
        `<p class="pb-progression"><b>${prets}/${n}</b> prêts</p>`;
    }
    if (p.phase === "verdict" && suisArbitre(p)) {
      return `<div class="pb-actions"><button class="bouton leger" id="personne" type="button">Personne</button><button class="bouton plein" id="donner" type="button">Donner le point</button></div>`;
    }
    return "";
  }

  // Sélections locales (arbitre, devinettes) : on met à jour les classes sans réécrire la scène
  function syncChoix(p) {
    if (p.phase === "verdict") {
      document.querySelectorAll("[data-candidat]").forEach((c) => c.classList.toggle("choisi", choisis.has(c.dataset.candidat)));
      const d = $("#donner"); if (d) d.disabled = !choisis.size;
    }
    if (p.phase === "devinettes") {
      const pris = new Set(Object.values(devinettes));
      document.querySelectorAll("[data-perso][data-cible]").forEach((b) => {
        const mien = devinettes[b.dataset.cible] === b.dataset.perso;
        b.classList.toggle("choisi", mien); b.classList.toggle("pris", !mien && pris.has(b.dataset.perso));
      });
      const autres = (p.ordre || []).filter((id) => id !== moiId());
      const e = $("#envoyer-devinettes"); if (e) e.disabled = !autres.every((id) => devinettes[id]);
    }
  }

  // Découverte : chacun retourne sa carte
  function sceneDecouverte(p) {
    if (suisJoueur(p)) {
      return `<div class="pb-titre-scene"><small>Manche ${p.manche}</small><h2>Ton perso secret</h2></div>` +
        `<div class="pb-retourne">${secret?.moi ? carte(secret.moi, "grande") : `<div class="pb-perso grande dos"></div>`}</div>` +
        `<p class="pb-consigne">Garde-le pour toi. Les autres joueurs ne le connaissent pas.</p>`;
    }
    if (suisArbitre(p)) {
      return `<div class="pb-titre-scene"><small>Manche ${p.manche}</small><h2>Tu es l'arbitre</h2></div>` +
        `<div class="pb-tableau-arbitre">${(p.ordre || []).map((id, i) => `<div class="pb-qui" style="--i:${i}" data-joueur="${id}">${avatar(id)}<span>${echapper(pseudo(id))}</span>${carte(secret?.tous?.[id], "mini")}</div>`).join("")}</div>` +
        `<p class="pb-consigne">Toi seul vois qui a quel perso. Donne le point à celui qui dit vrai.</p>`;
    }
    return `<div class="pb-titre-scene"><small>Manche ${p.manche}</small><h2>Distribution des persos…</h2></div>`;
  }

  // Affirmation : le joueur dont c'est le tour écrit sa phrase
  function sceneAffirmation(p) {
    const parle = p.courant;
    if (parle === moiId()) {
      const idees = melange(IDEES, p.numero * 100 + p.manche * 10 + p.tour).slice(0, 5);
      return `<div class="pb-titre-scene"><small>C'est à toi</small><h2>Affirme quelque chose sur ton perso</h2></div>` +
        `<form class="pb-saisie" id="form-affirmer" autocomplete="off">` +
        `<div class="pb-bulle moi"><textarea id="affirmation" maxlength="140" rows="2" placeholder="Je suis le plus…"></textarea></div>` +
        `<div class="pb-idees">${idees.map((t) => `<button type="button" class="pb-idee" data-idee="${echapper(t)}">${echapper(t)}</button>`).join("")}</div>` +
        `<button class="bouton plein grand" type="submit">Affirmer, point barre.</button></form>`;
    }
    return `<div class="pb-orateur" data-joueur="${parle}">${avatar(parle, "grand")}<b>${echapper(pseudo(parle))}</b><small>prépare son affirmation</small></div>` +
      `<div class="pb-bulle attente"><span class="pb-points"><i></i><i></i><i></i></span></div>`;
  }

  const citation = (p) => `<div class="pb-orateur" data-joueur="${p.courant}">${avatar(p.courant, "grand")}<b>${echapper(pseudo(p.courant))}</b><small>affirme</small></div>` +
    `<blockquote class="pb-bulle citation">${phrase(p.affirmation)}</blockquote>`;
  // La phrase se termine par un point violet (« point barre ») sauf si elle finit par ! ou ?
  const phrase = (t) => { t = String(t || "").trim(); return /[!?…]$/.test(t) ? echapper(t) : echapper(t.replace(/\.+$/, "")) + "<i>.</i>"; };

  // Verdict : l'arbitre choisit qui marque
  function sceneVerdict(p) {
    if (suisArbitre(p)) {
      return citation(p) + `<p class="pb-consigne">Qui mérite le point ? Tu peux en choisir plusieurs.</p>` +
        `<div class="pb-choix-arbitre">${(p.ordre || []).map((id, i) => `<button type="button" class="pb-candidat" style="--i:${i}" data-candidat="${id}" data-joueur="${id}">` +
          `${avatar(id)}<span class="pb-candidat-nom">${echapper(pseudo(id))}${id === p.courant ? "<em>a parlé</em>" : ""}</span>${carte(secret?.tous?.[id], "mini")}<span class="pb-coche" aria-hidden="true"></span></button>`).join("")}</div>`;
    }
    return citation(p) + `<div class="pb-attente-arbitre"><span class="pb-balance" aria-hidden="true"><i></i><i></i></span>${echapper(pseudo(p.arbitre))} tranche…</div>`;
  }

  function sceneResultat(p) {
    const g = p.gagnants || [], passe = !p.affirmation;
    const verdict = passe ? `<div class="pb-verdict vide">${echapper(pseudo(p.courant))} n'a rien dit à temps.</div>`
      : !g.length ? `<div class="pb-verdict vide">Personne ne marque</div>`
      : `<div class="pb-verdict"><span>Point pour</span><div class="pb-gagnants">${g.map((id, i) => `<span class="pb-gagnant${id === p.courant ? " lui" : ""}" style="--i:${i}" data-joueur="${id}">${avatar(id)}${echapper(pseudo(id))}<b>+1</b></span>`).join("")}</div>` +
        `<small>${g.includes(p.courant) ? (g.length > 1 ? "Égalité avec un autre perso." : "C'était vrai.") : "Un autre perso correspond mieux."}</small></div>`;
    return (passe ? `<div class="pb-orateur" data-joueur="${p.courant}">${avatar(p.courant, "grand")}<b>${echapper(pseudo(p.courant))}</b><small>passe son tour</small></div>` : citation(p)) + verdict;
  }

  // Devinettes : chaque joueur associe un perso à chaque autre joueur
  function sceneDevinettes(p) {
    if (!suisJoueur(p) || (p.devines || []).includes(moiId())) {
      return `<div class="pb-titre-scene"><small>Fin de la manche ${p.manche}</small><h2>Qui était qui ?</h2></div>` +
        `<p class="pb-consigne">${suisJoueur(p) ? "C'est envoyé. On attend les autres…" : "Les joueurs essaient de deviner les persos des autres."}</p>` +
        `<div class="pb-points grand"><i></i><i></i><i></i></div>`;
    }
    const autres = (p.ordre || []).filter((id) => id !== moiId());
    const mien = secret?.moi?.id;
    const options = (p.en_jeu || []).filter((x) => x.id !== mien);
    return `<div class="pb-titre-scene"><small>Fin de la manche ${p.manche}</small><h2>Qui était qui ?</h2></div>` +
      `<p class="pb-consigne">Associe un perso à chaque joueur. +1 point par bonne réponse. Attention, 2 persos sont des leurres.</p>` +
      `<div class="pb-devinettes">${autres.map((id) => `<div class="pb-ligne-dev" data-joueur="${id}"><div class="pb-dev-qui">${avatar(id)}<b>${echapper(pseudo(id))}</b></div>` +
        `<div class="pb-dev-choix">${options.map((x) => `<button type="button" class="pb-jeton" style="--t:${teinte(x.id)}" data-cible="${id}" data-perso="${x.id}">${echapper(x.nom)}</button>`).join("")}</div></div>`).join("")}</div>`;
  }

  function sceneRevelation(p) {
    const rev = p.revelation || [];
    const mesChoix = rev.find((r) => r.joueur === moiId())?.choix || {};
    return `<div class="pb-titre-scene"><small>Manche ${p.manche}</small><h2>Révélation</h2></div>` +
      `<div class="pb-revelations">${rev.map((r, i) => {
        const devine = r.joueur !== moiId() && mesChoix[r.joueur];
        const bon = devine && devine === r.perso?.id;
        return `<div class="pb-revele" style="--i:${i}" data-joueur="${r.joueur}"><div class="pb-revele-qui">${avatar(r.joueur)}<b>${echapper(pseudo(r.joueur))}</b></div>` +
          `<div class="pb-flip"><div class="pb-flip-in"><div class="pb-perso moyenne dos"></div>${carte(r.perso, "moyenne")}</div></div>` +
          `<div class="pb-revele-bas">${r.bonnes ? `<span class="pb-bonus">+${r.bonnes} devinette${r.bonnes > 1 ? "s" : ""}</span>` : `<span class="pb-bonus nul">0 devinette</span>`}` +
          (devine ? `<span class="pb-mon-avis ${bon ? "bon" : "faux"}">${bon ? "Tu avais vu juste" : "Tu disais " + echapper(persoDe(devine)?.nom || "?")}</span>` : "") + `</div></div>`;
      }).join("")}</div>`;
  }

  // Après chaque nouvelle scène : focus, sons, petites animations
  function apresScene(p) {
    if (p.phase === "affirmation" && p.courant === moiId()) {
      const t = $("#affirmation");
      if (t && !t.value) { t.value = "Je suis le plus "; }
      if (t) { t.focus(); t.setSelectionRange(t.value.length, t.value.length); }
    }
    if (p.phase === "resultat") {
      const cle = `${p.numero}:${p.manche}:${p.tour}`;
      if (dernierVerdict !== cle) {
        dernierVerdict = cle;
        (p.gagnants || []).forEach((id) => {
          const l = document.querySelector(`#scores [data-ligne="${id}"]`);
          if (l) { l.classList.remove("marque"); void l.offsetWidth; l.classList.add("marque"); }
        });
      }
    }
    if (p.phase === "revelation") requestAnimationFrame(() => requestAnimationFrame(() => document.querySelectorAll(".pb-revele").forEach((r) => r.classList.add("ouvert"))));
  }

  function renduPerso(p) {
    let html;
    if (suisJoueur(p)) {
      html = `<div class="pb-bloc-tete"><span class="petit-titre">Ton perso</span><button type="button" class="pb-oeil" id="cacher" aria-pressed="${persoCache}">${persoCache ? "Afficher" : "Masquer"}</button></div>` +
        `<div class="pb-mon-perso${persoCache ? " cache" : ""}">${secret?.moi ? carte(secret.moi, "moyenne") : `<div class="pb-perso moyenne dos"></div>`}</div>`;
    } else if (suisArbitre(p)) {
      html = `<div class="pb-bloc-tete"><span class="petit-titre">Qui est qui</span><span class="pb-role">arbitre</span></div>` +
        `<div class="pb-liste-arbitre">${(p.ordre || []).map((id) => `<div class="pb-qui petit" data-joueur="${id}">${avatar(id)}<span>${echapper(pseudo(id))}</span>${carte(secret?.tous?.[id], "mini")}</div>`).join("")}</div>`;
    } else {
      html = `<div class="petit-titre">Spectateur</div><p class="pb-consigne gauche">Tu regardes la partie. ${echapper(pseudo(p.arbitre))} est l'arbitre.</p>`;
    }
    jeu.poser("#bloc-perso", html);
  }

  function renduScores(p) {
    const lignes = [...(p.ordre || [])].map((id) => p.joueurs.find((j) => j.id === id)).filter(Boolean)
      .sort((a, b) => (b.score || 0) - (a.score || 0));
    const arb = p.joueurs.find((j) => j.id === p.arbitre);
    const html = lignes.map((j) => `<div class="ligne-score${j.id === moiId() ? " moi" : ""}${j.id === p.courant && ["affirmation", "verdict", "resultat"].includes(p.phase) ? " parle" : ""}" data-ligne="${j.id}" data-joueur="${j.id}">` +
      `<span class="initiale">${initiale(j.pseudo)}</span><span class="nom">${echapper(j.pseudo)}${j.id === moiId() ? " <small>toi</small>" : ""}</span>` +
      (p.phase === "devinettes" ? `<span class="etat${(p.devines || []).includes(j.id) ? " vert" : ""}">${(p.devines || []).includes(j.id) ? "a deviné" : "réfléchit"}</span>` : "") +
      `<b>${j.score || 0}</b></div>`).join("") +
      (arb ? `<div class="ligne-score pb-ligne-arbitre" data-joueur="${arb.id}"><span class="initiale">${initiale(arb.pseudo)}</span><span class="nom">${echapper(arb.pseudo)}${arb.id === moiId() ? " <small>toi</small>" : ""}</span><span class="pb-role">arbitre</span></div>` : "");
    jeu.poser("#scores", html);
  }

  function renduPool(p) {
    const mien = secret?.moi?.id;
    jeu.poser("#pool", (p.en_jeu || []).map((x) => `<span class="pb-pastille-perso${x.id === mien ? " mien" : ""}" style="--t:${teinte(x.id)}" title="${echapper(x.univers)}"><i>${monogramme(x.nom)}</i>${echapper(x.nom)}</span>`).join(""));
    $("#leurres").textContent = (p.en_jeu || []).length ? "· dont 2 leurres" : "";
  }

  function renduHistorique(p) {
    const h = (p.historique || []).filter((x) => x.manche === p.manche).slice().reverse();
    $("#bloc-historique").hidden = !h.length;
    jeu.poser("#historique", h.map((x) => `<li><span class="pb-h-qui">${echapper(pseudo(x.joueur))}</span>` +
      `<span class="pb-h-texte">${x.passe ? "<em>a passé son tour</em>" : "« " + echapper(x.texte) + " »"}</span>` +
      `<span class="pb-h-point">${(x.gagnants || []).length ? "+1 " + x.gagnants.map((id) => echapper(pseudo(id))).join(", ") : "—"}</span></li>`).join(""));
  }

  // Mélange déterministe (pour que les idées ne bougent pas à chaque rendu)
  function melange(liste, graine) {
    const a = liste.slice(); let s = graine || 1;
    for (let i = a.length - 1; i > 0; i--) { s = (s * 9301 + 49297) % 233280; const j = Math.floor((s / 233280) * (i + 1)); [a[i], a[j]] = [a[j], a[i]]; }
    return a;
  }

  // ------------------------------------------------------------ Actions

  async function action(nom, options = {}) {
    $("#erreur-jeu").textContent = "";
    try { jeu.recevoir(await jeu.appel(nom, options)); } catch (err) { $("#erreur-jeu").textContent = err.message; }
  }

  document.addEventListener("submit", (e) => {
    if (e.target.id !== "form-affirmer") return;
    e.preventDefault();
    const texte = $("#affirmation").value.trim();
    if (texte.length < 4 || /^je suis le plus$/i.test(texte)) { $("#erreur-jeu").textContent = "Termine ta phrase avant d'affirmer."; return; }
    e.target.querySelector("button[type=submit]").disabled = true;
    action("affirmer", { texte });
  });
  document.addEventListener("keydown", (e) => {
    if (e.target.id === "affirmation" && e.key === "Enter" && !e.shiftKey) { e.preventDefault(); e.target.form.requestSubmit(); }
  });

  document.addEventListener("click", (e) => {
    const idee = e.target.closest("[data-idee]");
    if (idee) { const t = $("#affirmation"); t.value = idee.dataset.idee; t.focus(); return; }

    const c = e.target.closest("[data-candidat]");
    if (c) {
      const id = c.dataset.candidat;
      choisis.has(id) ? choisis.delete(id) : choisis.add(id);
      syncChoix(jeu.partie);
      BG.son(choisis.has(id) ? 660 : 440, 0.07, "sine", 0.05);
      return;
    }
    if (e.target.closest("#donner")) { e.target.closest("#donner").disabled = true; return action("juger", { gagnants: [...choisis] }); }
    if (e.target.closest("#personne")) return action("juger", { gagnants: [] });

    const j = e.target.closest("[data-perso][data-cible]");
    if (j) {
      const cible = j.dataset.cible, perso = j.dataset.perso;
      // un perso ne peut aller qu'à un seul joueur : on le retire ailleurs
      for (const k of Object.keys(devinettes)) if (devinettes[k] === perso && k !== cible) delete devinettes[k];
      devinettes[cible] = devinettes[cible] === perso ? undefined : perso;
      if (!devinettes[cible]) delete devinettes[cible];
      syncChoix(jeu.partie); BG.son(620, 0.06, "sine", 0.04);
      return;
    }
    if (e.target.closest("#envoyer-devinettes")) { e.target.closest("#envoyer-devinettes").disabled = true; return action("deviner", { choix: devinettes }); }
    if (e.target.closest("#pret")) { e.target.closest("#pret").disabled = true; return action("pret"); }
    if (e.target.closest("#cacher")) {
      persoCache = !persoCache;
      try { localStorage.setItem("bg_pb_cache", persoCache ? "1" : "0"); } catch {}
      renduPerso(jeu.partie);
    }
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
      rev.map((r) => `<div class="pb-qui petit" data-joueur="${r.joueur}">${avatar(r.joueur)}<span>${echapper(pseudo(r.joueur))}</span>${carte(r.perso, "mini")}</div>`).join("") + `</div>` : "");
  }
})();
