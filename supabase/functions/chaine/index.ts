// Fonction serveur des jeux "en chaîne" (Roland Gamos pour le rap, Casting pour le cinéma).
// C'est elle seule qui modifie les parties. Le site l'appelle avec { action, ... } ;
// elle répond toujours en 200 avec { ok, ... } ou { erreur }.
import { createClient } from "npm:@supabase/supabase-js@2";
import { revelationAutorisee, chercherRevelation } from "./revelation.mjs";

const TOUR_SECONDES = 30;   // temps pour trouver un lien
const VOTE_SECONDES = 20;   // temps pour voter quand la source ne trouve rien
const MARGE_MS = 2500;      // tolérance réseau pour une réponse envoyée juste avant la fin
const GRACE_MS = 1000;      // on attend 1 s après la fin affichée avant d'éliminer
const MAX_JOUEURS = 8;
const AGENT = "BouffonsGames/1.0 (https://bouffonsgames.github.io/)";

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

type Maillon = { id: string; nom: string; image: string; detail?: string; popularite?: number };
type Joueur = { id: string; pseudo: string; elimine: boolean };
type Verdict = { ok: boolean; source?: string; oeuvres?: string[]; panne?: boolean };
type Jeu = {
  departs: string[];
  chercher: (q: string) => Promise<Maillon[]>;
  resoudre: (id: string) => Promise<Maillon>;
  verifier: (a: Maillon, b: Maillon) => Promise<Verdict>;
  aucunLien: (a: Maillon, b: Maillon) => string;
};

class ErreurJeu extends Error {}
const refuser = (message: string): never => { throw new ErreurJeu(message); };
// Chaque réponse donne l'heure du serveur : les pages s'en servent pour caler leur minuteur.
const reponse = (corps: any) =>
  new Response(JSON.stringify({ ...corps, maintenant: Date.now() }), { headers: { ...CORS, "Content-Type": "application/json" } });

async function lireJson(url: string, delai = 7000) {
  const controle = new AbortController();
  const minuteur = setTimeout(() => controle.abort(), delai);
  try {
    const r = await fetch(url, { signal: controle.signal, headers: { "User-Agent": AGENT, "Api-User-Agent": AGENT } });
    if (!r.ok) throw new Error("HTTP " + r.status);
    return await r.json();
  } finally {
    clearTimeout(minuteur);
  }
}

const normaliser = (s: string) =>
  s.toLowerCase().normalize("NFD").replace(/[̀-ͯ]/g, "").replace(/[^a-z0-9]+/g, " ").trim();

// ---------------------------------------------------------------- Cache des liens validés

async function dejaConnu(jeu: string, a: Maillon, b: Maillon): Promise<string[] | null> {
  const [lo, hi] = a.id < b.id ? [a, b] : [b, a];
  // Seuls les liens vérifiés par une source (Deezer, Apple Music, MusicBrainz, Wikidata) comptent : un lien accepté au vote n'est jamais réutilisé.
  const { data } = await admin.from("chaine_liens").select("exemple, oeuvres").eq("jeu", jeu).eq("a", lo.id).eq("b", hi.id)
    .neq("source", "vote").maybeSingle();
  if (!data) return null;
  return Array.isArray(data.oeuvres) ? data.oeuvres : data.exemple ? [data.exemple] : [];
}

async function memoriser(jeu: string, a: Maillon, b: Maillon, source: string, oeuvres: string[] = []) {
  const [lo, hi] = a.id < b.id ? [a, b] : [b, a];
  await admin.from("chaine_liens").upsert({
    jeu, a: lo.id, b: hi.id, nom_a: lo.nom, nom_b: hi.nom, source,
    exemple: oeuvres[0] ?? null, oeuvres: oeuvres.length ? oeuvres : null,
  });
}

// ---------------------------------------------------------------- Notre base d'acteurs / d'artistes
// Tout ce qui a été trouvé une fois sur Deezer ou Wikidata est gardé ici : la fois suivante, c'est instantané.

