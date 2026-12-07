// Ardoise de dessin réutilisable : crayon, gomme, pot de peinture, couleurs, tailles, annuler, tout effacer.
// BG.ardoise(conteneur, { largeur, hauteur }) → { exporter(), vider(), estVide(), bloquer(oui) }
(function () {
  const COULEURS = ["#111111", "#FFFFFF", "#8A8A8E", "#E5484D", "#FF8A3D", "#FFC83D", "#3DBE6E", "#12A594", "#2E6BFF", "#8E4EC6", "#FF6FB5", "#8B5A2B"];
  const TAILLES = [4, 10, 22, 44];
  const ICONES = {
    crayon: '<svg viewBox="0 0 24 24"><path d="M4 20l1.2-4.6L15.8 4.8a2 2 0 0 1 2.8 0l.6.6a2 2 0 0 1 0 2.8L8.6 18.8z"/><path d="M13.5 7l3.5 3.5"/></svg>',
    gomme: '<svg viewBox="0 0 24 24"><path d="M8.5 19.5h11"/><path d="M4.6 14.6l8.8-8.8a2 2 0 0 1 2.8 0l3 3a2 2 0 0 1 0 2.8L12 19H8.9z"/></svg>',
    pot: '<svg viewBox="0 0 24 24"><path d="M11 3.5l8 8-7 7a2 2 0 0 1-2.8 0L4 13.3a2 2 0 0 1 0-2.8z"/><path d="M4.5 12h14"/><path d="M20 15.5s1.8 2.2 1.8 3.4a1.8 1.8 0 0 1-3.6 0c0-1.2 1.8-3.4 1.8-3.4z"/></svg>',
    annuler: '<svg viewBox="0 0 24 24"><path d="M9 14L4 9l5-5"/><path d="M4 9h10.5a5.5 5.5 0 0 1 0 11H11"/></svg>',
    effacer: '<svg viewBox="0 0 24 24"><path d="M4 7h16"/><path d="M10 11v6M14 11v6"/><path d="M5.5 7l1 12a2 2 0 0 0 2 2h7a2 2 0 0 0 2-2l1-12"/><path d="M9 7V4.5h6V7"/></svg>',
  };

  const style = document.createElement("style");
  style.textContent = `
  .ardoise { display: flex; flex-direction: column; gap: 10px; }
  .ardoise canvas { width: 100%; aspect-ratio: 4 / 3; background: #fff; border-radius: 18px; touch-action: none; cursor: crosshair;
    box-shadow: inset 0 0 0 1.5px var(--gris-trait, #E8E8ED); }
  .ardoise.bloquee canvas { cursor: default; opacity: .75; }
  .ar-outils { display: flex; flex-wrap: wrap; gap: 8px; align-items: center; justify-content: space-between; background: #fff; border-radius: 16px; padding: 8px; }
  .ar-groupe { display: flex; gap: 4px; flex-wrap: wrap; align-items: center; }
  .ar-couleur { width: 26px; height: 26px; border-radius: 50%; border: 0; cursor: pointer; box-shadow: inset 0 0 0 1.5px rgba(0,0,0,.12); }
  .ar-couleur.actif { box-shadow: 0 0 0 2px #fff, 0 0 0 4px var(--noir, #0A0A0A); }
  .ar-taille, .ar-outil { width: 34px; height: 34px; border-radius: 10px; border: 0; background: #F3F3F6; cursor: pointer; display: grid; place-items: center; }
  .ar-taille i { display: block; border-radius: 50%; background: var(--noir, #0A0A0A); }
  .ar-taille.actif, .ar-outil.actif { background: var(--noir, #0A0A0A); }
  .ar-taille.actif i { background: #fff; }
  .ar-outil svg { width: 18px; height: 18px; fill: none; stroke: var(--noir, #0A0A0A); stroke-width: 1.8; stroke-linecap: round; stroke-linejoin: round; }
  .ar-outil.actif svg { stroke: #fff; }`;
  document.head.appendChild(style);

  BG.ardoise = function (conteneur, { largeur = 800, hauteur = 600 } = {}) {
    conteneur.classList.add("ardoise");
    conteneur.innerHTML = `<canvas width="${largeur}" height="${hauteur}"></canvas>
      <div class="ar-outils">
        <div class="ar-groupe ar-couleurs">${COULEURS.map((c, i) => `<button type="button" class="ar-couleur${i === 0 ? " actif" : ""}" data-c="${c}" style="background:${c}" aria-label="Couleur"></button>`).join("")}</div>
        <div class="ar-groupe">${TAILLES.map((t, i) => `<button type="button" class="ar-taille${i === 1 ? " actif" : ""}" data-t="${t}" aria-label="Taille"><i style="width:${[4, 8, 13, 20][i]}px;height:${[4, 8, 13, 20][i]}px"></i></button>`).join("")}</div>
        <div class="ar-groupe">${["crayon", "gomme", "pot"].map((o, i) => `<button type="button" class="ar-outil${i === 0 ? " actif" : ""}" data-o="${o}" title="${o}">${ICONES[o]}</button>`).join("")}
          <button type="button" class="ar-outil" data-action="annuler" title="Annuler">${ICONES.annuler}</button>
          <button type="button" class="ar-outil" data-action="effacer" title="Tout effacer">${ICONES.effacer}</button></div>
      </div>`;
    const toile = conteneur.querySelector("canvas");
    const ctx = toile.getContext("2d", { willReadFrequently: true });
    let couleur = COULEURS[0], taille = TAILLES[1], outil = "crayon", bloquee = false;
    let ops = [], trait = null;

    function fond() { ctx.fillStyle = "#fff"; ctx.fillRect(0, 0, largeur, hauteur); }
    function ligne(op, depuis = 0) {
      ctx.strokeStyle = op.c; ctx.lineWidth = op.w; ctx.lineCap = "round"; ctx.lineJoin = "round";
      const p = op.p;
      if (p.length === 2) { ctx.beginPath(); ctx.arc(p[0], p[1], op.w / 2, 0, Math.PI * 2); ctx.fillStyle = op.c; ctx.fill(); return; }
      ctx.beginPath();
      ctx.moveTo(p[Math.max(0, depuis - 2)], p[Math.max(1, depuis - 1)]);
      for (let i = Math.max(2, depuis); i < p.length; i += 2) ctx.lineTo(p[i], p[i + 1]);
      ctx.stroke();
    }
    function remplir(x0, y0, hex) {
      const img = ctx.getImageData(0, 0, largeur, hauteur), d = img.data;
      const r = parseInt(hex.slice(1, 3), 16), g = parseInt(hex.slice(3, 5), 16), b = parseInt(hex.slice(5, 7), 16);
      const i0 = (y0 * largeur + x0) * 4, cible = [d[i0], d[i0 + 1], d[i0 + 2]];
      if (Math.abs(cible[0] - r) + Math.abs(cible[1] - g) + Math.abs(cible[2] - b) < 10) return;
      const proche = (i) => Math.abs(d[i] - cible[0]) + Math.abs(d[i + 1] - cible[1]) + Math.abs(d[i + 2] - cible[2]) < 60;
      const pile = [[x0, y0]], vu = new Uint8Array(largeur * hauteur);
      while (pile.length) {
        const [x, y] = pile.pop();
        if (x < 0 || y < 0 || x >= largeur || y >= hauteur) continue;
        const k = y * largeur + x; if (vu[k]) continue; vu[k] = 1;
        const i = k * 4; if (!proche(i)) continue;
        d[i] = r; d[i + 1] = g; d[i + 2] = b; d[i + 3] = 255;
        pile.push([x + 1, y], [x - 1, y], [x, y + 1], [x, y - 1]);
      }
      ctx.putImageData(img, 0, 0);
    }
    function redessiner() { fond(); for (const op of ops) op.t === "l" ? ligne(op) : remplir(op.x, op.y, op.c); }
    fond();

    const pos = (e) => { const r = toile.getBoundingClientRect(); return [Math.round((e.clientX - r.left) * largeur / r.width), Math.round((e.clientY - r.top) * hauteur / r.height)]; };
    toile.addEventListener("pointerdown", (e) => {
      if (bloquee) return;
      e.preventDefault();
      const [x, y] = pos(e);
      if (outil === "pot") { const op = { t: "f", x, y, c: couleur }; ops.push(op); remplir(x, y, couleur); return; }
      toile.setPointerCapture(e.pointerId);
      trait = { t: "l", c: outil === "gomme" ? "#FFFFFF" : couleur, w: outil === "gomme" ? taille * 1.8 : taille, p: [x, y] };
      ops.push(trait); ligne(trait);
    });
    toile.addEventListener("pointermove", (e) => {
      if (!trait) return;
      const [x, y] = pos(e), p = trait.p;
      if (Math.abs(x - p[p.length - 2]) + Math.abs(y - p[p.length - 1]) < 2) return;
      p.push(x, y); ligne(trait, p.length - 2);
    });
    const finir = () => { trait = null; };
    toile.addEventListener("pointerup", finir); toile.addEventListener("pointercancel", finir);

    conteneur.querySelector(".ar-outils").addEventListener("click", (e) => {
      const b = e.target.closest("button"); if (!b || bloquee) return;
      if (b.dataset.c) { couleur = b.dataset.c; if (outil === "gomme") choisir("crayon"); conteneur.querySelectorAll(".ar-couleur").forEach((x) => x.classList.toggle("actif", x === b)); }
      if (b.dataset.t) { taille = Number(b.dataset.t); conteneur.querySelectorAll(".ar-taille").forEach((x) => x.classList.toggle("actif", x === b)); }
      if (b.dataset.o) choisir(b.dataset.o);
      if (b.dataset.action === "annuler") { ops.pop(); redessiner(); }
      if (b.dataset.action === "effacer") { ops = []; redessiner(); }
    });
    function choisir(o) { outil = o; conteneur.querySelectorAll("[data-o]").forEach((x) => x.classList.toggle("actif", x.dataset.o === o)); }
    document.addEventListener("keydown", (e) => {
      if (!conteneur.isConnected || bloquee || !conteneur.offsetParent) return;
      if ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === "z") { e.preventDefault(); ops.pop(); redessiner(); }
    });

    return {
      exporter(qualite = 0.72) {
        const url = toile.toDataURL("image/webp", qualite);
        return url.startsWith("data:image/webp") ? url : toile.toDataURL("image/jpeg", 0.75);
      },
      vider() { ops = []; trait = null; redessiner(); },
      estVide: () => ops.length === 0,
      bloquer(oui) { bloquee = !!oui; conteneur.classList.toggle("bloquee", bloquee); },
    };
  };
})();
