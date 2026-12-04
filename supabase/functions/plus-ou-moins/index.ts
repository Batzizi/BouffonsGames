// Fonction serveur du jeu Plus ou moins. Elle seule connaît les chiffres, vérifie les réponses et retire les vies.
// Les chiffres restent dans pm_secrets jusqu'à la révélation de chaque question.
import { createClient } from "npm:@supabase/supabase-js@2";
import { type Element, type Famille, AGES, PAYS, VILLES, TRANSFERTS, PRIX_SORTIE, BOX_OFFICE } from "./donnees.ts";

const DECOMPTE_MS = 1200;        // petit temps pour lire les deux cartes avant que le chrono parte
const QUESTION_SECONDES = 10;
const REVELATION_SECONDES = 4;
const MARGE_MS = 1200;           // tolérance réseau pour une réponse envoyée juste avant la fin
const GRACE_MS = 200;
const VIES = 3;
const MAX_JOUEURS = 12;
const NB_QUESTIONS = 100;
const THEMES = ["melange", "rap", "ages", "geo", "argent"];

const CORS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

const admin = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, { auth: { persistSession: false } });

type Joueur = { id: string; pseudo: string; vies: number; score: number; mort_a?: number | null; gagne?: boolean };
type Carte = { nom: string; image?: string; emoji?: string; detail?: string; valeur: number; affichage: string };
type Question = { theme: string; texte: string; unite: "date" | "nombre"; a: Carte; b: Carte; bonne: "a" | "b" };

class ErreurJeu extends Error {}
const refuser = (message: string): never => { throw new ErreurJeu(message); };
const reponse = (corps: any) => new Response(JSON.stringify({ ...corps, maintenant: Date.now() }), { headers: { ...CORS, "Content-Type": "application/json" } });
const melanger = <T>(t: T[]) => { const c = [...t]; for (let i = c.length - 1; i > 0; i--) { const j = Math.floor(Math.random() * (i + 1)); [c[i], c[j]] = [c[j], c[i]]; } return c; };
const auHasard = <T>(t: T[]) => t[Math.floor(Math.random() * t.length)];
const dans = (ms: number) => new Date(Date.now() + ms).toISOString();

// ---------------------------------------------------------------- Questions

// Rap : les fans Deezer, déjà en base pour les jeux en chaîne (mis à jour quand les artistes sont joués).
function fans(n: number) {
  if (n >= 1e6) return `${(n / 1e6).toFixed(1).replace(".", ",").replace(",0", "")} M fans`;
  return `${Math.round(n / 1000)} k fans`;
}
async function familleRap(): Promise<Famille> {
  const { data } = await admin.from("chaine_elements").select("nom, popularite, image").eq("jeu", "rap")
    .gte("popularite", 500_000).not("image", "is", null).order("popularite", { ascending: false }).limit(150);
  const vus = new Set<string>();
  const elements: Element[] = [];
  for (const e of data ?? []) {
    if (vus.has(e.nom)) continue;
    vus.add(e.nom);
    elements.push({ nom: e.nom, valeur: Number(e.popularite), affichage: fans(Number(e.popularite)), image: e.image } as any);
  }
  return { theme: "rap", question: "Qui a le plus de fans sur Deezer ?", unite: "nombre", elements };
}

// Plus on avance, plus les deux chiffres sont proches.
function ecartSuffisant(f: Famille, x: Element, y: Element, rang: number) {
  if (x.valeur === y.valeur) return false;
  if (f.unite === "date") {
    const jours = Math.abs(x.valeur - y.valeur) / 86_400_000;
    const min = rang < 5 ? 3650 : rang < 15 ? 1500 : rang < 30 ? 500 : 90;
    return jours >= min;
  }
  const grand = Math.max(x.valeur, y.valeur), petit = Math.min(x.valeur, y.valeur);
  const rapport = petit <= 0 ? Infinity : grand / petit;
  const min = rang < 5 ? 1.8 : rang < 15 ? 1.35 : rang < 30 ? 1.18 : 1.1;
  return rapport >= min;
}

const carte = (e: Element): Carte => ({ nom: e.nom, image: (e as any).image, emoji: e.emoji, detail: e.detail, valeur: e.valeur, affichage: e.affichage });