async function garderElements(jeu: string, elements: Maillon[]) {
  if (!elements.length) return;
  // La popularité n'est envoyée que si on la connaît (sinon on garde celle déjà en base).
  const avecPopularite = elements.every((e) => typeof e.popularite === "number");
  await admin.from("chaine_elements").upsert(elements.map((e) => ({
    jeu, id: e.id, nom: e.nom, nom_norm: normaliser(e.nom), image: e.image ?? "", detail: e.detail ?? "",
    maj_le: new Date().toISOString(), ...(avecPopularite ? { popularite: e.popularite } : {}),
  })), { onConflict: "jeu,id" });
}

async function chercherDansLaBase(jeu: string, q: string): Promise<Maillon[]> {
  const n = normaliser(q);
  if (n.length < 2) return [];
  const { data } = await admin.rpc("rechercher_noms", { p_jeu: jeu, p_q: n, p_limite: 6 });
  return (data ?? []).map((e: any) => ({ id: e.id, nom: e.nom, image: e.image, detail: e.detail }));
}

async function lireDansLaBase(jeu: string, id: string): Promise<Maillon | null> {
  const { data } = await admin.from("chaine_elements").select("id, nom, image, detail").eq("jeu", jeu).eq("id", id).maybeSingle();
  return data ?? null;
}

// ---------------------------------------------------------------- Rap (Deezer)

async function deezer(chemin: string) {
  const json = await lireJson("https://api.deezer.com" + chemin, 6000);
  if (json?.error) throw new Error(json.error.message || "erreur Deezer");
  return json;
}

const versRappeur = (a: any): Maillon => ({
  id: String(a.id), nom: String(a.name), image: a.picture_medium || a.picture || "",
  detail: `${Number(a.nb_fan || 0).toLocaleString("fr-FR")} fans`,
  popularite: Number(a.nb_fan || 0),
});

function titreCite(titre: string, nom: string) {
  const t = ` ${normaliser(titre)} `;
  const n = normaliser(nom);
  return n.length > 0 && /\b(feat|ft|featuring|with|avec)\b/.test(t) && t.includes(` ${n} `);
}

// Tous les morceaux où les deux artistes apparaissent (titre « feat. X » ou artistes invités du morceau).
// Les doublons (version clean / explicit, réédition…) sont fusionnés.
const sansFeat = (titre: string) =>
  normaliser(String(titre).replace(/\s*[([][^)\]]*\b(feat|ft|featuring|with|avec)\b[^)\]]*[)\]]/gi, ""));

async function verifierFeat(a: Maillon, b: Maillon): Promise<Verdict> {
  const requetes = [`${a.nom} ${b.nom}`, `artist:"${a.nom}" ${b.nom}`, `artist:"${b.nom}" ${a.nom}`];
  const reponses = await Promise.allSettled(requetes.map((q) => deezer(`/search?q=${encodeURIComponent(q)}&limit=50`)));
  const titres = new Map<string, string>();
  const ajouter = (titre: string) => { const cle = sansFeat(titre); if (cle && !titres.has(cle)) titres.set(cle, titre); };
  const candidats = new Map<string, any>();
  let pannes = 0;
  for (const rep of reponses) {
    if (rep.status !== "fulfilled") { pannes++; continue; }
    for (const t of rep.value.data ?? []) {
      const principal = String(t.artist?.id);
      if (principal !== a.id && principal !== b.id) continue;
      const autre = principal === a.id ? b : a;
      if (titreCite(t.title ?? "", autre.nom)) ajouter(t.title);
      else candidats.set(String(t.id), t);
    }
  }
  // Morceaux sans « feat » dans le titre : on regarde les artistes invités.
  const aVerifier = [...candidats.values()].filter((t) => !titres.has(sansFeat(t.title ?? ""))).slice(0, 20);
  const details = await Promise.allSettled(aVerifier.map((t) => deezer(`/track/${t.id}`)));
  for (const d of details) {
    if (d.status !== "fulfilled") continue;
    const ids = new Set<string>((d.value.contributors ?? []).map((c: any) => String(c.id)));
    ids.add(String(d.value.artist?.id));
    if (ids.has(a.id) && ids.has(b.id)) ajouter(d.value.title);
  }
  if (titres.size) return { ok: true, source: "deezer", oeuvres: [...titres.values()] };
  // Rien sur Deezer : on cherche dans d'autres bases gratuites et fiables (sans clé ni compte).
  const [apple, mb] = await Promise.allSettled([featAppleMusic(a, b), featMusicBrainz(a, b)]);
  for (const [r, source] of [[apple, "apple-music"], [mb, "musicbrainz"]] as const) {
    if (r.status === "fulfilled" && r.value.length) return { ok: true, source, oeuvres: r.value };
  }
  const toutesEnPanne = pannes >= requetes.length && apple.status === "rejected" && mb.status === "rejected";
  return { ok: false, panne: toutesEnPanne };
}

