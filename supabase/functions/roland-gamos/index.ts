// Fonction serveur du jeu Roland Gamos : c'est elle seule qui modifie les parties.
// Le site l'appelle avec { action, ... } ; elle répond toujours en 200 avec { ok } ou { erreur }.
import { createClient } from "npm:@supabase/supabase-js@2";

const TOUR_SECONDES = 30;   // temps pour trouver un feat
const VOTE_SECONDES = 20;   // temps pour voter quand Deezer ne trouve pas
const MARGE_MS = 2500;      // tolérance réseau
const MAX_JOUEURS = 8;

const ARTISTES_DE_DEPART = [
  "Booba", "Ninho", "Jul", "SCH", "Niska", "Damso", "Gazo", "Kaaris", "Rohff",
  "Soprano", "Nekfeu", "Orelsan", "Lacrim", "Hamza", "Tiakola", "Werenoi",
  "Leto", "Koba LaD", "Naps", "Alonzo", "Kalash Criminel", "Dinos", "Gims",
];

const CORS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

const admin = createClient(
  Deno.env.get("SUPABASE_URL")!,
  Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
  { auth: { persistSession: false } },
);

type Artiste = { id: number; nom: string; image: string };
type Joueur = { id: string; pseudo: string; elimine: boolean };

class ErreurJeu extends Error {}
const refuser = (message: string): never => { throw new ErreurJeu(message); };
const reponse = (corps: unknown) =>
  new Response(JSON.stringify(corps), { headers: { ...CORS, "Content-Type": "application/json" } });

// ---------------------------------------------------------------- Deezer

async function deezer(chemin: string) {
  const controle = new AbortController();
  const minuteur = setTimeout(() => controle.abort(), 6000);
  try {
    const r = await fetch("https://api.deezer.com" + chemin, { signal: controle.signal });
    const json = await r.json();
    if (json?.error) throw new Error(json.error.message || "erreur Deezer");
    return json;
  } finally {
    clearTimeout(minuteur);
  }
}

const versArtiste = (a: any): Artiste => ({ id: Number(a.id), nom: String(a.name), image: a.picture_medium || a.picture || "" });

const normaliser = (s: string) =>
  s.toLowerCase().normalize("NFD").replace(/[̀-ͯ]/g, "").replace(/[^a-z0-9]+/g, " ").trim();

function titreCiteArtiste(titre: string, nom: string) {
  const t = ` ${normaliser(titre)} `;
  const n = normaliser(nom);
  return n.length > 0 && /\b(feat|ft|featuring|with|avec)\b/.test(t) && t.includes(` ${n} `);
}

// Cherche un morceau où les deux artistes apparaissent.
async function verifierFeat(a: Artiste, b: Artiste): Promise<{ ok: boolean; source?: string; exemple?: string; panne?: boolean }> {
  const [lo, hi] = a.id < b.id ? [a, b] : [b, a];
  const { data: deja } = await admin.from("rg_feats").select("exemple, source").eq("a", lo.id).eq("b", hi.id).maybeSingle();
  if (deja) return { ok: true, source: "base", exemple: deja.exemple ?? undefined };

  const requetes = [
    `${a.nom} ${b.nom}`,
    `artist:"${a.nom}" ${b.nom}`,
    `artist:"${b.nom}" ${a.nom}`,
  ];
  const candidats = new Map<number, any>();
  let pannes = 0;
  for (const q of requetes) {
    try {
      const r = await deezer(`/search?q=${encodeURIComponent(q)}&limit=50`);
      for (const t of r.data ?? []) {
        const principal = Number(t.artist?.id);
        if (principal !== a.id && principal !== b.id) continue;
        const autre = principal === a.id ? b : a;
        if (titreCiteArtiste(t.title ?? "", autre.nom)) {
          await memoriser(a, b, "deezer", t.title);
          return { ok: true, source: "deezer", exemple: t.title };
        }
        candidats.set(Number(t.id), t);
      }
    } catch { pannes++; }
    if (candidats.size >= 15) break;
  }

  // Vérifie les artistes invités de chaque morceau candidat.
  const liste = [...candidats.values()].slice(0, 15);
  const details = await Promise.allSettled(liste.map((t) => deezer(`/track/${t.id}`)));
  for (const d of details) {
    if (d.status !== "fulfilled") { pannes++; continue; }
    const ids = new Set<number>((d.value.contributors ?? []).map((c: any) => Number(c.id)));
    ids.add(Number(d.value.artist?.id));
    if (ids.has(a.id) && ids.has(b.id)) {
      await memoriser(a, b, "deezer", d.value.title);
      return { ok: true, source: "deezer", exemple: d.value.title };
    }
  }
  return { ok: false, panne: pannes >= requetes.length };
}

