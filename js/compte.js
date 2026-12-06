// Comptes : un pseudo + un mot de passe (obligatoire), pour jouer depuis n'importe quel appareil.
// Techniquement : compte Supabase créé de façon anonyme, puis protégé par un mot de passe (fonction « compte »).
(function () {
  // Service worker : le site se met à jour tout seul (plus besoin de Ctrl + F5 après une modification).
  if ("serviceWorker" in navigator && (location.protocol === "https:" || location.hostname === "localhost")) {
    navigator.serviceWorker.register(new URL("../sw.js", document.currentScript.src).href).catch(() => {});
  }

  const { supabaseUrl, supabaseCle } = window.BG_CONFIG;
  const sb = window.supabase.createClient(supabaseUrl, supabaseCle);
  window.BG = { sb, joueur: null };
  // Écrit un texte seulement s'il a changé (les chronos tournent 5 à 10 fois par seconde : inutile de tout redessiner).
  window.BG.texte = (sel, t) => { const el = typeof sel === "string" ? document.querySelector(sel) : sel; if (el && el.textContent !== String(t)) el.textContent = t; };

  const FORMAT_PSEUDO = /^[A-Za-z0-9À-ÿ_.\-]{2,20}$/;

  const $ = (s) => document.querySelector(s);
  const boutonConnexion = $("#bouton-connexion");
  const badge = $("#badge-joueur");
  const fenetre = $("#fenetre-pseudo");
  const formulaire = $("#form-pseudo");
  const champ = $("#champ-pseudo");
  const erreur = $("#erreur-pseudo");
  const valider = $("#valider-pseudo");
  const champMotDePasse = document.createElement("input");
  champMotDePasse.type = "password"; champMotDePasse.id = "champ-mdp"; champMotDePasse.minLength = 6; champMotDePasse.maxLength = 72;
  champMotDePasse.placeholder = "Mot de passe (6 caractères minimum)"; champMotDePasse.autocomplete = "new-password"; champMotDePasse.required = true;
  champ.autocomplete = "username";
  champ.insertAdjacentElement("afterend", champMotDePasse);
  const titreFenetre = formulaire.querySelector("h2");
  if (titreFenetre) titreFenetre.textContent = "Crée ton compte";
  const texteFenetre = formulaire.querySelector("p");
  if (texteFenetre) texteFenetre.textContent = "Choisis ton pseudo et un mot de passe : tu pourras te connecter sur n'importe quel ordi ou téléphone.";

  function afficherJoueur(joueur) {
    window.BG.joueur = joueur;
    try { joueur ? localStorage.setItem("bg_joueur", JSON.stringify(joueur)) : localStorage.removeItem("bg_joueur"); } catch {}
    document.body.classList.toggle("connecte", !!joueur);
    if (joueur) {
      badge.querySelector(".initiale").textContent = joueur.pseudo[0].toUpperCase();
      badge.querySelector(".pseudo").textContent = joueur.pseudo;
    }
    document.dispatchEvent(new CustomEvent("bg:joueur", { detail: joueur }));
  }

  function ouvrir() {
    erreur.textContent = "";
    fenetre.classList.add("ouverte");
    setTimeout(() => champ.focus(), 50);
  }
  function fermer() { fenetre.classList.remove("ouverte", "mode-connexion"); }

  async function chargerJoueur() {
    const { data: { session } } = await sb.auth.getSession();
    let data = null;
    if (session) {
      const rep = await sb.from("joueurs").select("id, pseudo, cree_le, pseudo_change_le").eq("id", session.user.id).maybeSingle();
      data = rep.data;
      // Réseau lent ou coupé : on garde le pseudo connu sur cet ordinateur au lieu d'afficher « déconnecté ».
      if (rep.error && window.BG.joueur?.id === session.user.id) data = window.BG.joueur;
    }
    afficherJoueur(data || null);
    if (data) verifierMotDePasse(session);
    // Page qui demande un compte (un jeu) : on propose tout de suite le pseudo.
    if (!data && document.body.dataset.compteRequis !== undefined) ouvrir();
  }

  async function proteger(motDePasse) {
    const { data: r } = await sb.functions.invoke("compte", { body: { action: "proteger", mot_de_passe: motDePasse } });
    if (!r || r.erreur) throw new Error(r?.erreur || "Impossible d'enregistrer le mot de passe. Réessaie.");
    // Le serveur ferme les anciennes sessions quand le mot de passe change : on se reconnecte aussitôt avec le nouveau.
    const { error } = await sb.auth.signInWithPassword({ email: r.adresse, password: motDePasse });
    if (error) throw new Error("Mot de passe enregistré, mais reconnexion impossible : utilise « J'ai déjà un compte ».");
  }

  async function creerCompte(pseudo, motDePasse) {
    if (!FORMAT_PSEUDO.test(pseudo)) {
      throw new Error("Pseudo : 2 à 20 caractères (lettres, chiffres, point, tiret ou _).");
    }
    if (motDePasse.length < 6) throw new Error("Le mot de passe doit faire au moins 6 caractères.");
    const { data: libre, error: e1 } = await sb.rpc("pseudo_disponible", { p: pseudo });
    if (e1) throw new Error("Le serveur ne répond pas. Réessaie dans un instant.");
    if (!libre) throw new Error("Ce pseudo est déjà pris.");

    let { data: { session } } = await sb.auth.getSession();
    if (!session) {
      const { data, error } = await sb.auth.signInAnonymously();
      if (error) throw new Error("Connexion impossible : les comptes anonymes ne sont pas activés sur Supabase.");
      session = data.session;
    }

    const { data: joueur, error: e2 } = await sb.from("joueurs")
      .insert({ id: session.user.id, pseudo }).select("id, pseudo, cree_le, pseudo_change_le").single();
    if (e2) {
      if (e2.code === "23505") throw new Error("Ce pseudo est déjà pris.");
      throw new Error("Impossible de créer le compte. Réessaie.");
    }
    try { await proteger(motDePasse); } catch { /* la fenêtre « mot de passe » le redemandera */ }
    return joueur;
  }

  // ---------- Compte sans mot de passe (créé avant) : on demande d'en choisir un, une seule fois ----------
  let fenetreMdp = null;
  async function verifierMotDePasse(session) {
    let utilisateur = session?.user;
    if (!utilisateur?.email) utilisateur = (await sb.auth.getUser().catch(() => ({ data: {} }))).data?.user;
    if (!utilisateur || utilisateur.email || !window.BG.joueur) return;
    if (!fenetreMdp) {
      fenetreMdp = document.createElement("div");
      fenetreMdp.className = "fenetre";
      fenetreMdp.innerHTML = `<form class="boite" autocomplete="on">
        <h2>Choisis un mot de passe</h2>
        <p>Pour que ton compte soit à toi partout (autre ordi, téléphone), il te faut un mot de passe. Tu te connecteras avec ton pseudo <b></b> et ce mot de passe.</p>
        <input type="text" name="pseudo" autocomplete="username" hidden>
        <input type="password" name="mdp" minlength="6" maxlength="72" placeholder="Mot de passe (6 caractères minimum)" autocomplete="new-password" required>
        <input type="password" name="mdp2" minlength="6" maxlength="72" placeholder="Retape-le" autocomplete="new-password" required>
        <div class="erreur"></div>
        <button type="submit">Enregistrer</button></form>`;
      document.body.appendChild(fenetreMdp);
      const f = fenetreMdp.querySelector("form");
      f.addEventListener("submit", async (e) => {
        e.preventDefault();
        const err = f.querySelector(".erreur"), b = f.querySelector("button");
        err.textContent = "";
        if (f.mdp.value !== f.mdp2.value) { err.textContent = "Les deux mots de passe ne sont pas pareils."; return; }
        b.disabled = true; b.textContent = "Un instant…";
        try { await proteger(f.mdp.value); fenetreMdp.classList.remove("ouverte"); }
        catch (x) { err.textContent = x.message; }
        finally { b.disabled = false; b.textContent = "Enregistrer"; }
      });
    }
    fenetreMdp.querySelector("b").textContent = window.BG.joueur.pseudo;
    fenetreMdp.querySelector("[name=pseudo]").value = window.BG.joueur.pseudo;
    fenetreMdp.classList.add("ouverte");
    setTimeout(() => fenetreMdp.querySelector("[name=mdp]").focus(), 50);
  }

  // Pseudo déjà connu sur cet ordinateur : on l'affiche tout de suite, la vérification suit.
  try {
    const enCache = JSON.parse(localStorage.getItem("bg_joueur") || "null");
    // Pseudo déjà connu sur cet ordinateur : les pages s'en servent tout de suite, le serveur confirme ensuite.
    if (enCache?.id && enCache?.pseudo) window.BG.joueur = enCache;
    if (enCache?.pseudo) {
      badge.querySelector(".initiale").textContent = enCache.pseudo[0].toUpperCase();
      badge.querySelector(".pseudo").textContent = enCache.pseudo;
    }
  } catch {}

  // ---------- « J'ai déjà un compte » : se connecter sur un autre appareil avec pseudo + mot de passe ----------
  const boite = formulaire.closest(".boite") || formulaire;
  const lienCompte = document.createElement("button");
  lienCompte.type = "button";
  lienCompte.className = "lien-compte";
  lienCompte.textContent = "J'ai déjà un compte";
  formulaire.appendChild(lienCompte);
  const connexion = document.createElement("form");
  connexion.className = "boite connexion-compte";
  connexion.setAttribute("autocomplete", "on");
  connexion.innerHTML = `
    <button type="button" class="fermer" aria-label="Fermer">×</button>
    <h2>Se connecter</h2>
    <p>Entre ton pseudo et ton mot de passe.</p>
    <input name="pseudo" maxlength="20" placeholder="Ton pseudo" autocomplete="username" required>
    <input name="mdp" type="password" placeholder="Mot de passe" autocomplete="current-password" required>
    <div class="erreur"></div>
    <button type="submit">Se connecter</button>
    <button type="button" class="lien-compte retour">Créer un nouveau compte</button>`;
  fenetre.appendChild(connexion);
  const basculer = (versConnexion) => {
    fenetre.classList.toggle("mode-connexion", versConnexion);
    setTimeout(() => (versConnexion ? connexion.pseudo : champ).focus(), 30);
  };
  lienCompte.addEventListener("click", () => basculer(true));
  connexion.querySelector(".retour").addEventListener("click", () => basculer(false));
  connexion.querySelector(".fermer").addEventListener("click", fermer);
  connexion.addEventListener("submit", async (e) => {
    e.preventDefault();
    const err = connexion.querySelector(".erreur"), bouton = connexion.querySelector("button[type=submit]");
    err.textContent = ""; bouton.disabled = true; bouton.textContent = "Connexion…";
    try {
      const { data: r } = await sb.functions.invoke("compte", { body: { action: "adresse", pseudo: connexion.pseudo.value } });
      if (!r || r.erreur) throw new Error(r?.erreur || "Le serveur ne répond pas. Réessaie.");
      const { error } = await sb.auth.signInWithPassword({ email: r.adresse, password: connexion.mdp.value });
      if (error) throw new Error(/invalid/i.test(error.message) ? "Mot de passe incorrect." : "Connexion impossible pour l'instant. Réessaie.");
      // On repart de zéro sur cet appareil avec le bon compte.
      ["bg_joueur", "bg_bandeau", "bg_page_amis"].forEach((c) => localStorage.removeItem(c));
      location.reload();
    } catch (x) {
      err.textContent = x.message;
      bouton.disabled = false; bouton.textContent = "Se connecter";
    }
  });

  boutonConnexion.addEventListener("click", (e) => { e.preventDefault(); ouvrir(); });
  fenetre.addEventListener("click", (e) => { if (e.target === fenetre) fermer(); });
  $("#fermer-pseudo").addEventListener("click", fermer);
  document.addEventListener("keydown", (e) => { if (e.key === "Escape") fermer(); });

  formulaire.addEventListener("submit", async (e) => {
    e.preventDefault();
    erreur.textContent = "";
    valider.disabled = true;
    valider.textContent = "Un instant…";
    try {
      afficherJoueur(await creerCompte(champ.value.trim(), champMotDePasse.value));
      fermer();
      verifierMotDePasse();
    } catch (err) {
      erreur.textContent = err.message;
    } finally {
      valider.disabled = false;
      valider.textContent = "C'est parti";
    }
  });

  // Un jeu demande d'être connecté : on ouvre la fenêtre du pseudo.
  document.querySelectorAll("[data-jeu]").forEach((lien) => {
    lien.addEventListener("click", (e) => {
      if (!window.BG.joueur) { e.preventDefault(); ouvrir(); }
    });
  });


  // ---------- Panneau profil : clic sur son pseudo en haut à droite ----------
  const JEUX = [["roland-gamos", "Roland Gamos"], ["casting", "Casting"], ["undercover", "Undercover"], ["blind-test", "Blind Test"], ["plus-ou-moins", "Plus ou moins"], ["gribouille", "Gribouille"]];
  const racine = () => document.querySelector(".logo")?.getAttribute("href") || "./";
  const echapper = (t) => String(t ?? "").replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]));
  let panneau = null;

  function construirePanneau() {
    panneau = document.createElement("div");
    panneau.className = "profil";
    panneau.id = "panneau-profil";
    panneau.setAttribute("role", "dialog");
    panneau.setAttribute("aria-label", "Ton profil");
    panneau.innerHTML = `
      <div class="profil-haut">
        <div class="profil-ident"><span class="profil-avatar"></span>
          <div style="min-width:0"><div class="profil-nom"></div><div class="profil-depuis"></div></div></div>
        <div class="profil-stats">${JEUX.map(([id, nom]) =>
          `<div class="profil-stat" data-jeu-stat="${id}"><div class="jeu">${nom}</div><div class="val">–</div><div class="place">&nbsp;</div></div>`).join("")}</div>
      </div>
      <div class="profil-corps">
        <div class="profil-pseudo">
          <div class="titre">Pseudo <button type="button" class="modifier">Changer</button></div>
          <form autocomplete="off">
            <div class="rangee"><input maxlength="20" placeholder="Nouveau pseudo" aria-label="Nouveau pseudo"><button type="submit">OK</button></div>
          </form>
          <div class="aide"></div>
        </div>
        <div class="profil-pseudo profil-appareil">
          <div class="titre">Jouer sur un autre appareil <button type="button" class="modifier">Choisir un mot de passe</button></div>
          <form autocomplete="on">
            <input type="text" name="username" autocomplete="username" hidden>
            <div class="rangee"><input type="password" minlength="6" maxlength="72" placeholder="Nouveau mot de passe" autocomplete="new-password" aria-label="Mot de passe"><button type="submit">OK</button></div>
          </form>
          <div class="aide">Choisis un mot de passe, puis sur l'autre appareil : « Connexion » → « J'ai déjà un compte ».</div>
        </div>
        <div class="profil-liens"><a data-lien="amis/">Mes amis</a><a data-lien="classement/">Classement</a></div>
      </div>`;
    document.body.appendChild(panneau);
    panneau.querySelectorAll("[data-lien]").forEach((a) => (a.href = racine() + a.dataset.lien));

    const bloc = panneau.querySelector(".profil-pseudo");
    const champP = bloc.querySelector("input");
    const aide = bloc.querySelector(".aide");
    const ok = bloc.querySelector("button[type=submit]");
    bloc.querySelector(".modifier").addEventListener("click", () => {
      bloc.classList.add("edition");
      champP.value = window.BG.joueur?.pseudo || "";
      majAide();
      setTimeout(() => { champP.focus(); champP.select(); }, 30);
    });
    bloc.querySelector("form").addEventListener("submit", async (e) => {
      e.preventDefault();
      const p = champP.value.trim();
      if (p === window.BG.joueur?.pseudo) { bloc.classList.remove("edition"); majAide(); return; }
      if (!FORMAT_PSEUDO.test(p)) return direAide("2 à 20 caractères : lettres, chiffres, point, tiret ou _.", "erreur");
      ok.disabled = true;
      const { data, error } = await sb.rpc("changer_pseudo", { p });
      ok.disabled = false;
      if (error) {
        const m = error.message || "";
        if (m.includes("pris")) return direAide("Ce pseudo est déjà pris.", "erreur");
        if (m.includes("trop_tot")) return direAide(`Tu as déjà changé de pseudo récemment. Prochain changement ${prochainChangement()}.`, "erreur");
        if (m.includes("format")) return direAide("2 à 20 caractères : lettres, chiffres, point, tiret ou _.", "erreur");
        return direAide("Impossible pour l'instant. Réessaie.", "erreur");
      }
      const casse = data.toLowerCase() === window.BG.joueur.pseudo.toLowerCase();
      afficherJoueur({ ...window.BG.joueur, pseudo: data, pseudo_change_le: casse ? window.BG.joueur.pseudo_change_le : new Date().toISOString() });
      remplirPanneau();
      bloc.classList.remove("edition");
      direAide(`C'est fait, tu t'appelles maintenant ${data}.`, "ok");
    });
    champP.addEventListener("keydown", (e) => { if (e.key === "Escape") { e.stopPropagation(); bloc.classList.remove("edition"); majAide(); } });

    // Mot de passe pour retrouver son compte ailleurs
    const appareil = panneau.querySelector(".profil-appareil");
    const champMdp = appareil.querySelector("input[type=password]");
    const aideMdp = appareil.querySelector(".aide");
    appareil.querySelector(".modifier").addEventListener("click", () => {
      appareil.classList.add("edition");
      appareil.querySelector("input[name=username]").value = window.BG.joueur?.pseudo || "";
      setTimeout(() => champMdp.focus(), 30);
    });
    appareil.querySelector("form").addEventListener("submit", async (e) => {
      e.preventDefault();
      if (champMdp.value.length < 6) { aideMdp.className = "aide erreur"; aideMdp.textContent = "6 caractères minimum."; return; }
      const bouton = appareil.querySelector("button[type=submit]");
      bouton.disabled = true;
      try { await proteger(champMdp.value); }
      catch (x) { aideMdp.className = "aide erreur"; aideMdp.textContent = x.message; return; }
      finally { bouton.disabled = false; }
      champMdp.value = "";
      appareil.classList.remove("edition");
      appareil.classList.add("protege");
      appareil.querySelector(".modifier").textContent = "Changer le mot de passe";
      aideMdp.className = "aide ok";
      aideMdp.textContent = `C'est fait ! Ailleurs : « Connexion » → « J'ai déjà un compte », pseudo ${window.BG.joueur?.pseudo} + ce mot de passe.`;
    });
    champMdp.addEventListener("keydown", (e) => { if (e.key === "Escape") { e.stopPropagation(); appareil.classList.remove("edition"); } });
  }

  // Le profil indique si un mot de passe existe déjà.
  async function majAppareil() {
    const appareil = panneau?.querySelector(".profil-appareil");
    if (!appareil) return;
    const { data: { session } } = await sb.auth.getSession();
    const protege = !!session?.user?.email;
    appareil.classList.toggle("protege", protege);
    appareil.querySelector(".modifier").textContent = protege ? "Changer le mot de passe" : "Choisir un mot de passe";
    if (!appareil.querySelector(".aide").classList.contains("ok")) {
      appareil.querySelector(".aide").textContent = protege
        ? "Mot de passe défini ✓ Sur un autre appareil : « Connexion » → « J'ai déjà un compte »."
        : "Choisis un mot de passe, puis sur l'autre appareil : « Connexion » → « J'ai déjà un compte ».";
    }
  }

  function prochainChangement() {
    const d = window.BG.joueur?.pseudo_change_le;
    if (!d) return "dès maintenant";
    const fin = new Date(new Date(d).getTime() + 864e5);
    if (fin <= new Date()) return "dès maintenant";
    return fin.toDateString() === new Date().toDateString()
      ? `aujourd'hui à ${fin.toLocaleTimeString("fr-FR", { hour: "2-digit", minute: "2-digit" })}`
      : `demain à ${fin.toLocaleTimeString("fr-FR", { hour: "2-digit", minute: "2-digit" })}`;
  }
  function direAide(texte, genre = "") {
    const aide = panneau.querySelector(".profil-pseudo .aide");
    aide.className = "aide" + (genre ? " " + genre : "");
    aide.textContent = texte;
  }
  function majAide() {
    const libre = prochainChangement() === "dès maintenant";
    direAide(libre ? "Tu peux changer de pseudo une fois par 24 h. Tes victoires et tes amis te suivent."
                   : `Prochain changement possible ${prochainChangement()}.`);
  }

  async function remplirPanneau() {
    const j = window.BG.joueur;
    if (!j || !panneau) return;
    panneau.querySelector(".profil-avatar").textContent = j.pseudo[0].toUpperCase();
    panneau.querySelector(".profil-nom").textContent = j.pseudo;
    panneau.querySelector(".profil-depuis").textContent = j.cree_le
      ? "Bouffon depuis " + new Date(j.cree_le).toLocaleDateString("fr-FR", { day: "numeric", month: "long", year: "numeric" }) : "";
    await Promise.all(JEUX.map(async ([id]) => {
      const tuile = panneau.querySelector(`[data-jeu-stat="${id}"]`);
      const { data } = await sb.rpc("mon_rang", { p_jeu: id });
      const r = data?.[0];
      const v = Number(r?.victoires || 0), n = Number(r?.parties || 0);
      tuile.querySelector(".val").innerHTML = `${v} <small>${v > 1 ? "victoires" : "victoire"}</small>`;
      const place = tuile.querySelector(".place");
      place.className = "place" + (r && v > 0 ? ["", " or", " argent", " bronze"][Number(r.rang)] || "" : "");
      place.textContent = r && v > 0 ? `${r.rang}${Number(r.rang) === 1 ? "er" : "e"} · ${n} partie${n > 1 ? "s" : ""}`
                                     : n ? `${n} partie${n > 1 ? "s" : ""}` : "Pas encore joué";
    }));
  }

  function ouvrirProfil() {
    if (!window.BG.joueur) return;
    if (!panneau) construirePanneau();
    panneau.querySelectorAll(".profil-pseudo").forEach((b) => b.classList.remove("edition"));
    majAide();
    majAppareil();
    remplirPanneau();
    panneau.classList.add("ouvert");
    badge.setAttribute("aria-expanded", "true");
  }
  function fermerProfil() {
    if (!panneau?.classList.contains("ouvert")) return;
    panneau.classList.remove("ouvert");
    badge.setAttribute("aria-expanded", "false");
  }
  badge.setAttribute("role", "button");
  badge.setAttribute("tabindex", "0");
  badge.setAttribute("aria-haspopup", "dialog");
  badge.setAttribute("aria-expanded", "false");
  badge.title = "Ton profil";
  badge.addEventListener("click", (e) => { e.stopPropagation(); panneau?.classList.contains("ouvert") ? fermerProfil() : ouvrirProfil(); });
  badge.addEventListener("keydown", (e) => { if (e.key === "Enter" || e.key === " ") { e.preventDefault(); badge.click(); } });
  document.addEventListener("click", (e) => { if (panneau && !panneau.contains(e.target)) fermerProfil(); });
  document.addEventListener("keydown", (e) => { if (e.key === "Escape") fermerProfil(); });

  document.querySelectorAll(".bientot-lien").forEach((a) => a.addEventListener("click", (e) => e.preventDefault()));
  window.BG.pret = chargerJoueur();
  window.BG.ouvrirPseudo = ouvrir;
})();