// ---------------------------------------------------------------- Autres bases (sans clé)

// Noms crédités sur un morceau : « Ninho & Niska », « Jul, SCH », « Titre (feat. Naps) », « A x B »…
const SEPARATEURS = /\s*(?:,|&|\+|\/|\bx\b|\bfeat\.?|\bft\.?|\bfeaturing\b|\bwith\b|\bavec\b|\bet\b|\band\b)\s*/i;
function nomsCredites(...textes: string[]) {
  const noms = new Set<string>();
  for (const texte of textes) {
    if (!texte) continue;
    noms.add(normaliser(texte));
    for (const morceau of texte.split(SEPARATEURS)) { const n = normaliser(morceau); if (n) noms.add(n); }
  }
  return noms;
}
// Les artistes invités cités dans le titre : « Titre (feat. X & Y) », « Titre [ft. X] », « Titre - feat. X ».
function invitesDuTitre(titre: string) {
  const m = /(?:\(|\[|-)\s*(?:feat\.?|ft\.?|featuring|with|avec)\s+([^)\]]+)/i.exec(titre);
  return m ? m[1] : "";
}
const titreSansInvites = (titre: string) => titre.replace(/\s*[([][^)\]]*\b(feat|ft|featuring|with|avec)\b[^)\]]*[)\]]/gi, "").replace(/\s+-\s+(feat|ft)\.?\s.*$/i, "").trim();
// Un nom crédité correspond à l'artiste (accents, majuscules et ponctuation ignorés ; « Gims » = « Maître Gims »).
function credite(noms: Set<string>, nom: string) {
  const n = normaliser(nom);
  if (!n) return false;
  if (noms.has(n)) return true;
  for (const c of noms) if (n.length >= 4 && c.length >= 4 && (` ${c} `.endsWith(` ${n} `) || ` ${n} `.endsWith(` ${c} `)) && Math.abs(c.length - n.length) <= 7) return true;
  return false;
}
function ajouterTitre(titres: Map<string, string>, titre: string) {
  const propre = titreSansInvites(titre) || titre;
  const cle = normaliser(propre);
  if (cle && !titres.has(cle)) titres.set(cle, propre);
}

// Apple Music (catalogue iTunes) : recherche publique, sans clé.
async function featAppleMusic(a: Maillon, b: Maillon): Promise<string[]> {
  const titres = new Map<string, string>();
  const requetes = [`${a.nom} ${b.nom}`, `${b.nom} ${a.nom}`];
  const reponses = await Promise.allSettled(requetes.map((q) =>
    lireJson(`https://itunes.apple.com/search?term=${encodeURIComponent(q)}&media=music&entity=song&limit=50&country=FR`, 5000)));
  if (reponses.every((r) => r.status === "rejected")) throw new Error("Apple Music injoignable");
  for (const r of reponses) {
    if (r.status !== "fulfilled") continue;
    for (const t of r.value?.results ?? []) {
      const titre = String(t.trackName ?? ""), artistes = String(t.artistName ?? "");
      const noms = nomsCredites(artistes, invitesDuTitre(titre));
      if (credite(noms, a.nom) && credite(noms, b.nom)) ajouterTitre(titres, titre);
    }
  }
  return [...titres.values()].slice(0, 8);
}

