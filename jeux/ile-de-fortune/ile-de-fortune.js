(() => {
  const $ = (id) => document.getElementById(id);
  const el = (tag, contenu, classe) => {
    const n = document.createElement(tag);
    if (contenu != null) n.textContent = contenu;
    if (classe) n.className = classe;
    return n;
  };
  const argent = (n) => (n ?? 0).toLocaleString("fr-FR") + " M";
  const noms = { voiture:"Voiture", metro:"Tramway", kebab:"Kebab", trottinette:"Trottinette", basket:"Basket", chaussure:"Chaussure" };
  const couleurs = { Marron:"#8b553b", "Bleu clair":"#83c8e8", Rose:"#da72a7", Orange:"#ed773e",
    Rouge:"#d94246", Jaune:"#dfba47", Vert:"#449162", "Bleu foncé":"#4268aa" };
  const joueursCouleurs = ["#E5484D","#2E6BFF","#E0A800","#12A594","#8E4EC6","#FF6A2B"];
  const icones = { depart:"🏁", visite:"🚓", planque:"💰", prison:"👮", chance:"?", communaute:"📦", taxe:"💸", gare:"🚆", compagnie:"⚡" };
  const actionsPhase = { ordre:"tire l’ordre…", avant:"lance les dés…", achat:"choisit une propriété…",
    deplacement:"avance…", revelation:"pioche une carte…", dette:"règle une dette…", offre:"négocie un échange…", enchere:"participe à une enchère…", gestion:"gère ses propriétés…" };
  const rotations = ["rotateY(0deg)","rotateY(90deg)","rotateX(-90deg)","rotateX(90deg)","rotateY(-90deg)","rotateY(180deg)"];
  const finales = [[0,0],[0,-90],[90,0],[-90,0],[0,90],[0,180]];
  const casesDom = [];
  let catalogue;
  let etat;
  let canal;
  let enCours;
  let lectureEnCours = false;
  let dernierRendu;
  let cleAmis;
  let cleDes;
  let cleCosmetiques;
  let mouvement;
  let panneauCarte;
  const soldes = new Map();
  const mouvementReduit = matchMedia("(prefers-reduced-motion: reduce)");
  let signal;
  let cleAnnonce;
  let dialogue;
  let decalage = 0;
  let audio;
  let volume = .35;
  let muet = false;
  try {
    volume = Number(localStorage.getItem("fortune-volume") ?? ".35");
    muet = localStorage.getItem("fortune-muet") === "1";
  } catch {}
  if (!Number.isFinite(volume) || volume < 0 || volume > 1) volume = .35;

  function texte(id, valeur) {
    if ($(id).textContent !== valeur) $(id).textContent = valeur;
  }
  function bouton(titre, action, options = {}, desactive = false, secondaire = false) {
    const b = el("button", titre, "bouton " + (secondaire ? "leger" : "plein"));
    b.type = "button";
    b.disabled = desactive;
    b.addEventListener("click", () => typeof action === "string" ? appeler(action, options) : action());
    return b;
  }
  function nom(id) { return etat.membres[id]?.pseudo ?? "Un joueur"; }
  function pion(id) {
    const n = el("span", null, "fortune-pion " + (noms[id] || id === "navigo" ? id : "voiture"));
    n.setAttribute("aria-hidden", "true");
    return n;
  }
  function codeUrl(code) {
    const url = new URL(location.href);
    if (code) url.searchParams.set("code", code);
    else url.searchParams.delete("code");
    if (url.href !== location.href) history.replaceState(null, "", url);
  }
  function ecouter(code) {
    if (canal) BG.sb.removeChannel(canal);
    canal = null;
    if (code) canal = BG.sb.channel("fortune:" + code).on("postgres_changes", {
      event:"UPDATE", schema:"public", table:"fortune_signaux", filter:"code=eq." + code,
    }, ({new:s}) => { if (etat?.code === code && s.revision > etat.revision) appeler("etat"); }).subscribe();
  }
  function afficherErreur(s) {
    texte("erreur", s);
    texte("erreur-dialogue", s);
  }
  async function appeler(action, options = {}, code = etat?.code, secondeTentative = false) {
    if (enCours && lectureEnCours && action !== "etat") await enCours;
    if (enCours || (code && etat && etat.code !== code)) return;
    if (!window.BG?.joueur) {
      if (action !== "etat") afficherErreur("Connecte-toi pour jouer.");
      return;
    }
    let finir;
    enCours = new Promise((resolve) => { finir = resolve; });
    lectureEnCours = action === "etat";
    let relancer = false;
    const precedent = etat;
    const debut = Date.now();
    try {
      if (!catalogue) {
        const { data, error } = await BG.sb.rpc("fortune_catalogue");
        if (error) throw error;
        catalogue = data;
        construirePlateau();
      }
      const {data, error} = await BG.sb.rpc("fortune_partie", {
        action, salon:code ?? null, options, version:etat?.revision ?? null,
      }).abortSignal(AbortSignal.timeout(8000));
      if (error) throw error;
      decalage = Date.parse(data.serveur) - (Date.now() + debut) / 2;
      if (action === "quitter" && !data.erreur) {
        etat = null;
        fermer();
        ecouter(null);
        codeUrl(null);
      } else {
        etat = data;
        if (precedent?.code !== etat.code) {
          dernierRendu = null;
          cleAmis = null;
          ecouter(etat.code);
        }
        codeUrl(etat.code);
        const cle = Object.keys(etat.membres).join(",");
        if (cle !== cleCosmetiques) {
          cleCosmetiques = cle;
          BG.perso?.charger(Object.keys(etat.membres)).then(() => {
            if (etat) dessinerDes(false, true);
            for (const carte of $("joueurs").querySelectorAll("[data-joueur]")) {
              const avatar = BG.perso?.infos(carte.dataset.joueur)?.avatar;
              if (avatar) BG.poserAvatar(carte.querySelector(".initiale"),nom(carte.dataset.joueur),avatar);
            }
          }).catch(() => {});
        }
      }
      relancer = Boolean(data.erreur && !secondeTentative && data.phase === "salon" &&
        ["pion", "reglages", "demarrer", "quitter"].includes(action));
      if ((action !== "etat" || data.erreur) && !relancer) afficherErreur(data.erreur ?? "");
      if (action !== "etat" && !data.erreur && ["offrir","contre-offre","accepter-offre","refuser-offre","acheter","refuser"].includes(action)) fermer();
      if (dernierRendu !== etat?.revision || precedent?.code !== etat?.code || precedent?.phase !== etat?.phase) {
        dessiner(precedent);
      }
    } catch (error) {
      afficherErreur(error.code === "PGRST202" ? "Le serveur du Monopoly reste à installer." :
        error.code === "P0001" ? error.message : "Connexion au jeu interrompue.");
    } finally {
      enCours = null;
      lectureEnCours = false;
      finir();
      if (relancer) appeler(action, options, code, true);
    }
  }

  function construirePlateau() {
    catalogue.cases.forEach((c) => {
      const i = c.id;
      const cote = i % 10 === 0 ? "coins" : i < 10 ? "bas" : i < 20 ? "gauche" : i < 30 ? "haut" : "droite";
      const n = el(c.hypotheque ? "button" : "div", null, "fortune-case " + cote + " type-" + c.type);
      const [ligne, col] = i <= 10 ? [11,11-i] : i <= 20 ? [21-i,1] : i <= 30 ? [1,i-19] : [i-29,11];
      n.style.gridArea = ligne + " / " + col;
      n.style.setProperty("--couleur", couleurs[c.groupe] ?? "#a6ac9d");
      if (c.hypotheque) {
        n.type = "button";
        n.addEventListener("click", () => fiche(i));
      }
      if (c.type === "prison") n.append(el("span", null, "fortune-prison"));
      else if (icones[c.type]) n.append(el("span", icones[c.type], "fortune-icone"));
      n.append(el("span", c.type === "depart" ? "Départ" : c.type === "visite" ? "Simple visite" : c.type === "prison" ? "Prison" : c.nom, "fortune-nom"));
      if (c.type === "depart") n.append(el("small", "+200 M en passant"));
      else if (c.prix) n.append(el("small", argent(c.prix)));
      const proprio = el("span", null, "fortune-proprio");
      const batiments = el("span", null, "fortune-batiments");
      const pions = el("span", null, "fortune-pions-case");
      n.append(proprio, batiments, pions);
      n.title = c.nom;
      $("plateau").append(n);
      casesDom.push({n, proprio, batiments, pions});
    });
  }

  function dessinerSalon() {
    const membres = Object.entries(etat.membres);
    const moi = etat.membres[etat.moi];
    const hote = etat.hote === etat.moi;
    texte("salon-code", etat.code);
    document.querySelectorAll("#duree .pastille").forEach((p) => {
      p.classList.toggle("actif", Number(p.dataset.duree) === Number(etat.duree));
      p.disabled = !hote;
    });
    // Joueurs : même présentation que dans les autres jeux (pastille + pseudo + hôte).
    $("salon-joueurs").replaceChildren(...membres.map(([id,m]) => {
      const puce = el("div", null, "puce-joueur");
      puce.dataset.joueur = id;
      const tete = el("span", null, "initiale fortune-tete");
      tete.append(pion(m.pion));
      puce.append(tete, document.createTextNode(m.pseudo));
      if (id === etat.hote) puce.append(el("span", "hôte", "hote"));
      if (id === etat.moi) puce.append(el("span", "toi", "moi"));
      return puce;
    }));
    $("pions").replaceChildren(...Object.entries(noms).map(([id,titre]) => {
      const pris = membres.some(([uid,m]) => uid !== etat.moi && m.pion === id);
      const b = bouton("", "pion", {pion:id}, pris, true);
      b.className = "fortune-choix-pion";
      b.title = titre + (pris ? " (déjà pris)" : "");
      b.setAttribute("aria-label", titre);
      b.append(pion(id));
      b.setAttribute("aria-pressed", String(moi.pion === id));
      return b;
    }));
    $("demarrer").hidden = !hote;
    $("demarrer").disabled = membres.length < 2;
    texte("salon-info", membres.length < 2 ? "2 joueurs minimum" : hote ? "" : "En attente de l’hôte…");
    const cle = etat.code + membres.map(([id]) => id).join(",");
    if (cle !== cleAmis && BG.amis) {
      cleAmis = cle;
      BG.amis.blocInviter($("inviter-amis"), etat.code, "ile-de-fortune",
        membres.map(([id,m]) => ({id, pseudo:m.pseudo}))).catch(() => { cleAmis = null; });
    }
  }

  function ordonner() {
    return etat.ordre ?? Object.keys(etat.joueurs);
  }
  function statutActif() {
    if (etat.phase === "dette") return etat.dette.joueur;
    if (etat.phase === "enchere") return etat.enchere.tour ?? etat.actif;
    return etat.actif;
  }
  function dessinerJoueurs(positionAnimee, precedent, garderSoldes = false) {
    const ids = ordonner();
    const emplacements = {
      2:["gauche","droite"],3:["haut","gauche","droite"],4:["haut","droite","gauche","bas"],
      5:["haut","haut","gauche","droite","bas"],6:["haut","haut","gauche","droite","bas","bas"],
    }[ids.length] ?? ["haut"];
    const groupes = Object.fromEntries(["haut","gauche","droite","bas"].map(k => [k,el("div",null,"fortune-groupe "+k)]));
    soldes.clear();
    for (const [i,id] of ids.entries()) {
      const j = etat.joueurs[id];
      const m = etat.membres[id];
      if (!m) continue;
      const actif = statutActif() === id;
      const carte = el("div", null, "fortune-joueur" + (actif ? " actif" : "") + (j.elimine ? " elimine" : "") + (id === etat.moi ? " moi" : ""));
      carte.dataset.joueur = id;
      carte.style.setProperty("--proprio", joueursCouleurs[i]);
      const jeton = el("span", null, "fortune-jeton");
      const avatar = el("span",m.pseudo[0],"initiale");
      BG.poserAvatar?.(avatar,m.pseudo,BG.perso?.infos(id)?.avatar);
      jeton.append(avatar);
      const nombre = Object.values(etat.biens).filter(b => b.proprio === id).length;
      const deconnecte = Date.now() + decalage - Date.parse(m.vu) > 45000;
      const qui = el("div", null, "fortune-qui");
      qui.append(el("strong", m.pseudo + (id === etat.moi ? " (toi)" : "")));
      const infos = [nombre + (nombre > 1 ? " titres" : " titre"), j.liberte?.length && "🗝 " + j.liberte.length,
        j.prison && "En prison", deconnecte && "Déconnecté", j.afk === 1 && "Inactif", j.elimine && "Éliminé"].filter(Boolean);
      qui.append(el("small", infos.join(" · ")));
      const montant = garderSoldes ? precedent?.joueurs[id]?.solde ?? j.solde : j.solde;
      const solde = el("span", j.elimine ? "—" : argent(montant), "fortune-solde");
      const pile = el("div", null, "fortune-pile");
      pile.setAttribute("aria-hidden", "true");
      actualiserPile(pile, j.elimine ? 0 : montant);
      soldes.set(id, {solde,pile});
      carte.append(jeton, qui, pile, solde);
      if (actif) carte.append(el("span",
        etat.signal === "construire" ? "construit…" : actionsPhase[etat.phase] ?? "joue…","fortune-bulle"));
      groupes[emplacements[i]].append(carte);
    }
    $("joueurs").replaceChildren(...Object.values(groupes));
    const ici = etat.phase === "enchere" ? etat.enchere?.case : etat.phase === "achat" ? etat.case : etat.joueurs[statutActif()]?.position;
    casesDom.forEach(({n, proprio, batiments, pions}, i) => {
      const bien = etat.biens[i];
      n.classList.toggle("ici", i === ici && !positionAnimee);
      n.classList.toggle("possede", !!bien);
      n.classList.toggle("nouveau-proprio", Boolean(bien && precedent && bien.proprio !== precedent.biens[i]?.proprio));
      if (bien) n.style.setProperty("--proprio", joueursCouleurs[ids.indexOf(bien.proprio)]);
      n.classList.toggle("hypotheque", !!bien?.hypotheque);
      n.classList.toggle("chantier", etat.chantier === i && ["construire","vendre"].includes(etat.signal));
      proprio.hidden = !bien;
      if (bien) {
        proprio.style.setProperty("--proprio", joueursCouleurs[ids.indexOf(bien.proprio)]);
        n.title = catalogue.cases[i].nom + " · " + nom(bien.proprio) + (bien.hypotheque ? " · Hypothéqué" : "");
      } else n.title = catalogue.cases[i].nom;
      batiments.replaceChildren(...Array.from({length:bien?.niveau === 5 ? 1 : bien?.niveau ?? 0}, () =>
        el("span",null,"fortune-maison" + (bien.niveau === 5 ? " hotel" : ""))));
      if (bien && !bien.niveau && !bien.hypotheque) batiments.append(el("span",null,"fortune-marque-proprio"));
      pions.replaceChildren(...ids.filter(id => id !== positionAnimee && etat.joueurs[id].position === i && !etat.joueurs[id].elimine)
        .map(id => pion(etat.membres[id].pion)));
    });
  }

  function dessinerDes(rouler, forcer = false) {
    const d = etat.des;
    const cle = etat.id + ":" + etat.animation + ":" + etat.lanceur + ":" + d;
    if (!d || (!forcer && cle === cleDes)) return;
    cleDes = cle;
    const skin = BG.perso?.skin(etat.lanceur, "des") ?? "classique";
    const cubes = d.map((valeur) => {
      const cube = el("div", null, "fortune-cube");
      cube.setAttribute("role","img");
      cube.setAttribute("aria-label","Dé : " + valeur);
      for (let k=0;k<6;k++) {
        const face = el("div", null, "fortune-face");
        face.setAttribute("aria-hidden","true");
        face.style.setProperty("--face", rotations[k]);
        face.innerHTML = BG.perso?.htmlDe(k+1, skin) ?? (k+1);
        cube.append(face);
      }
      const [x,y] = finales[valeur-1];
      cube.style.setProperty("--rotation", "rotateX(" + (x + (rouler ? 360 : 0)) + "deg) rotateY(" + (y + (rouler ? -360 : 0)) + "deg)");
      if (rouler) {
        const derive = Math.round((Math.random() - .5) * 140);
        cube.animate([{translate: derive + "px -75px"},{translate: (-derive * .4) + "px 14px",offset:.65},
          {translate:"0 -12px",offset:.85},{translate:"0 0"}], {duration:1250,easing:"ease-out"});
        cube.classList.add("roule");
        requestAnimationFrame(() => requestAnimationFrame(() => cube.classList.remove("roule")));
      }
      return cube;
    });
    $("des").replaceChildren(...cubes);
  }

  function jouerTrajet(trajet, id, terminer) {
    const cle = trajet && etat.id + ":" + id + ":" + trajet.debut + ":" + trajet.cible;
    if (mouvement?.cle === cle) return;
    if (mouvement) {
      mouvement.marque.remove();
      mouvement.total.remove();
      mouvement.destination.classList.remove("arrivee");
      mouvement = null;
    }
    if (!trajet || !id) return;
    const type = etat.membres[id].pion;
    const marque = pion(type);
    const roulant = ["voiture","metro","trottinette"].includes(type);
    const destination = casesDom[trajet.fin].n;
    const total = el("span", etat.total, "fortune-arrivee-total");
    marque.classList.add("fortune-pion-animation");
    $("plateau").append(marque);
    mouvement = {cle,marque,total,destination};
    const debut = Date.parse(trajet.debut);
    const dureePas = trajet.dureePas ?? 145;
    marque.style.setProperty("--pas", dureePas + "ms");
    let ancien;
    function avancer() {
      if (mouvement?.cle !== cle) return;
      const ecoule = Date.now() + decalage - debut;
      const pas = Math.max(0, Math.min(trajet.pas, Math.floor((ecoule - trajet.attente) / dureePas) + 1));
      const arrive = ecoule >= trajet.attente + trajet.pas * dureePas;
      const position = arrive ? trajet.cible : (trajet.origine + pas * trajet.sens + 40) % 40;
      if (position !== ancien) {
        const c = casesDom[position].n;
        marque.style.left = c.offsetLeft + c.offsetWidth / 2 + "px";
        marque.style.top = c.offsetTop + c.offsetHeight / 2 + "px";
        if (ancien != null) {
          son("pas");
          if (!roulant && !mouvementReduit.matches) {
            marque.animate([{translate:"0 0"},{translate:"0 -8px"},{translate:"0 0"}],{duration:dureePas});
          }
        }
        ancien = position;
      }
      if (ecoule >= 1060 && trajet.attente === 1400 && !total.isConnected) {
        destination.classList.add("arrivee");
        destination.append(total);
      }
      if (!arrive) requestAnimationFrame(avancer);
      else terminer?.();
    }
    avancer();
  }

  function actualiserPile(pile, valeur) {
    const nombre = valeur > 0 ? Math.min(9, Math.ceil(Math.log2(1 + valeur / 75))) : 0;
    while (pile.childElementCount > nombre) pile.lastElementChild.remove();
    while (pile.childElementCount < nombre) {
      const billet = el("i");
      billet.style.setProperty("--billet", pile.childElementCount);
      pile.append(billet);
    }
  }

  function animerSoldes(avant) {
    if (!avant || mouvementReduit.matches || document.hidden) return;
    const changements = [...soldes].flatMap(([id, hud]) => {
      const initial = avant.joueurs[id]?.solde;
      const j = etat.joueurs[id];
      return initial == null || initial === j.solde || j.elimine ? [] : [{...hud, initial, delta:j.solde-initial}];
    });
    if (!changements.length) return;
    const pertes = changements.filter(x => x.delta < 0);
    const gains = changements.filter(x => x.delta > 0);
    const loyer = etat.signal === "loyer" && pertes.length === 1 && gains.length === 1 && pertes[0].delta === -gains[0].delta;
    const cadre = $("effets");
    const zone = cadre.getBoundingClientRect();
    const coord = (n) => {
      const r = n.getBoundingClientRect();
      return {transform:"translate("+(r.left+r.width/2-zone.left-15)+"px,"+(r.top+r.height/2-zone.top-10)+"px)"};
    };
    const milieu = coord($("sur-plateau"));
    function transfert(montant, chemin, duree) {
      const flux = el("div",null,"fortune-transfert");
      flux.append(el("div",null,"fortune-billet"), el("span",argent(montant)));
      cadre.append(flux);
      flux.animate(chemin,{duration:duree,easing:"ease-in-out"}).finished.then(()=>flux.remove(),()=>flux.remove());
    }
    if (loyer) transfert(gains[0].delta,[coord(pertes[0].pile),milieu,coord(gains[0].pile)],850);
    for (const x of changements) {
      const hausse = x.delta > 0;
      if (!loyer) transfert(Math.abs(x.delta),hausse ? [milieu,coord(x.pile)] : [coord(x.pile),milieu],540);
      const couleur = hausse ? "gain" : "perte";
      const debut = performance.now() + (hausse ? loyer ? 750 : 425 : 0);
      x.solde.classList.add(couleur);
      const compter = (t) => {
        if (!x.solde.isConnected) return;
        const progression = Math.min(1, Math.max(0,(t-debut)/390));
        const valeur = x.initial + Math.round(progression*x.delta);
        x.solde.textContent = argent(valeur);
        actualiserPile(x.pile,valeur);
        if (progression < 1) requestAnimationFrame(compter);
        else setTimeout(()=>x.solde.classList.remove(couleur),280);
      };
      compter(performance.now());
    }
  }

  function maquette(c) {
    const scene = el("div",null,"fortune-maquette");
    scene.style.setProperty("--toit", couleurs[c.groupe] ?? "#637d6c");
    scene.append(el("div",null,"fortune-maquette-maison"));
    scene.setAttribute("aria-hidden","true");
    return scene;
  }

  function ouvrir(titre, contenu, type = null, couleur = null) {
    texte("titre-dialogue",titre);
    $("dialogue").dataset.type = type?.type ?? "";
    if (couleur) $("dialogue").style.setProperty("--titre", couleur); else $("dialogue").style.removeProperty("--titre");
    texte("erreur-dialogue","");
    $("contenu-dialogue").replaceChildren(...contenu);
    dialogue = type;
    if (!$("dialogue").open) $("dialogue").showModal();
  }
  function fermer() {
    dialogue = null;
    if ($("dialogue").open) $("dialogue").close();
  }
  function fiche(i, achat = false) {
    const c = catalogue.cases[i];
    const b = etat.biens[i];
    if (achat && (etat.phase !== "achat" || etat.actif !== etat.moi || etat.case !== i)) return;
    const items = [maquette(c), el("p","Achat " + argent(c.prix) + " · Hypothèque " + argent(c.hypotheque)),
      el("p",b ? nom(b.proprio) + (b.hypotheque ? " · Hypothéqué" : "") : "Titre disponible")];
    const tableau = el("table",null,"fortune-loyers");
    const l = c.loyers ? ["Terrain seul","1 maison","2 maisons","3 maisons","4 maisons","Hôtel"].map((nom,k)=>[nom,argent(c.loyers[k])]) :
      c.type === "gare" ? [25,50,100,200].map((n,k)=>[(k+1) + (k === 0 ? " gare" : " gares"),argent(n)]) :
        [["1 compagnie","Total des dés ×4"],["2 compagnies","Total des dés ×10"]];
    for (const [label,montant] of l) {
      const row = el("tr");
      const th = el("th",label);
      th.scope = "row";
      row.append(th,el("td",montant));
      tableau.append(row);
    }
    if (c.loyers) items.push(el("p","Loyer de base " + argent(c.loyers[0])));
    const details = el("details");
    details.append(el("summary",achat ? "Infos et loyers" : "Voir les loyers"), tableau);
    if (c.cout) details.append(el("p","Construction " + argent(c.cout) + " par maison ou hôtel"));
    items.push(details);
    if (achat) {
      items.push(el("p","Ton solde : " + argent(etat.joueurs[etat.moi].solde)));
      items.push(groupe(
        bouton("Acheter","acheter",{},etat.joueurs[etat.moi].solde<c.prix),
        bouton("Annuler","refuser",{},false,true)));
    } else if (b?.proprio === etat.moi && statutActif() === etat.moi && ["avant","gestion","dette"].includes(etat.phase)) {
      const a = [];
      if (c.cout && !b.hypotheque) {
        if (etat.phase !== "dette" && b.niveau<5) a.push(bouton("Construire","construire",{case:i}));
        if (b.niveau) a.push(bouton("Vendre un bâtiment","vendre",{case:i},false,true));
      }
      if (!b.hypotheque) a.push(bouton("Hypothéquer","hypothequer",{case:i},false,true));
      else if (etat.phase !== "dette") a.push(bouton("Lever l’hypothèque","lever",{case:i},false,true));
      items.push(groupe(...a));
    }
    ouvrir(c.nom,items,{type:achat ? "achat" : "fiche",i},
      couleurs[c.groupe] ?? (c.type === "gare" ? "#3a3f4b" : c.type === "compagnie" ? "#12A594" : null));
  }
  function groupe(...enfants) {
    const g = el("div",null,"fortune-actions");
    g.append(...enfants);
    return g;
  }
  function mesBiens() {
    const items = Object.entries(etat.biens).filter(([,b]) => b.proprio === etat.moi)
      .map(([i]) => bouton(catalogue.cases[i].nom,()=>fiche(Number(i)),{},false,true));
    ouvrir("Tes propriétés",[items.length ? groupe(...items) : el("p","Tu ne possèdes encore aucun titre.")],{type:"biens"});
  }
  function choixOffre(contre) {
    const form = el("form",null,"fortune-offre");
    const select = el("select");
    select.setAttribute("aria-label","Destinataire");
    const adversaires = Object.entries(etat.joueurs).filter(([id,j]) => id!==etat.moi && !j.elimine);
    adversaires.forEach(([id]) => select.add(new Option(nom(id),id)));
    if (contre) { select.value=etat.offre.de; select.disabled=true; }
    form.append(select);
    const choix = el("div");
    function panier(titre, id, initial) {
      const field = el("fieldset");
      field.append(el("legend",titre));
      const label = el("label","Argent ");
      const montant = el("input");
      montant.type="number"; montant.min="0"; montant.step="1"; montant.max=etat.joueurs[id].solde;
      montant.value=initial?.argent ?? 0;
      label.append(montant);
      field.append(label);
      const biens=[];
      const cartes=[];
      const cocher = (liste,valeur,titre, coche) => {
        const label = el("label");
        const check = el("input");
        check.type="checkbox";
        check.checked=!!coche;
        label.append(check,document.createTextNode(" "+titre));
        field.append(label); liste.push({check,valeur});
      };
      for (const [i,b] of Object.entries(etat.biens)) {
        if (b.proprio===id) cocher(biens,Number(i),catalogue.cases[i].nom,initial?.biens.includes(Number(i)));
      }
      for (const carte of etat.joueurs[id].liberte) cocher(cartes,carte,"Sortie de prison (" + carte + ")",initial?.cartes.includes(carte));
      return {field, lire:()=>({argent:Number(montant.value),
        biens:biens.filter(x=>x.check.checked).map(x=>x.valeur),
        cartes:cartes.filter(x=>x.check.checked).map(x=>x.valeur)})};
    }
    function champs() {
      const donne=panier("Tu donnes",etat.moi,contre ? etat.offre.recoit : null);
      const recoit=panier("Tu reçois",select.value,contre ? etat.offre.donne : null);
      choix.replaceChildren(donne.field,recoit.field);
      form.onsubmit=(e) => {
        e.preventDefault();
        appeler(contre ? "contre-offre" : "offrir",{vers:select.value,donne:donne.lire(),recoit:recoit.lire()});
      };
    }
    if (!select.value) return;
    select.addEventListener("change",champs);
    champs();
    const envoyer=el("button",contre ? "Envoyer la contre-offre" : "Envoyer l’offre","bouton plein");
    form.append(choix,envoyer);
    ouvrir(contre ? "Contre-offre" : "Proposer un échange",[form],{type:"formulaire-offre"});
  }
  function inclut(items) {
    return [items.argent && argent(items.argent),...items.biens.map(i=>catalogue.cases[i].nom),
      ...items.cartes.map(()=>"Carte de sortie de prison")].filter(Boolean).join(" · ") || "Rien";
  }
  function voirOffre() {
    const o = etat.offre;
    if (!o) return;
    const dest = o.vers === etat.moi;
    const chrono = el("p");
    chrono.dataset.delai = "";
    ouvrir(dest ? "Échange proposé par " + nom(o.de) : "Échange envoyé à " + nom(o.vers), [
      el("p","Tu donnes : " + inclut(dest ? o.recoit : o.donne)),
      el("p","Tu reçois : " + inclut(dest ? o.donne : o.recoit)),chrono,
      ...(dest ? [groupe(bouton("Accepter","accepter-offre"),bouton("Refuser","refuser-offre",{},false,true),
        bouton("Contre-proposer",()=>choixOffre(true),{},false,true))] : []),
    ],{type:"offre"});
  }

  function dessinerCommandes() {
    const {phase,moi,actif,joueurs,bonus} = etat;
    const a = [];
    const moiActif = actif===moi;
    const bloque = Boolean(mouvement?.local) || ["deplacement","revelation"].includes(phase);
    if (mouvement?.local) {
      $("commandes").replaceChildren();
      return;
    }
    if (phase==="ordre") {
      const doitJouer=etat.tirage.includes(moi)&&!etat.jets[moi]&&!joueurs[moi].elimine;
      if (doitJouer) a.push(bouton("Tirer l’ordre","ordre",{},bloque));
    } else if (!joueurs[moi].elimine) {
      if (!bloque && phase !== "enchere") a.push(bouton("Mes propriétés",mesBiens,{},false,true));
      if (phase==="avant" && moiActif) {
        const lancer = bouton(bonus ? "Relancer les dés" : "Lancer les dés","lancer",{},bloque);
        lancer.classList.add("fortune-lancer");
        a.push(lancer);
        a.push(bouton("Échanger",()=>choixOffre(false),{},bloque,true));
        if (joueurs[moi].prison) {
          a.push(bouton("Payer 50 M","liberer",{},bloque,true));
          if (joueurs[moi].liberte.length) a.push(bouton("Utiliser une carte de sortie","carte-liberte",{},bloque,true));
        }
      }
      if (phase==="achat" && moiActif) a.push(bouton("Voir la proposition",()=>fiche(etat.case,true),{},bloque));
      if (phase==="gestion" && moiActif) {
        a.push(bouton("Finir le tour","terminer",{},bloque));
        a.push(bouton("Échanger",()=>choixOffre(false),{},bloque,true));
      }
      if (phase==="dette" && etat.dette.joueur===moi) {
        // Sans action avant la fin du temps, le jeu vend et hypothèque automatiquement (faillite seulement si ça ne suffit pas).
        const info=el("p","Il te manque "+argent(etat.dette.montant-joueurs[moi].solde)+". Vends, hypothèque ou échange. Sinon le jeu vendra pour toi · ");
        const reste=el("span",""); reste.dataset.delai=""; info.append(reste);
        a.unshift(info);
        a.push(bouton("Vendre et payer automatiquement","liquider",{},bloque));
        a.push(bouton("Échanger",()=>choixOffre(false),{},bloque,true));
        a.push(bouton("Déclarer faillite",()=>demanderFaillite(),{},bloque,true));
      }
      if (phase==="offre" && etat.offre) a.push(bouton("Voir l’offre",voirOffre,{},false,true));
    }
    if (phase==="enchere") {
      const e = etat.enchere;
      const c = catalogue.cases[e.case];
      const panel = el("section",null,"fortune-enchere");
      panel.append(el("h2","Vente aux enchères"), maquette(c), el("strong",c.nom),
        el("p",e.meneur ? nom(e.meneur)+" mène à "+argent(e.mise) : "Mise de départ · 10 M"));
      const reste = el("small"); reste.dataset.delai = "";
      if (e.tour) panel.append(el("small","Au tour de "+nom(e.tour)),reste);
      else panel.append(reste);
      const inscrits = el("div",null,"fortune-encherisseurs");
      for (const id of e.inscrits ?? e.joueurs) {
        const [statut, classe] = id === e.tour ? ["À son tour","tour"] : id === e.meneur ? ["En tête","meneur"] :
          e.joueurs.includes(id) ? ["En attente","attend"] : ["A passé","passe"];
        inscrits.append(el("span",nom(id)+" · "+statut,"fortune-encherisseur "+classe));
      }
      panel.append(inscrits);
      if (e.tour ? e.tour === moi : e.joueurs.includes(moi) && e.meneur !== moi) {
        const actions = (e.meneur ? [10,50,100] : [10]).map(increment =>
          bouton("+"+argent(increment),"encherir",{increment},joueurs[moi].solde<e.mise+increment));
        panel.append(groupe(...actions,bouton("Passer","passer-enchere",{},false,true)));
      }
      a.push(panel);
    }
    const carte = dessinerPioche();
    if (carte) a.push(carte);
    $("commandes").replaceChildren(...a);
  }

  function demanderFaillite() {
    ouvrir("Déclarer faillite ?",[el("p","Tu seras éliminé de cette partie."),
      groupe(bouton("Confirmer","faillite"),bouton("Annuler",fermer,{},false,true))],{type:"confirm"});
  }

  function dessinerPioche() {
    if (etat.phase !== "revelation") {
      panneauCarte = null;
      return null;
    }
    if (panneauCarte) return panneauCarte;
    const c = catalogue.cartes[etat.carte];
    const chance = etat.carte.startsWith("CH");
    const titre = chance ? "Chance" : "Caisse de communauté";
    const carte = el("article",null,"fortune-pioche");
    const dos = el("div",chance ? "?" : "♜","fortune-carte-dos");
    const face = el("div",null,"fortune-carte-face");
    const icone = {gain:"💵",amende:"🧾",frais:"🧾",prison:"🔒",liberte:"🗝️",travaux:"🏗️",recul:"↶"}[c.action] ?? "➜";
    face.append(el("strong",titre),el("span",icone,"fortune-carte-illustration"),el("p",c.texte));
    carte.append(dos,face);
    const delai = Date.parse(etat.limite) - Date.now() - decalage;
    if (mouvementReduit.matches || delai < 550) carte.classList.add("face");
    else setTimeout(()=>carte.classList.add("face"),250);
    panneauCarte = carte;
    return carte;
  }

  function annoncer(avant) {
    const cle = etat.id+":"+etat.phase+":"+etat.actif+":"+etat.case+":"+etat.carte+":"+JSON.stringify(etat.offre);
    if (cle===cleAnnonce) return;
    cleAnnonce=cle;
    if (etat.phase==="offre" && etat.offre?.vers===etat.moi) voirOffre();
    else if (etat.phase==="achat" && etat.actif===etat.moi) fiche(etat.case,true);
    else if (etat.carte && avant && avant.carte !== etat.carte && !["revelation","deplacement"].includes(etat.phase) && !dialogue) {
      const c = catalogue.cartes[etat.carte];
      ouvrir(etat.carte.startsWith("CH") ? "Chance" : "Caisse de communauté",
        [el("p",c.texte,"fortune-carte-texte")],{type:"carte"});
    }
  }

  function dessiner(precedent) {
    dernierRendu=etat?.revision;
    const phase=etat?.phase ?? "accueil";
    document.querySelectorAll("main .vue").forEach(v=>v.classList.toggle("active",v.id==="vue-"+(
      ["accueil","salon","fin"].includes(phase) ? phase : "jeu")));
    if (["accueil","salon","fin"].includes(phase)) jouerTrajet(null,null);
    if (phase==="accueil") return;
    if (phase==="salon") { dessinerSalon(); return; }
    if (phase==="fin") {
      fermer();
      const gagnants=etat.classement.filter(j=>j.place===1&&!j.elimine);
      texte("vainqueur",gagnants.length ? gagnants.map(j=>nom(j.id)).join(" et ") +
        (gagnants.length===1 ? " remporte la partie" : " remportent la partie") : "Partie terminée");
      $("classement").replaceChildren(...etat.classement.map(j=>{
        const li=el("li",null,"place-"+j.place+(j.elimine ? " elimine" : ""));
        const jeton=el("span",null,"fortune-jeton"); jeton.append(pion(etat.membres[j.id]?.pion));
        const qui=el("div",null,"fortune-qui");
        qui.append(el("strong",nom(j.id)),el("small",j.elimine ? "Éliminé" : argent(j.solde)+" en caisse · "+j.titres+" titres · "+j.maisons+" maisons · "+j.hotels+" hôtels"));
        li.append(el("span",j.place===1&&!j.elimine ? "🥇" : j.place===2 ? "🥈" : j.place===3 ? "🥉" : String(j.place),"fortune-rang"),jeton,qui,
          el("span",argent(j.patrimoine),"fortune-solde"));
        return li;
      }));
      $("revanche").hidden=etat.hote!==etat.moi;
      if (precedent?.phase!=="fin") { confettis(); son(estGagnant(gagnants) ? "fin" : "defaite"); }
      return;
    }
    if (dialogue?.type==="offre" && phase!=="offre" || dialogue?.type==="achat" && phase!=="achat") fermer();
    const avant = precedent?.id === etat.id ? precedent : null;
    const ageLancer = Date.now() + decalage - Date.parse(etat.animation);
    const roule = Boolean(avant && etat.animation !== avant.animation && etat.des &&
      ageLancer < 1100 && !mouvementReduit.matches && !document.hidden);
    const trajetServeur = phase === "deplacement" ? etat.trajet : null;
    const lanceur = etat.lanceur;
    const origine = avant?.joueurs[lanceur]?.position;
    const cible = etat.joueurs[lanceur]?.position;
    // Un serveur ancien peut déjà avoir livré l'état d'arrivée, tout comme une
    // reconnexion qui a manqué la phase de déplacement.
    const reconstituer = !trajetServeur && avant && avant.phase !== "deplacement" &&
      etat.animation !== avant.animation && !mouvementReduit.matches && !document.hidden &&
      origine != null && cible != null && origine !== cible && etat.total > 0;
    if (roule) son("des");
    dessinerDes(roule);
    if (reconstituer) {
      const pas = !etat.sautDirect && (origine + etat.total) % 40 === cible ? etat.total : 0;
      const trajet = {origine,cible,fin:cible,pas,sens:1,attente:1400,dureePas:220,
        debut:new Date(Date.now()+decalage).toISOString()};
      dessinerJoueurs(lanceur, avant, true);
      jouerTrajet(trajet, lanceur, () => {
        jouerTrajet(null,null);
        dessinerJoueurs(null,avant);
        animerSoldes(avant);
        dessinerCommandes();
        texte("planque",argent(etat.planque));
        annoncer(avant);
        annoncerSignal(avant);
      });
      mouvement.local = lanceur;
    } else if (trajetServeur || !mouvement?.local) {
      const anime = trajetServeur ? etat.actif : null;
      dessinerJoueurs(anime, avant);
      jouerTrajet(trajetServeur, anime);
      animerSoldes(avant);
    }
    texte("etat-tour",phase==="ordre" ? "Tirage de l’ordre" : nom(statutActif())+" "+(actionsPhase[phase] ?? "joue…"));
    if (!mouvement?.local) texte("planque",argent(etat.planque));
    texte("statut-centre",phase==="dette" ? nom(etat.dette.joueur)+" doit "+argent(etat.dette.montant)
      +" · manque "+argent(etat.dette.montant-etat.joueurs[etat.dette.joueur].solde)
      : etat.total && phase !== "deplacement" ? "Total des dés : "+etat.total : "");
    dessinerCommandes();
    if (!mouvement?.local) {
      annoncer(avant);
      annoncerSignal(avant);
    }
    horloge();
  }
  function annoncerSignal(avant) {
    const prochain=etat.id+":"+etat.signal+":"+etat.animation+":"+etat.chantier+":"+JSON.stringify(etat.biens);
    if (signal!==prochain && avant?.id===etat.id) son(etat.signal);
    signal=prochain;
  }
  function estGagnant(gagnants) { return gagnants.some(j=>j.id===etat.moi); }

  function confettis() {
    const pluie=el("div",null,"fortune-confettis");
    pluie.setAttribute("aria-hidden","true");
    for(let i=0;i<30;i++) {
      const p=el("span"); p.style.left=(i*17%100)+"vw"; p.style.background=joueursCouleurs[i%6];
      p.style.setProperty("--delai",(i%7)*60+"ms"); pluie.append(p);
    }
    document.body.append(pluie);
    setTimeout(()=>pluie.remove(),2600);
  }
  function son(type) {
    const notes={des:[116,195,142],pas:[315],achat:[450,640],loyer:[590,760],construire:[180,250],vendre:[240,160],
      carte:[230,390],prison:[110,73],jackpot:[420,610,780],fin:[420,530,630,850],defaite:[440,330,220],alerte:[760]};
    if (!notes[type] || !audio || audio.state!=="running" || muet || volume===0 || document.hidden) return;
    notes[type].forEach((f,i)=>{
      const o=audio.createOscillator(), g=audio.createGain(), debut=audio.currentTime+i*.07;
      o.frequency.value=f;
      g.gain.setValueAtTime(.09*volume,debut);
      g.gain.exponentialRampToValueAtTime(.0001,debut+.15);
      o.connect(g).connect(audio.destination); o.start(debut); o.stop(debut+.16);
    });
  }
  let dernierBip;
  function horloge() {
    if (!etat) return;
    const t=Date.now()+decalage;
    const delai=(date)=>Math.max(0,Math.ceil((Date.parse(date)-t)/1000));
    const s=delai(etat.fin);
    texte("chrono",Number.isFinite(s) ? Math.floor(s/60)+":"+String(s%60).padStart(2,"0") : "—");
    const d=delai(etat.limite);
    document.querySelectorAll("[data-delai]").forEach(n=>{n.textContent=d+" s restantes";});
    const cle=etat.limite+":"+d;
    // Bip des dernières secondes seulement pour le joueur concerné par le minuteur
    const concerne = etat.phase==="enchere" ? (etat.enchere?.tour ? etat.enchere.tour===etat.moi : etat.enchere?.joueurs.includes(etat.moi))
      : etat.phase==="dette" ? etat.dette?.joueur===etat.moi
      : etat.phase==="offre" ? etat.offre?.vers===etat.moi
      : etat.phase==="ordre" ? etat.tirage?.includes(etat.moi) && !etat.jets?.[etat.moi]
      : etat.actif===etat.moi;
    if (!["deplacement","revelation"].includes(etat.phase)&&concerne&&d>=1&&d<=10&&cle!==dernierBip) { dernierBip=cle; son("alerte"); }
  }

  $("creer").onclick=()=>appeler("creer");
  $("rejoindre").onsubmit=e=>{e.preventDefault();appeler("rejoindre",{},$("code-saisi").value.trim().toUpperCase());};
  $("duree").onclick=e=>{const p=e.target.closest("[data-duree]");if(p&&!p.disabled)appeler("reglages",{duree:Number(p.dataset.duree)});};
  $("demarrer").onclick=()=>appeler("demarrer");
  $("copier").onclick=async()=>{
    try {await navigator.clipboard.writeText(location.href);texte("copier","Lien copié !");}
    catch {afficherErreur("Copie le lien depuis la barre d’adresse.");}
  };
  document.querySelectorAll("[data-action]").forEach(b=>b.onclick=()=>{
    if(b.dataset.action==="abandonner") ouvrir("Abandonner la partie ?",[el("p","Tes titres seront remis en jeu."),
      groupe(bouton("Confirmer l’abandon","abandonner"),bouton("Continuer",fermer,{},false,true))],{type:"confirm"});
    else appeler(b.dataset.action);
  });
  $("fermer-dialogue").onclick=fermer;
  $("dialogue").addEventListener("close",()=>{dialogue=null;});
  document.addEventListener("pointerdown",()=>{
    if (!window.AudioContext) return;
    audio??=new AudioContext(); audio.resume().catch(()=>{});
  },{once:true});
  $("volume").value=volume;
  $("volume").oninput=()=>{volume=Number($("volume").value);try{localStorage.setItem("fortune-volume",volume);}catch{}};
  function etiquetteSon() {texte("muet",muet?"Réactiver le son":"Couper le son");$("muet").setAttribute("aria-pressed",String(muet));}
  etiquetteSon();
  $("muet").onclick=()=>{muet=!muet;etiquetteSon();try{localStorage.setItem("fortune-muet",Number(muet));}catch{}};
  $("volume-bouton").onclick=()=>{
    $("volume-panneau").hidden=!$("volume-panneau").hidden;
    $("volume-bouton").setAttribute("aria-expanded",String(!$("volume-panneau").hidden));
  };
  const reprendre=()=>{
    const code=new URL(location.href).searchParams.get("code")?.trim().toUpperCase();
    if (code && /^[A-Z]{4}$/.test(code) && BG.joueur && !etat && !enCours) appeler("rejoindre",{},code);
  };
  window.BG?.pret?.then(reprendre);
  document.addEventListener("bg:joueur",reprendre);
  let derniereLecture = 0;
  setInterval(()=>{
    if (!etat || enCours) return;
    const delai = ["deplacement","revelation"].includes(etat.phase) ? 250 : 1700;
    if (Date.now() - derniereLecture < delai) return;
    derniereLecture = Date.now();
    appeler("etat");
  },250);
  setInterval(horloge,300);
})();