function genererQuestions(theme: string, rap: Famille | null): Question[] {
  const parTheme: Record<string, Famille[]> = {
    rap: rap && rap.elements.length >= 4 ? [rap] : [],
    ages: [AGES],
    geo: [PAYS, VILLES],
    argent: [TRANSFERTS, PRIX_SORTIE, BOX_OFFICE],
  };
  const themes = theme === "melange" ? Object.keys(parTheme).filter((t) => parTheme[t].length) : [theme];
  const questions: Question[] = [];
  const pairesVues = new Set<string>();
  const recents: string[] = [];          // éléments des 3 dernières questions : on évite de les revoir tout de suite
  for (let rang = 0; rang < NB_QUESTIONS; rang++) {
    let trouvee: Question | null = null;
    for (let essai = 0; essai < 300 && !trouvee; essai++) {
      const t = auHasard(themes);
      const familles = parTheme[t];
      if (!familles?.length) continue;
      const f = auHasard(familles);
      const [x, y] = melanger(f.elements).slice(0, 2);
      if (!x || !y) continue;
      const cle = [f.question, x.nom, y.nom].sort().join("|");
      const relache = essai > 200;     // plus rien de neuf : on accepte un écart plus petit ou une paire déjà vue
      if (!relache && (pairesVues.has(cle) || recents.includes(x.nom) || recents.includes(y.nom))) continue;
      if (!ecartSuffisant(f, x, y, relache ? 99 : rang)) continue;
      pairesVues.add(cle);
      const aGagne = f.unite === "date" ? x.valeur < y.valeur : x.valeur > y.valeur;
      trouvee = { theme: t, texte: f.question, unite: f.unite, a: carte(x), b: carte(y), bonne: aGagne ? "a" : "b" };
    }
    if (!trouvee) break;
    questions.push(trouvee);
    recents.push(trouvee.a.nom, trouvee.b.nom);
    while (recents.length > 6) recents.shift();
  }
  return questions;
}

// Ce que tout le monde voit pendant la question : sans les chiffres.
const sansChiffres = (q: Question) => ({
  theme: q.theme, texte: q.texte,
  a: { nom: q.a.nom, image: q.a.image, emoji: q.a.emoji, detail: q.a.detail },
  b: { nom: q.b.nom, image: q.b.image, emoji: q.b.emoji, detail: q.b.detail },
});

// ---------------------------------------------------------------- Lecture / écriture

async function charger(id: string) {
  const { data } = await admin.from("pm_parties").select("*").eq("id", id).maybeSingle();
  if (!data) refuser("Partie introuvable.");
  return data;
}
async function secrets(id: string) {
  const { data } = await admin.from("pm_secrets").select("*").eq("partie_id", id).maybeSingle();
  return data ?? { questions: [], choix: {} };
}

async function modifier(id: string, calcul: (p: any) => Promise<Record<string, unknown> | null>) {
  for (let essai = 0; essai < 6; essai++) {
    const p = await charger(id);
    const changements = await calcul(p);
    if (!changements) return p;
    const { data } = await admin.from("pm_parties")
      .update({ ...changements, version: p.version + 1, maj_le: new Date().toISOString() })
      .eq("id", id).eq("version", p.version).select().maybeSingle();
    if (data) return data;
  }
  refuser("La partie vient de bouger, réessaie.");
}

// ---------------------------------------------------------------- Déroulé

const enVie = (joueurs: Joueur[]) => joueurs.filter((j) => j.vies > 0);

function question(questions: Question[], numero: number) {
  const debut = Date.now() + DECOMPTE_MS;
  return {
    statut: "question", numero_q: numero, question: sansChiffres(questions[numero - 1]), ont_repondu: [], revelation: null,
    debut: new Date(debut).toISOString(), fin_phase: new Date(debut + QUESTION_SECONDES * 1000).toISOString(),
    dernier_evenement: `Question ${numero}`,
  };
}

// Fin de la question : bonnes réponses, vies perdues, puis révélation.
function reveler(x: any, s: any) {
  const q: Question = s.questions[x.numero_q - 1];
  // Réponses rangées par « numéro de question:joueur » : une réponse tardive ne peut pas compter pour la suivante.
  const choix: Record<string, string> = {};
  for (const j of x.joueurs) { const c = s.choix?.[`${x.numero_q}:${j.id}`]; if (c) choix[j.id] = c; }
  const bons: string[] = [];
  const joueurs: Joueur[] = x.joueurs.map((j: Joueur) => {
    if (j.vies <= 0) return j;
    if (choix[j.id] === q.bonne) { bons.push(j.id); return { ...j, score: j.score + 1 }; }
    const vies = j.vies - 1;
    return { ...j, vies, mort_a: vies <= 0 ? x.numero_q : j.mort_a ?? null };
  });
  const gagnant = q.bonne === "a" ? q.a : q.b;
  const historique = [...x.historique, {
    numero: x.numero_q, texte: q.texte, bonne: q.bonne, bons,
    a: { nom: q.a.nom, affichage: q.a.affichage, emoji: q.a.emoji, image: q.a.image },
    b: { nom: q.b.nom, affichage: q.b.affichage, emoji: q.b.emoji, image: q.b.image },
  }].slice(-40);
  const nb = x.joueurs.filter((j: Joueur) => j.vies > 0).length;
  return {
    statut: "revelation", joueurs, historique, fin_phase: dans(REVELATION_SECONDES * 1000),
    revelation: { a: q.a.affichage, b: q.b.affichage, valeur_a: q.a.valeur, valeur_b: q.b.valeur, unite: q.unite, bonne: q.bonne, choix },
    dernier_evenement: nb === 1 ? (bons.length ? "Bien vu !" : "Raté…") :
      bons.length === 0 ? `Personne n'a trouvé : c'était ${gagnant.nom}.` : `${bons.length} sur ${nb} ont trouvé : ${gagnant.nom}.`,
  };
}