// MusicBrainz : base musicale collaborative, sans clé (on s'identifie avec un User-Agent).
async function featMusicBrainz(a: Maillon, b: Maillon): Promise<string[]> {
  const guillemets = (n: string) => `"${n.replace(/["\\]/g, " ")}"`;
  const q = `artistname:${guillemets(a.nom)} AND artistname:${guillemets(b.nom)}`;
  const json = await lireJson(`https://musicbrainz.org/ws/2/recording?fmt=json&limit=40&query=${encodeURIComponent(q)}`, 5000);
  const titres = new Map<string, string>();
  for (const r of json?.recordings ?? []) {
    const credits = (r["artist-credit"] ?? []).flatMap((c: any) => [c?.name, c?.artist?.name, ...(c?.artist?.aliases ?? []).map((x: any) => x?.name)]).filter(Boolean);
    const noms = nomsCredites(...credits.map(String), invitesDuTitre(String(r.title ?? "")));
    if (credite(noms, a.nom) && credite(noms, b.nom)) ajouterTitre(titres, String(r.title ?? ""));
  }
  return [...titres.values()].slice(0, 8);
}

const RAP: Jeu = {
  departs: [
    "Booba", "Ninho", "Jul", "SCH", "Niska", "Damso", "Gazo", "Kaaris", "Rohff",
    "Soprano", "Nekfeu", "Orelsan", "Lacrim", "Hamza", "Tiakola", "Werenoi",
    "Leto", "Koba LaD", "Naps", "Alonzo", "Kalash Criminel", "Dinos", "Gims",
    "PNL", "Lomepal", "Vald", "PLK", "La Fouine", "Maes", "Heuss L'enfoiré",
    "Laylow", "Zola", "Josman", "Soolking", "Rim'K", "Sofiane", "Freeze Corleone",
  ],
  chercher: async (q) => ((await deezer(`/search/artist?q=${encodeURIComponent(q)}&limit=6`)).data ?? []).map(versRappeur),
  resoudre: async (id) => {
    if (!/^\d+$/.test(id)) refuser("Choisis un artiste dans la liste.");
    return versRappeur(await deezer(`/artist/${id}`));
  },
  verifier: verifierFeat,
  aucunLien: (a, b) => `Aucun feat trouvé entre ${a.nom} et ${b.nom} : à vous de voter !`,
};

// ---------------------------------------------------------------- Cinéma (Wikidata)

const WIKIDATA = "https://www.wikidata.org/w/api.php?format=json&";
const METIERS_ACTEUR = new Set([
  "Q33999",     // acteur
  "Q10800557",  // acteur de cinéma
  "Q10798782",  // acteur de télévision
  "Q2405480",   // acteur de doublage
  "Q2259451",   // acteur de théâtre
  "Q245068",    // humoriste
  "Q948329",    // acteur de genre
]);

// Nom affiché : français, sinon anglais, sinon le nom « multilingue » de Wikidata.
const libelle = (e: any) => e?.labels?.fr?.value || e?.labels?.en?.value || e?.labels?.mul?.value || "";

const valeurs = (entite: any, propriete: string) =>
  (entite?.claims?.[propriete] ?? []).map((c: any) => c.mainsnak?.datavalue?.value);

function versActeur(e: any): Maillon | null {
  const humain = valeurs(e, "P31").some((v: any) => v?.id === "Q5");
  const acteur = valeurs(e, "P106").some((v: any) => METIERS_ACTEUR.has(v?.id));
  if (!humain || !acteur) return null;
  const photo = valeurs(e, "P18")[0];
  return {
    id: e.id,
    nom: libelle(e) || e.id,
    image: photo ? `https://commons.wikimedia.org/wiki/Special:FilePath/${encodeURIComponent(photo)}?width=300` : "",
    detail: e.descriptions?.fr?.value || e.descriptions?.en?.value || "",
  };
}

async function entites(ids: string[], props = "labels|descriptions|claims") {
  if (!ids.length) return {};
  const r = await lireJson(WIKIDATA + `action=wbgetentities&ids=${ids.join("|")}&props=${props}&languages=fr|en|mul`);
  return r.entities ?? {};
}

