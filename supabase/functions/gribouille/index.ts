// Fonction serveur du jeu Gribouille (dessine et fais deviner). Elle seule connaît le mot, vérifie les propositions,
// dévoile les lettres petit à petit et compte les points. Le dessin lui-même passe directement entre les joueurs
// (canal temps réel) et il est gardé dans gb_dessins.
import { createClient } from "npm:@supabase/supabase-js@2";
import { DIFFICILES, FACILES, MOYENS } from "./mots.ts";

const CHOIX_SECONDES = 15;
const REVELATION_SECONDES = 6;
const MARGE_MS = 800;            // une bonne réponse envoyée juste avant la fin compte encore
const GRACE_MS = 300;
const MAX_JOUEURS = 12;
const MANCHES = [2, 3, 4, 5];
const SECONDES = [60, 80, 100, 120];

const CORS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

const admin = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, { auth: { persistSession: false } });

type Joueur = { id: string; pseudo: string; score: number; gagne?: boolean };

class ErreurJeu extends Error {}
const refuser = (message: string): never => { throw new ErreurJeu(message); };
const reponse = (corps: any) => new Response(JSON.stringify({ ...corps, maintenant: Date.now() }), { headers: { ...CORS, "Content-Type": "application/json" } });
const auHasard = <T>(t: T[]) => t[Math.floor(Math.random() * t.length)];
const dans = (ms: number) => new Date(Date.now() + ms).toISOString();
const temps = (d: string | null) => (d ? new Date(d).getTime() : 0);

// ---------------------------------------------------------------- Mots

// Pour comparer : sans accents, sans majuscules, sans espaces ni tirets (« Tour Eiffel » = « tour-eiffel » = « toureiffel »).
const simple = (t: string) => t.normalize("NFD").replace(/[\u0300-\u036f]/g, "").toLowerCase()
  .replace(/œ/g, "oe").replace(/æ/g, "ae").replace(/[^a-z0-9]/g, "");
const estLettre = (c: string) => /[\p{L}\p{N}]/u.test(c);
const masque = (mot: string) => [...mot].map((c) => (estLettre(c) ? "_" : c)).join("");
const nbLettres = (mot: string) => [...mot].filter(estLettre).length;

function distance(a: string, b: string) {
  if (Math.abs(a.length - b.length) > 2) return 3;
  const d = Array.from({ length: a.length + 1 }, (_, i) => [i, ...Array(b.length).fill(0)]);
  for (let j = 1; j <= b.length; j++) d[0][j] = j;
  for (let i = 1; i <= a.length; i++) for (let j = 1; j <= b.length; j++) {
    d[i][j] = Math.min(d[i - 1][j] + 1, d[i][j - 1] + 1, d[i - 1][j - 1] + (a[i - 1] === b[j - 1] ? 0 : 1));
    if (i > 1 && j > 1 && a[i - 1] === b[j - 2] && a[i - 2] === b[j - 1]) d[i][j] = Math.min(d[i][j], d[i - 2][j - 2] + 1);
  }
  return d[a.length][b.length];
}
// Exact (fautes d'accent et d'espaces permises) ou « presque » (une ou deux lettres de travers).
function comparer(proposition: string, mot: string): "bon" | "presque" | "non" {
  const p = simple(proposition), m = simple(mot);
  if (!p) return "non";
  if (p === m) return "bon";
  const tolere = m.length >= 9 ? 2 : m.length >= 4 ? 1 : 0;
  return tolere && distance(p, m) <= tolere ? "presque" : "non";
}

const LISTES = [FACILES, MOYENS, DIFFICILES].map((l) => [...new Set(l)]);
function proposer(dejaVus: string[]) {
  const vus = new Set(dejaVus.map(simple));
  return LISTES.map((liste) => {
    const libres = liste.filter((m) => !vus.has(simple(m)));
    return auHasard(libres.length ? libres : liste);
  });
}

