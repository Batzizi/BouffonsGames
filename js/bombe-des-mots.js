(() => {
  const $ = (id) => document.getElementById(id);
  const afficher = (id, visible) => { $(id).hidden = !visible; };
  const texte = (id, valeur) => { if ($(id).textContent !== valeur) $(id).textContent = valeur; };
  const invitation = new URL(location.href).searchParams.get("code")?.trim().toUpperCase();
  const champ = $("mot");
  const erreurs = {
    indisponible: "Le serveur de La Bombe des Mots n’est pas encore installé.",
    reseau: "Connexion interrompue. Réessaie dans un instant.",
  };
  let etat;
  let canal;
  let requete;
  let actionEnCours;
  let actualisationDemandee = false;
  let cleJoueurs;
  let cleLettres;
  let cleInvitations;
  let dernierTour;

  function codeUrl(code) {
    const url = new URL(location.href);
    if (code) url.searchParams.set("code", code);
    else url.searchParams.delete("code");
    if (url.href !== location.href) history.replaceState(null, "", url);
  }

  function ecouter(code) {
    if (canal) BG.sb.removeChannel(canal);
    canal = null;
    if (!code) return;
    canal = BG.sb.channel("bombe-mots:" + code)
      .on("postgres_changes", {
        event: "UPDATE", schema: "public", table: "bombe_mots_signaux", filter: "code=eq." + code,
      }, ({ new: signal }) => {
        if (etat?.code === code && signal.revision > etat.revision) actualiser();
      }).subscribe();
  }

  function actualiser() {
    if (!etat) return;
    if (requete) actualisationDemandee = true;
    else appeler("etat");
  }

  async function appeler(action, code = etat?.code, proposition = null, version = etat?.revision) {
    if (requete && actionEnCours === "etat" && action !== "etat") await requete;
    if (requete) return;
    if (!window.BG?.joueur) {
      texte("message", window.BG ? "Connecte-toi pour jouer." : erreurs.reseau);
      return;
    }
    let terminer;
    requete = new Promise((resolve) => { terminer = resolve; });
    actionEnCours = action;
    try {
      const { data, error } = await BG.sb.rpc("bombe_mots_partie", {
        action, salon: code ?? null, version: version ?? null, proposition,
      }).abortSignal(AbortSignal.timeout(8000));
      if (error) {
        if (action === "etat" && error.code === "P0001") vider();
        throw new Error(error.code === "P0001" ? error.message :
          error.code === "PGRST202" ? erreurs.indisponible : erreurs.reseau);
      }
      if (action !== "etat" || $("message").textContent === erreurs.reseau) texte("message", "");
      if (action === "quitter") {
        vider();
        return;
      }
      const precedent = etat;
      etat = data;
      codeUrl(etat.code);
      if (precedent?.code !== etat.code) ecouter(etat.code);
      if (action === "mot" && !etat.erreur) champ.value = "";
      afficherEtat();
      if (etat.erreur) texte("message", etat.erreur);
      if (action === "mot" && etat.actif === etat.moi && etat.phase === "jeu") champ.focus();
      if (precedent && precedent.revision !== etat.revision) marquerEvenement();
    } catch (error) {
      texte("message", error.message);
    } finally {
      requete = null;
      terminer();
      queueMicrotask(() => {
        if (!requete && actualisationDemandee) {
          actualisationDemandee = false;
          actualiser();
        }
      });
    }
  }

  function vider() {
    etat = null;
    ecouter(null);
    codeUrl(null);
    champ.value = "";
    dernierTour = null;
    cleInvitations = null;
    $("inviter-amis").replaceChildren();
    texte("evenement", "");
    afficherEtat();
  }

  function pseudo(id) {
    return etat.joueurs.find((j) => j.id === id)?.pseudo || "Un joueur";
  }

  function inviter(force = false) {
    if (etat?.phase !== "salon") return;
    const cle = etat.code + etat.joueurs.map((j) => j.id).join(",");
    if (!force && cle === cleInvitations) return;
    cleInvitations = cle;
    BG.amis?.blocInviter($("inviter-amis"), etat.code, "bombe-des-mots", etat.joueurs).catch(() => {
      cleInvitations = null;
    });
  }

  function afficherSalon() {
    texte("salon-code", etat.code);
    texte("salon-info", etat.joueurs.length + "/8 joueurs · 3 vies au départ");
    texte("salon-joueurs", etat.joueurs.map((j) => j.pseudo + (j.id === etat.hote ? " (hôte)" : "")).join(" · "));
    afficher("lancer", etat.moi === etat.hote);
    $("lancer").disabled = etat.joueurs.length < 2;
    inviter();
  }

  function carteJoueur(joueur, index, angle) {
    const carte = document.createElement("li");
    carte.className = "bm-joueur";
    carte.classList.toggle("actif", joueur.id === etat.actif);
    carte.classList.toggle("elimine", joueur.vies === 0);
    carte.style.setProperty("--x", (50 + 34 * Math.cos(angle)) + "%");
    carte.style.setProperty("--y", (50 + 41 * Math.sin(angle)) + "%");
    carte.style.setProperty("--teinte", index * 64 + 28);
    carte.dataset.joueur = joueur.id;

    const avatar = document.createElement("span");
    avatar.className = "bm-avatar";
    avatar.setAttribute("aria-hidden", "true");
    avatar.textContent = joueur.pseudo.slice(0, 1).toUpperCase();

    const nom = document.createElement("span");
    nom.className = "bm-pseudo";
    nom.title = joueur.pseudo;
    nom.textContent = joueur.pseudo + (joueur.id === etat.moi ? " · toi" : "");

    const vies = document.createElement("span");
    vies.className = "bm-vies";
    vies.setAttribute("aria-label", joueur.vies + " vies");
    for (let n = 0; n < 3; n++) {
      const coeur = document.createElement("span");
      coeur.textContent = "♥";
      coeur.setAttribute("aria-hidden", "true");
      coeur.classList.toggle("perdue", n >= joueur.vies);
      vies.append(coeur);
    }
    if (joueur.vies > 3) {
      const bonus = document.createElement("b");
      bonus.textContent = "+" + (joueur.vies - 3);
      bonus.setAttribute("aria-hidden", "true");
      vies.append(bonus);
    }
    carte.append(avatar, nom, vies);
    if (joueur.dernierMot) {
      const dernier = document.createElement("span");
      dernier.className = "bm-dernier";
      dernier.textContent = joueur.dernierMot;
      carte.append(dernier);
    }
    return carte;
  }

  function orienter() {
    const carte = $("joueurs").querySelector(".actif");
    if (!carte || etat?.phase !== "jeu") return;
    const plateau = $("plateau").getBoundingClientRect();
    const cible = carte.getBoundingClientRect();
    const dx = cible.x + cible.width / 2 - plateau.x - plateau.width / 2;
    const dy = cible.y + cible.height / 2 - plateau.y - plateau.height / 2;
    const angle = Math.atan2(dy, dx);
    const bordX = cible.width / 2 / Math.abs(Math.cos(angle));
    const bordY = cible.height / 2 / Math.abs(Math.sin(angle));
    const longueur = Math.max(0, Math.hypot(dx, dy) - Math.min(bordX, bordY) - 5);
    $("aiguille").style.setProperty("--angle", angle + "rad");
    $("aiguille").style.width = longueur + "px";
  }

  function afficherPartie() {
    const aMoi = etat.actif === etat.moi;
    texte("prefixe", etat.prefixe);
    texte("tour", aMoi ? "À toi de jouer !" : "Au tour de " + pseudo(etat.actif));
    champ.placeholder = aMoi ? "Un mot qui commence par " + etat.prefixe + "…" : "Attends ton tour…";
    champ.disabled = !aMoi;
    $("valider").disabled = !aMoi;

    const cle = JSON.stringify([etat.code, etat.actif, etat.joueurs]);
    if (cle !== cleJoueurs) {
      cleJoueurs = cle;
      const origine = etat.joueurs.length === 2 ? Math.PI : -Math.PI / 2;
      $("joueurs").replaceChildren(...etat.joueurs.map((joueur, index) =>
        carteJoueur(joueur, index, origine + index * 2 * Math.PI / etat.joueurs.length)));
      orienter();
    }
    const lettres = etat.lettres + ":" + etat.placees;
    if (lettres !== cleLettres) {
      cleLettres = lettres;
      texte("progression", etat.placees.length + " / 10 lettres placées");
      $("tuiles").replaceChildren(...Array.from(etat.lettres, (lettre) => {
        const tuile = document.createElement("li");
        const placee = etat.placees.includes(lettre);
        tuile.textContent = lettre;
        tuile.setAttribute("aria-label", lettre + (placee ? ", placée" : ", à placer"));
        tuile.classList.toggle("placee", placee);
        return tuile;
      }));
    }
    if (dernierTour !== etat.revision) {
      dernierTour = etat.revision;
      champ.value = "";
      if (aMoi && matchMedia("(pointer: fine)").matches && !document.hidden) {
        champ.focus({ preventScroll: true });
      }
    }
  }

  function afficherEtat() {
    const phase = etat?.phase ?? "accueil";
    document.querySelectorAll("main .vue").forEach((vue) => {
      vue.classList.toggle("active", vue.id === "vue-" + phase);
    });
    if (phase === "salon") afficherSalon();
    if (phase === "jeu") afficherPartie();
    if (phase === "fin") {
      const gagnant = etat.joueurs.find((j) => j.id === etat.gagnant);
      texte("resultat", gagnant ? (gagnant.id === etat.moi ? "Tu as gagné !" : gagnant.pseudo + " remporte la partie !") : "Égalité !");
      texte("bilan", gagnant ? gagnant.vies + (gagnant.vies === 1 ? " vie restante" : " vies restantes") : "");
      afficher("rejouer", etat.hote === etat.moi && etat.joueurs.length >= 2);
    }
  }

  function marquerEvenement() {
    const e = etat.evenement;
    if (e?.type === "explosion") {
      texte("evenement", pseudo(e.joueur) + " perd une vie !");
      $("bombe").classList.remove("explosion");
      requestAnimationFrame(() => { $("bombe").classList.add("explosion"); });
    } else if (e?.type === "mot") {
      texte("evenement", e.bonus ? pseudo(e.joueur) + " gagne une vie !" : e.mot + " accepté !");
    } else {
      texte("evenement", "");
    }
  }

  $("creer").addEventListener("click", () => appeler("creer"));
  $("rejoindre").addEventListener("submit", (e) => {
    e.preventDefault();
    appeler("rejoindre", $("code-saisi").value.trim().toUpperCase());
  });
  $("repondre").addEventListener("submit", (e) => {
    e.preventDefault();
    if (etat?.actif === etat?.moi && champ.value.trim()) appeler("mot", etat.code, champ.value.trim());
  });
  for (const id of ["lancer", "rejouer"]) $(id).addEventListener("click", () => appeler("lancer"));
  document.querySelectorAll("[data-quitter]").forEach((bouton) => {
    bouton.addEventListener("click", () => appeler("quitter"));
  });
  $("copier").addEventListener("click", async () => {
    try {
      await navigator.clipboard.writeText(location.href);
      texte("copier", "Lien copié !");
    } catch {
      texte("message", "Copie le lien depuis la barre d’adresse.");
    }
  });

  function reprendre(joueur) {
    if (!joueur && etat) vider();
    if (joueur && !etat && !requete && /^[A-Z]{4}$/.test(invitation || "") &&
        new URL(location.href).searchParams.has("code")) appeler("rejoindre", invitation);
  }

  if (/^[A-Z]{4}$/.test(invitation || "")) $("code-saisi").value = invitation;
  document.addEventListener("bg:amis", () => inviter(true));
  document.addEventListener("bg:joueur", ({ detail }) => reprendre(detail));
  window.BG?.pret?.then(() => reprendre(BG.joueur));
  window.addEventListener("online", actualiser);
  document.addEventListener("visibilitychange", () => { if (!document.hidden) actualiser(); });
  new ResizeObserver(orienter).observe($("plateau"));
  setInterval(actualiser, 1200);
})();