// Image principale de la page Wikipédia (affiche d'un film, portrait) quand Wikidata n'a pas de photo.
async function completerImages(elements: Maillon[]) {
  const sans = elements.filter((e) => !e.image);
  if (!sans.length) return elements;
  try {
    const liens = await entites(sans.map((e) => e.id), "sitelinks&sitefilter=enwiki|frwiki");
    const titres: Record<string, string> = {};
    for (const e of sans) { const s = liens[e.id]?.sitelinks; const t = s?.enwiki?.title; if (t) titres[e.id] = t; }
    if (!Object.keys(titres).length) return elements;
    const r = await lireJson(`https://en.wikipedia.org/w/api.php?format=json&action=query&prop=pageimages&piprop=thumbnail` +
      `&pithumbsize=300&pilicense=any&redirects=1&titles=${encodeURIComponent(Object.values(titres).join("|"))}`);
    const versDemande: Record<string, string> = {};
    for (const n of [...(r.query?.normalized ?? []), ...(r.query?.redirects ?? [])]) versDemande[n.to] = versDemande[n.from] ?? n.from;
    const parTitre: Record<string, string> = {};
    for (const page of Object.values(r.query?.pages ?? {}) as any[]) if (page.thumbnail?.source) parTitre[versDemande[page.title] ?? page.title] = page.thumbnail.source;
    for (const e of sans) if (parTitre[titres[e.id]]) e.image = parTitre[titres[e.id]];
  } catch { /* pas grave : on garde la vignette grise */ }
  return elements;
}

async function chercherActeurs(q: string) {
  const r = await lireJson(WIKIDATA + `action=wbsearchentities&search=${encodeURIComponent(q)}&language=fr&uselang=fr&type=item&limit=15`);
  const ids: string[] = (r.search ?? []).map((x: any) => x.id);
  const details = await entites(ids);
  return completerImages(ids.map((id) => versActeur(details[id])).filter((x): x is Maillon => !!x).slice(0, 6));
}

// Tous les films / séries où les deux acteurs apparaissent (hors épisodes isolés et sagas entières).
async function verifierFilm(a: Maillon, b: Maillon): Promise<Verdict> {
  try {
    const recherche = `haswbstatement:P161=${a.id} haswbstatement:P161=${b.id} -haswbstatement:P31=Q21191270 -haswbstatement:P31=Q24856 -haswbstatement:P31=Q13593818`;
    const r = await lireJson(WIKIDATA + `action=query&list=search&srsearch=${encodeURIComponent(recherche)}&srlimit=50`);
    const ids: string[] = (r.query?.search ?? []).map((x: any) => x.title);
    if (!ids.length) return { ok: false };
    const noms = await entites(ids, "labels");
    const titres = ids.map((id) => libelle(noms[id])).filter(Boolean);
    return { ok: true, source: "wikidata", oeuvres: [...new Set<string>(titres)] };
  } catch {
    return { ok: false, panne: true };
  }
}

const CINEMA: Jeu = {
  departs: [
    "Tom Cruise", "Leonardo DiCaprio", "Brad Pitt", "Omar Sy", "Jean Dujardin", "Marion Cotillard",
    "Vincent Cassel", "Jean Reno", "Scarlett Johansson", "Morgan Freeman", "Robert De Niro",
    "Tom Hanks", "Meryl Streep", "Will Smith", "Matt Damon", "Léa Seydoux", "Gilles Lellouche",
    "Christian Clavier", "Ryan Gosling", "Margot Robbie", "Kad Merad", "Audrey Tautou",
    "Jean-Paul Belmondo", "Louis de Funès", "Dany Boon", "José Garcia", "Jamel Debbouze", "Gad Elmaleh",
    "François Cluzet", "Sophie Marceau", "Catherine Deneuve", "Johnny Depp", "Tom Holland", "Robert Downey Jr.",
    "Keanu Reeves", "Denzel Washington", "Samuel L. Jackson", "Angelina Jolie", "Natalie Portman", "Zendaya",
    "Timothée Chalamet", "Dwayne Johnson", "Jackie Chan", "Al Pacino", "Johnny Hallyday",
  ],
  chercher: chercherActeurs,
  resoudre: async (id) => {
    if (!/^Q\d+$/.test(id)) refuser("Choisis un acteur dans la liste.");
    const acteur = versActeur((await entites([id]))[id]);
    if (!acteur) refuser("Ce n'est pas un acteur.");
    return (await completerImages([acteur!]))[0];
  },
  verifier: verifierFilm,
  aucunLien: (a, b) => `Aucun film commun trouvé entre ${a.nom} et ${b.nom} : à vous de voter !`,
};


// ---------------------------------------------------------------- Films (Wikidata) : chaîne de films reliés par un acteur commun