// Lettres dévoilées au fil du tour : rien pendant les 40 premiers %, puis jusqu'à 3 lettres (jamais plus d'un tiers du mot).
function nbIndicesMax(mot: string) {
  const n = nbLettres(mot);
  return n < 4 ? 0 : Math.min(3, Math.floor(n / 3));
}
function heureIndice(debut: number, fin: number, rang: number, max: number) {
  return debut + (fin - debut) * (0.4 + (0.45 * rang) / max);
}
function devoilerUneLettre(indice: string, mot: string) {
  const lettres = [...mot], actuel = [...indice];
  const cachees = actuel.map((c, i) => (c === "_" ? i : -1)).filter((i) => i >= 0);
  if (!cachees.length) return indice;
  const i = auHasard(cachees);
  actuel[i] = lettres[i];
  return actuel.join("");
}
const nbDevoilees = (indice: string, mot: string) => [...indice].filter((c, i) => estLettre(c) && c === [...mot][i]).length;

// Points : plus on trouve vite, plus on gagne (50 à 300), +50 au premier, +25 au deuxième.
function pointsTrouve(debut: number, fin: number, ordre: number) {
  const reste = Math.max(0, Math.min(1, (fin - Date.now()) / (fin - debut)));
  return Math.round(50 + 250 * reste) + (ordre === 0 ? 50 : ordre === 1 ? 25 : 0);
}

// ---------------------------------------------------------------- Lecture / écriture

async function charger(id: string) {
  const { data } = await admin.from("gb_parties").select("*").eq("id", id).maybeSingle();
  if (!data) refuser("Partie introuvable.");
  return data;
}
async function secrets(id: string) {
  const { data } = await admin.from("gb_secrets").select("*").eq("partie_id", id).maybeSingle();
  return data ?? { mot: null, propositions: [], deja_vus: [] };
}
async function modifier(id: string, calcul: (p: any) => Promise<Record<string, unknown> | null>) {
  for (let essai = 0; essai < 6; essai++) {
    const p = await charger(id);
    const changements = await calcul(p);
    if (!changements) return p;
    const { data } = await admin.from("gb_parties")
      .update({ ...changements, version: p.version + 1, maj_le: new Date().toISOString() })
      .eq("id", id).eq("version", p.version).select().maybeSingle();
    if (data) return data;
  }
  refuser("La partie vient de bouger, réessaie.");
}
async function message(partie: any, texte: string, genre = "systeme", auteur?: Joueur) {
  await admin.from("gb_messages").insert({ partie_id: partie.id, tour: partie.tour, joueur: auteur?.id ?? null, pseudo: auteur?.pseudo ?? null, texte, genre });
}

// ---------------------------------------------------------------- Déroulé

// Nouveau tour : le dessinateur reçoit trois mots au choix.
async function nouveauTour(x: any, rang: number, manche: number) {
  const s = await secrets(x.id);
  const propositions = proposer(s.deja_vus ?? []);
  await admin.from("gb_secrets").update({ mot: null, propositions }).eq("partie_id", x.id);
  const dessinateur: Joueur = x.joueurs[rang];
  return {
    statut: "choix", manche, rang_dessin: rang, tour: x.tour + 1, dessinateur: dessinateur.id,
    indice: null, trouves: [], revelation: null, debut: null, prochain_indice: null,
    fin_phase: dans(CHOIX_SECONDES * 1000),
    dernier_evenement: `${dessinateur.pseudo} choisit un mot…`,
  };
}

// Le mot est choisi : le chrono du dessin démarre.
async function commencerDessin(x: any, mot: string) {
  const s = await secrets(x.id);
  await admin.from("gb_secrets").update({ mot, deja_vus: [...(s.deja_vus ?? []), mot].slice(-200) }).eq("partie_id", x.id);
  const debut = Date.now(), fin = debut + (x.reglages?.secondes ?? 80) * 1000;
  const max = nbIndicesMax(mot);
  const dessinateur = x.joueurs.find((j: Joueur) => j.id === x.dessinateur);
  return {
    statut: "dessin", indice: masque(mot), trouves: [],
    debut: new Date(debut).toISOString(), fin_phase: new Date(fin).toISOString(),
    prochain_indice: max ? new Date(heureIndice(debut, fin, 0, max)).toISOString() : null,
    dernier_evenement: `${dessinateur?.pseudo ?? "Le dessinateur"} dessine !`,
  };
}

