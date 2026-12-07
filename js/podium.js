// Classement de fin de partie, le même pour tous les jeux : un podium (or, argent, bronze) pour les 3 premiers,
// puis les autres en dessous. Utilisation :
//   BG.classementFin(zone, [{ id, nom, score, detail, moi, statut }], { unite: "pt", sansScore: false })
// - unite : mot affiché après le score (« pt » devient « pts » au pluriel)
// - sansScore : jeux à élimination (pas de points) ; on affiche alors « statut » (ex. « Vainqueur »)
// Les ex æquo ont le même rang et la même marche du podium.
(function () {
  window.BG = window.BG || {};
  if (BG.classementFin) return;

  const COULEURS = ["#FF6A2B", "#E5484D", "#8E4EC6", "#2E6BFF", "#12A594", "#D9822B", "#0A0A0A"];
  const echapper = (s) => String(s ?? "").replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]));
  const couleur = (p) => { let h = 0; for (const c of String(p)) h = (h * 31 + c.codePointAt(0)) >>> 0; return COULEURS[h % COULEURS.length]; };
  const couronne = '<svg class="cf-couronne" viewBox="0 0 24 18" aria-hidden="true"><path d="M2 16h20l1-11-6 4.5L12 1 7 9.5 1 5z" fill="url(#cf-or)"/><defs><linearGradient id="cf-or" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#FFF1B8"/><stop offset=".5" stop-color="#F5C542"/><stop offset="1" stop-color="#C98A12"/></linearGradient></defs></svg>';

  const style = document.createElement("style");
  style.textContent = `
  .cf { width: 100%; margin: 6px 0 22px; padding: 26px 18px 18px; border-radius: 28px; color: #fff; text-align: left;
    background: radial-gradient(120% 90% at 50% 0%, #3A2A12 0%, #1B1626 45%, #120F1A 100%);
    box-shadow: 0 0 0 1px rgba(245,197,66,.28), 0 28px 60px -28px rgba(0,0,0,.65); }
  .cf-podium { display: flex; justify-content: center; align-items: flex-end; gap: 10px; }
  .cf-marche { flex: 1; max-width: 170px; min-width: 0; display: flex; flex-direction: column; align-items: center; gap: 7px; }
  .cf-avatar { position: relative; width: 58px; height: 58px; border-radius: 50%; display: grid; place-items: center; background: var(--c);
    font-family: var(--police-titre); font-size: 24px; font-weight: 800; color: #fff; box-shadow: 0 0 0 3px var(--metal-bord), 0 10px 22px -8px rgba(0,0,0,.7); }
  .cf-marche.r1 .cf-avatar { width: 74px; height: 74px; font-size: 30px; }
  .cf-couronne { position: absolute; top: -22px; left: 50%; width: 34px; height: 26px; transform: translateX(-50%) rotate(-8deg);
    filter: drop-shadow(0 3px 4px rgba(0,0,0,.5)); }
  .cf-nom { max-width: 100%; font-weight: 700; font-size: 15px; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; text-align: center; }
  .cf-nom em, .cf-ligne em { font-style: normal; font-size: 9.5px; font-weight: 800; letter-spacing: .06em; text-transform: uppercase;
    padding: 2px 6px; border-radius: 999px; background: #F5C542; color: #2A1E05; margin-left: 5px; vertical-align: 2px; }
  .cf-detail { font-size: 11.5px; color: rgba(255,255,255,.55); text-align: center; margin-top: -4px; max-width: 100%; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
  .cf-score { font-family: var(--police-titre); font-size: 22px; font-weight: 800; letter-spacing: -0.02em; color: var(--metal-texte); line-height: 1; }
  .cf-score small { font-size: 12px; font-weight: 600; color: rgba(255,255,255,.55); margin-left: 2px; }
  .cf-socle { width: 100%; display: grid; place-items: center; border-radius: 16px 16px 8px 8px; background: var(--metal);
    box-shadow: inset 0 2px 0 rgba(255,255,255,.55), inset 0 -6px 0 rgba(0,0,0,.18); }
  .cf-socle span { font-family: var(--police-titre); font-size: 34px; font-weight: 800; color: rgba(40,25,0,.75); text-shadow: 0 1px 0 rgba(255,255,255,.5); }
  .cf-marche.r1 { --metal: linear-gradient(135deg, #FFF1B8 0%, #F5C542 38%, #D99A1E 70%, #FFE27A 100%); --metal-bord: #F5C542; --metal-texte: #FFD95A; }
  .cf-marche.r2 { --metal: linear-gradient(135deg, #FFFFFF 0%, #D6DAE0 40%, #8D939B 72%, #EEF0F3 100%); --metal-bord: #D6DAE0; --metal-texte: #E8EBF0; }
  .cf-marche.r3 { --metal: linear-gradient(135deg, #FFD7B0 0%, #D9894A 40%, #9A5524 72%, #F0B07A 100%); --metal-bord: #D9894A; --metal-texte: #F0B07A; }
  .cf-marche.r1 .cf-socle { height: 104px; } .cf-marche.r2 .cf-socle { height: 76px; } .cf-marche.r3 .cf-socle { height: 56px; }
  .cf-marche.moi .cf-nom { color: #FFD95A; }
  .cf-liste { display: flex; flex-direction: column; gap: 6px; margin-top: 16px; }
  .cf-ligne { display: flex; align-items: center; gap: 12px; padding: 9px 14px; border-radius: 16px; background: rgba(255,255,255,.06); }
  .cf-ligne.moi { background: rgba(245,197,66,.14); box-shadow: inset 0 0 0 1.5px rgba(245,197,66,.6); }
  .cf-ligne .cf-rang { width: 22px; text-align: center; font-family: var(--police-titre); font-size: 16px; font-weight: 800; color: rgba(255,255,255,.5); }
  .cf-ligne .cf-pastille { width: 32px; height: 32px; border-radius: 50%; display: grid; place-items: center; background: var(--c); font-weight: 800; font-size: 13px; flex: none; }
  .cf-ligne .cf-qui { flex: 1; min-width: 0; }
  .cf-ligne .cf-qui b { display: block; font-size: 14.5px; font-weight: 650; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
  .cf-ligne .cf-qui small { display: block; font-size: 11.5px; color: rgba(255,255,255,.5); white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
  .cf-ligne .cf-pts { font-family: var(--police-titre); font-size: 17px; font-weight: 800; }
  .cf-ligne .cf-pts small { font-size: 11px; font-weight: 600; color: rgba(255,255,255,.5); margin-left: 2px; }
  .cf-solo { display: flex; flex-direction: column; align-items: center; gap: 8px; padding: 6px 0 4px; }
  .cf-solo .cf-score { font-size: 44px; color: #FFD95A; }
  @media (max-width: 520px) {
    .cf { padding: 22px 10px 12px; }
    .cf-avatar { width: 48px; height: 48px; font-size: 20px; } .cf-marche.r1 .cf-avatar { width: 60px; height: 60px; font-size: 25px; }
    .cf-score { font-size: 18px; } .cf-nom { font-size: 13.5px; }
  }`;
  document.head.appendChild(style);

  BG.classementFin = function (zone, lignes, o = {}) {
    if (!zone) return;
    zone.style.width = "100%";   // le panneau de fin centre ses enfants : le classement prend toute la largeur
    const unite = (n) => !o.unite ? "" : o.unite === "pt" ? (n > 1 ? "pts" : "pt") : o.unite;
    const val = (l) => (o.sansScore ? (l.rang ?? 99) * -1 : Number(l.score) || 0);
    const tries = [...lignes].sort((a, b) => val(b) - val(a) || String(a.nom).localeCompare(String(b.nom)));
    const rang = (l) => 1 + tries.filter((x) => val(x) > val(l)).length;
    const score = (l) => o.sansScore ? echapper(l.statut || "") : `${Number(l.score) || 0}<small>${unite(Number(l.score) || 0)}</small>`;
    const initiale = (n) => echapper(String(n || "?")[0].toUpperCase());
    const toi = (l) => (l.moi ? "<em>toi</em>" : "");
    const dj = (l) => (l.id && /^[0-9a-f-]{36}$/i.test(String(l.id)) ? ` data-joueur="${l.id}"` : "");

    if (tries.length === 1) {
      const l = tries[0];
      zone.innerHTML = `<div class="cf"><div class="cf-solo cf-marche r1"${dj(l)}>` +
        `<div class="cf-avatar" style="--c:${couleur(l.nom)}">${initiale(l.nom)}${couronne}</div>` +
        `<div class="cf-nom">${echapper(l.nom)}</div><div class="cf-score">${score(l)}</div></div></div>`;
      return;
    }
    const podium = tries.slice(0, 3);
    const ordre = [podium[1], podium[0], podium[2]].filter(Boolean);
    const marches = ordre.map((l) => {
      const r = Math.min(3, rang(l));
      return `<div class="cf-marche r${r}${l.moi ? " moi" : ""}"${dj(l)}>` +
        `<div class="cf-avatar" style="--c:${couleur(l.nom)}">${initiale(l.nom)}${r === 1 ? couronne : ""}</div>` +
        `<div class="cf-nom">${echapper(l.nom)}${toi(l)}</div>` + (l.detail ? `<div class="cf-detail">${echapper(l.detail)}</div>` : "") +
        `<div class="cf-score">${score(l)}</div><div class="cf-socle"><span>${rang(l)}</span></div></div>`;
    }).join("");
    const reste = tries.slice(3).map((l) =>
      `<div class="cf-ligne${l.moi ? " moi" : ""}"${dj(l)}><span class="cf-rang">${rang(l)}</span>` +
      `<span class="cf-pastille" style="--c:${couleur(l.nom)}">${initiale(l.nom)}</span>` +
      `<span class="cf-qui"><b>${echapper(l.nom)}${toi(l)}</b>${l.detail ? `<small>${echapper(l.detail)}</small>` : ""}</span>` +
      `<span class="cf-pts">${score(l)}</span></div>`).join("");
    zone.innerHTML = `<div class="cf"><div class="cf-podium">${marches}</div>${reste ? `<div class="cf-liste">${reste}</div>` : ""}</div>`;
  };
})();