const distribution = (e: any) => new Set<string>(valeurs(e, "P161").map((v: any) => v?.id).filter(Boolean));

// Une œuvre avec une distribution (film, série, téléfilm…), pas une personne.
function versFilm(e: any): Maillon | null {
  if (!e || valeurs(e, "P31").some((v: any) => v?.id === "Q5")) return null;
  if (!distribution(e).size) return null;
  const affiche = valeurs(e, "P18")[0];
  return {
    id: e.id,
    nom: libelle(e) || e.id,
    image: affiche ? `https://commons.wikimedia.org/wiki/Special:FilePath/${encodeURIComponent(affiche)}?width=300` : "",
    detail: e.descriptions?.fr?.value || e.descriptions?.en?.value || "",
  };
}

async function chercherFilms(q: string) {
  const r = await lireJson(WIKIDATA + `action=wbsearchentities&search=${encodeURIComponent(q)}&language=fr&uselang=fr&type=item&limit=15`);
  const ids: string[] = (r.search ?? []).map((x: any) => x.id);
  const details = await entites(ids);
  return completerImages(ids.map((id) => versFilm(details[id])).filter((x): x is Maillon => !!x).slice(0, 6));
}

// Tous les acteurs présents dans les deux films.
async function verifierActeurCommun(a: Maillon, b: Maillon): Promise<Verdict> {
  try {
    const e = await entites([a.id, b.id], "claims");
    const castA = distribution(e[a.id]);
    const communs = [...distribution(e[b.id])].filter((id) => castA.has(id)).slice(0, 50);
    if (!communs.length) return { ok: false };
    const noms = await entites(communs, "labels");
    const acteurs = communs.map((id) => libelle(noms[id])).filter(Boolean);
    return { ok: true, source: "wikidata", oeuvres: [...new Set<string>(acteurs)] };
  } catch {
    return { ok: false, panne: true };
  }
}

const FILMS: Jeu = {
  departs: [
    "Inception", "Titanic", "Intouchables", "Le Dîner de cons", "Avengers: Endgame", "Pulp Fiction",
    "Le Parrain", "Astérix et Obélix : Mission Cléopâtre", "Les Visiteurs", "Interstellar", "Forrest Gump",
    "Oppenheimer", "La Haine", "Bienvenue chez les Ch'tis", "Gladiator", "Matrix", "Barbie", "Le Loup de Wall Street",
    "Taxi", "Le Fabuleux Destin d'Amélie Poulain", "OSS 117 : Le Caire, nid d'espions", "Jurassic Park",
    "Harry Potter à l'école des sorciers", "Le Seigneur des anneaux : La Communauté de l'anneau", "Iron Man",
    "Pirates des Caraïbes : La Malédiction du Black Pearl", "The Dark Knight : Le Chevalier noir", "Retour vers le futur",
    "Joker", "Fight Club", "Les Bronzés", "La Grande Vadrouille", "Avatar", "Spider-Man", "Inglourious Basterds",
  ],
  chercher: chercherFilms,
  resoudre: async (id) => {
    if (!/^Q\d+$/.test(id)) refuser("Choisis un film dans la liste.");
    const film = versFilm((await entites([id]))[id]);
    if (!film) refuser("Ce n'est pas un film.");
    return (await completerImages([film!]))[0];
  },
  verifier: verifierActeurCommun,
  aucunLien: (a, b) => `Aucun acteur commun trouvé entre ${a.nom} et ${b.nom} : à vous de voter !`,
};

const JEUX: Record<string, Jeu> = { rap: RAP, cinema: CINEMA, films: FILMS };

// Point de départ tiré au hasard parmi des noms connus (listes « departs »).
// On le prend dans notre base (instantané, avec photo) ; sinon on le cherche sur la source externe.
async function tirerDepart(nomJeu: string): Promise<Maillon> {
  const jeu = JEUX[nomJeu] ?? RAP;
  for (const nom of melanger(jeu.departs).slice(0, 3)) {
    const [enBase] = await chercherDansLaBase(nomJeu, nom).catch(() => []);
    if (enBase && normaliser(enBase.nom) === normaliser(nom)) return enBase;
    const [dehors] = await jeu.chercher(nom).catch(() => []);
    if (dehors) { await garderElements(nomJeu, [dehors]).catch(() => {}); return dehors; }
  }
  return refuser("La source ne répond pas, réessaie.");
}
const jeuDe = (partie: any) => JEUX[partie.jeu] ?? RAP;

