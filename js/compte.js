// Comptes "par ordinateur" : un compte anonyme Supabase par navigateur, relié à un pseudo définitif.
(function () {
  const { supabaseUrl, supabaseCle } = window.BG_CONFIG;
  const sb = window.supabase.createClient(supabaseUrl, supabaseCle);
  window.BG = { sb, joueur: null };

  const FORMAT_PSEUDO = /^[A-Za-z0-9À-ÿ_.\-]{2,20}$/;

  const $ = (s) => document.querySelector(s);
  const boutonConnexion = $("#bouton-connexion");
  const badge = $("#badge-joueur");
  const fenetre = $("#fenetre-pseudo");
  const formulaire = $("#form-pseudo");
  const champ = $("#champ-pseudo");
  const erreur = $("#erreur-pseudo");
  const valider = $("#valider-pseudo");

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
  function fermer() { fenetre.classList.remove("ouverte"); }

  async function chargerJoueur() {
    const { data: { session } } = await sb.auth.getSession();
    let data = null;
    if (session) data = (await sb.from("joueurs").select("id, pseudo").eq("id", session.user.id).maybeSingle()).data;
    afficherJoueur(data || null);
    // Page qui demande un compte (un jeu) : on propose tout de suite le pseudo.
    if (!data && document.body.dataset.compteRequis !== undefined) ouvrir();
  }

  async function creerCompte(pseudo) {
    if (!FORMAT_PSEUDO.test(pseudo)) {
      throw new Error("2 à 20 caractères : lettres, chiffres, point, tiret ou _.");
    }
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
      .insert({ id: session.user.id, pseudo }).select("id, pseudo").single();
    if (e2) {
      if (e2.code === "23505") throw new Error("Ce pseudo est déjà pris.");
      throw new Error("Impossible de créer le compte. Réessaie.");
    }
    return joueur;
  }

  // Pseudo déjà connu sur cet ordinateur : on l'affiche tout de suite, la vérification suit.
  try {
    const enCache = JSON.parse(localStorage.getItem("bg_joueur") || "null");
    if (enCache?.pseudo) {
      badge.querySelector(".initiale").textContent = enCache.pseudo[0].toUpperCase();
      badge.querySelector(".pseudo").textContent = enCache.pseudo;
    }
  } catch {}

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
      afficherJoueur(await creerCompte(champ.value.trim()));
      fermer();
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

  document.querySelectorAll(".bientot-lien").forEach((a) => a.addEventListener("click", (e) => e.preventDefault()));
  window.BG.pret = chargerJoueur();
  window.BG.ouvrirPseudo = ouvrir;
})();