// Après la révélation : question suivante, ou fin quand il ne reste qu'un joueur (ou plus personne).
function suite(x: any, s: any) {
  const joueurs: Joueur[] = x.joueurs;
  const vivants = enVie(joueurs);
  const multi = joueurs.length > 1;
  const fini = multi ? vivants.length <= 1 : vivants.length === 0;
  if (fini || x.numero_q >= s.questions.length) {
    // Gagnant : le dernier en vie ; si les derniers sont tombés ensemble, le meilleur score d'entre eux.
    let gagnants: Joueur[] = vivants;
    if (multi && !vivants.length) {
      const dernier = Math.max(...joueurs.map((j) => j.mort_a ?? 0));
      const tombes = joueurs.filter((j) => j.mort_a === dernier);
      const meilleur = Math.max(...tombes.map((j) => j.score));
      gagnants = tombes.filter((j) => j.score === meilleur);
    }
    const ids = new Set(gagnants.map((j) => j.id));
    const final = joueurs.map((j) => ({ ...j, gagne: multi && ids.has(j.id) }));
    const evenement = !multi ? `Partie terminée : ${joueurs[0].score} bonne${joueurs[0].score > 1 ? "s" : ""} réponse${joueurs[0].score > 1 ? "s" : ""}.`
      : gagnants.length === 1 ? `${gagnants[0].pseudo} gagne !` : `Égalité entre ${gagnants.map((j) => j.pseudo).join(" et ")} !`;
    return { statut: "finie", joueurs: final, fin_phase: null, debut: null, question: null, dernier_evenement: evenement };
  }
  return question(s.questions, x.numero_q + 1);
}

// ---------------------------------------------------------------- Actions