// Completed games only. Cache promises so simultaneous spectators share the lookup.
const revelations = new Map<string, {expiration: number; resultat: Promise<any>}>();
async function revelationFinale(partie: any, moi: Joueur) {
  if (!revelationAutorisee(partie, moi.id)) refuser("La révélation attend la fin du duel final.");
  const cle = partie.id + ":" + partie.version;
  const existante = revelations.get(cle);
  if (existante && existante.expiration > Date.now()) return existante.resultat;
  for (const [k,v] of revelations) if (v.expiration <= Date.now()) revelations.delete(k);
  if (revelations.size >= 100) revelations.delete(revelations.keys().next().value!);
  const resultat = chercherRevelation(partie, moi.id, {
    nomsConnus: RAP.departs, deezer,
    liens: async (id: string) => {
      const {data,error} = await admin.from("chaine_liens").select("jeu,a,b,nom_a,nom_b,source,exemple,oeuvres")
        .eq("jeu","rap").neq("source","vote").or(`a.eq.${id},b.eq.${id}`).limit(1000);
      if (error) throw error; return data ?? [];
    },
    elements: async (ids: string[]) => {
      const {data,error} = await admin.from("chaine_elements").select("id,nom,image,popularite")
        .eq("jeu","rap").in("id",ids);
      if (error) throw error; return data ?? [];
    },
  });
  revelations.set(cle, {expiration:Date.now()+30*60*1000,resultat});
  try { const r = await resultat; if (r.indisponible) revelations.delete(cle); return r; }
  catch(e) { revelations.delete(cle); throw e; }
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

function validerEtAvancer(partie: any, element: Maillon, source: string, oeuvres: string[] = []) {
  const joueur: Joueur = partie.joueurs[partie.tour];
  const { detail: _ignore, ...propre } = element;
  const chaine = [...partie.chaine, {
    artiste: propre, par: joueur.id, pseudo: joueur.pseudo, source, exemple: oeuvres[0] ?? null, oeuvres,
  }];
  const precision = oeuvres.length > 1 ? ` (« ${oeuvres[0]} » et ${oeuvres.length - 1} autre${oeuvres.length > 2 ? "s" : ""})`
    : oeuvres.length === 1 ? ` (« ${oeuvres[0]} »)` : source === "vote" ? " (validé au vote)" : "";
  return {
    chaine, vote: null, tour: prochainVivant(partie.joueurs, partie.tour), fin_tour: dansSecondes(TOUR_SECONDES),
    dernier_evenement: `${joueur.pseudo} enchaîne avec ${element.nom}${precision}`,
  };
}

async function resoudreVote(partie: any) {
  const votes = Object.values(partie.vote.votes ?? {}) as boolean[];
  const oui = votes.filter((v) => v).length;
  const non = votes.length - oui;
  if (oui > non) {
    // Accepté pour ce coup seulement : on ne l'enregistre pas comme un vrai feat (sinon des blagues validées entre potes
    // deviendraient des « feats » acceptés automatiquement dans toutes les parties suivantes).
    return enregistrer(partie, validerEtAvancer(partie, partie.vote.artiste, "vote"));
  }
  return enregistrer(partie, eliminerEtAvancer(partie, `refusé au vote : ${partie.vote.artiste.nom}`));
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
    case "revelation": {
      const partie = await charger(corps.id);
      return revelationFinale(partie, moi);
    }
    // source "base" : notre base seulement (instantané) ; sinon Deezer / Wikidata, et on garde ce qu'on trouve.
    case "chercher": {
      const nomJeu = String(corps.jeu);
      const jeu = JEUX[nomJeu] ?? refuser("Jeu inconnu.");
      const q = String(corps.q ?? "").trim();
      if (q.length < 2) return { resultats: [] };
      if (corps.source === "base") return { resultats: await chercherDansLaBase(nomJeu, q) };
      const resultats = await jeu.chercher(q);
      await garderElements(nomJeu, resultats).catch(() => {});
      return { resultats };
    }

    case "creer": {
      const jeu = String(corps.jeu ?? "rap");
      if (!JEUX[jeu]) refuser("Jeu inconnu.");
      for (let essai = 0; essai < 5; essai++) {
        const { data, error } = await admin.from("rg_parties")
          .insert({ jeu, code: codeAleatoire(), hote: moi.id, joueurs: [moi], dernier_evenement: `${moi.pseudo} a créé la partie.` })
          .select().single();
        if (!error) return { partie: data };
      }
      refuser("Impossible de créer la partie.");
    }

    case "rejoindre": {
      const code = String(corps.code ?? "").trim().toUpperCase();
      const { data: partie } = await admin.from("rg_parties").select("*").eq("code", code).maybeSingle();
      if (!partie) refuser("Aucune partie avec ce code.");
      const jeuxPage: string[] = Array.isArray(corps.jeux) ? corps.jeux : corps.jeu ? [corps.jeu] : [];
      if (jeuxPage.length && !jeuxPage.includes(partie.jeu)) refuser("Ce code est celui d'un autre jeu.");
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
      // Point de départ tiré au hasard parmi des noms connus (sinon le premier pourrait choisir un inconnu).
      const joueurs = melanger<Joueur>(partie.joueurs).map((j: Joueur) => ({ ...j, elimine: false }));
      const { detail: _d, popularite: _p, ...depart } = await tirerDepart(partie.jeu);
      return {
        partie: await enregistrer(partie, {
          statut: "en_cours", joueurs, tour: 0, vote: null, gagnant: null,
          chaine: [{ artiste: depart, par: null, pseudo: null, source: "depart" }],
          fin_tour: dansSecondes(TOUR_SECONDES),
          dernier_evenement: `C'est parti ! On commence avec ${depart.nom}. À ${joueurs[0].pseudo} de jouer.`,
        }),
      };
    }

    case "jouer": {
      const partie = await charger(corps.id);
      if (partie.statut !== "en_cours") refuser("La partie n'est pas en cours.");
      if (partie.vote) refuser("Un vote est en cours.");
      if (partie.joueurs[partie.tour]?.id !== moi.id) refuser("Ce n'est pas ton tour.");
      if (Date.now() > new Date(partie.fin_tour).getTime() + MARGE_MS) refuser("Trop tard !");
      const id = String(corps.artisteId ?? "");
      if (partie.chaine.some((m: any) => String(m.artiste.id) === id)) refuser("Déjà cité ! Trouve quelqu'un d'autre.");
      const jeu = jeuDe(partie);
      // D'abord notre base, sinon la source externe (et on garde le résultat).
      let element = await lireDansLaBase(partie.jeu, id);
      if (!element) { element = await jeu.resoudre(id); await garderElements(partie.jeu, [element]).catch(() => {}); }
      admin.rpc("compter_utilisation", { p_jeu: partie.jeu, p_id: id }).then(() => {}, () => {});

      const precedent: Maillon = { ...partie.chaine.at(-1).artiste, id: String(partie.chaine.at(-1).artiste.id) };

      const connu = await dejaConnu(partie.jeu, precedent, element);
      if (connu) return { partie: await enregistrer(partie, validerEtAvancer(partie, element, "base", connu)) };

      const verdict = await jeu.verifier(precedent, element);
      if (verdict.ok) {
        await memoriser(partie.jeu, precedent, element, verdict.source!, verdict.oeuvres);
        return { partie: await enregistrer(partie, validerEtAvancer(partie, element, verdict.source!, verdict.oeuvres)) };
      }
      const { detail: _ignore, ...propre } = element;
      return {
        partie: await enregistrer(partie, {
          vote: { artiste: propre, par: moi.id, pseudo: moi.pseudo, votes: {} },
          fin_tour: dansSecondes(VOTE_SECONDES),
          dernier_evenement: verdict.panne
            ? `La vérification ne répond pas : votez pour ${precedent.nom} × ${element.nom}.`
            : jeu.aucunLien(precedent, element),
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
      if (partie.statut !== "en_cours" || Date.now() < new Date(partie.fin_tour).getTime() + GRACE_MS) return { partie };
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