async function memoriser(a: Artiste, b: Artiste, source: string, exemple?: string) {
  const [lo, hi] = a.id < b.id ? [a, b] : [b, a];
  await admin.from("rg_feats").upsert({ a: lo.id, b: hi.id, nom_a: lo.nom, nom_b: hi.nom, source, exemple: exemple ?? null });
}

// ---------------------------------------------------------------- Parties

async function charger(id: string) {
  const { data } = await admin.from("rg_parties").select("*").eq("id", id).maybeSingle();
  if (!data) refuser("Partie introuvable.");
  return data;
}

async function enregistrer(partie: any, changements: Record<string, unknown>) {
  const { data, error } = await admin.from("rg_parties")
    .update({ ...changements, version: partie.version + 1, maj_le: new Date().toISOString() })
    .eq("id", partie.id).eq("version", partie.version)
    .select().maybeSingle();
  if (error) refuser("Erreur serveur, réessaie.");
  if (!data) refuser("La partie vient de bouger, réessaie.");
  return data;
}

const dansSecondes = (s: number) => new Date(Date.now() + s * 1000).toISOString();
const vivants = (joueurs: Joueur[]) => joueurs.filter((j) => !j.elimine);

function prochainVivant(joueurs: Joueur[], depuis: number) {
  for (let k = 1; k <= joueurs.length; k++) {
    const i = (depuis + k) % joueurs.length;
    if (!joueurs[i].elimine) return i;
  }
  return depuis;
}

// Élimine le joueur qui devait jouer, puis passe au suivant ou termine la partie.
function eliminerEtAvancer(partie: any, motif: string) {
  const joueurs: Joueur[] = structuredClone(partie.joueurs);
  const perdant = joueurs[partie.tour];
  perdant.elimine = true;
  const restants = vivants(joueurs);
  if (restants.length <= 1) {
    return {
      joueurs, vote: null, fin_tour: null, statut: "finie", gagnant: restants[0]?.id ?? null,
      dernier_evenement: `${perdant.pseudo} est éliminé (${motif}). ${restants[0]?.pseudo ?? "Personne"} gagne !`,
    };
  }
  return {
    joueurs, vote: null, tour: prochainVivant(joueurs, partie.tour), fin_tour: dansSecondes(TOUR_SECONDES),
    dernier_evenement: `${perdant.pseudo} est éliminé (${motif}).`,
  };
}

function validerEtAvancer(partie: any, artiste: Artiste, source: string, exemple?: string) {
  const joueur: Joueur = partie.joueurs[partie.tour];
  const chaine = [...partie.chaine, { artiste, par: joueur.id, pseudo: joueur.pseudo, source, exemple: exemple ?? null }];
  return {
    chaine, vote: null, tour: prochainVivant(partie.joueurs, partie.tour), fin_tour: dansSecondes(TOUR_SECONDES),
    dernier_evenement: `${joueur.pseudo} enchaîne avec ${artiste.nom}` + (exemple ? ` (« ${exemple} »)` : source === "vote" ? " (validé au vote)" : ""),
  };
}