// Fin du tour : on montre le mot et les points gagnés. Le dessinateur gagne la moyenne des points des devineurs.
function finDuTour(x: any, mot: string | null, raison?: string) {
  const gains: Record<string, number> = {};
  for (const t of x.trouves) gains[t.id] = t.points;
  const solo = x.joueurs.length === 1;
  const devineurs = solo ? 1 : x.joueurs.filter((j: Joueur) => j.id !== x.dessinateur).length;
  const total = x.trouves.reduce((n: number, t: any) => n + t.points, 0);
  const pourDessinateur = devineurs ? Math.round(total / devineurs) : 0;
  if (!solo && pourDessinateur && x.dessinateur) gains[x.dessinateur] = pourDessinateur;
  const joueurs = x.joueurs.map((j: Joueur) => ({ ...j, score: j.score + (gains[j.id] ?? 0) }));
  const nb = x.trouves.length;
  return {
    statut: "revelation", joueurs, indice: mot, prochain_indice: null, fin_phase: dans(REVELATION_SECONDES * 1000),
    revelation: { mot, gains, raison: raison ?? null, dessinateur: x.dessinateur },
    dernier_evenement: raison ?? (!mot ? "Tour passé." : solo ? (nb ? `Trouvé : « ${mot} » !` : `Temps écoulé : c'était « ${mot} ».`) : nb === 0 ? `Personne n'a trouvé ! C'était « ${mot} ».`
      : nb === devineurs ? `Tout le monde a trouvé « ${mot} » !` : `${nb} sur ${devineurs} ont trouvé « ${mot} ».`),
  };
}

// Après la révélation : joueur suivant, manche suivante, ou fin de la partie.
async function suite(x: any) {
  let rang = x.rang_dessin + 1, manche = x.manche;
  if (rang >= x.joueurs.length) { rang = 0; manche++; }
  if (manche > (x.reglages?.manches ?? 3) || x.joueurs.length < 1) return finir(x);
  return nouveauTour(x, rang, manche);
}
function finir(x: any) {
  const joueurs: Joueur[] = x.joueurs;
  const meilleur = Math.max(0, ...joueurs.map((j) => j.score));
  const multi = joueurs.length > 1;
  const gagnants = joueurs.filter((j) => j.score === meilleur);
  return {
    statut: "finie", fin_phase: null, debut: null, prochain_indice: null, dessinateur: null,
    joueurs: joueurs.map((j) => ({ ...j, gagne: multi && meilleur > 0 && j.score === meilleur })),
    dernier_evenement: !multi ? "Partie terminée." : meilleur === 0 ? "Personne n'a marqué de point."
      : gagnants.length === 1 ? `${gagnants[0].pseudo} gagne avec ${meilleur} points !` : `Égalité entre ${gagnants.map((j) => j.pseudo).join(" et ")} !`,
  };
}

// ---------------------------------------------------------------- Actions

