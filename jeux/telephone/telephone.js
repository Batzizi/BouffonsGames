// Gartic Phone : affichage et actions. Chaînes secrètes, étapes et album : fonctions SQL public.telephone*().
(function () {
  const IDEES = ["Un chat qui fait du skate", "Mon prof de maths en vacances", "Un dinosaure au McDo", "Le PSG gagne enfin la Ligue des champions",
    "Une pizza qui pleure", "Un rappeur dans l'espace", "Ma grand-mère fait de la boxe", "Un requin dans une piscine municipale",
    "Le père Noël en retard", "Un zombie qui fait ses courses", "Un poisson qui prend le métro", "Une licorne en prison"];
  let jeModifie = null;
  let ardoise = null, monEtape = null, monEtapeDe = null, envoyeDe = null, album = null, albumDe = null;

  const jeu = BG.partieCommune({
    rpc: "telephone", table: "tl_parties", minJoueurs: 3,
    rendu: { salon: renduSalon, jeu: renduJeu, fin: renduFin },
    avantRendu(p, avant) {
      if (["ecrire", "dessiner", "decrire"].includes(p.statut)) chargerEtape(p);
      if (p.statut === "album" || p.statut === "finie") chargerAlbum(p);
      if (avant && avant.etape !== p.etape) BG.son(740, 0.12);
    },
    tic(p, t) {
      if (!["ecrire", "dessiner", "decrire"].includes(p.statut)) return;
      const total = (p.statut === "dessiner" ? p.reglages?.dessin || 90 : p.reglages?.texte || 45) * 1000;
      const reste = jeu.chrono(p, t, total);
      // Le temps est presque écoulé : on envoie ce qu'on a (une seule fois par étape).
      if (reste < 1200 && envoyeDe !== cleEtape(p) && (!(p.rendus || []).includes(jeu.moi.id) || jeModifie === cleEtape(p))) envoyer(true);
    },
  });
  const { $, echapper, initiale } = jeu;
  const cleEtape = (p) => `${p.id}:${p.numero}:${p.etape}`;

  async function chargerEtape(p) {
    const k = cleEtape(p);
    if (monEtapeDe === k) return;
    monEtapeDe = k; monEtape = null;
    const { data } = await BG.sb.rpc("telephone_moi", { p_id: p.id });
    if (monEtapeDe !== k) return;
    monEtape = data;
    preparer(p);
    jeu.rendu();
  }
  async function chargerAlbum(p) {
    const k = `${p.id}:${p.numero}`;
    if (albumDe === k) return;
    albumDe = k; album = null;
    const { data } = await BG.sb.rpc("telephone_album", { p_id: p.id });
    if (albumDe === k) { album = data || []; jeu.rendu(); }
  }

  // ------------------------------------------------------------ Salon
  function renduSalon(p) {
    const r = p.reglages || {}, hote = p.hote === jeu.moi.id;
    const pastilles = (sel, valeurs, actuelle, cle) => jeu.poser(sel, valeurs.map((v) =>
      `<button type="button" class="pastille${actuelle === v ? " actif" : ""}" data-cle="${cle}" data-v="${v}" ${hote ? "" : "disabled"}>${v} s</button>`).join(""));
    pastilles("#reglage-dessin", [60, 90, 120, 180], r.dessin || 90, "dessin");
    pastilles("#reglage-texte", [30, 45, 60, 90], r.texte || 45, "texte");
  }
  document.querySelector("#vue-salon").addEventListener("click", async (e) => {
    const b = e.target.closest("[data-cle]"); if (!b || b.disabled) return;
    try { jeu.recevoir(await jeu.appel("configurer", { ...jeu.partie.reglages, [b.dataset.cle]: Number(b.dataset.v) })); }
    catch (err) { $("#erreur-salon").textContent = err.message; }
  });

  // ------------------------------------------------------------ Étapes
  // Nouvelle étape : on vide le champ et l'ardoise.
  let preparee = null;
  function preparer(p) {
    const k = cleEtape(p);
    if (preparee === k) return;
    preparee = k;
    $("#champ-texte").value = monEtape?.mien || "";
    $("#champ-texte").placeholder = p.statut === "ecrire" ? IDEES[Math.floor(Math.random() * IDEES.length)] + "…" : "Ce que tu vois…";
    if (!ardoise) ardoise = BG.ardoise($("#ardoise"));
    ardoise.vider();
    ardoise.bloquer(false);
    $("#champ-texte").disabled = false;
  }

  function renduJeu(p) {
    const etape = ["ecrire", "dessiner", "decrire"].includes(p.statut);
    const vue = $("#vue-jeu");
    vue.dataset.etape = etape ? p.statut : p.statut;
    $("#bloc-album").style.display = p.statut === "album" ? "" : "none";
    $("#bloc-etape").style.display = etape ? "" : "none";
    renduAvancement(p);
    if (p.statut === "album") return renduAlbum(p);
    if (!etape) return;

    const fait = (p.rendus || []).includes(jeu.moi.id) && jeModifie !== cleEtape(p);
    const titres = { ecrire: "Écris une phrase marrante", dessiner: "Dessine cette phrase", decrire: "Décris ce dessin" };
    jeu.poser("#titre-etape", `<div class="petit-titre">Étape ${p.etape + 1} / ${p.nb_etapes}</div><h2>${titres[p.statut]}</h2>`);
    const prec = monEtape?.precedent;
    jeu.poser("#a-voir", p.statut === "dessiner" ? (prec ? `<div class="phrase">« ${echapper(prec.contenu || "…")} »</div>` : `<div class="phrase">…</div>`)
      : p.statut === "decrire" ? (prec?.contenu ? `<img class="dessin-recu" src="${prec.contenu}" alt="Dessin à décrire">` : `<div class="phrase vide">Pas de dessin… invente !</div>`) : "");
    $("#zone-texte").style.display = p.statut === "dessiner" ? "none" : "";
    $("#ardoise").style.display = p.statut === "dessiner" ? "" : "none";
    $("#envoyer").textContent = fait ? "Modifier" : "C'est bon !";
    $("#envoyer").classList.toggle("leger", fait); $("#envoyer").classList.toggle("plein", !fait);
    $("#champ-texte").disabled = fait;
    ardoise?.bloquer(fait);
    $("#attente-autres").textContent = fait ? "Envoyé ✓ En attente des autres…" : "";
  }

  function renduAvancement(p) {
    const rendus = new Set(p.rendus || []);
    jeu.poser("#joueurs-etape", (p.ordre || []).map((id) => {
      const j = p.joueurs.find((x) => x.id === id) || { pseudo: "?" };
      return `<div class="ligne-score${id === jeu.moi.id ? " moi" : ""}" data-joueur="${id}"><span class="initiale">${initiale(j.pseudo)}</span><span class="nom">${echapper(j.pseudo)}</span>` +
        (["ecrire", "dessiner", "decrire"].includes(p.statut) ? (rendus.has(id) ? `<span class="etat vert">✓</span>` : `<span class="etat">…</span>`) : "") + `</div>`;
    }).join(""));
  }

  async function envoyer(auto = false) {
    const p = jeu.partie;
    if (!p || !["ecrire", "dessiner", "decrire"].includes(p.statut)) return;
    const fait = (p.rendus || []).includes(jeu.moi.id) && jeModifie !== cleEtape(p);
    if (fait && !auto) { jeModifie = cleEtape(p); return renduJeu(p); }   // « Modifier » : on rouvre l'étape
    const contenu = p.statut === "dessiner" ? (ardoise && !ardoise.estVide() ? ardoise.exporter() : "") : $("#champ-texte").value.trim();
    if (!auto && !contenu) { $("#erreur-jeu").textContent = p.statut === "dessiner" ? "Dessine quelque chose !" : "Écris quelque chose !"; return; }
    envoyeDe = cleEtape(p);
    $("#erreur-jeu").textContent = "";
    $("#envoyer").disabled = true;
    try { const r = await jeu.appel("envoyer", { contenu }); jeModifie = null; jeu.recevoir(r); jeu.rendu(); }
    catch (err) { if (!auto) $("#erreur-jeu").textContent = err.message; envoyeDe = null; }
    finally { $("#envoyer").disabled = false; }
  }
  $("#envoyer").addEventListener("click", () => envoyer(false));
  $("#champ-texte").addEventListener("keydown", (e) => { if (e.key === "Enter") { e.preventDefault(); envoyer(false); } });

  // ------------------------------------------------------------ Album
  function bulle(e, p) {
    const auteur = jeu.pseudo(e.auteur);
    return `<div class="bulle ${e.type}"><div class="auteur" data-joueur="${e.auteur || ""}"><span class="initiale">${initiale(auteur)}</span>${echapper(auteur)}` +
      `<small>${e.etape === 0 ? "a écrit" : e.type === "dessin" ? "a dessiné" : "a compris"}</small></div>` +
      (e.type === "dessin" ? (e.contenu ? `<img src="${e.contenu}" alt="Dessin de ${echapper(auteur)}">` : `<div class="texte vide">(rien dessiné)</div>`)
        : `<div class="texte">${e.contenu ? echapper(e.contenu) : "<span class='vide'>(rien écrit)</span>"}</div>`) + `</div>`;
  }
  function renduAlbum(p) {
    const a = p.album || { chaine: 0, etape: 0 };
    const hote = p.hote === jeu.moi.id;
    const auteurChaine = jeu.pseudo(p.ordre?.[a.chaine]);
    jeu.poser("#titre-album", `<div class="petit-titre">Album ${a.chaine + 1} / ${p.ordre.length}</div><h2>La chaîne de ${echapper(auteurChaine)}</h2>`);
    const etapes = (album || []).filter((e) => e.chaine === a.chaine && e.etape <= a.etape);
    const html = album ? etapes.map((e) => bulle(e, p)).join("") : `<div class="attente">Chargement de l'album…</div>`;
    const el = jeu.poser("#chaine-album", html);
    if (el) el.lastElementChild?.scrollIntoView({ behavior: "smooth", block: "nearest" });
    const derniere = a.etape + 1 >= p.nb_etapes, fin = derniere && a.chaine + 1 >= p.ordre.length;
    $("#suivant-album").style.display = hote ? "" : "none";
    $("#suivant-album").textContent = fin ? "Terminer" : derniere ? "Album suivant →" : "Suivant →";
    $("#info-album").textContent = hote ? "" : `${jeu.pseudo(p.hote)} fait défiler l'album…`;
  }
  jeu.bouton("#suivant-album", "#erreur-jeu", async () => { BG.son(600, 0.08); jeu.recevoir(await jeu.appel("suivant")); });

  // ------------------------------------------------------------ Fin : toutes les chaînes
  function renduFin(p) {
    $("#fin-titre").textContent = "Quel bazar !";
    $("#fin-detail").textContent = `${p.ordre.length} chaînes · ${p.nb_etapes} étapes chacune`;
    if (!album) { jeu.poser("#galerie", `<div class="attente">Chargement…</div>`); return; }
    jeu.poser("#galerie", p.ordre.map((id, c) => `<div class="chaine-fin"><div class="petit-titre">Chaîne de ${echapper(jeu.pseudo(id))}</div>` +
      album.filter((e) => e.chaine === c).map((e) => bulle(e, p)).join("") + `</div>`).join(""));
  }
})();
