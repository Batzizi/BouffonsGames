// Joueurs test : dans le salon d'un jeu, le bouton « + Joueur test » ajoute un faux joueur, contrôlé par toi,
// dans une petite fenêtre en bas à droite. Chaque joueur test est un vrai compte à part (T1_…, T2_…),
// qui ne compte ni dans le classement ni dans les profils. Pratique pour tester un jeu quand on est seul.
(function () {
  if (window.BG_TESTEUR || window.parent !== window) return;
  const jeu = (location.pathname.match(/\/jeux\/([^/]+)/) || [])[1];
  if (!jeu) return;
  const MAX = 7;

  const style = document.createElement("style");
  style.textContent = `
  .bg-test-bouton { display: inline-flex; align-items: center; gap: 8px; margin: 14px auto 0; padding: 10px 16px; border: 1.5px dashed rgba(10,10,10,.28);
    border-radius: 999px; background: rgba(255,255,255,.6); color: #1d1d1f; font: 600 14px/1 var(--police, system-ui); cursor: pointer; transition: background .2s, border-color .2s; }
  .bg-test-bouton:hover { background: #fff; border-color: rgba(10,10,10,.5); }
  .bg-test-bouton small { font-weight: 500; color: #6e6e73; }
  .bg-test-panneau { position: fixed; right: 16px; bottom: 16px; z-index: 900; width: min(400px, calc(100vw - 32px)); height: min(720px, calc(100vh - 32px));
    display: flex; flex-direction: column; border-radius: 22px; overflow: hidden; background: #f5f5f7;
    box-shadow: 0 0 0 1px rgba(0,0,0,.08), 0 30px 70px -20px rgba(0,0,0,.45); transition: width .25s, height .25s; }
  .bg-test-panneau.grand { width: min(760px, calc(100vw - 32px)); height: calc(100vh - 32px); }
  .bg-test-panneau.reduit { height: 50px; }
  .bg-test-tete { display: flex; align-items: center; gap: 6px; padding: 8px 8px 8px 12px; background: #1d1d1f; color: #fff; flex: none; }
  .bg-test-tete > b { font: 700 12px/1 var(--police, system-ui); letter-spacing: .06em; text-transform: uppercase; color: #f5c542; margin-right: 4px; white-space: nowrap; }
  .bg-test-onglets { display: flex; gap: 4px; flex: 1; min-width: 0; overflow-x: auto; scrollbar-width: none; }
  .bg-test-onglets button, .bg-test-outil { border: 0; border-radius: 999px; padding: 7px 11px; background: rgba(255,255,255,.1); color: #fff;
    font: 600 12.5px/1 var(--police, system-ui); cursor: pointer; white-space: nowrap; flex: none; }
  .bg-test-onglets button.actif { background: #fff; color: #1d1d1f; }
  .bg-test-outil { padding: 7px 9px; background: transparent; color: rgba(255,255,255,.75); }
  .bg-test-outil:hover { color: #fff; background: rgba(255,255,255,.12); }
  .bg-test-corps { position: relative; flex: 1; background: #fff; }
  .bg-test-corps iframe { position: absolute; inset: 0; width: 100%; height: 100%; border: 0; display: none; }
  .bg-test-corps iframe.actif { display: block; }
  @media (max-width: 700px) { .bg-test-panneau, .bg-test-panneau.grand { right: 8px; bottom: 8px; width: calc(100vw - 16px); height: 70vh; } }`;
  document.head.appendChild(style);

  const testeurs = new Map();   // numéro -> iframe
  let panneau = null, actif = null, codeSuivi = null;

  const codeDuSalon = () => {
    const vue = document.getElementById("vue-salon");
    const visible = vue && vue.offsetParent !== null && getComputedStyle(vue).display !== "none";
    const brut = (document.getElementById("salon-code")?.textContent || new URLSearchParams(location.search).get("code") || "").trim().toUpperCase();
    return { visible, code: /^[A-Z0-9]{3,8}$/.test(brut) ? brut : null };
  };
  const adresse = (code) => `${location.pathname}?code=${encodeURIComponent(code)}`;

  // ---------- Bouton dans le salon, sous « Inviter tes amis »
  const bouton = document.createElement("button");
  bouton.type = "button";
  bouton.className = "bg-test-bouton";
  bouton.innerHTML = `🧪 + Joueur test <small>pour tester seul</small>`;
  bouton.addEventListener("click", () => { const { code } = codeDuSalon(); if (code) ajouter(code); });

  function placerBouton() {
    const { visible, code } = codeDuSalon();
    const ancre = document.getElementById("inviter-amis");
    if (visible && code && ancre) {
      if (bouton.previousElementSibling !== ancre) ancre.after(bouton);
      bouton.disabled = testeurs.size >= MAX;
      bouton.style.display = "";
    } else bouton.style.display = "none";
    // Nouveau salon (rejouer, autre code) : les joueurs test suivent.
    if (code && codeSuivi && code !== codeSuivi && testeurs.size) testeurs.forEach((f) => { f.src = adresse(code); });
    if (code) codeSuivi = code;
  }
  setInterval(placerBouton, 1000);
  placerBouton();

  // ---------- Fenêtre des joueurs test
  function creerPanneau() {
    panneau = document.createElement("div");
    panneau.className = "bg-test-panneau";
    panneau.innerHTML = `<div class="bg-test-tete"><b>🧪 Test</b><div class="bg-test-onglets"></div>
      <button type="button" class="bg-test-outil" data-a="ajouter" title="Ajouter un joueur test">＋</button>
      <button type="button" class="bg-test-outil" data-a="grand" title="Agrandir">⤢</button>
      <button type="button" class="bg-test-outil" data-a="reduire" title="Réduire">▁</button>
      <button type="button" class="bg-test-outil" data-a="fermer" title="Retirer ce joueur test">✕</button></div>
      <div class="bg-test-corps"></div>`;
    document.body.appendChild(panneau);
    panneau.querySelector(".bg-test-tete").addEventListener("click", (e) => {
      const b = e.target.closest("button"); if (!b) return;
      if (b.dataset.n) return montrer(Number(b.dataset.n));
      const a = b.dataset.a;
      if (a === "ajouter") { const { code } = codeDuSalon(); if (code || codeSuivi) ajouter(code || codeSuivi); }
      if (a === "grand") { panneau.classList.toggle("grand"); panneau.classList.remove("reduit"); }
      if (a === "reduire") panneau.classList.toggle("reduit");
      if (a === "fermer" && actif) retirer(actif);
    });
  }

  function ajouter(code) {
    if (testeurs.size >= MAX) return;
    if (!panneau) creerPanneau();
    let n = 1; while (testeurs.has(n)) n++;
    const f = document.createElement("iframe");
    f.name = "bg-testeur-" + n;          // donne à la fenêtre son propre compte (voir js/config.js)
    f.title = "Joueur test " + n;
    f.src = adresse(code);
    f.allow = "autoplay; clipboard-write";
    panneau.querySelector(".bg-test-corps").appendChild(f);
    testeurs.set(n, f);
    codeSuivi = code;
    panneau.classList.remove("reduit");
    montrer(n);
  }

  function retirer(n) {
    const f = testeurs.get(n); if (!f) return;
    // On quitte proprement si le jeu le permet ; sinon le salon le retire après 20 s d'absence.
    try { f.contentWindow.dispatchEvent(new Event("pagehide")); } catch {}
    f.remove();
    testeurs.delete(n);
    if (!testeurs.size) { panneau.remove(); panneau = null; actif = null; return; }
    montrer([...testeurs.keys()][0]);
  }

  function montrer(n) {
    actif = n;
    testeurs.forEach((f, k) => f.classList.toggle("actif", k === n));
    panneau.querySelector(".bg-test-onglets").innerHTML = [...testeurs.keys()].sort((a, b) => a - b)
      .map((k) => `<button type="button" data-n="${k}" class="${k === n ? "actif" : ""}">Test ${k}</button>`).join("");
    placerBouton();
  }
})();
