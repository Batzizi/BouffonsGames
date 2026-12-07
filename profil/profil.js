// Page profil : photo, pseudo, statistiques. Les données viennent de la fonction mon_profil().
(function () {
  const $ = (s) => document.querySelector(s);
  const echapper = (s) => String(s ?? "").replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]));
  const JEUX = {
    "roland-gamos": "Roland Gamos", casting: "Casting", undercover: "Undercover", "blind-test": "Blind Test",
    "plus-ou-moins": "Plus ou moins", gribouille: "Gribouille", "petit-bac": "Petit Bac", motus: "Motus",
    "nom-de-code": "Nom de code", "loup-garou": "Loup-garou", memes: "Jeu des mèmes", "bombe-des-mots": "Bombe des mots",
  };
  const image = (jeu) => `../img/jeux/${jeu}.webp`;
  const pluriel = (n, mot) => `${n} ${mot}${n > 1 ? "s" : ""}`;

  // ------------------------------------------------------------ En-tête de la page

  function afficherIdentite() {
    const j = BG.joueur;
    if (!j) return;
    BG.poserAvatar($("#grand-avatar"), j.pseudo, j.avatar);
    $("#nom").textContent = j.pseudo;
    $("#depuis").textContent = j.cree_le
      ? "Bouffon depuis le " + new Date(j.cree_le).toLocaleDateString("fr-FR", { day: "numeric", month: "long", year: "numeric" }) : "";
    $("#retirer-photo").style.display = j.avatar ? "" : "none";
    if (document.activeElement !== $("#nouveau-pseudo")) $("#nouveau-pseudo").value = j.pseudo;
    majAidePseudo();
  }

  // ------------------------------------------------------------ Statistiques

  async function chargerStats() {
    const { data, error } = await BG.sb.rpc("mon_profil");
    if (error || !data) { $("#tuiles").innerHTML = `<div class="vide">Statistiques indisponibles.</div>`; return; }
    const parties = Number(data.parties), victoires = Number(data.victoires);
    const taux = parties ? Math.round((victoires / parties) * 100) : 0;
    $("#chiffres").innerHTML = [
      [parties, parties > 1 ? "parties" : "partie"],
      [victoires, victoires > 1 ? "victoires" : "victoire"],
      ...(parties ? [[taux + " %", "de victoires"]] : []),
      [Number(data.amis), Number(data.amis) > 1 ? "amis" : "ami"],
    ].map(([n, t]) => `<span class="chiffre"><b>${n}</b>${t}</span>`).join("");

    const parJeu = Object.fromEntries((data.jeux || []).map((x) => [x.jeu, x]));
    const ordre = Object.keys(JEUX).sort((a, b) => (parJeu[b]?.parties || 0) - (parJeu[a]?.parties || 0));
    $("#tuiles").innerHTML = ordre.map((id) => {
      const s = parJeu[id];
      const v = Number(s?.victoires || 0), n = Number(s?.parties || 0), r = s?.rang ? Number(s.rang) : null;
      return `<div class="tuile${n ? "" : " jamais"}"><img src="${image(id)}" alt="" loading="lazy">` +
        `<div class="nom-jeu">${JEUX[id]}</div>` +
        `<div class="v">${v} <small>${v > 1 ? "victoires" : "victoire"}</small></div>` +
        `<div class="detail">${n ? pluriel(n, "partie") : "Pas encore joué"}${r ? `<span class="rang${r <= 3 ? " r" + r : ""}">${r}${r === 1 ? "er" : "e"}</span>` : ""}</div></div>`;
    }).join("");

    const recentes = data.recentes || [];
    $("#recentes").innerHTML = recentes.length ? recentes.map((p) =>
      `<div class="partie"><img src="${image(p.jeu)}" alt="">` +
      `<span class="jeu">${echapper(JEUX[p.jeu] || p.jeu)}<br><span class="quand">${quand(p.le)}</span></span>` +
      `<span class="res${p.gagne ? " gagne" : ""}">${p.gagne ? "Victoire" : "Défaite"}</span></div>`).join("")
      : `<div class="vide">Aucune partie pour l'instant.</div>`;
  }

  function quand(date) {
    const d = new Date(date), min = Math.round((Date.now() - d.getTime()) / 60000);
    if (min < 60) return `il y a ${Math.max(1, min)} min`;
    const h = Math.round(min / 60);
    if (h < 24) return `il y a ${h} h`;
    return d.toLocaleDateString("fr-FR", { day: "numeric", month: "short" });
  }

  // ------------------------------------------------------------ Photo

  // Recadre au centre en carré 256 x 256 et compresse (≈ 15 à 40 Ko).
  async function preparer(fichier) {
    const url = URL.createObjectURL(fichier);
    try {
      const img = await new Promise((ok, ko) => { const i = new Image(); i.onload = () => ok(i); i.onerror = ko; i.src = url; });
      const cote = Math.min(img.naturalWidth, img.naturalHeight);
      const c = document.createElement("canvas");
      c.width = c.height = 256;
      const ctx = c.getContext("2d");
      ctx.imageSmoothingQuality = "high";
      ctx.drawImage(img, (img.naturalWidth - cote) / 2, (img.naturalHeight - cote) / 2, cote, cote, 0, 0, 256, 256);
      const blob = (await new Promise((ok) => c.toBlob(ok, "image/webp", 0.85)));
      if (blob && blob.type === "image/webp") return blob;
      return await new Promise((ok) => c.toBlob(ok, "image/jpeg", 0.85));
    } finally { URL.revokeObjectURL(url); }
  }

  function aidePhoto(texte, genre = "") { const a = $("#aide-photo"); a.className = "aide" + (genre ? " " + genre : ""); a.textContent = texte; }

  async function envoyerPhoto(fichier) {
    if (!fichier) return;
    if (!fichier.type.startsWith("image/")) return aidePhoto("Ce fichier n'est pas une image.", "erreur");
    const zone = document.querySelector(".photo-zone");
    zone.classList.add("charge"); aidePhoto("Envoi…");
    try {
      const blob = await preparer(fichier);
      if (!blob) throw new Error("image");
      const chemin = BG.joueur.id + ".webp";
      const { error } = await BG.sb.storage.from("avatars").upload(chemin, blob, { upsert: true, contentType: blob.type, cacheControl: "60" });
      if (error) throw error;
      const adresse = `${BG_CONFIG.supabaseUrl}/storage/v1/object/public/avatars/${chemin}?v=${Date.now()}`;
      const { error: e2 } = await BG.sb.rpc("changer_avatar", { p: adresse });
      if (e2) throw e2;
      BG.majJoueur({ ...BG.joueur, avatar: adresse });
      afficherIdentite();
      aidePhoto("Photo mise à jour.", "ok");
    } catch (err) {
      aidePhoto(err?.message === "image" ? "Impossible de lire cette image." : "Envoi impossible. Réessaie.", "erreur");
    } finally { zone.classList.remove("charge"); }
  }
  ["#fichier-photo", "#fichier-photo-2"].forEach((s) => $(s).addEventListener("change", (e) => { envoyerPhoto(e.target.files[0]); e.target.value = ""; }));

  $("#retirer-photo").addEventListener("click", async (e) => {
    e.target.disabled = true;
    try {
      const { error } = await BG.sb.rpc("changer_avatar", { p: null });
      if (error) throw error;
      BG.sb.storage.from("avatars").remove([BG.joueur.id + ".webp"]).catch(() => {});
      BG.majJoueur({ ...BG.joueur, avatar: null });
      afficherIdentite();
      aidePhoto("Photo retirée.", "ok");
    } catch { aidePhoto("Impossible pour l'instant. Réessaie.", "erreur"); }
    finally { e.target.disabled = false; }
  });

  // ------------------------------------------------------------ Pseudo (une fois par 24 h)

  function prochainChangement() {
    const d = BG.joueur?.pseudo_change_le;
    const fin = d ? new Date(new Date(d).getTime() + 864e5) : null;
    if (!fin || fin <= new Date()) return null;
    const h = fin.toLocaleTimeString("fr-FR", { hour: "2-digit", minute: "2-digit" });
    return fin.toDateString() === new Date().toDateString() ? `aujourd'hui à ${h}` : `demain à ${h}`;
  }
  function aidePseudo(texte, genre = "") { const a = $("#aide-pseudo"); a.className = "aide" + (genre ? " " + genre : ""); a.textContent = texte; }
  function majAidePseudo() {
    const p = prochainChangement();
    aidePseudo(p ? `Prochain changement ${p}.` : "Modifiable une fois par 24 h.");
  }

  $("#form-pseudo-profil").addEventListener("submit", async (e) => {
    e.preventDefault();
    const p = $("#nouveau-pseudo").value.trim();
    if (p === BG.joueur?.pseudo) return;
    if (!BG.FORMAT_PSEUDO.test(p)) return aidePseudo("2 à 20 caractères : lettres, chiffres, point, tiret ou _.", "erreur");
    const b = $("#enregistrer-pseudo");
    b.disabled = true;
    const { data, error } = await BG.sb.rpc("changer_pseudo", { p });
    b.disabled = false;
    if (error) {
      const m = error.message || "";
      if (m.includes("pris")) return aidePseudo("Ce pseudo est déjà pris.", "erreur");
      if (m.includes("trop_tot")) return aidePseudo(`Prochain changement ${prochainChangement() || "bientôt"}.`, "erreur");
      if (m.includes("format")) return aidePseudo("2 à 20 caractères : lettres, chiffres, point, tiret ou _.", "erreur");
      return aidePseudo("Impossible pour l'instant. Réessaie.", "erreur");
    }
    const casse = data.toLowerCase() === BG.joueur.pseudo.toLowerCase();
    BG.majJoueur({ ...BG.joueur, pseudo: data, pseudo_change_le: casse ? BG.joueur.pseudo_change_le : new Date().toISOString() });
    $("#nouveau-pseudo").blur();
    afficherIdentite();
    aidePseudo("Pseudo changé.", "ok");
  });

  // ------------------------------------------------------------ Démarrage

  let statsPour = null;
  function demarrer() {
    afficherIdentite();
    if (BG.joueur && statsPour !== BG.joueur.id) { statsPour = BG.joueur.id; chargerStats(); }
  }
  document.addEventListener("bg:joueur", demarrer);
  afficherIdentite();
  BG.pret.then(demarrer);
})();