async function traiter(action: string, corps: any, moi: Joueur) {
  switch (action) {
    case "creer": {
      for (let essai = 0; essai < 5; essai++) {
        const code = Array.from({ length: 4 }, () => "ABCDEFGHJKLMNPQRSTUVWXYZ"[Math.floor(Math.random() * 24)]).join("");
        const { data, error } = await admin.from("gb_parties")
          .insert({ code, hote: moi.id, joueurs: [moi], dernier_evenement: `${moi.pseudo} a créé la partie.` }).select().single();
        if (!error) { await admin.from("gb_secrets").insert({ partie_id: data.id }); return { partie: data }; }
      }
      refuser("Impossible de créer la partie.");
    }

    case "rejoindre": {
      const code = String(corps.code ?? "").trim().toUpperCase();
      const { data: p } = await admin.from("gb_parties").select("id").eq("code", code).maybeSingle();
      if (!p) refuser("Aucune partie avec ce code.");
      let arrive = false;
      const partie = await modifier(p!.id, async (x) => {
        if (x.joueurs.some((j: Joueur) => j.id === moi.id)) return null;
        if (x.statut === "finie") refuser("Cette partie est terminée.");
        if (x.joueurs.length >= MAX_JOUEURS) refuser("La partie est pleine.");
        arrive = true;
        // Comme sur skribbl : on peut arriver en cours de partie (on dessinera quand son tour viendra).
        return { joueurs: [...x.joueurs, { id: moi.id, pseudo: moi.pseudo, score: 0 }], dernier_evenement: `${moi.pseudo} a rejoint.` };
      });
      if (arrive && partie.statut !== "salon") await message(partie, `${moi.pseudo} a rejoint la partie.`);
      return { partie };
    }

    case "reglages": {
      return {
        partie: await modifier(corps.id, async (x) => {
          if (x.hote !== moi.id) refuser("Seul l'hôte change les réglages.");
          if (x.statut !== "salon") return null;
          const manches = MANCHES.includes(Number(corps.manches)) ? Number(corps.manches) : x.reglages.manches;
          const secondes = SECONDES.includes(Number(corps.secondes)) ? Number(corps.secondes) : x.reglages.secondes;
          return { reglages: { ...x.reglages, manches, secondes } };
        }),
      };
    }

    case "quitter": {
      const p = await charger(corps.id);
      const reste = p.joueurs.filter((j: Joueur) => j.id !== moi.id);
      if (!reste.length) { await admin.from("gb_parties").delete().eq("id", p.id); return { ok: true }; }
      let parti = false;
      const partie = await modifier(p.id, async (x) => {
        const index = x.joueurs.findIndex((j: Joueur) => j.id === moi.id);
        if (index < 0) return null;
        parti = true;
        const joueurs = x.joueurs.filter((j: Joueur) => j.id !== moi.id);
        const hote = x.hote === moi.id ? joueurs[0].id : x.hote;
        const base = { joueurs, hote, dernier_evenement: `${moi.pseudo} est parti.` };
        if (["salon", "finie"].includes(x.statut)) return base;
        // En pleine partie : on garde la place du dessinateur dans la liste.
        let rang = x.rang_dessin - (index < x.rang_dessin ? 1 : 0);
        const y = { ...x, ...base, rang_dessin: rang, trouves: x.trouves.filter((t: any) => t.id !== moi.id) };
        if (joueurs.length < 2) return { ...base, ...finir(y) };
        if (x.dessinateur === moi.id && x.statut !== "revelation") {
          rang = index - 1;   // le suivant a pris sa place : « suite » avancera de un
          const s = await secrets(x.id);
          return { ...base, rang_dessin: rang, ...finDuTour({ ...y, rang_dessin: rang }, x.statut === "dessin" ? s.mot : null, `${moi.pseudo} (le dessinateur) est parti.`) };
        }
        return { ...base, rang_dessin: rang, trouves: y.trouves };
      });
      if (parti && partie && !["salon", "finie"].includes(p.statut)) await message(partie, `${moi.pseudo} a quitté la partie.`);
      return { ok: true };
    }

    case "lancer": {
      const avant = await charger(corps.id);
      if (avant.hote !== moi.id) refuser("Seul l'hôte peut lancer.");
      if (avant.statut !== "salon") refuser("La partie est déjà lancée.");
      await admin.from("gb_messages").delete().eq("partie_id", avant.id);
      await admin.from("gb_dessins").delete().eq("partie_id", avant.id);
      await admin.from("gb_secrets").update({ mot: null, propositions: [], deja_vus: [] }).eq("partie_id", avant.id);
      const partie = await modifier(avant.id, async (x) => {
        if (x.statut !== "salon") refuser("La partie est déjà lancée.");
        const joueurs = x.joueurs.map((j: Joueur) => ({ id: j.id, pseudo: j.pseudo, score: 0, gagne: false }));
        return { ...(await nouveauTour({ ...x, joueurs, tour: 0 }, 0, 1)), joueurs, numero: x.numero + 1 };
      });
      await message(partie, partie.joueurs.length === 1
        ? `Mode solo (test) : dessine, puis écris ton mot dans le tchat pour essayer. ${partie.reglages.manches} manches, ${partie.reglages.secondes} s.`
        : `C'est parti ! ${partie.reglages.manches} manches, ${partie.reglages.secondes} s pour dessiner.`);
      return { partie };
    }

    // Ce que moi seul ai le droit de voir : les 3 mots (dessinateur pendant le choix) ou le mot (dessinateur, ou une fois trouvé).
    case "mon_mot": {
      const p = await charger(corps.id);
      const s = await secrets(p.id);
      if (p.dessinateur === moi.id && p.statut === "choix") return { propositions: s.propositions, tour: p.tour };
      const trouve = p.trouves.some((t: any) => t.id === moi.id);
      if (p.statut === "dessin" && (p.dessinateur === moi.id || trouve)) return { mot: s.mot, tour: p.tour };
      return { tour: p.tour };
    }

    case "choisir": {
      const avant = await charger(corps.id);
      if (avant.dessinateur !== moi.id) refuser("Ce n'est pas à toi de dessiner.");
      if (avant.statut !== "choix") refuser("Le mot est déjà choisi.");
      const s = await secrets(avant.id);
      const mot = s.propositions[Number(corps.index)] ?? refuser("Choisis un des trois mots.");
      const partie = await modifier(avant.id, async (x) => {
        if (x.statut !== "choix" || x.tour !== avant.tour) return null;
        return commencerDessin(x, mot);
      });
      return { partie, mot };
    }

    case "deviner": {
      const texte = String(corps.texte ?? "").replace(/\s+/g, " ").trim().slice(0, 100);
      if (!texte) return { ok: true };
      const avant = await charger(corps.id);
      if (!avant.joueurs.some((j: Joueur) => j.id === moi.id)) refuser("Tu ne joues pas dans cette partie.");
      const enDessin = avant.statut === "dessin" && Date.now() <= temps(avant.fin_phase) + MARGE_MS;
      if (!enDessin) { await message(avant, texte, "message", moi); return { ok: true }; }

      const s = await secrets(avant.id);
      const dejaTrouve = avant.trouves.some((t: any) => t.id === moi.id);
      const resultat = comparer(texte, s.mot ?? "");
      const contientLeMot = !!s.mot && simple(s.mot).length >= 4 && simple(texte).includes(simple(s.mot));
      // Le dessinateur et ceux qui ont trouvé parlent entre eux, sans pouvoir donner la réponse.
      const solo = avant.joueurs.length === 1;
      if ((avant.dessinateur === moi.id && !solo) || dejaTrouve) {
        if (resultat !== "non" || contientLeMot) refuser("Chut, pas de réponse dans le tchat !");
        await message(avant, texte, "equipe", moi);
        return { ok: true };
      }
      if (resultat === "presque") { await message(avant, texte, "message", moi); return { ok: true, presque: true }; }
      if (resultat === "non") {
        if (contientLeMot) refuser("Écris juste le mot, sans rien autour.");
        await message(avant, texte, "message", moi);
        return { ok: true };
      }

      // Bonne réponse
      let points = 0;
      const partie = await modifier(avant.id, async (x) => {
        if (x.statut !== "dessin" || x.tour !== avant.tour || x.trouves.some((t: any) => t.id === moi.id)) return null;
        points = pointsTrouve(temps(x.debut), temps(x.fin_phase), x.trouves.length);
        const trouves = [...x.trouves, { id: moi.id, points }];
        const devineurs = x.joueurs.length === 1 ? x.joueurs : x.joueurs.filter((j: Joueur) => j.id !== x.dessinateur);
        const y = { ...x, trouves, dernier_evenement: `${moi.pseudo} a trouvé !` };
        if (devineurs.every((j: Joueur) => trouves.some((t: any) => t.id === j.id))) return { trouves, ...finDuTour(y, s.mot) };
        return { trouves, dernier_evenement: y.dernier_evenement };
      });
      if (points) await message(partie, `${moi.pseudo} a trouvé le mot ! (+${points})`, "trouve", moi);
      if (points && partie.statut === "revelation" && partie.revelation?.mot) await message(partie, `Le mot était « ${partie.revelation.mot} ».`);
      return { partie, trouve: !!points, mot: points ? s.mot : undefined, points };
    }

    // Appelé par n'importe quel joueur quand une échéance est passée (choix, lettre à dévoiler, fin du dessin, fin de la révélation).
    case "temps": {
      const avant = await charger(corps.id);
      const maintenant = Date.now();
      const echu = (d: string | null) => d && maintenant >= temps(d) + GRACE_MS;
      if (!["choix", "dessin", "revelation"].includes(avant.statut)) return { partie: avant };
      if (!echu(avant.fin_phase) && !(avant.statut === "dessin" && echu(avant.prochain_indice))) return { partie: avant };
      const s = await secrets(avant.id);
      const partie = await modifier(avant.id, async (x) => {
        if (x.statut !== avant.statut || x.tour !== avant.tour) return null;
        if (x.statut === "choix" && echu(x.fin_phase)) return commencerDessin(x, auHasard(s.propositions.length ? s.propositions : proposer([])));
        if (x.statut === "dessin" && echu(x.fin_phase)) return finDuTour(x, s.mot);
        if (x.statut === "dessin" && echu(x.prochain_indice) && s.mot) {
          const max = nbIndicesMax(s.mot);
          const indice = devoilerUneLettre(x.indice, s.mot);
          const fait = nbDevoilees(indice, s.mot);
          const prochain = fait < max ? new Date(heureIndice(temps(x.debut), temps(x.fin_phase), fait, max)).toISOString() : null;
          return { indice, prochain_indice: prochain };
        }
        if (x.statut === "revelation" && echu(x.fin_phase)) return suite(x);
        return null;
      });
      if (partie.statut === "revelation" && avant.statut !== "revelation" && partie.revelation?.mot)
        await message(partie, `Le mot était « ${partie.revelation.mot} ».`);
      return { partie };
    }

    case "rejouer": {
      return {
        partie: await modifier(corps.id, async (x) => {
          if (x.hote !== moi.id) refuser("Seul l'hôte peut relancer.");
          if (x.statut !== "finie") refuser("La partie n'est pas finie.");
          return {
            statut: "salon", manche: 0, tour: 0, rang_dessin: 0, dessinateur: null, indice: null, trouves: [], revelation: null,
            debut: null, fin_phase: null, prochain_indice: null,
            joueurs: x.joueurs.map((j: Joueur) => ({ id: j.id, pseudo: j.pseudo, score: 0 })),
            dernier_evenement: "Nouvelle partie : en attente de l'hôte.",
          };
        }),
      };
    }
  }
  refuser("Action inconnue.");
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: CORS });
  try {
    const jeton = (req.headers.get("Authorization") ?? "").replace(/^Bearer\s+/i, "");
    const { data: { user } } = await admin.auth.getUser(jeton);
    if (!user) return reponse({ erreur: "Connecte-toi d'abord." });
    const { data: profil } = await admin.from("joueurs").select("id, pseudo").eq("id", user.id).maybeSingle();
    if (!profil) return reponse({ erreur: "Choisis d'abord un pseudo." });
    const corps = await req.json().catch(() => ({}));
    const resultat = await traiter(String(corps.action ?? ""), corps, { id: profil.id, pseudo: profil.pseudo, score: 0 });
    return reponse({ ok: true, ...resultat });
  } catch (e) {
    if (e instanceof ErreurJeu) return reponse({ erreur: e.message });
    console.error(e);
    return reponse({ erreur: "Erreur serveur, réessaie." });
  }
});

export { comparer, masque, nbIndicesMax, pointsTrouve, proposer };
