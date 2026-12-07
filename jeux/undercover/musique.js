(() => {
  const piste = document.querySelector("#piste-uc");
  const bouton = document.querySelector("#musique");
  const curseur = document.querySelector("#volume-musique");
  const cle = "bg_undercover_musique";
  let activee = true;
  let volume = 24;
  let demarree = false;
  let contexte, gain;

  try {
    const reglage = JSON.parse(localStorage.getItem(cle) || "{}");
    activee = reglage.activee !== false;
    if (Number.isFinite(reglage.volume)) volume = Math.max(0, Math.min(100, reglage.volume));
  } catch {}
  curseur.value = String(volume);

  function memoriser() {
    try { localStorage.setItem(cle, JSON.stringify({ activee, volume })); } catch {}
  }
  function appliquerVolume() {
    if (gain) gain.gain.setTargetAtTime(volume / 100, contexte.currentTime, .025);
    else piste.volume = volume / 100;
    curseur.setAttribute("aria-valuetext", volume + " %");
  }
  function afficher() {
    const joue = !piste.paused && activee;
    bouton.setAttribute("aria-pressed", String(joue));
    bouton.title = joue ? "Couper la musique" : "Lancer la musique";
  }
  function jouer() {
    if (!activee || document.hidden) return;
    if (!contexte) {
      // Le gain donne aussi un vrai réglage de volume sur les téléphones.
      const Audio = window.AudioContext || window.webkitAudioContext;
      if (Audio) {
        try {
          contexte = new Audio();
          const source = contexte.createMediaElementSource(piste);
          gain = contexte.createGain();
          gain.gain.value = volume / 100;
          source.connect(gain).connect(contexte.destination);
          piste.volume = 1;
        } catch { gain = null; appliquerVolume(); }
      }
    }
    if (contexte && contexte.state !== "running") contexte.resume().catch(() => {});
    piste.play().then(() => { demarree = true; }).catch(afficher);
  }
  function gesteDeJeu(e) {
    if (!e.isTrusted || !e.target.closest(".vue") || !activee || !piste.paused) return;
    jouer();
  }
  document.addEventListener("click", gesteDeJeu);
  document.addEventListener("keydown", (e) => {
    if (e.key === "Enter" || e.key === " ") gesteDeJeu(e);
  });
  bouton.addEventListener("click", () => {
    activee = piste.paused;
    memoriser();
    if (activee) jouer();
    else piste.pause();
    afficher();
  });
  curseur.addEventListener("input", () => {
    volume = Number(curseur.value);
    appliquerVolume();
    memoriser();
  });
  piste.addEventListener("play", afficher);
  piste.addEventListener("pause", afficher);
  piste.addEventListener("error", () => { afficher(); bouton.title = "Réessayer la musique"; });
  document.addEventListener("visibilitychange", () => {
    if (document.hidden) piste.pause();
    else if (demarree) jouer();
  });
  window.addEventListener("pagehide", () => piste.pause());
  window.addEventListener("pageshow", () => { if (demarree) jouer(); });
  appliquerVolume();
  afficher();
})();