async function traiter(action: string, corps: any, moi: Joueur) {
  switch (action) {
    case "creer": {
      for (let essai = 0; essai < 5; essai++) {
        const code = Array.from({ length: 4 }, () => "ABCDEFGHJKLMNPQRSTUVWXYZ"[Math.floor(Math.random() * 24)]).join("");
        const { data, error } = await admin.from("pm_parties")
          .insert({ code, hote: moi.id, joueurs: [moi], dernier_evenement: `${moi.pseudo} a créé la partie.` }).select().single();
        if (!error) { await admin.from("pm_secrets").insert({ partie_id: data.id }); return { partie: data }; }
      }
      refuser("Impossible de créer la partie.");
    }

    case "rejoindre": {
      const code = String(corps.code ?? "").trim().toUpperCase();
      const { data: p } = await admin.from("pm_parties").select("id").eq("code", code).maybeSingle();
      if (!p) refuser("Aucune partie avec ce code.");
      return {
        partie: await modifier(p!.id, async (x) => {
          if (x.joueurs.some((j: Joueur) => j.id === moi.id)) return null;
          if (x.statut !== "salon") refuser("La partie a déjà commencé.");
          if (x.joueurs.length >= MAX_JOUEURS) refuser("La partie est pleine.");
          return { joueurs: [...x.joueurs, moi], dernier_evenement: `${moi.pseudo} a rejoint.` };
        }),
      };
    }

    case "quitter": {
      const p = await charger(corps.id);
      if (p.statut !== "salon" && p.statut !== "finie") refuser("On ne quitte pas une partie en cours.");
      const reste = p.joueurs.filter((j: Joueur) => j.id !== moi.id);
      if (!reste.length) { await admin.from("pm_parties").delete().eq("id", p.id); return { ok: true }; }
      await modifier(p.id, async (x) => {
        const joueurs = x.joueurs.filter((j: Joueur) => j.id !== moi.id);
        return { joueurs, hote: x.hote === moi.id ? joueurs[0].id : x.hote, dernier_evenement: `${moi.pseudo} est parti.` };
      });
      return { ok: true };
    }

    case "reglages": {
      return {
        partie: await modifier(corps.id, async (x) => {
          if (x.hote !== moi.id) refuser("Seul l'hôte change les réglages.");
          if (x.statut !== "salon") refuser("La partie a déjà commencé.");
          return { reglages: { theme: THEMES.includes(corps.theme) ? corps.theme : x.reglages.theme } };
        }),
      };
    }

    case "lancer": {
      const avant = await charger(corps.id);
      if (avant.hote !== moi.id) refuser("Seul l'hôte peut lancer.");
      if (avant.statut !== "salon") refuser("La partie est déjà lancée.");
      const theme = avant.reglages.theme;
      const rap = theme === "rap" || theme === "melange" ? await familleRap().catch(() => null) : null;
      const questions = genererQuestions(theme, rap);
      if (questions.length < 5) refuser("Impossible de préparer les questions. Réessaie.");
      await admin.from("pm_secrets").update({ questions, choix: {} }).eq("partie_id", avant.id);
      return {
        partie: await modifier(avant.id, async (x) => {
          if (x.statut !== "salon") refuser("La partie est déjà lancée.");
          return {
            ...question(questions, 1), historique: [], numero: x.numero + 1,
            joueurs: x.joueurs.map((j: Joueur) => ({ id: j.id, pseudo: j.pseudo, vies: VIES, score: 0, mort_a: null, gagne: false })),
          };
        }),
      };
    }

    case "repondre": {
      const choix = corps.choix === "a" || corps.choix === "b" ? corps.choix : refuser("Choisis une des deux cartes.");
      const avant = await charger(corps.id);
      if (avant.statut !== "question") refuser("Pas de question en cours.");
      const mien = avant.joueurs.find((j: Joueur) => j.id === moi.id);
      if (!mien) refuser("Tu ne joues pas dans cette partie.");
      if (mien.vies <= 0) refuser("Tu es éliminé : regarde les autres finir !");
      if (Date.now() < new Date(avant.debut).getTime() - 300) refuser("Attends le top départ !");
      if (Date.now() > new Date(avant.fin_phase).getTime() + MARGE_MS) refuser("Trop tard !");
      // Une seule réponse par question, enregistrée à part pour que personne ne la voie avant la fin.
      const { data: ok } = await admin.rpc("pm_enregistrer_choix", { p_partie: avant.id, p_cle: `${avant.numero_q}:${moi.id}`, p_choix: choix });
      if (!ok) refuser("Tu as déjà répondu.");
      const partie = await modifier(avant.id, async (x) => {
        if (x.statut !== "question" || x.numero_q !== avant.numero_q) return null;
        const ontRepondu = [...new Set<string>([...x.ont_repondu, moi.id])];
        if (enVie(x.joueurs).every((j) => ontRepondu.includes(j.id))) return { ont_repondu: ontRepondu, ...reveler(x, await secrets(x.id)) };
        return { ont_repondu: ontRepondu };
      });
      return { partie, choix };
    }

    case "temps": {
      const avant = await charger(corps.id);
      if (!["question", "revelation"].includes(avant.statut) || Date.now() < new Date(avant.fin_phase).getTime() + GRACE_MS) return { partie: avant };
      const s = await secrets(avant.id);
      const partie = await modifier(avant.id, async (x) => {
        if (x.statut !== avant.statut || x.numero_q !== avant.numero_q || Date.now() < new Date(x.fin_phase).getTime() + GRACE_MS) return null;
        if (x.statut === "question") return reveler(x, await secrets(x.id));
        return suite(x, s);
      });
      return { partie };
    }

    case "rejouer": {
      return {
        partie: await modifier(corps.id, async (x) => {
          if (x.hote !== moi.id) refuser("Seul l'hôte peut relancer.");
          if (x.statut !== "finie") refuser("La partie n'est pas finie.");
          return {
            statut: "salon", numero_q: 0, question: null, ont_repondu: [], revelation: null, historique: [], debut: null, fin_phase: null,
            joueurs: x.joueurs.map((j: Joueur) => ({ id: j.id, pseudo: j.pseudo, vies: VIES, score: 0 })),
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
    const resultat = await traiter(String(corps.action ?? ""), corps, { id: profil.id, pseudo: profil.pseudo, vies: VIES, score: 0 });
    return reponse({ ok: true, ...resultat });
  } catch (e) {
    if (e instanceof ErreurJeu) return reponse({ erreur: e.message });
    console.error(e);
    return reponse({ erreur: "Erreur serveur, réessaie." });
  }
});

export { genererQuestions, reveler, suite };
