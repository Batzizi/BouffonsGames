// Page Amis : recherche, demandes, liste d'amis. Toute la logique de données est dans js/amis.js.
(function () {
  const $ = (s) => document.querySelector(s);
  const echapper = (s) => String(s ?? "").replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]));
  const initiale = (p) => echapper((p || "?")[0].toUpperCase());
  let etat = { amis: [], recues: [], envoyees: [] };

  function vuIlYa(vu) {
    if (!vu) return "jamais vu";
    if (BG.amis.enLigne(vu)) return "en ligne";
    const min = Math.round((Date.now() - new Date(vu).getTime()) / 60000);
    if (min < 60) return `vu il y a ${min} min`;
    const h = Math.round(min / 60);
    if (h < 24) return `vu il y a ${h} h`;
    return `vu il y a ${Math.round(h / 24)} j`;
  }

  const ligne = (p, boutons, sousTitre = "") =>
    `<div class="ami-ligne" data-joueur="${p.id}"><span class="initiale${BG.classePhoto(p.avatar)}" style="${BG.stylePhoto(p.avatar)}">${initiale(p.pseudo)}</span>` +
    `<span class="ami-nom">${echapper(p.pseudo)}${p.enLigne ? '<i class="point-en-ligne" title="En ligne"></i>' : ""}` +
    (sousTitre ? `<small>${echapper(sousTitre)}</small>` : "") + `</span><span class="boutons">${boutons}</span></div>`;

  // Clic sur un ami : son profil.
  document.getElementById("amis").addEventListener("click", (e) => {
    const l = e.target.closest(".ami-ligne[data-joueur]");
    if (!l || e.target.closest("a, button")) return;
    location.href = "../profil/?id=" + encodeURIComponent(l.dataset.joueur);
  });

  async function charger() {
    afficher(await BG.amis.lister());
    try { localStorage.setItem("bg_page_amis", JSON.stringify({ moi: BG.joueur?.id, ...etat })); } catch {}
    BG.amis.majBadge();
    if ($("#recherche").value.trim().length >= 2) rechercher();
  }

  function afficher(donnees) {
    etat = donnees;
    $("#nb-amis").textContent = etat.amis.length ? `· ${etat.amis.length}` : "";
    $("#nb-recues").textContent = etat.recues.length ? `· ${etat.recues.length}` : "";
    $("#amis").innerHTML = etat.amis.map((a) => ligne(a,
      `<button class="ami-bouton leger" data-retirer="${a.id}">Retirer</button>`, vuIlYa(a.vu_le))).join("")
      || `<p class="vide">Pas encore d'amis. Cherche un pseudo à gauche pour en ajouter.</p>`;
    $("#recues").innerHTML = etat.recues.map((a) => ligne(a,
      `<button class="ami-bouton" data-accepter="${a.id}">Accepter</button><button class="ami-bouton leger" data-retirer="${a.id}">Refuser</button>`)).join("")
      || `<p class="vide">Aucune demande en attente.</p>`;
    $("#envoyees").innerHTML = etat.envoyees.map((a) => ligne(a,
      `<button class="ami-bouton leger" data-retirer="${a.id}">Annuler</button>`, "en attente")).join("")
      || `<p class="vide">Aucune demande envoyée.</p>`;
  }
  // Dernière liste connue sur cet ordinateur : affichée tout de suite, rafraîchie dès que le serveur répond.
  try {
    const c = JSON.parse(localStorage.getItem("bg_page_amis") || "null");
    if (c && c.moi && c.moi === BG.joueur?.id) afficher({ amis: c.amis || [], recues: c.recues || [], envoyees: c.envoyees || [] });
  } catch {}
  if (BG.joueur) setTimeout(charger, 0);

  // Recherche de joueurs par pseudo
  let attente = null, numero = 0;
  async function rechercher() {
    const n = ++numero;
    const resultats = await BG.amis.chercher($("#recherche").value);
    if (n !== numero) return;
    const statut = (id) => etat.amis.some((a) => a.id === id) ? "ami"
      : etat.envoyees.some((a) => a.id === id) ? "envoyee" : etat.recues.some((a) => a.id === id) ? "recue" : null;
    $("#resultats").innerHTML = resultats.map((p) => {
      const s = statut(p.id);
      const bouton = s === "ami" ? `<button class="ami-bouton fait" disabled>Ami ✓</button>`
        : s === "envoyee" ? `<button class="ami-bouton fait" disabled>Demande envoyée</button>`
        : s === "recue" ? `<button class="ami-bouton" data-accepter="${p.id}">Accepter</button>`
        : `<button class="ami-bouton" data-ajouter="${p.id}">Ajouter</button>`;
      return ligne(p, bouton);
    }).join("") || ($("#recherche").value.trim().length >= 2 ? `<p class="vide">Aucun joueur avec ce pseudo.</p>` : "");
  }
  $("#recherche").addEventListener("input", () => { clearTimeout(attente); attente = setTimeout(rechercher, 200); });

  // Un seul écouteur pour tous les boutons de la page
  document.addEventListener("click", async (e) => {
    const b = e.target.closest("[data-ajouter], [data-accepter], [data-retirer]");
    if (!b) return;
    b.disabled = true;
    $("#erreur-recherche").textContent = "";
    try {
      if (b.dataset.ajouter) await BG.amis.demander(b.dataset.ajouter);
      if (b.dataset.accepter) await BG.amis.accepter(b.dataset.accepter);
      if (b.dataset.retirer) await BG.amis.retirer(b.dataset.retirer);
    } catch (err) { $("#erreur-recherche").textContent = err.message; }
    await charger();
  });

  // Mise à jour en direct quand quelqu'un accepte / envoie une demande
  document.addEventListener("bg:amis", () => { clearTimeout(window.__majAmis); window.__majAmis = setTimeout(charger, 300); });
  document.addEventListener("bg:amis-pret", charger);
  setInterval(() => { if (BG.joueur) charger(); }, 30000);
})();
