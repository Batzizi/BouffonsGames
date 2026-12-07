// Mèmes : affichage et actions. Modèles, légendes cachées, votes et points : fonction SQL public.memes().
(function () {
  // Où écrire sur chaque type de modèle (en % de l'image) : [gauche, haut, largeur, hauteur].
  const ZONES = {
    "haut-bas": [[2, 2, 96, 26], [2, 72, 96, 26]],
    drake: [[51, 2, 47, 46], [51, 52, 47, 46]],
    trois: [[2, 2, 48, 31], [2, 35, 48, 31], [2, 68, 48, 30]],
    cerveau: [[2, 1, 48, 23], [2, 26, 48, 23], [2, 51, 48, 23], [2, 76, 48, 23]],
    gru: [[27, 18, 20, 30], [77, 18, 20, 30], [27, 68, 20, 30], [77, 68, 20, 30]],
  };
  const NOMS_ZONES = { "haut-bas": ["Texte du haut", "Texte du bas"], drake: ["Non 🙅", "Oui 👌"] };
  let modeles = null, moiInfo = null, moiDe = null, envoyeDe = null, textesDe = null, jeModifie = null;

  const jeu = BG.partieCommune({
    rpc: "memes", table: "me_parties", minJoueurs: 3,
    rendu: { salon: renduSalon, jeu: renduJeu, fin: renduFin },
    avantRendu(p, avant) {
      if (p.statut !== "salon") chargerMoi(p);
      if (avant && avant.statut !== p.statut && p.statut === "resultats") { BG.son(660, 0.12); setTimeout(() => BG.son(990, 0.2), 120); }
    },
    tic(p, t) {
      const total = p.statut === "creation" ? ((p.reglages?.secondes || 90) + 10) * 1000 : p.statut === "vote" ? Math.min(90, 20 + 6 * (p.memes?.length || 0)) * 1000 : 10000;
      const reste = jeu.chrono(p, t, total);
      if (p.statut === "creation" && reste < 1300 && (p.choix || []).includes(jeu.moi.id) && envoyeDe !== cle(p) && (!(p.rendus || []).includes(jeu.moi.id) || jeModifie === cle(p))) envoyer(true);
    },
  });
  const { $, echapper, initiale } = jeu;
  const cle = (p) => `${p.id}:${p.numero}:${p.manche}:${p.modeles?.[jeu.moi.id] || ""}`;

  async function chargerModeles() {
    if (modeles) return modeles;
    const { data } = await BG.sb.from("me_modeles").select("*");
    modeles = Object.fromEntries((data || []).map((m) => [m.id, m]));
    jeu.rendu();
    return modeles;
  }
  async function chargerMoi(p) {
    const k = `${p.id}:${p.numero}:${p.manche}:${p.statut}`;
    if (moiDe === k) return;
    moiDe = k;
    const { data } = await BG.sb.rpc("memes_moi", { p_id: p.id });
    if (moiDe === k) { moiInfo = data; jeu.rendu(); }
  }

  // Un mème : l'image et ses légendes par-dessus, en police « Impact » blanche cernée de noir.
  function meme(m, textes, classe = "") {
    const mod = modeles?.[m];
    if (!mod) return `<div class="meme ${classe}"><div class="meme-vide">…</div></div>`;
    const zones = ZONES[mod.zones] || ZONES["haut-bas"];
    return `<div class="meme ${classe}" style="aspect-ratio:${mod.largeur}/${mod.hauteur}"><img src="${mod.url}" alt="${echapper(mod.nom)}" loading="lazy" referrerpolicy="no-referrer">` +
      zones.map((z, i) => `<div class="legende" style="left:${z[0]}%;top:${z[1]}%;width:${z[2]}%;height:${z[3]}%"><span>${echapper((textes || [])[i] || "")}</span></div>`).join("") + `</div>`;
  }
  // Taille du texte : la plus grande qui tient dans la zone.
  function ajuster(racine = document) {
    racine.querySelectorAll(".legende span").forEach((s) => {
      const z = s.parentElement;
      if (!s.textContent) return;
      let taille = Math.min(56, z.clientHeight * 0.9);
      s.style.fontSize = taille + "px";
      while (taille > 9 && (s.scrollHeight > z.clientHeight || s.scrollWidth > z.clientWidth)) { taille -= 1.5; s.style.fontSize = taille + "px"; }
    });
  }
  window.addEventListener("resize", () => ajuster());

  // ------------------------------------------------------------ Salon
  function renduSalon(p) {
    chargerModeles();
    const r = p.reglages || {}, hote = p.hote === jeu.moi.id;
    const pastilles = (sel, valeurs, actuelle, cle, texte) => jeu.poser(sel, valeurs.map((v) =>
      `<button type="button" class="pastille${actuelle === v ? " actif" : ""}" data-cle="${cle}" data-v="${v}" ${hote ? "" : "disabled"}>${texte(v)}</button>`).join(""));
    pastilles("#reglage-manches", [2, 3, 4, 5], r.manches || 3, "manches", (v) => v);
    pastilles("#reglage-secondes", [60, 90, 120], r.secondes || 90, "secondes", (v) => v + " s");
  }
  document.querySelector("#vue-salon").addEventListener("click", async (e) => {
    const b = e.target.closest("[data-cle]"); if (!b || b.disabled) return;
    try { jeu.recevoir(await jeu.appel("configurer", { ...jeu.partie.reglages, [b.dataset.cle]: Number(b.dataset.v) })); }
    catch (err) { $("#erreur-salon").textContent = err.message; }
  });

  // ------------------------------------------------------------ Partie
  function renduJeu(p) {
    chargerModeles();
    jeu.poser("#titre-manche", `<div class="petit-titre">Manche ${p.manche} / ${p.reglages?.manches || 3}</div><h2>${
      p.statut === "creation" ? ((p.choix || []).includes(jeu.moi.id) ? "Écris ta légende" : "Choisis ton mème") : p.statut === "vote" ? "Vote pour ton préféré" : "Résultats de la manche"}</h2>`);
    $("#phase").textContent = p.statut === "creation" ? `${(p.rendus || []).length}/${p.joueurs.length} ont fini` : p.statut === "vote" ? `${Object.keys(p.votes || {}).length}/${p.joueurs.length} ont voté` : "";
    renduScores(p);
    if (p.statut === "creation") renduCreation(p);
    if (p.statut === "vote") renduVote(p);
    if (p.statut === "resultats") renduResultats(p);
  }

  function renduScores(p) {
    const points = p.statut === "resultats" ? p.resultat?.points || {} : {};
    const fini = new Set(p.statut === "creation" ? p.rendus || [] : Object.keys(p.votes || {}));
    jeu.poser("#scores", [...p.joueurs].sort((a, b) => b.score - a.score).map((j) =>
      `<div class="ligne-score${j.id === jeu.moi.id ? " moi" : ""}" data-joueur="${j.id}"><span class="initiale">${initiale(j.pseudo)}</span>` +
      `<span class="nom">${echapper(j.pseudo)}${j.id === jeu.moi.id ? " <small>toi</small>" : ""}</span>` +
      (p.statut === "resultats" && points[j.id] ? `<span class="etat vert">+${points[j.id]}</span>` : "") +
      (p.statut !== "resultats" && fini.has(j.id) ? `<span class="etat vert">✓</span>` : "") + `<b>${j.score}</b></div>`).join(""));
  }

  function renduCreation(p) {
    // D'abord, choisir un des 3 mèmes proposés.
    const choisi = (p.choix || []).includes(jeu.moi.id);
    $(".zone-creation").dataset.etape = choisi ? "ecrire" : "choisir";
    if (!choisi) {
      jeu.poser("#choix-memes", (p.propositions?.[jeu.moi.id] || []).map((id) =>
        `<button type="button" class="carte-meme choix" data-modele="${id}">${meme(id, [])}<div class="pied-meme"><b>${echapper(modeles?.[id]?.nom || "")}</b></div></button>`).join(""));
      $("#attente").textContent = "";
      return;
    }
    const m = p.modeles?.[jeu.moi.id];
    const mod = modeles?.[m];
    const zones = ZONES[mod?.zones] || ZONES["haut-bas"];
    const k = cle(p);
    // Nouveau modèle : on prépare les champs (en reprenant ce qui a déjà été envoyé).
    if (textesDe !== k && mod) {
      textesDe = k;
      const deja = moiInfo?.modele === m ? moiInfo.textes || [] : [];
      const noms = NOMS_ZONES[mod.zones] || zones.map((_, i) => `Texte ${i + 1}`);
      $("#champs").innerHTML = zones.map((_, i) => `<input data-i="${i}" maxlength="90" placeholder="${noms[i]}" value="${echapper(deja[i] || "")}" spellcheck="false" autocomplete="off">`).join("");
    }
    const fait = (p.rendus || []).includes(jeu.moi.id) && jeModifie !== k;
    jeu.poser("#apercu", meme(m, textesSaisis()));
    ajuster($("#apercu"));
    $("#nom-modele").textContent = mod ? mod.nom : "";
    document.querySelectorAll("#champs input").forEach((i) => { i.disabled = fait; });
    $("#changer").disabled = fait;
    $("#valider").textContent = fait ? "Modifier" : "C'est bon !";
    $("#valider").classList.toggle("plein", !fait); $("#valider").classList.toggle("leger", fait);
    $("#attente").textContent = fait ? "Envoyé ✓ En attente des autres…" : "";
  }
  const textesSaisis = () => [...document.querySelectorAll("#champs input")].map((i) => i.value);
  $("#champs").addEventListener("input", () => {
    const p = jeu.partie; if (!p) return;
    const el = $("#apercu");
    el.dataset.html = "";
    el.innerHTML = meme(p.modeles?.[jeu.moi.id], textesSaisis());
    ajuster(el);
  });
  $("#champs").addEventListener("keydown", (e) => {
    if (e.key !== "Enter") return;
    e.preventDefault();
    const champs = [...document.querySelectorAll("#champs input")], i = champs.indexOf(e.target);
    if (i < champs.length - 1) champs[i + 1].focus(); else envoyer(false);
  });

  async function envoyer(auto) {
    const p = jeu.partie;
    if (!p || p.statut !== "creation") return;
    const k = cle(p);
    const fait = (p.rendus || []).includes(jeu.moi.id) && jeModifie !== k;
    if (fait && !auto) { jeModifie = k; return renduCreation(p); }
    const textes = textesSaisis();
    if (!auto && !textes.some((t) => t.trim())) { $("#erreur-jeu").textContent = "Écris au moins une légende !"; return; }
    envoyeDe = k; $("#erreur-jeu").textContent = "";
    try { const r = await jeu.appel("ecrire", { textes, fini: true }); jeModifie = null; jeu.recevoir(r); jeu.rendu(); }
    catch (err) { if (!auto) $("#erreur-jeu").textContent = err.message; envoyeDe = null; }
  }
  $("#valider").addEventListener("click", () => envoyer(false));
  // Revenir au choix des 3 mèmes
  jeu.bouton("#changer", "#erreur-jeu", async () => { textesDe = null; jeModifie = null; jeu.recevoir(await jeu.appel("choisir", { modele: null })); });
  $("#choix-memes").addEventListener("click", async (e) => {
    const b = e.target.closest("[data-modele]"); if (!b) return;
    BG.son(620, 0.07);
    textesDe = null; jeModifie = null;
    document.querySelectorAll("#choix-memes button").forEach((x) => { x.disabled = true; });
    try { jeu.recevoir(await jeu.appel("choisir", { modele: b.dataset.modele })); }
    catch (err) { $("#erreur-jeu").textContent = err.message; }
    finally { document.querySelectorAll("#choix-memes button").forEach((x) => { x.disabled = false; }); }
  });

  function renduVote(p) {
    const monVote = p.votes?.[jeu.moi.id];
    const mien = moiInfo?.rang;
    jeu.poser("#grille-memes", (p.memes || []).map((m, i) =>
      `<button type="button" class="carte-meme${monVote === i ? " choisi" : ""}${mien === i ? " mien" : ""}" data-i="${i}" ${mien === i ? "disabled" : ""}>` +
      meme(m.modele, m.textes) + (mien === i ? `<span class="tag">Le tien</span>` : monVote === i ? `<span class="tag vote">Ton vote ✓</span>` : "") + `</button>`).join(""));
    ajuster($("#grille-memes"));
  }
  $("#grille-memes").addEventListener("click", async (e) => {
    const b = e.target.closest(".carte-meme"); if (!b || b.disabled || jeu.partie?.statut !== "vote") return;
    BG.son(520, 0.06);
    try { jeu.recevoir(await jeu.appel("voter", { meme: Number(b.dataset.i) })); } catch (err) { $("#erreur-jeu").textContent = err.message; }
  });

  function renduResultats(p) {
    const r = p.resultat || {};
    const ordre = (p.memes || []).map((m, i) => ({ m, i, voix: r.voix?.[i] || 0, auteur: r.auteurs?.[i] })).sort((a, b) => b.voix - a.voix);
    jeu.poser("#grille-memes", ordre.map((x, rang) =>
      `<div class="carte-meme resultat${rang === 0 && x.voix > 0 ? " gagnant" : ""}${x.auteur === jeu.moi.id ? " mien" : ""}">` + meme(x.m.modele, x.m.textes) +
      `<div class="pied-meme" data-joueur="${x.auteur || ""}"><span class="initiale">${initiale(jeu.pseudo(x.auteur))}</span><b>${echapper(jeu.pseudo(x.auteur))}</b>` +
      `<span class="voix">${x.voix} vote${x.voix > 1 ? "s" : ""}</span></div>` + (rang === 0 && x.voix > 0 ? `<span class="tag couronne">👑</span>` : "") + `</div>`).join(""));
    ajuster($("#grille-memes"));
  }

  // ------------------------------------------------------------ Fin
  function renduFin(p) {
    chargerModeles();
    const classes = [...p.joueurs].sort((a, b) => b.score - a.score);
    const gagnants = classes.filter((j) => j.gagne);
    $("#fin-titre").textContent = gagnants.length === 1 ? `${gagnants[0].pseudo} est le roi du mème !` : gagnants.length ? "Égalité !" : "Partie terminée";
    $("#fin-detail").textContent = `${p.manche} manche${p.manche > 1 ? "s" : ""}`;
    BG.classementFin($("#fin-classement"), p.joueurs.map((j) => ({ id: j.id, nom: j.pseudo, score: j.score, moi: j.id === jeu.moi.id })), { unite: "pt" });
    jeu.poser("#meilleurs", (p.historique || []).length ? `<div class="petit-titre">Les meilleurs mèmes</div><div class="meilleurs-grille">` +
      p.historique.map((h) => `<div class="carte-meme resultat">${meme(h.meme.modele, h.meme.textes)}<div class="pied-meme"><b>${echapper(jeu.pseudo(h.auteur))}</b>` +
        `<span class="voix">manche ${h.manche} · ${h.voix} vote${h.voix > 1 ? "s" : ""}</span></div></div>`).join("") + `</div>` : "");
    ajuster($("#meilleurs"));
  }
})();