async function resoudreVote(partie: any) {
  const votes = Object.values(partie.vote.votes ?? {}) as boolean[];
  const oui = votes.filter((v) => v).length;
  const non = votes.length - oui;
  if (oui > non) {
    await memoriser(partie.chaine.at(-1).artiste, partie.vote.artiste, "vote");
    return enregistrer(partie, validerEtAvancer(partie, partie.vote.artiste, "vote"));
  }
  return enregistrer(partie, eliminerEtAvancer(partie, `feat refusé au vote avec ${partie.vote.artiste.nom}`));
}

function codeAleatoire() {
  const lettres = "ABCDEFGHJKLMNPQRSTUVWXYZ";
  return Array.from({ length: 4 }, () => lettres[Math.floor(Math.random() * lettres.length)]).join("");
}

function melanger<T>(t: T[]) {
  const c = [...t];
  for (let i = c.length - 1; i > 0; i--) { const j = Math.floor(Math.random() * (i + 1)); [c[i], c[j]] = [c[j], c[i]]; }
  return c;
}

// ---------------------------------------------------------------- Actions

async function traiter(action: string, corps: any, moi: Joueur) {
  switch (action) {
    case "chercher": {
      const q = String(corps.q ?? "").trim();
      if (q.length < 2) return { artistes: [] };
      const r = await deezer(`/search/artist?q=${encodeURIComponent(q)}&limit=6`);
      return { artistes: (r.data ?? []).map((a: any) => ({ ...versArtiste(a), fans: a.nb_fan })) };
    }

    case "creer": {
      for (let essai = 0; essai < 5; essai++) {
        const { data, error } = await admin.from("rg_parties")
          .insert({ code: codeAleatoire(), hote: moi.id, joueurs: [moi], dernier_evenement: `${moi.pseudo} a créé la partie.` })
          .select().single();
        if (!error) return { partie: data };
      }
      refuser("Impossible de créer la partie.");
    }

    case "rejoindre": {
      const code = String(corps.code ?? "").trim().toUpperCase();
      const { data: partie } = await admin.from("rg_parties").select("*").eq("code", code).maybeSingle();
      if (!partie) refuser("Aucune partie avec ce code.");
      if (partie.joueurs.some((j: Joueur) => j.id === moi.id)) return { partie };
      if (partie.statut !== "salon") refuser("La partie a déjà commencé.");
      if (partie.joueurs.length >= MAX_JOUEURS) refuser("La partie est pleine.");
      return { partie: await enregistrer(partie, { joueurs: [...partie.joueurs, moi], dernier_evenement: `${moi.pseudo} a rejoint.` }) };
    }

    case "quitter": {
      const partie = await charger(corps.id);
      if (partie.statut !== "salon") refuser("On ne quitte pas une partie en cours.");
      const joueurs = partie.joueurs.filter((j: Joueur) => j.id !== moi.id);
      if (joueurs.length === 0) { await admin.from("rg_parties").delete().eq("id", partie.id); return { ok: true }; }
      const hote = partie.hote === moi.id ? joueurs[0].id : partie.hote;
      await enregistrer(partie, { joueurs, hote, dernier_evenement: `${moi.pseudo} est parti.` });
      return { ok: true };
    }

    case "lancer": {
      const partie = await charger(corps.id);
      if (partie.hote !== moi.id) refuser("Seul l'hôte peut lancer.");
      if (partie.statut !== "salon") refuser("La partie est déjà lancée.");
      if (partie.joueurs.length < 2) refuser("Il faut au moins 2 joueurs.");
      const nom = ARTISTES_DE_DEPART[Math.floor(Math.random() * ARTISTES_DE_DEPART.length)];
      const r = await deezer(`/search/artist?q=${encodeURIComponent(nom)}&limit=1`);
      if (!r.data?.length) refuser("Deezer ne répond pas, réessaie.");
      const depart = versArtiste(r.data[0]);
      return {
        partie: await enregistrer(partie, {
          statut: "en_cours",
          joueurs: melanger<Joueur>(partie.joueurs).map((j: Joueur) => ({ ...j, elimine: false })),
          tour: 0, vote: null, gagnant: null,
          chaine: [{ artiste: depart, par: null, pseudo: null, source: "depart" }],
          fin_tour: dansSecondes(TOUR_SECONDES),
          dernier_evenement: `C'est parti ! Premier artiste : ${depart.nom}.`,
        }),
      };
    }

    case "jouer": {
      const partie = await charger(corps.id);
      if (partie.statut !== "en_cours") refuser("La partie n'est pas en cours.");
      if (partie.vote) refuser("Un vote est en cours.");
      if (partie.joueurs[partie.tour]?.id !== moi.id) refuser("Ce n'est pas ton tour.");
      if (Date.now() > new Date(partie.fin_tour).getTime() + MARGE_MS) refuser("Trop tard !");
      const id = Number(corps.artisteId);
      if (!Number.isFinite(id)) refuser("Choisis un artiste dans la liste.");
      if (partie.chaine.some((m: any) => m.artiste.id === id)) refuser("Déjà cité ! Trouve quelqu'un d'autre.");
      const artiste = versArtiste(await deezer(`/artist/${id}`));
      const precedent: Artiste = partie.chaine.at(-1).artiste;
      const resultat = await verifierFeat(precedent, artiste);
      if (resultat.ok) {
        return { partie: await enregistrer(partie, validerEtAvancer(partie, artiste, resultat.source!, resultat.exemple)) };
      }
      return {
        partie: await enregistrer(partie, {
          vote: { artiste, par: moi.id, pseudo: moi.pseudo, votes: {} },
          fin_tour: dansSecondes(VOTE_SECONDES),
          dernier_evenement: resultat.panne
            ? `Deezer ne répond pas : votez pour ${moi.pseudo} × ${artiste.nom}.`
            : `Aucun feat trouvé entre ${precedent.nom} et ${artiste.nom} : à vous de voter !`,
        }),
      };
    }

    case "voter": {
      const partie = await charger(corps.id);
      if (!partie.vote) refuser("Aucun vote en cours.");
      if (partie.vote.par === moi.id) refuser("Tu ne votes pas pour toi-même.");
      const votant = partie.joueurs.find((j: Joueur) => j.id === moi.id);
      if (!votant || votant.elimine) refuser("Seuls les joueurs encore en jeu votent.");
      if (moi.id in partie.vote.votes) refuser("Tu as déjà voté.");
      const vote = { ...partie.vote, votes: { ...partie.vote.votes, [moi.id]: !!corps.valide } };
      const votants = vivants(partie.joueurs).filter((j) => j.id !== partie.vote.par);
      const maj = await enregistrer(partie, { vote });
      if (votants.every((j) => j.id in vote.votes)) return { partie: await resoudreVote(maj) };
      return { partie: maj };
    }

    case "temps": {
      const partie = await charger(corps.id);
      if (partie.statut !== "en_cours" || Date.now() < new Date(partie.fin_tour).getTime()) return { partie };
      if (partie.vote) return { partie: await resoudreVote(partie) };
      return { partie: await enregistrer(partie, eliminerEtAvancer(partie, "temps écoulé")) };
    }

    case "rejouer": {
      const partie = await charger(corps.id);
      if (partie.hote !== moi.id) refuser("Seul l'hôte peut relancer.");
      if (partie.statut !== "finie") refuser("La partie n'est pas finie.");
      return {
        partie: await enregistrer(partie, {
          statut: "salon", chaine: [], vote: null, gagnant: null, fin_tour: null, tour: 0,
          joueurs: partie.joueurs.map((j: Joueur) => ({ ...j, elimine: false })),
          dernier_evenement: "Nouvelle manche : en attente de l'hôte.",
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
    const resultat = await traiter(String(corps.action ?? ""), corps, { id: profil.id, pseudo: profil.pseudo, elimine: false });
    return reponse({ ok: true, ...resultat });
  } catch (e) {
    if (e instanceof ErreurJeu) return reponse({ erreur: e.message });
    console.error(e);
    return reponse({ erreur: "Erreur serveur, réessaie." });
  }
});
