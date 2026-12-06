// Données fixes du jeu Plus ou moins (le thème Rap, lui, lit les fans Deezer dans la base).
// Chaque famille = une question ; on ne compare que des éléments d'une même famille.
// Les chiffres approximatifs ne sont comparés que s'ils sont assez éloignés (voir ECART_MIN dans index.ts).

// album / son : [artiste, titre] pour aller chercher la pochette sur Deezer au lancement de la partie.
// approx : chiffre estimé (pas une source officielle) ; on ne le compare que si l'écart est très net.
export type Element = { nom: string; valeur: number; affichage: string; detail?: string; emoji?: string; image?: string; album?: [string, string]; son?: [string, string]; approx?: boolean };
// unite : "nombre" (le plus grand gagne), "date" et "annee" (le plus ancien gagne).
// rapportMin : écart minimum entre deux chiffres pour cette famille (chiffres approximatifs).
// piegeZero : un élément à 0 peut affronter un élément jusqu'à cette valeur (ex. « aucun Ballon d'Or » contre 1 ou 2).
// bandes : écarts permis (rapport grand/petit) pour les 4 étapes [début, milieu, fin, secours], à la place du calcul automatique.
export type Famille = { theme: string; question: string; unite: "date" | "nombre" | "annee"; elements: Element[]; rapportMin?: number; source?: string; piegeZero?: number; bandes?: [number, number][] };

// ---------------------------------------------------------------- Âge des stars (dates de naissance)
// Dates des personnalités françaises vérifiées une par une.

const ne = (nom: string, date: string, emoji: string): Element => {
  const [a, m, j] = date.split("-").map(Number);
  const mois = ["janv.", "févr.", "mars", "avr.", "mai", "juin", "juil.", "août", "sept.", "oct.", "nov.", "déc."][m - 1];
  return { nom, valeur: Date.UTC(a, m - 1, j), affichage: `${j} ${mois} ${a}`, emoji };
};
const RAP = "🎤", FOOT = "⚽", SPORT = "🏆", ECRAN = "🎬", MUSIQUE = "🎵", NET = "📱", BUSINESS = "💼";

export const AGES: Famille = {
  theme: "celebrites",
  question: "Qui est né en premier ?",
  unite: "date",
  elements: [
    // Rap FR
    ne("Booba", "1976-12-09", RAP), ne("Rohff", "1977-12-15", RAP), ne("Kaaris", "1980-01-30", RAP), ne("La Fouine", "1981-12-25", RAP),
    ne("Jul", "1990-01-14", RAP), ne("Ninho", "1996-04-02", RAP), ne("Niska", "1994-04-06", RAP), ne("SCH", "1993-04-06", RAP),
    ne("Damso", "1992-05-10", RAP), ne("Nekfeu", "1990-04-03", RAP), ne("Orelsan", "1982-08-01", RAP), ne("Gims", "1986-05-06", RAP),
    ne("Soprano", "1979-01-14", RAP), ne("Aya Nakamura", "1995-05-10", MUSIQUE), ne("Lacrim", "1985-04-19", RAP),
    ne("MC Solaar", "1969-03-05", RAP), ne("Oxmo Puccino", "1974-08-03", RAP), ne("Akhenaton", "1968-09-17", RAP),
    ne("JoeyStarr", "1967-10-27", RAP), ne("Diam's", "1980-07-25", RAP), ne("Vald", "1992-07-15", RAP),
    // Rap US
    ne("Eminem", "1972-10-17", RAP), ne("Jay-Z", "1969-12-04", RAP), ne("Drake", "1986-10-24", RAP), ne("Kanye West", "1977-06-08", RAP),
    ne("Snoop Dogg", "1971-10-20", RAP), ne("50 Cent", "1975-07-06", RAP), ne("Kendrick Lamar", "1987-06-17", RAP),
    ne("Post Malone", "1995-07-04", RAP), ne("Nicki Minaj", "1982-12-08", RAP), ne("Lil Wayne", "1982-09-27", RAP),
    ne("Dr. Dre", "1965-02-18", RAP), ne("2Pac", "1971-06-16", RAP),
    // Foot
    ne("Messi", "1987-06-24", FOOT), ne("Cristiano Ronaldo", "1985-02-05", FOOT), ne("Neymar", "1992-02-05", FOOT),
    ne("Mbappé", "1998-12-20", FOOT), ne("Benzema", "1987-12-19", FOOT), ne("Zidane", "1972-06-23", FOOT),
    ne("Griezmann", "1991-03-21", FOOT), ne("Giroud", "1986-09-30", FOOT), ne("Pogba", "1993-03-15", FOOT),
    ne("Ronaldinho", "1980-03-21", FOOT), ne("Zlatan", "1981-10-03", FOOT), ne("Haaland", "2000-07-21", FOOT),
    ne("Thierry Henry", "1977-08-17", FOOT), ne("Didier Deschamps", "1968-10-15", FOOT), ne("Dembélé", "1997-05-15", FOOT),
    ne("Kanté", "1991-03-29", FOOT), ne("Ribéry", "1983-04-07", FOOT), ne("Lewandowski", "1988-08-21", FOOT),
    ne("Modrić", "1985-09-09", FOOT), ne("Vinícius Jr", "2000-07-12", FOOT), ne("Bellingham", "2003-06-29", FOOT),
    ne("Lamine Yamal", "2007-07-13", FOOT),
    // Autres sports
    ne("LeBron James", "1984-12-30", SPORT), ne("Michael Jordan", "1963-02-17", SPORT), ne("Wembanyama", "2004-01-04", SPORT),
    ne("Teddy Riner", "1989-04-07", SPORT), ne("Usain Bolt", "1986-08-21", SPORT),
    ne("Serena Williams", "1981-09-26", SPORT), ne("Rafael Nadal", "1986-06-03", SPORT), ne("Roger Federer", "1981-08-08", SPORT),
    ne("Novak Djokovic", "1987-05-22", SPORT),
    // Musique
    ne("Beyoncé", "1981-09-04", MUSIQUE), ne("Rihanna", "1988-02-20", MUSIQUE), ne("Taylor Swift", "1989-12-13", MUSIQUE),
    ne("Michael Jackson", "1958-08-29", MUSIQUE), ne("Madonna", "1958-08-16", MUSIQUE), ne("Lady Gaga", "1986-03-28", MUSIQUE),
    ne("Bruno Mars", "1985-10-08", MUSIQUE), ne("The Weeknd", "1990-02-16", MUSIQUE), ne("Billie Eilish", "2001-12-18", MUSIQUE),
    ne("Justin Bieber", "1994-03-01", MUSIQUE), ne("Ed Sheeran", "1991-02-17", MUSIQUE), ne("Dua Lipa", "1995-08-22", MUSIQUE),
    ne("Stromae", "1985-03-12", MUSIQUE), ne("Angèle", "1995-12-03", MUSIQUE),
    // Écrans
    ne("Omar Sy", "1978-01-20", ECRAN), ne("Jamel Debbouze", "1975-06-18", ECRAN),     ne("Kev Adams", "1991-07-01", ECRAN), ne("Cyril Hanouna", "1974-09-23", ECRAN),     ne("Leonardo DiCaprio", "1974-11-11", ECRAN), ne("Brad Pitt", "1963-12-18", ECRAN), ne("Tom Cruise", "1962-07-03", ECRAN),
    ne("Will Smith", "1968-09-25", ECRAN), ne("Dwayne Johnson", "1972-05-02", ECRAN), ne("Kim Kardashian", "1980-10-21", NET),
    ne("Squeezie", "1996-01-27", NET), ne("Cyprien", "1989-05-12", NET),
    // Business
    ne("Elon Musk", "1971-06-28", BUSINESS), ne("Jeff Bezos", "1964-01-12", BUSINESS), ne("Mark Zuckerberg", "1984-05-14", BUSINESS),
    ne("Bill Gates", "1955-10-28", BUSINESS), ne("Steve Jobs", "1955-02-24", BUSINESS),
  ],
};

// ---------------------------------------------------------------- Pays et villes

const hab = (nom: string, millions: number, emoji: string): Element =>
  ({ nom, valeur: millions * 1e6, affichage: millions >= 100 ? `${Math.round(millions)} millions` : `${String(millions).replace(".", ",")} millions`, emoji });

// Populations récentes (estimations 2024, arrondies).
export const PAYS: Famille = {
  theme: "geo",
  question: "Quel pays a le plus d'habitants ?",
  unite: "nombre",
  elements: [
    hab("Inde", 1450, "🇮🇳"), hab("Chine", 1410, "🇨🇳"), hab("États-Unis", 340, "🇺🇸"), hab("Indonésie", 283, "🇮🇩"),
    hab("Pakistan", 251, "🇵🇰"), hab("Nigeria", 233, "🇳🇬"), hab("Brésil", 212, "🇧🇷"), hab("Bangladesh", 174, "🇧🇩"),
    hab("Russie", 144, "🇷🇺"), hab("Mexique", 131, "🇲🇽"), hab("Japon", 124, "🇯🇵"), hab("Égypte", 116, "🇪🇬"),
    hab("Philippines", 116, "🇵🇭"), hab("RD Congo", 109, "🇨🇩"), hab("Vietnam", 101, "🇻🇳"), hab("Iran", 91, "🇮🇷"),
    hab("Turquie", 87, "🇹🇷"), hab("Allemagne", 84, "🇩🇪"), hab("Thaïlande", 72, "🇹🇭"), hab("Royaume-Uni", 69, "🇬🇧"),
    hab("France", 68, "🇫🇷"), hab("Afrique du Sud", 64, "🇿🇦"), hab("Italie", 59, "🇮🇹"), hab("Kenya", 56, "🇰🇪"),
    hab("Colombie", 53, "🇨🇴"), hab("Corée du Sud", 52, "🇰🇷"), hab("Espagne", 48, "🇪🇸"), hab("Algérie", 47, "🇩🇿"),
    hab("Argentine", 46, "🇦🇷"), hab("Canada", 41, "🇨🇦"), hab("Maroc", 38, "🇲🇦"), hab("Pologne", 37, "🇵🇱"),
    hab("Arabie saoudite", 34, "🇸🇦"), hab("Côte d'Ivoire", 32, "🇨🇮"), hab("Cameroun", 29, "🇨🇲"), hab("Australie", 27, "🇦🇺"),
    hab("Mali", 23, "🇲🇱"), hab("Sénégal", 18, "🇸🇳"), hab("Pays-Bas", 18, "🇳🇱"), hab("Tunisie", 12.2, "🇹🇳"),
    hab("Belgique", 11.8, "🇧🇪"), hab("Portugal", 10.6, "🇵🇹"), hab("Grèce", 10.4, "🇬🇷"), hab("Suisse", 9, "🇨🇭"),
  ],
};

const ville = (nom: string, habitants: number): Element =>
  ({ nom, valeur: habitants, affichage: `${habitants.toLocaleString("fr-FR")} hab.`, emoji: "🏙️" });

// Population de la commune elle-même (Insee), pas de l'agglomération.
export const VILLES: Famille = {
  theme: "geo",
  question: "Quelle ville a le plus d'habitants ? (la commune, pas l'agglo)",
  unite: "nombre",
  elements: [
    ville("Marseille", 873_000), ville("Lyon", 522_000), ville("Toulouse", 504_000),
    ville("Nice", 348_000), ville("Nantes", 323_000), ville("Montpellier", 302_000), ville("Strasbourg", 291_000),
    ville("Bordeaux", 261_000), ville("Lille", 236_000), ville("Rennes", 225_000), ville("Reims", 180_000),
    ville("Saint-Étienne", 173_000), ville("Le Havre", 167_000), ville("Grenoble", 158_000), ville("Dijon", 158_000),
    ville("Angers", 157_000), ville("Nîmes", 148_000), ville("Clermont-Ferrand", 147_000), ville("Le Mans", 146_000),
    ville("Brest", 139_000), ville("Tours", 137_000), ville("Amiens", 134_000), ville("Limoges", 130_000),
    ville("Perpignan", 120_000), ville("Metz", 120_000), ville("Besançon", 119_000), ville("Orléans", 116_000),
    ville("Rouen", 114_000), ville("Mulhouse", 106_000), ville("Caen", 106_000), ville("Nancy", 104_000),
    ville("Roubaix", 98_000), ville("Avignon", 91_000), ville("Poitiers", 89_000), ville("La Rochelle", 78_000),
    ville("Ajaccio", 73_000), ville("Bayonne", 52_000),
  ],
};

// ---------------------------------------------------------------- Prix et argent

const meur = (nom: string, millions: number, detail: string): Element =>
  ({ nom, valeur: millions, affichage: millions === 0 ? "0 € (libre)" : `${String(millions).replace(".", ",")} M€`, detail, emoji: "⚽" });

// Montants de base les plus cités (hors bonus).
export const TRANSFERTS: Famille = {
  theme: "foot",
  question: "Quel transfert a coûté le plus cher ?",
  unite: "nombre",
  piegeZero: 130, rapportMin: 1.08,
  elements: [
    meur("Coutinho au Barça", 120, "Liverpool → Barça, 2018"), meur("Dembélé au Barça", 105, "Dortmund → Barça, 2017"),
    meur("Lukaku à Chelsea", 113, "Inter → Chelsea, 2021"), meur("Hazard au Real", 100, "Chelsea → Real, 2019"),
    meur("Grealish à Manchester City", 117, "Aston Villa → Man City, 2021"), meur("Bellingham au Real", 103, "Dortmund → Real, 2023"),
    meur("Enzo Fernández à Chelsea", 121, "Benfica → Chelsea, 2023"), meur("Van Dijk à Liverpool", 85, "Southampton → Liverpool, 2018"),
    meur("Zlatan au Barça", 69, "Inter → Barça, 2009"), meur("Figo au Real", 60, "Barça → Real, 2000"),
    meur("Neymar au PSG", 222, "Barça → PSG, 2017"), meur("Mbappé au PSG", 180, "Monaco → PSG, 2018"),
    meur("João Félix à l'Atlético", 127, "Benfica → Atlético, 2019"), meur("Griezmann au Barça", 120, "Atlético → Barça, 2019"),
    meur("Pogba à Manchester United", 105, "Juventus → Man United, 2016"), meur("Bale au Real", 101, "Tottenham → Real, 2013"),
    meur("Cristiano Ronaldo au Real", 94, "Man United → Real, 2009"), meur("Higuaín à la Juventus", 90, "Naples → Juventus, 2016"),
    meur("Zidane au Real", 75, "Juventus → Real, 2001"), meur("Kaká au Real", 65, "Milan → Real, 2009"),
    meur("Haaland à Manchester City", 60, "Dortmund → Man City, 2022"), meur("Ronaldo (R9) à l'Inter", 28, "Barça → Inter, 1997"),
    meur("Ronaldinho au Barça", 32, "PSG → Barça, 2003"), meur("Mbappé au Real", 0, "PSG → Real, 2024"),
    meur("Messi au PSG", 0, "Barça → PSG, 2021"),
  ],
};

const prix = (nom: string, euros: number, detail: string, emoji: string): Element =>
  ({ nom, valeur: euros, affichage: `${euros.toLocaleString("fr-FR")} €`, detail, emoji });

// Prix officiels à la sortie en France.
export const PRIX_SORTIE: Famille = {
  theme: "quotidien",
  question: "Qu'est-ce qui coûtait le plus cher à sa sortie en France ?",
  unite: "nombre",
  elements: [
    prix("PS5", 499, "2020", "🎮"), prix("PS4", 399, "2013", "🎮"), prix("Nintendo Switch", 330, "2017", "🎮"),
    prix("Nintendo Switch 2", 470, "2025", "🎮"), prix("Xbox Series S", 300, "2020", "🎮"), prix("Steam Deck", 419, "2022", "🎮"),
    prix("iPhone 16 Pro", 1229, "2024", "📱"), prix("AirPods Pro 2", 299, "2022", "🎧"),
    prix("MacBook Air M1", 1129, "2020", "💻"), prix("PS3", 599, "2007", "🎮"), prix("Xbox One", 499, "2013", "🎮"),
    prix("Xbox Series X", 499, "2020", "🎮"), prix("Xbox 360", 399, "2005", "🎮"), prix("Wii", 249, "2006", "🎮"), prix("Wii U", 299, "2012", "🎮"),
    prix("Nintendo DS", 149, "2005", "🎮"), prix("PS5 Pro", 799, "2024", "🎮"), prix("PS Vita", 249, "2012", "🎮"), prix("Meta Quest 3", 549, "2023", "🥽"),
    prix("Apple Vision Pro", 3999, "2024", "🥽"), prix("iPhone X", 1159, "2017", "📱"), prix("AirPods (1re génération)", 179, "2016", "🎧"),
  ],
};

const bo = (nom: string, milliards: number, annee: string): Element =>
  ({ nom, valeur: milliards, affichage: `${String(milliards).replace(".", ",")} Md$`, detail: annee, emoji: "🎬" });

// Recettes mondiales au box-office.
export const BOX_OFFICE: Famille = {
  theme: "films",
  question: "Quel film a rapporté le plus au box-office mondial ?",
  unite: "nombre",
  elements: [
    bo("Avatar", 2.92, "2009"), bo("Avengers : Endgame", 2.8, "2019"), bo("Avatar : La Voie de l'eau", 2.32, "2022"),
    bo("Titanic", 2.26, "1997"), bo("Star Wars : Le Réveil de la Force", 2.07, "2015"), bo("Avengers : Infinity War", 2.05, "2018"),
    bo("Spider-Man : No Way Home", 1.92, "2021"), bo("Vice-versa 2", 1.7, "2024"), bo("Jurassic World", 1.67, "2015"),
    bo("Le Roi lion (2019)", 1.66, "2019"), bo("Top Gun : Maverick", 1.5, "2022"), bo("Barbie", 1.45, "2023"),
    bo("La Reine des neiges 2", 1.45, "2019"), bo("Super Mario Bros, le film", 1.36, "2023"), bo("Black Panther", 1.35, "2018"),
    bo("Avengers", 1.52, "2012"), bo("Fast & Furious 7", 1.52, "2015"), bo("Avengers : L'Ère d'Ultron", 1.4, "2015"),
    bo("Harry Potter et les Reliques de la Mort, 2e partie", 1.34, "2011"), bo("Deadpool & Wolverine", 1.34, "2024"),
    bo("La Reine des neiges", 1.29, "2013"), bo("Iron Man 3", 1.21, "2013"), bo("Les Minions", 1.16, "2015"), bo("Aquaman", 1.15, "2018"),
    bo("Skyfall", 1.11, "2012"), bo("Toy Story 4", 1.07, "2019"), bo("Vaiana 2", 1.06, "2024"), bo("Le Monde de Dory", 1.03, "2016"),
    bo("Joker", 1.08, "2019"), bo("Oppenheimer", 0.98, "2023"), bo("Lucy", 0.46, "2014"), bo("Intouchables", 0.43, "2011"),
  ],
};

// ================================================================ Nouveaux thèmes

const virgule = (n: number) => String(n).replace(".", ",");
const el = (nom: string, valeur: number, affichage: string, emoji: string, detail?: string): Element => ({ nom, valeur, affichage, emoji, detail });

// ---------------------------------------------------------------- Foot

// Les 15 vainqueurs les plus connus, plus des stars qui ne l'ont jamais eu, pour piéger.
export const BALLONS_OR: Famille = {
  theme: "foot", question: "Qui a gagné le plus de Ballons d'Or ?", unite: "nombre", piegeZero: 2,
  elements: [
    ["Messi", 8], ["Cristiano Ronaldo", 5], ["Michel Platini", 3], ["Johan Cruyff", 3], ["Marco van Basten", 3],
    ["Ronaldo (R9)", 2], ["Franz Beckenbauer", 2], ["Zinédine Zidane", 1], ["Ronaldinho", 1], ["Kaká", 1],
    ["Karim Benzema", 1], ["Luka Modrić", 1], ["Ousmane Dembélé", 1], ["Harry Kane", 1], ["Jean-Pierre Papin", 1],
    // Jamais gagné
    ["Thierry Henry", 0], ["Kylian Mbappé", 0], ["Neymar", 0], ["Andrés Iniesta", 0], ["Xavi", 0], ["Robert Lewandowski", 0],
    ["Franck Ribéry", 0], ["Erling Haaland", 0],
  ].map(([n, v]) => el(n as string, v as number, v ? `${v} Ballon${(v as number) > 1 ? "s" : ""} d'Or` : "Aucun Ballon d'Or", "🏆")),
};

const stade = (nom: string, places: number, detail: string) => el(nom, places, `${places.toLocaleString("fr-FR")} places`, "🏟️", detail);
export const STADES: Famille = {
  theme: "foot", question: "Quel stade a le plus de places ?", unite: "nombre",
  elements: [
    stade("Wembley", 90_000, "Londres"), stade("Stade Azteca", 87_500, "Mexico"), stade("Santiago Bernabéu", 83_000, "Madrid"),
    stade("Stade de France", 80_700, "Saint-Denis"), stade("Maracanã", 78_800, "Rio"), stade("San Siro", 75_800, "Milan"),
    stade("Allianz Arena", 75_000, "Munich"), stade("Old Trafford", 74_300, "Manchester"), stade("Vélodrome", 67_400, "Marseille"),
    stade("Anfield", 61_300, "Liverpool"), stade("Groupama Stadium", 59_200, "Lyon"), stade("Pierre-Mauroy", 50_200, "Lille"),
    stade("Parc des Princes", 47_900, "Paris"), stade("Geoffroy-Guichard", 42_000, "Saint-Étienne"), stade("Allianz Riviera", 36_200, "Nice"),
  ],
};

// ---------------------------------------------------------------- Films

const sortie = (nom: string, annee: number) => el(nom, annee, String(annee), "🎬");
export const SORTIE_FILMS: Famille = {
  theme: "films", question: "Quel film est sorti en premier ?", unite: "annee",
  elements: [
    sortie("Le Parrain", 1972), sortie("Star Wars (le premier)", 1977), sortie("E.T.", 1982), sortie("Scarface", 1983),
    sortie("Retour vers le futur", 1985), sortie("Jurassic Park", 1993), sortie("Les Visiteurs", 1993), sortie("Le Roi lion", 1994),
    sortie("Pulp Fiction", 1994), sortie("La Haine", 1995), sortie("Toy Story", 1995), sortie("Titanic", 1997), sortie("Taxi", 1998),
    sortie("Matrix", 1999), sortie("Gladiator", 2000), sortie("Shrek", 2001), sortie("Harry Potter à l'école des sorciers", 2001),
    sortie("Astérix : Mission Cléopâtre", 2002), sortie("The Dark Knight", 2008), sortie("Bienvenue chez les Ch'tis", 2008),
    sortie("Avatar", 2009), sortie("Inception", 2010), sortie("Intouchables", 2011), sortie("Interstellar", 2014),
    sortie("Avengers : Endgame", 2019), sortie("Joker", 2019), sortie("Oppenheimer", 2023),
  ],
};

const duree = (nom: string, minutes: number) => el(nom, minutes, `${Math.floor(minutes / 60)} h ${String(minutes % 60).padStart(2, "0")}`, "⏱️");
export const DUREE_FILMS: Famille = {
  theme: "films", question: "Quel film est le plus long ?", unite: "nombre",
  elements: [
    duree("Le Seigneur des anneaux : Le Retour du roi", 201), duree("Titanic", 194), duree("Avengers : Endgame", 181),
    duree("Oppenheimer", 180), duree("Le Parrain", 175), duree("Scarface", 170), duree("Interstellar", 169), duree("Avatar", 162),
    duree("Gladiator", 155), duree("Pulp Fiction", 154), duree("The Dark Knight", 152), duree("Harry Potter à l'école des sorciers", 152),
    duree("Inception", 148), duree("Forrest Gump", 142), duree("Matrix", 136), duree("Jurassic Park", 127), duree("Joker", 122),
    duree("Barbie", 114), duree("Intouchables", 112), duree("La Haine", 98), duree("Shrek", 90), duree("Le Roi lion", 88), duree("Toy Story", 81),
  ],
};

// ---------------------------------------------------------------- Célébrités

// Tailles : seulement des duels serrés (2 à 6 cm d'écart), sinon la réponse saute aux yeux.
const taille = (nom: string, cm: number, emoji: string) => el(nom, cm, `${Math.floor(cm / 100)},${String(cm % 100).padStart(2, "0")} m`, emoji);
export const TAILLES: Famille = {
  theme: "celebrites", question: "Qui est le plus grand ?", unite: "nombre",
  bandes: [[1.011, 1.036], [1.011, 1.03], [1.011, 1.024], [1.011, 1.045]],
  elements: [
    taille("Wembanyama", 224, "🏀"), taille("Shaquille O'Neal", 216, "🏀"), taille("Kevin Durant", 211, "🏀"), taille("LeBron James", 206, "🏀"),
    taille("Teddy Riner", 204, "🥋"), taille("Thibaut Courtois", 199, "⚽"), taille("Michael Jordan", 198, "🏀"), taille("Dwayne Johnson", 196, "🎬"),
    taille("Zlatan", 195, "⚽"), taille("Haaland", 194, "⚽"), taille("Snoop Dogg", 193, "🎤"), taille("Jason Momoa", 193, "🎬"),
    taille("Olivier Giroud", 192, "⚽"), taille("Paul Pogba", 191, "⚽"), taille("Omar Sy", 190, "🎬"), taille("Chris Hemsworth", 190, "🎬"),
    taille("Will Smith", 188, "🎬"), taille("Thierry Henry", 188, "⚽"), taille("Novak Djokovic", 188, "🎾"), taille("Elon Musk", 188, "💼"),
    taille("Cristiano Ronaldo", 187, "⚽"), taille("Keanu Reeves", 186, "🎬"), taille("Zidane", 185, "⚽"), taille("Rafael Nadal", 185, "🎾"),
    taille("Leonardo DiCaprio", 183, "🎬"), taille("Drake", 182, "🎤"), taille("Brad Pitt", 180, "🎬"), taille("Taylor Swift", 180, "🎵"),
    taille("Nicole Kidman", 180, "🎬"), taille("Zendaya", 178, "🎬"), taille("Mbappé", 178, "⚽"), taille("Timothée Chalamet", 178, "🎬"),
    taille("Johnny Depp", 178, "🎬"), taille("Naomi Campbell", 177, "📸"), taille("Griezmann", 176, "⚽"), taille("Neymar", 175, "⚽"),
    taille("Justin Bieber", 175, "🎵"), taille("Serena Williams", 175, "🎾"), taille("Rihanna", 173, "🎵"), taille("Dua Lipa", 173, "🎵"),
    taille("Eminem", 173, "🎤"), taille("Ed Sheeran", 173, "🎵"), taille("Tom Holland", 173, "🎬"), taille("Mark Zuckerberg", 171, "💼"),
    taille("Messi", 170, "⚽"), taille("Tom Cruise", 170, "🎬"), taille("Beyoncé", 169, "🎵"), taille("Angelina Jolie", 169, "🎬"),
    taille("N'Golo Kanté", 168, "⚽"), taille("Margot Robbie", 168, "🎬"), taille("Kylie Jenner", 168, "📱"), taille("Bruno Mars", 165, "🎵"),
    taille("Selena Gomez", 165, "🎵"), taille("Jamel Debbouze", 165, "🎬"), taille("Emma Watson", 165, "🎬"), taille("Jennifer Lopez", 164, "🎵"),
    taille("Billie Eilish", 161, "🎵"), taille("Scarlett Johansson", 160, "🎬"), taille("Kim Kardashian", 157, "📱"), taille("Shakira", 157, "🎵"),
    taille("Lady Gaga", 155, "🎵"), taille("Ariana Grande", 153, "🎵"), taille("Danny DeVito", 147, "🎬"),
  ],
};

// ---------------------------------------------------------------- Pays et villes

const km2 = (nom: string, surface: number, emoji: string) =>
  el(nom, surface, surface >= 1e6 ? `${virgule(Math.round(surface / 1e5) / 10)} M km²` : `${surface.toLocaleString("fr-FR")} km²`, emoji);
export const SUPERFICIE: Famille = {
  theme: "geo", question: "Quel pays est le plus grand (en superficie) ?", unite: "nombre",
  elements: [
    km2("Russie", 17_100_000, "🇷🇺"), km2("Canada", 9_985_000, "🇨🇦"), km2("Brésil", 8_516_000, "🇧🇷"), km2("Australie", 7_692_000, "🇦🇺"),
    km2("Inde", 3_287_000, "🇮🇳"), km2("Argentine", 2_780_000, "🇦🇷"), km2("Algérie", 2_382_000, "🇩🇿"), km2("Arabie saoudite", 2_150_000, "🇸🇦"),
    km2("Mexique", 1_964_000, "🇲🇽"), km2("Mali", 1_240_000, "🇲🇱"), km2("Afrique du Sud", 1_221_000, "🇿🇦"), km2("Égypte", 1_002_000, "🇪🇬"),
    km2("Nigeria", 924_000, "🇳🇬"), km2("Turquie", 784_000, "🇹🇷"), km2("France métropolitaine", 552_000, "🇫🇷"), km2("Espagne", 506_000, "🇪🇸"),
    km2("Japon", 378_000, "🇯🇵"), km2("Allemagne", 357_000, "🇩🇪"), km2("Italie", 302_000, "🇮🇹"), km2("Royaume-Uni", 243_000, "🇬🇧"),
    km2("Sénégal", 197_000, "🇸🇳"), km2("Tunisie", 164_000, "🇹🇳"), km2("Portugal", 92_000, "🇵🇹"), km2("Suisse", 41_300, "🇨🇭"),
    km2("Belgique", 30_700, "🇧🇪"), km2("Chine", 9_597_000, "🇨🇳"), km2("États-Unis", 9_834_000, "🇺🇸"), km2("Kazakhstan", 2_725_000, "🇰🇿"),
    km2("RD Congo", 2_345_000, "🇨🇩"), km2("Iran", 1_648_000, "🇮🇷"), km2("Pérou", 1_285_000, "🇵🇪"), km2("Colombie", 1_142_000, "🇨🇴"),
    km2("Maroc", 447_000, "🇲🇦"), km2("Suède", 450_000, "🇸🇪"), km2("Cameroun", 475_000, "🇨🇲"), km2("Thaïlande", 513_000, "🇹🇭"),
    km2("Norvège", 385_000, "🇳🇴"), km2("Pologne", 313_000, "🇵🇱"), km2("Côte d'Ivoire", 322_000, "🇨🇮"), km2("Grèce", 132_000, "🇬🇷"),
    km2("Irlande", 70_300, "🇮🇪"), km2("Pays-Bas", 41_900, "🇳🇱"), km2("Danemark", 42_900, "🇩🇰"),
  ],
};

const haut = (nom: string, m: number, detail: string) => el(nom, m, `${m} m`, "🏛️", detail);
export const MONUMENTS: Famille = {
  theme: "geo", question: "Quel monument est le plus haut ?", unite: "nombre",
  elements: [
    haut("Burj Khalifa", 828, "Dubaï"), haut("Tokyo Skytree", 634, "Tokyo"), haut("One World Trade Center", 541, "New York"),
    haut("Taipei 101", 508, "Taïwan"), haut("Tours Petronas", 452, "Kuala Lumpur"), haut("Empire State Building", 443, "New York, antenne comprise"),
    haut("Tour Eiffel", 330, "Paris, antennes comprises"), haut("Tour First", 231, "La Défense"), haut("Tour Montparnasse", 210, "Paris"),
    haut("Cathédrale de Cologne", 157, "Allemagne"), haut("Pyramide de Khéops", 138, "Égypte"), haut("Big Ben", 96, "Londres"),
    haut("Statue de la Liberté", 93, "New York, socle compris"), haut("Tour de Pise", 56, "Italie"), haut("Arc de Triomphe", 50, "Paris"),
    haut("Christ Rédempteur", 38, "Rio, socle compris"),
  ],
};

// ---------------------------------------------------------------- Fortune des stars
// Milliardaires : Forbes 2026 (liste du 1er mars ; Ronaldo, Messi et Beckham : Forbes, mai-juin 2026).
// Les autres (≈) : estimations de presse, moins sûres, comparées seulement quand l'écart est très net.

const fortune = (nom: string, md: number, emoji: string, approx = false): Element => ({
  ...el(nom, md, `${approx ? "≈ " : ""}${md >= 100 ? md : md >= 1 ? virgule(md) : Math.round(md * 1000)} ${md >= 1 ? "Md$" : "M$"}`, emoji), approx,
});
export const FORTUNES: Famille = {
  theme: "fortune", question: "Qui est le plus riche ?", unite: "nombre", source: "Forbes 2026",
  elements: [
    fortune("Jeff Bezos", 224, "📦"), fortune("Mark Zuckerberg", 222, "📱"), fortune("Bernard Arnault", 171, "👜"),
    fortune("Jensen Huang", 154, "💻"), fortune("Warren Buffett", 149, "📈"), fortune("Bill Gates", 108, "💻"), fortune("Xavier Niel", 14.6, "📶"),
    fortune("Steven Spielberg", 7.1, "🎬"), fortune("George Lucas", 5.2, "🎬"), fortune("Michael Jordan", 4.3, "🏀"), fortune("Jay-Z", 2.8, "🎤"),
    fortune("Taylor Swift", 2, "🎵"), fortune("Kim Kardashian", 1.9, "📱"), fortune("Tiger Woods", 1.5, "⛳"), fortune("LeBron James", 1.4, "🏀"),
    fortune("Cristiano Ronaldo", 1.2, "⚽"), fortune("Arnold Schwarzenegger", 1.2, "🎬"), fortune("Roger Federer", 1.1, "🎾"), fortune("Messi", 1.1, "⚽"),
    fortune("Rihanna", 1, "🎵"), fortune("Beyoncé", 1, "🎵"), fortune("Dr. Dre", 1, "🎤"), fortune("David Beckham", 1, "⚽", true),
    fortune("Selena Gomez", 0.7, "🎵", true), fortune("Kylie Jenner", 0.7, "📱", true), fortune("Kanye West", 0.4, "🎤", true),
    fortune("Neymar", 0.4, "⚽", true), fortune("Drake", 0.3, "🎤", true), fortune("Eminem", 0.25, "🎤", true), fortune("Kylian Mbappé", 0.25, "⚽", true),
  ],
};

// ---------------------------------------------------------------- Musique la plus écoutée (Spotify, avril 2026)

const stream = (titre: string, artiste: string, md: number): Element => ({ ...el(titre, md, `${virgule(md)} Md d'écoutes`, "🎧", artiste), son: [artiste.split(" & ")[0], titre] });
export const STREAMS: Famille = {
  theme: "musique", question: "Quel son a le plus d'écoutes sur Spotify ?", unite: "nombre", source: "Spotify, avril 2026",
  elements: [
    stream("Blinding Lights", "The Weeknd", 5.35), stream("Shape of You", "Ed Sheeran", 4.85), stream("Sweater Weather", "The Neighbourhood", 4.5),
    stream("Starboy", "The Weeknd", 4.46), stream("As It Was", "Harry Styles", 4.34), stream("Someone You Loved", "Lewis Capaldi", 4.28),
    stream("Sunflower", "Post Malone", 4.19), stream("One Dance", "Drake", 4.14), stream("Perfect", "Ed Sheeran", 3.9), stream("STAY", "The Kid LAROI & Justin Bieber", 3.85),
    stream("Believer", "Imagine Dragons", 3.8), stream("Heat Waves", "Glass Animals", 3.71), stream("Yellow", "Coldplay", 3.68),
    stream("Birds of a Feather", "Billie Eilish", 3.61), stream("Die With A Smile", "Lady Gaga & Bruno Mars", 3.57), stream("Dance Monkey", "Tones and I", 3.42),
    stream("rockstar", "Post Malone", 3.36), stream("Cruel Summer", "Taylor Swift", 3.3), stream("Señorita", "Shawn Mendes & Camila Cabello", 3.29),
    stream("Just the Way You Are", "Bruno Mars", 3.2), stream("Don't Start Now", "Dua Lipa", 3.2), stream("Bohemian Rhapsody", "Queen", 3.11),
    stream("Lucid Dreams", "Juice WRLD", 3.1), stream("In The End", "Linkin Park", 3.09), stream("Wake Me Up", "Avicii", 3.06),
  ],
};

// ---------------------------------------------------------------- Abonnés

const insta = (nom: string, m: number, emoji: string) => el(nom, m, `${m} M d'abonnés`, emoji);
export const INSTAGRAM: Famille = {
  theme: "abonnes", question: "Qui a le plus d'abonnés Instagram ?", unite: "nombre", source: "Instagram, novembre 2026",
  elements: [
    insta("Cristiano Ronaldo", 679, "⚽"), insta("Messi", 517, "⚽"), insta("Selena Gomez", 403, "🎵"), insta("Dwayne Johnson", 381, "🎬"),
    insta("Kylie Jenner", 380, "📱"), insta("Ariana Grande", 362, "🎵"), insta("Kim Kardashian", 343, "📱"), insta("Beyoncé", 299, "🎵"),
    insta("Justin Bieber", 286, "🎵"), insta("Taylor Swift", 272, "🎵"), insta("Neymar", 241, "⚽"), insta("Jennifer Lopez", 240, "🎵"),
    insta("Miley Cyrus", 205, "🎵"), insta("Real Madrid", 181, "⚽"), insta("Zendaya", 178, "🎬"), insta("Kevin Hart", 172, "🎬"),
    insta("Cardi B", 160, "🎤"), insta("LeBron James", 153, "🏀"), insta("FC Barcelone", 148, "⚽"), insta("Rihanna", 145, "🎵"),
  ],
};

const yt = (nom: string, m: number) => el(nom, m, `${virgule(m)} M d'abonnés`, "▶️");
export const YOUTUBE: Famille = {
  theme: "abonnes", question: "Quelle chaîne YouTube a le plus d'abonnés ?", unite: "nombre", source: "Social Blade, 2026",
  elements: [
    yt("Tibo InShape", 26.9), yt("Squeezie", 20.2), yt("Gims", 15), yt("Cyprien", 14.6), yt("Norman", 11.5),
    yt("Soolking", 11.3), yt("Michou", 11), yt("PSG", 10.8), yt("Inoxtag", 9.5), yt("Amixem", 9.4),
    yt("Furious Jumper", 10.1), yt("Lama Faché", 9.8),
  ],
};

// ---------------------------------------------------------------- Ventes d'albums de rap français

const album = (nom: string, artiste: string, ventes: number): Element => ({ ...el(nom, ventes, `${virgule(Math.round(ventes / 1e4) / 100)} M de ventes`, "💿", artiste), album: [artiste, nom] });
export const ALBUMS_RAP: Famille = {
  theme: "certifs", question: "Quel album de rap français s'est le plus vendu ?", unite: "nombre", rapportMin: 1.15,
  elements: [
    album("Dans ma bulle", "Diam's", 1_000_000), album("Ceinture noire", "Gims", 1_100_000), album("La fête est finie", "Orelsan", 1_050_000),
    album("Première consultation", "Doc Gynéco", 1_000_000), album("Subliminal", "Maître Gims", 1_000_000),
    album("L'École du micro d'argent", "IAM", 1_600_000), album("Dans la légende", "PNL", 1_070_000),
    album("Prose Combat", "MC Solaar", 850_000), album("Suprême NTM", "NTM", 800_000), album("Les Étoiles vagabondes", "Nekfeu", 800_000),
  ],
};

// ---------------------------------------------------------------- Voitures (chiffres arrondis)

const prixAuto = (nom: string, euros: number) =>
  el(nom, euros, euros >= 1e6 ? `≈ ${virgule(euros / 1e6)} M€` : `≈ ${euros.toLocaleString("fr-FR")} €`, "🚗", "prix neuf");
export const PRIX_VOITURES: Famille = {
  theme: "voitures", question: "Quelle voiture coûte le plus cher (neuve) ?", unite: "nombre", rapportMin: 1.4,
  elements: [
    prixAuto("Ferrari SF90", 450_000), prixAuto("Rolls-Royce Cullinan", 400_000), prixAuto("Lamborghini Urus", 250_000),
    prixAuto("Mercedes Classe G", 150_000), prixAuto("BMW M3", 100_000), prixAuto("Tesla Model 3", 40_000), prixAuto("Volkswagen Golf", 30_000),
    prixAuto("Peugeot 208", 20_000), prixAuto("Dacia Sandero", 13_000), prixAuto("Citroën Ami", 8_000),
    prixAuto("Bugatti Chiron", 2_500_000), prixAuto("Aston Martin DB12", 230_000), prixAuto("Porsche 911 Carrera", 130_000),
    prixAuto("Range Rover", 130_000), prixAuto("Audi RS6", 140_000), prixAuto("Tesla Model Y", 45_000), prixAuto("Audi A3", 35_000),
    prixAuto("Toyota Yaris", 23_000), prixAuto("Renault Clio", 20_000), prixAuto("Fiat 500", 17_000), prixAuto("Mercedes Classe A", 38_000),
  ],
};

const vitesse = (nom: string, kmh: number) => el(nom, kmh, `${kmh} km/h`, "🏁", "vitesse max");
export const VITESSE: Famille = {
  theme: "voitures", question: "Quelle voiture va le plus vite ?", unite: "nombre", rapportMin: 1.1,
  elements: [
    vitesse("Bugatti Chiron", 420), vitesse("Lamborghini Revuelto", 350), vitesse("Ferrari SF90", 340), vitesse("Porsche 911 Turbo S", 330),
    vitesse("Tesla Model S Plaid", 322), vitesse("Golf GTI", 250), vitesse("Tesla Model 3", 201), vitesse("Peugeot 208", 190),
    vitesse("Dacia Sandero", 175), vitesse("Fiat 500", 160), vitesse("Smart Fortwo", 145), vitesse("Citroën Ami", 45),
    vitesse("McLaren 720S", 341), vitesse("Audi R8", 331), vitesse("Renault Clio", 180), vitesse("Toyota Yaris", 175),
    vitesse("BMW M3", 290), vitesse("Mercedes Classe G", 220), vitesse("Renault Twingo", 151),
  ],
};

// ---------------------------------------------------------------- Palmarès

// Petits palmarès (1 à 7 titres) : 4 contre 3 ou 2 contre 1 restent de vraies questions.
const PETITS_NOMBRES: [number, number][] = [[1.2, 2], [1.2, 2], [1.14, 1.75], [1.14, 2.5]];
const titres = (nom: string, n: number, mot: string, emoji: string) => el(nom, n, `${n} ${mot}${n > 1 ? "s" : ""}`, emoji);
export const LIGUE_CHAMPIONS: Famille = {
  theme: "palmares", question: "Quel club a gagné le plus de Ligues des champions ?", unite: "nombre",
  elements: [
    ["Real Madrid", 15], ["AC Milan", 7], ["Bayern Munich", 6], ["Liverpool", 6], ["FC Barcelone", 5], ["Ajax", 4],
    ["Inter Milan", 3], ["Manchester United", 3], ["PSG", 2], ["Chelsea", 2], ["Juventus", 2], ["Benfica", 2], ["FC Porto", 2],
    ["OM", 1], ["Manchester City", 1], ["Dortmund", 1],
  ].map(([n, v]) => titres(n as string, v as number, "titre", "🏆")),
};
export const COUPES_MONDE: Famille = {
  theme: "palmares", question: "Quel pays a gagné le plus de Coupes du monde ?", unite: "nombre", bandes: PETITS_NOMBRES,
  elements: [
    ["Brésil", 5, "🇧🇷"], ["Allemagne", 4, "🇩🇪"], ["Italie", 4, "🇮🇹"], ["Argentine", 3, "🇦🇷"], ["France", 2, "🇫🇷"],
    ["Espagne", 2, "🇪🇸"], ["Uruguay", 2, "🇺🇾"], ["Angleterre", 1, "🏴"],
  ].map(([n, v, e]) => titres(n as string, v as number, "étoile", e as string)),
};
export const GRAND_CHELEM: Famille = {
  theme: "palmares", question: "Qui a gagné le plus de titres du Grand Chelem ?", unite: "nombre",
  elements: [
    ["Novak Djokovic", 24], ["Serena Williams", 23], ["Rafael Nadal", 22], ["Roger Federer", 20], ["Carlos Alcaraz", 7],
    ["Venus Williams", 7], ["Jannik Sinner", 5], ["Andy Murray", 3], ["Alexander Zverev", 2],
  ].map(([n, v]) => titres(n as string, v as number, "titre", "🎾")),
};
export const BAGUES_NBA: Famille = {
  theme: "palmares", question: "Qui a gagné le plus de titres NBA ?", unite: "nombre",
  elements: [
    ["Michael Jordan", 6], ["Kobe Bryant", 5], ["Magic Johnson", 5], ["Tim Duncan", 5], ["LeBron James", 4], ["Stephen Curry", 4],
    ["Shaquille O'Neal", 4], ["Tony Parker", 4], ["Kevin Durant", 2], ["Giannis Antetokounmpo", 1], ["Nikola Jokić", 1], ["Jalen Brunson", 1],
  ].map(([n, v]) => titres(n as string, v as number, "bague", "🏀")),
};

// ---------------------------------------------------------------- Vues YouTube

const vues = (titre: string, artiste: string, md: number, quand: string): Element =>
  ({ ...el(titre, md, md >= 1 ? `${virgule(md)} Md de vues` : `${Math.round(md * 1000)} M de vues`, "▶️", `${artiste} · ${quand}`), son: [artiste, titre] });
export const VUES_YOUTUBE: Famille = {
  theme: "youtube", question: "Quel clip a le plus de vues sur YouTube ?", unite: "nombre",
  elements: [
    vues("Baby Shark Dance", "Pinkfong", 17.49, "oct. 2026"), vues("Wheels on the Bus", "Cocomelon", 9.65, "oct. 2026"),
    vues("Despacito", "Luis Fonsi", 9.07, "juil. 2026"), vues("See You Again", "Wiz Khalifa", 7.03, "juil. 2026"),
    vues("Shape of You", "Ed Sheeran", 6.83, "oct. 2026"), vues("Axel F", "Crazy Frog", 6.25, "oct. 2026"), vues("Dernière danse", "Indila", 1.125, "avr. 2024"),
    vues("Ego", "Willy William", 1.046, "avr. 2024"), vues("Papaoutai", "Stromae", 1.04, "avr. 2024"), vues("Djadja", "Aya Nakamura", 0.96, "avr. 2024"),
  ],
};

// ---------------------------------------------------------------- Prix du quotidien (ordres de grandeur, 2026)

const prixVie = (nom: string, euros: number, emoji: string) =>
  el(nom, euros, euros < 20 ? `≈ ${virgule(euros)} €` : `≈ ${euros.toLocaleString("fr-FR")} €`, emoji);
export const PRIX_QUOTIDIEN: Famille = {
  theme: "quotidien", question: "Qu'est-ce qui coûte le plus cher ?", unite: "nombre", rapportMin: 1.5,
  elements: [
    prixVie("Une baguette", 1.1, "🥖"), prixVie("Un café au comptoir", 2, "☕"), prixVie("Un Big Mac", 6, "🍔"), prixVie("Un kebab frites", 9, "🥙"),
    prixVie("Une place de ciné", 12, "🎟️"), prixVie("Netflix (1 mois)", 15, "📺"), prixVie("Pass Navigo (1 mois)", 90, "🚇"),
    prixVie("Des AirPods 4", 150, "🎧"), prixVie("Un ticket de métro à Paris", 2.5, "🎫"), prixVie("Un menu Best Of chez McDo", 10, "🍟"),
    prixVie("Une pinte à Paris", 8, "🍺"), prixVie("Un plein d'essence", 85, "⛽"), prixVie("Un abonnement salle de sport (1 mois)", 30, "🏋️"),
    prixVie("Une paire d'Air Force 1", 120, "👟"), prixVie("Le SMIC net (1 mois)", 1430, "💶"), prixVie("Un Kinder Bueno", 1.5, "🍫"),
    prixVie("Un billet Paris-Marseille en TGV", 70, "🚄"), prixVie("Une PS5", 550, "🎮"), prixVie("Un iPhone neuf", 1000, "📱"), prixVie("Le permis de conduire", 1800, "🚗"),
  ],
};

// ================================================================ Questions ajoutées (décembre 2026)

// ---------------------------------------------------------------- Pays et villes
const km = (nom: string, longueur: number) => el(nom, longueur, `${longueur.toLocaleString("fr-FR")} km`, "🌊");
export const FLEUVES: Famille = {
  theme: "geo", question: "Quel fleuve est le plus long ?", unite: "nombre",
  elements: [
    km("Nil", 6650), km("Yangzi Jiang", 6300), km("Ienisseï", 5540), km("Fleuve Jaune", 5460), km("Congo", 4700), km("Mékong", 4350),
    km("Niger", 4180), km("Volga", 3530), km("Danube", 2850), km("Gange", 2525), km("Rhin", 1230), km("Loire", 1010), km("Rhône", 810),
    km("Seine", 777), km("Tamise", 346),
  ],
};
const sommet = (nom: string, m: number, detail: string) => el(nom, m, `${m.toLocaleString("fr-FR")} m`, "🏔️", detail);
export const MONTAGNES: Famille = {
  theme: "geo", question: "Quel sommet est le plus haut ?", unite: "nombre",
  elements: [
    sommet("Everest", 8849, "Népal / Chine"), sommet("K2", 8611, "Pakistan / Chine"), sommet("Kangchenjunga", 8586, "Népal / Inde"),
    sommet("Aconcagua", 6961, "Argentine"), sommet("Denali", 6190, "Alaska"), sommet("Kilimandjaro", 5895, "Tanzanie"), sommet("Elbrouz", 5642, "Russie"),
    sommet("Mont Blanc", 4806, "France / Italie"), sommet("Cervin", 4478, "Suisse / Italie"), sommet("Mont Fuji", 3776, "Japon"),
    sommet("Teide", 3715, "Canaries"), sommet("Pic du Midi de Bigorre", 2877, "Pyrénées"), sommet("Mont Ventoux", 1910, "Provence"),
    sommet("Puy de Dôme", 1465, "Auvergne"),
  ],
};
const ile = (nom: string, surface: number, emoji: string) =>
  el(nom, surface, surface >= 1e6 ? `${virgule(Math.round(surface / 1e4) / 100)} M km²` : `${surface.toLocaleString("fr-FR")} km²`, emoji);
export const ILES: Famille = {
  theme: "geo", question: "Quelle île est la plus grande ?", unite: "nombre",
  elements: [
    ile("Groenland", 2_166_000, "🇬🇱"), ile("Nouvelle-Guinée", 786_000, "🏝️"), ile("Bornéo", 743_000, "🏝️"), ile("Madagascar", 587_000, "🇲🇬"),
    ile("Sumatra", 473_000, "🏝️"), ile("Honshu", 228_000, "🇯🇵"), ile("Grande-Bretagne", 209_000, "🇬🇧"), ile("Cuba", 105_000, "🇨🇺"),
    ile("Islande", 103_000, "🇮🇸"), ile("Sicile", 25_700, "🇮🇹"), ile("Sardaigne", 24_100, "🇮🇹"), ile("Chypre", 9_250, "🇨🇾"),
    ile("Corse", 8_680, "🏝️"), ile("Majorque", 3_640, "🇪🇸"), ile("La Réunion", 2_510, "🏝️"), ile("Martinique", 1_130, "🏝️"), ile("Tahiti", 1_045, "🏝️"),
  ],
};

// ---------------------------------------------------------------- Foot
const buts = (nom: string, n: number) => el(nom, n, `${n} buts`, "🇫🇷");
export const BUTS_BLEUS: Famille = {
  theme: "foot", question: "Qui a marqué le plus de buts avec l'équipe de France ?", unite: "nombre",
  elements: [
    buts("Olivier Giroud", 57), buts("Thierry Henry", 51), buts("Antoine Griezmann", 44), buts("Michel Platini", 41), buts("Karim Benzema", 37),
    buts("David Trezeguet", 34), buts("Zinédine Zidane", 31), buts("Just Fontaine", 30), buts("Jean-Pierre Papin", 30), buts("Youri Djorkaeff", 28),
    buts("Sylvain Wiltord", 26), buts("Eric Cantona", 20), buts("Franck Ribéry", 16), buts("Robert Pirès", 14),
  ],
};
// Sans le PSG : son total change chaque saison.
export const CHAMPIONS_FRANCE: Famille = {
  theme: "foot", question: "Quel club a été le plus de fois champion de France ?", unite: "nombre",
  elements: [
    ["AS Saint-Étienne", 10], ["OM", 9], ["FC Nantes", 8], ["AS Monaco", 8], ["OL", 7], ["Girondins de Bordeaux", 6], ["Stade de Reims", 6],
    ["OGC Nice", 4], ["LOSC", 4], ["FC Sochaux", 2], ["FC Sète", 2], ["RC Lens", 1], ["Montpellier", 1], ["RC Strasbourg", 1], ["AJ Auxerre", 1],
  ].map(([n, v]) => el(n as string, v as number, `${v} titre${(v as number) > 1 ? "s" : ""}`, "🏆")),
};

// ---------------------------------------------------------------- Films
const oscars = (nom: string, n: number, annee: string) => el(nom, n, `${n} Oscar${n > 1 ? "s" : ""}`, "🏆", annee);
export const OSCARS: Famille = {
  theme: "films", question: "Quel film a gagné le plus d'Oscars ?", unite: "nombre",
  elements: [
    oscars("Ben-Hur", 11, "1959"), oscars("Titanic", 11, "1997"), oscars("Le Seigneur des anneaux : Le Retour du roi", 11, "2003"),
    oscars("West Side Story", 10, "1961"), oscars("Le Patient anglais", 9, "1996"), oscars("Le Dernier Empereur", 9, "1987"),
    oscars("Autant en emporte le vent", 8, "1939"), oscars("Amadeus", 8, "1984"), oscars("Slumdog Millionaire", 8, "2008"), oscars("Gandhi", 8, "1982"),
    oscars("Oppenheimer", 7, "2023"), oscars("Everything Everywhere All at Once", 7, "2022"), oscars("La La Land", 6, "2016"),
    oscars("Forrest Gump", 6, "1994"), oscars("Gladiator", 5, "2000"), oscars("The Artist", 5, "2011"), oscars("Le Silence des agneaux", 5, "1991"),
    oscars("Parasite", 4, "2019"), oscars("Le Parrain", 3, "1972"), oscars("Joker", 2, "2019"),
  ],
};
const entrees = (nom: string, millions: number, annee: string) => el(nom, millions, `${virgule(millions)} M d'entrées`, "🎟️", annee);
export const ENTREES_FRANCE: Famille = {
  theme: "films", question: "Quel film a fait le plus d'entrées en France ?", unite: "nombre", rapportMin: 1.08,
  elements: [
    entrees("Titanic", 21.8, "1998"), entrees("Bienvenue chez les Ch'tis", 20.5, "2008"), entrees("Intouchables", 19.4, "2011"),
    entrees("La Grande Vadrouille", 17.3, "1966"), entrees("Avatar", 14.8, "2009"), entrees("Astérix : Mission Cléopâtre", 14.6, "2002"),
    entrees("Les Visiteurs", 13.8, "1993"), entrees("Qu'est-ce qu'on a fait au Bon Dieu ?", 12.4, "2014"), entrees("Un p'tit truc en plus", 10.8, "2024"),
    entrees("Taxi 2", 10.3, "2000"), entrees("Le Roi lion", 10.1, "1994"), entrees("Harry Potter à l'école des sorciers", 9.4, "2001"),
    entrees("Le Dîner de cons", 9.2, "1998"), entrees("Les Choristes", 8.6, "2004"), entrees("Avengers : Endgame", 7, "2019"), entrees("Joker", 5.6, "2019"),
  ],
};

// ---------------------------------------------------------------- Musique
const sorti = (titre: string, artiste: string, annee: number): Element => ({ ...el(titre, annee, String(annee), "🎵", artiste), son: [artiste, titre] });
export const SORTIE_SONS: Famille = {
  theme: "musique", question: "Quel son est sorti en premier ?", unite: "annee",
  elements: [
    sorti("Hey Jude", "The Beatles", 1968), sorti("Imagine", "John Lennon", 1971), sorti("Bohemian Rhapsody", "Queen", 1975),
    sorti("Hotel California", "Eagles", 1977), sorti("Billie Jean", "Michael Jackson", 1983), sorti("Mistral gagnant", "Renaud", 1985),
    sorti("Smells Like Teen Spirit", "Nirvana", 1991), sorti("I Will Always Love You", "Whitney Houston", 1992), sorti("Wonderwall", "Oasis", 1995),
    sorti("...Baby One More Time", "Britney Spears", 1998), sorti("Still D.R.E.", "Dr. Dre", 1999), sorti("Lose Yourself", "Eminem", 2002),
    sorti("In Da Club", "50 Cent", 2003), sorti("Crazy in Love", "Beyoncé", 2003), sorti("Gasolina", "Daddy Yankee", 2004),
    sorti("Umbrella", "Rihanna", 2007), sorti("Single Ladies", "Beyoncé", 2008), sorti("Alors on danse", "Stromae", 2009),
    sorti("Je veux", "Zaz", 2010), sorti("Rolling in the Deep", "Adele", 2010), sorti("Gangnam Style", "PSY", 2012),
    sorti("Get Lucky", "Daft Punk", 2013), sorti("Papaoutai", "Stromae", 2013), sorti("Dernière danse", "Indila", 2013),
    sorti("Uptown Funk", "Mark Ronson", 2014), sorti("Despacito", "Luis Fonsi", 2017), sorti("Shape of You", "Ed Sheeran", 2017),
    sorti("Djadja", "Aya Nakamura", 2018), sorti("Blinding Lights", "The Weeknd", 2019), sorti("Bad Guy", "Billie Eilish", 2019),
    sorti("As It Was", "Harry Styles", 2022), sorti("Flowers", "Miley Cyrus", 2023), sorti("Espresso", "Sabrina Carpenter", 2024),
  ],
};

// ---------------------------------------------------------------- Ventes d'albums dans le monde (estimations)
const vente = (nom: string, artiste: string, millions: number): Element => ({ ...el(nom, millions, `≈ ${millions} M de ventes`, "💿", artiste), album: [artiste, nom] });
export const ALBUMS_MONDE: Famille = {
  theme: "certifs", question: "Quel album s'est le plus vendu dans le monde ?", unite: "nombre", rapportMin: 1.25,
  elements: [
    vente("Thriller", "Michael Jackson", 70), vente("Back in Black", "AC/DC", 50), vente("The Dark Side of the Moon", "Pink Floyd", 45),
    vente("The Bodyguard", "Whitney Houston", 45), vente("Bat Out of Hell", "Meat Loaf", 43), vente("Rumours", "Fleetwood Mac", 40),
    vente("Come On Over", "Shania Twain", 40), vente("Grease", "John Travolta", 38), vente("Bad", "Michael Jackson", 35),
    vente("Jagged Little Pill", "Alanis Morissette", 33), vente("Falling into You", "Céline Dion", 32), vente("Hotel California", "Eagles", 32),
    vente("21", "Adele", 31), vente("Let's Talk About Love", "Céline Dion", 31), vente("Nevermind", "Nirvana", 30),
    vente("Appetite for Destruction", "Guns N' Roses", 30), vente("Brothers in Arms", "Dire Straits", 30),
  ],
};

// ---------------------------------------------------------------- Fortune : les sportifs les mieux payés (Forbes 2025, sur 12 mois)
const gains = (nom: string, m: number, emoji: string) => el(nom, m, `${virgule(m)} M$`, emoji, "gains sur 1 an");
export const SPORTIFS_PAYES: Famille = {
  theme: "fortune", question: "Quel sportif a gagné le plus d'argent en un an ?", unite: "nombre", source: "Forbes 2025",
  elements: [
    gains("Cristiano Ronaldo", 275, "⚽"), gains("Stephen Curry", 156, "🏀"), gains("Tyson Fury", 146, "🥊"), gains("Dak Prescott", 137, "🏈"),
    gains("Messi", 135, "⚽"), gains("LeBron James", 133.8, "🏀"), gains("Juan Soto", 114, "⚾"), gains("Karim Benzema", 104, "⚽"),
    gains("Shohei Ohtani", 102.5, "⚾"), gains("Kevin Durant", 101.4, "🏀"),
  ],
};

// ---------------------------------------------------------------- Palmarès
export const TITRES_F1: Famille = {
  theme: "palmares", question: "Quel pilote a gagné le plus de titres de champion du monde de F1 ?", unite: "nombre", bandes: PETITS_NOMBRES,
  elements: [
    ["Michael Schumacher", 7], ["Juan Manuel Fangio", 5], ["Alain Prost", 4], ["Sebastian Vettel", 4], ["Ayrton Senna", 3], ["Niki Lauda", 3],
    ["Nelson Piquet", 3], ["Jackie Stewart", 3], ["Mika Häkkinen", 2], ["Jim Clark", 2], ["Kimi Räikkönen", 1], ["Jenson Button", 1],
    ["Nico Rosberg", 1], ["Nigel Mansell", 1],
  ].map(([n, v]) => titres(n as string, v as number, "titre", "🏎️")),
};
export const TOUR_DE_FRANCE: Famille = {
  theme: "palmares", question: "Qui a gagné le plus de Tours de France ?", unite: "nombre", bandes: PETITS_NOMBRES,
  elements: [
    ["Bernard Hinault", 5], ["Eddy Merckx", 5], ["Jacques Anquetil", 5], ["Miguel Indurain", 5], ["Chris Froome", 4], ["Greg LeMond", 3],
    ["Louison Bobet", 3], ["Laurent Fignon", 2], ["Alberto Contador", 2], ["Bernard Thévenet", 2], ["Bradley Wiggins", 1], ["Vincenzo Nibali", 1],
    ["Egan Bernal", 1], ["Geraint Thomas", 1],
  ].map(([n, v]) => titres(n as string, v as number, "victoire", "🚴")),
};
export const EUROS: Famille = {
  theme: "palmares", question: "Quel pays a gagné le plus d'Euros de foot ?", unite: "nombre", bandes: PETITS_NOMBRES,
  elements: [
    ["Espagne", 4, "🇪🇸"], ["Allemagne", 3, "🇩🇪"], ["France", 2, "🇫🇷"], ["Italie", 2, "🇮🇹"], ["Portugal", 1, "🇵🇹"], ["Pays-Bas", 1, "🇳🇱"],
    ["Grèce", 1, "🇬🇷"], ["Danemark", 1, "🇩🇰"],
  ].map(([n, v, e]) => titres(n as string, v as number, "titre", e as string)),
};
export const OR_OLYMPIQUE: Famille = {
  theme: "palmares", question: "Qui a gagné le plus de médailles d'or aux JO ?", unite: "nombre",
  elements: [
    ["Michael Phelps", 23], ["Katie Ledecky", 9], ["Carl Lewis", 9], ["Usain Bolt", 8], ["Simone Biles", 7], ["Teddy Riner", 5],
    ["Martin Fourcade", 5], ["Léon Marchand", 4], ["Tony Estanguet", 3], ["Marie-José Pérec", 3],
  ].map(([n, v]) => el(n as string, v as number, `${v} médaille${(v as number) > 1 ? "s" : ""} d'or`, "🥇")),
};

// ================================================================ Photos
// Objets, lieux, drapeaux, et les personnalités (PERSONNES, plus bas), comme dans Casting.
// IMAGES_WIKI : nom de l'élément → titre de la page Wikipédia (fr) dont on prend la photo principale.

export const IMAGES_WIKI: Record<string, string> = {
  // Villes
  "Marseille": "Marseille", "Lyon": "Lyon", "Toulouse": "Toulouse", "Nice": "Nice", "Nantes": "Nantes", "Montpellier": "Montpellier",
  "Strasbourg": "Strasbourg", "Bordeaux": "Bordeaux", "Lille": "Lille", "Rennes": "Rennes", "Reims": "Reims", "Saint-Étienne": "Saint-Étienne",
  "Le Havre": "Le Havre", "Grenoble": "Grenoble", "Dijon": "Dijon", "Angers": "Angers", "Nîmes": "Nîmes", "Clermont-Ferrand": "Clermont-Ferrand",
  "Le Mans": "Le Mans", "Brest": "Brest", "Tours": "Tours", "Amiens": "Amiens", "Limoges": "Limoges", "Perpignan": "Perpignan", "Metz": "Metz",
  "Besançon": "Besançon", "Orléans": "Orléans", "Rouen": "Rouen", "Mulhouse": "Mulhouse", "Caen": "Caen", "Nancy": "Nancy", "Roubaix": "Roubaix",
  "Avignon": "Avignon", "Poitiers": "Poitiers", "La Rochelle": "La Rochelle", "Ajaccio": "Ajaccio", "Bayonne": "Bayonne",
  // Monuments
  "Burj Khalifa": "Burj Khalifa", "Tokyo Skytree": "Tokyo Skytree", "One World Trade Center": "One World Trade Center", "Taipei 101": "Taipei 101",
  "Tours Petronas": "Tours jumelles Petronas", "Empire State Building": "Empire State Building", "Tour Eiffel": "Tour Eiffel", "Tour First": "Tour First",
  "Tour Montparnasse": "Tour Montparnasse", "Cathédrale de Cologne": "Cathédrale de Cologne", "Pyramide de Khéops": "Pyramide de Khéops",
  "Big Ben": "Big Ben", "Statue de la Liberté": "Statue de la Liberté", "Tour de Pise": "Tour de Pise", "Arc de Triomphe": "Arc de triomphe de l'Étoile",
  "Christ Rédempteur": "Christ Rédempteur (Rio de Janeiro)",
  // Stades
  "Wembley": "Stade de Wembley", "Stade Azteca": "Stade Azteca", "Santiago Bernabéu": "Stade Santiago-Bernabéu", "Stade de France": "Stade de France",
  "Maracanã": "Stade Maracanã", "San Siro": "Stade Giuseppe-Meazza", "Allianz Arena": "Allianz Arena", "Old Trafford": "Old Trafford",
  "Vélodrome": "Stade Vélodrome", "Anfield": "Anfield", "Groupama Stadium": "Parc Olympique lyonnais", "Pierre-Mauroy": "Stade Pierre-Mauroy",
  "Parc des Princes": "Parc des Princes", "Geoffroy-Guichard": "Stade Geoffroy-Guichard", "Allianz Riviera": "Allianz Riviera",
  // Voitures
  "Ferrari SF90": "Ferrari SF90 Stradale", "Rolls-Royce Cullinan": "Rolls-Royce Cullinan", "Lamborghini Urus": "Lamborghini Urus",
  "Mercedes Classe G": "Mercedes-Benz Classe G", "BMW M3": "BMW M3", "Tesla Model 3": "Tesla Model 3", "Volkswagen Golf": "Volkswagen Golf VIII",
  "Peugeot 208": "Peugeot 208 II", "Dacia Sandero": "Dacia Sandero III", "Citroën Ami": "Citroën Ami (2020)", "Bugatti Chiron": "Bugatti Chiron",
  "Lamborghini Revuelto": "Lamborghini Revuelto", "Porsche 911 Turbo S": "Porsche 911 (992)", "Tesla Model S Plaid": "Tesla Model S",
  "Golf GTI": "Volkswagen Golf GTI", "Fiat 500": "Fiat 500 (2007)", "Smart Fortwo": "Smart Fortwo",
  // Objets et prix
  "PS5": "PlayStation 5", "PS4": "PlayStation 4", "Nintendo Switch": "Nintendo Switch", "Nintendo Switch 2": "Nintendo Switch 2",
  "Xbox Series S": "Xbox Series X et Series S", "Steam Deck": "Steam Deck", "iPhone 16 Pro": "iPhone 16 Pro", "AirPods Pro 2": "AirPods Pro",
  "MacBook Air M1": "MacBook Air", "Une baguette": "Baguette (pain)", "Un café au comptoir": "Expresso", "Un Big Mac": "Big Mac",
  "Un kebab frites": "Kebab", "Une place de ciné": "Salle de cinéma", "Pass Navigo (1 mois)": "Passe Navigo", "Des AirPods 4": "AirPods",
  "Une PS5": "PlayStation 5", "Un iPhone neuf": "iPhone 17", "Le permis de conduire": "Permis de conduire en France",
  "PS3": "PlayStation 3", "Xbox One": "Xbox One", "Xbox Series X": "Xbox Series X et Series S", "Xbox 360": "Xbox 360", "Wii": "Wii",
  "Wii U": "Wii U", "Nintendo DS": "Nintendo DS", "PS5 Pro": "PlayStation 5", "PS Vita": "PlayStation Vita", "Meta Quest 3": "Meta Quest 3",
  "Apple Vision Pro": "Apple Vision Pro", "iPhone X": "iPhone X", "AirPods (1re génération)": "AirPods",
  "Un ticket de métro à Paris": "Métro de Paris", "Un menu Best Of chez McDo": "McDonald's", "Une pinte à Paris": "Bière",
  "Un plein d'essence": "Station-service", "Un abonnement salle de sport (1 mois)": "Salle de sport", "Une paire d'Air Force 1": "Nike Air Force 1",
  "Un Kinder Bueno": "Kinder Bueno", "Un billet Paris-Marseille en TGV": "TGV",
  // Voitures ajoutées
  "Aston Martin DB12": "Aston Martin DB12", "Porsche 911 Carrera": "Porsche 911 (992)", "Range Rover": "Range Rover", "Audi RS6": "Audi RS6",
  "Tesla Model Y": "Tesla Model Y", "Audi A3": "Audi A3", "Toyota Yaris": "Toyota Yaris", "Renault Clio": "Renault Clio V", "Mercedes Classe A": "Mercedes-Benz Classe A",
  "McLaren 720S": "McLaren 720S", "Audi R8": "Audi R8", "Renault Twingo": "Renault Twingo",
  // Fleuves, sommets, îles
  "Nil": "Nil", "Yangzi Jiang": "Yangzi Jiang", "Ienisseï": "Ienisseï", "Fleuve Jaune": "Fleuve Jaune", "Congo": "Congo (fleuve)", "Mékong": "Mékong",
  "Niger": "Niger (fleuve)", "Volga": "Volga", "Danube": "Danube", "Gange": "Gange", "Rhin": "Rhin", "Loire": "Loire (fleuve)", "Rhône": "Rhône (fleuve)",
  "Seine": "Seine", "Tamise": "Tamise", "Everest": "Everest", "K2": "K2", "Kangchenjunga": "Kangchenjunga", "Aconcagua": "Aconcagua",
  "Denali": "Denali", "Kilimandjaro": "Kilimandjaro", "Elbrouz": "Elbrouz", "Mont Blanc": "Mont Blanc", "Cervin": "Cervin", "Mont Fuji": "Mont Fuji",
  "Teide": "Teide", "Pic du Midi de Bigorre": "Pic du Midi de Bigorre", "Mont Ventoux": "Mont Ventoux", "Puy de Dôme": "Puy de Dôme",
  "Groenland": "Groenland", "Nouvelle-Guinée": "Nouvelle-Guinée", "Bornéo": "Bornéo", "Madagascar": "Madagascar", "Sumatra": "Sumatra",
  "Honshu": "Honshū", "Grande-Bretagne": "Grande-Bretagne", "Cuba": "Cuba", "Islande": "Islande", "Sicile": "Sicile", "Sardaigne": "Sardaigne",
  "Chypre": "Chypre (pays)", "Corse": "Corse", "Majorque": "Majorque", "La Réunion": "La Réunion", "Martinique": "Martinique", "Tahiti": "Tahiti",
};

// PERSONNES : nom affiché → titre de la page Wikipédia (fr) de la personne. Sa photo principale (fichier libre de
// Wikimedia Commons, comme pour Casting) s'affiche sur la carte, en portrait.
export const PERSONNES: Record<string, string> = {
  "Booba": "Booba", "Rohff": "Rohff", "Kaaris": "Kaaris", "La Fouine": "La Fouine", "Damso": "Damso", "Nekfeu": "Nekfeu",
  "Orelsan": "Orelsan", "Gims": "Gims", "Aya Nakamura": "Aya Nakamura", "Lacrim": "Lacrim", "MC Solaar": "MC Solaar",
  "Oxmo Puccino": "Oxmo Puccino", "JoeyStarr": "JoeyStarr", "Eminem": "Eminem", "Jay-Z": "Jay-Z",
  "Kanye West": "Kanye West", "Snoop Dogg": "Snoop Dogg", "50 Cent": "50 Cent", "Kendrick Lamar": "Kendrick Lamar",
  "Post Malone": "Post Malone", "Nicki Minaj": "Nicki Minaj", "Lil Wayne": "Lil Wayne", "Dr. Dre": "Dr. Dre", "Cardi B": "Cardi B",
  "Soolking": "Soolking", "Jul": "Jul (rappeur)", "Ninho": "Ninho", "Niska": "Niska", "SCH": "SCH (rappeur)",
  "Soprano": "Soprano (rappeur)", "Akhenaton": "Akhenaton (rappeur)", "Vald": "Vald", "Drake": "Drake (rappeur)",
  "2Pac": "Tupac Shakur", "Messi": "Lionel Messi", "Messi au PSG": "Lionel Messi", "Cristiano Ronaldo": "Cristiano Ronaldo",
  "Cristiano Ronaldo au Real": "Cristiano Ronaldo", "Neymar": "Neymar", "Neymar au PSG": "Neymar", "Mbappé": "Kylian Mbappé",
  "Kylian Mbappé": "Kylian Mbappé", "Mbappé au PSG": "Kylian Mbappé", "Mbappé au Real": "Kylian Mbappé", "Benzema": "Karim Benzema",
  "Karim Benzema": "Karim Benzema", "Zidane": "Zinédine Zidane", "Zinédine Zidane": "Zinédine Zidane", "Zidane au Real": "Zinédine Zidane",
  "Griezmann": "Antoine Griezmann", "Griezmann au Barça": "Antoine Griezmann", "Giroud": "Olivier Giroud", "Pogba": "Paul Pogba",
  "Pogba à Manchester United": "Paul Pogba", "Ronaldinho": "Ronaldinho", "Ronaldinho au Barça": "Ronaldinho",
  "Zlatan": "Zlatan Ibrahimović", "Haaland": "Erling Haaland", "Erling Haaland": "Erling Haaland",
  "Haaland à Manchester City": "Erling Haaland", "Dembélé": "Ousmane Dembélé", "Ousmane Dembélé": "Ousmane Dembélé",
  "Kanté": "N'Golo Kanté", "Ribéry": "Franck Ribéry", "Franck Ribéry": "Franck Ribéry", "Lewandowski": "Robert Lewandowski",
  "Robert Lewandowski": "Robert Lewandowski", "Modrić": "Luka Modrić", "Luka Modrić": "Luka Modrić", "Vinícius Jr": "Vinícius Júnior",
  "Bellingham": "Jude Bellingham", "Ronaldo (R9)": "Ronaldo Luís Nazário de Lima", "Ronaldo (R9) à l'Inter": "Ronaldo Luís Nazário de Lima",
  "João Félix à l'Atlético": "João Félix", "Bale au Real": "Gareth Bale", "Higuaín à la Juventus": "Gonzalo Higuaín", "Kaká": "Kaká",
  "Kaká au Real": "Kaká", "Xavi": "Xavi Hernández", "Thierry Henry": "Thierry Henry", "Didier Deschamps": "Didier Deschamps",
  "Lamine Yamal": "Lamine Yamal", "Michel Platini": "Michel Platini", "Johan Cruyff": "Johan Cruyff",
  "Marco van Basten": "Marco van Basten", "Franz Beckenbauer": "Franz Beckenbauer", "Harry Kane": "Harry Kane",
  "Jean-Pierre Papin": "Jean-Pierre Papin", "Andrés Iniesta": "Andrés Iniesta", "David Beckham": "David Beckham",
  "LeBron James": "LeBron James", "Michael Jordan": "Michael Jordan", "Teddy Riner": "Teddy Riner", "Usain Bolt": "Usain Bolt",
  "Serena Williams": "Serena Williams", "Rafael Nadal": "Rafael Nadal", "Roger Federer": "Roger Federer",
  "Novak Djokovic": "Novak Djokovic", "Shaquille O'Neal": "Shaquille O'Neal", "Tiger Woods": "Tiger Woods",
  "Carlos Alcaraz": "Carlos Alcaraz", "Venus Williams": "Venus Williams", "Jannik Sinner": "Jannik Sinner", "Andy Murray": "Andy Murray",
  "Alexander Zverev": "Alexander Zverev", "Kobe Bryant": "Kobe Bryant", "Magic Johnson": "Magic Johnson", "Tim Duncan": "Tim Duncan",
  "Stephen Curry": "Stephen Curry", "Tony Parker": "Tony Parker", "Kevin Durant": "Kevin Durant",
  "Giannis Antetokounmpo": "Giannis Antetokounmpo", "Nikola Jokić": "Nikola Jokić", "Jalen Brunson": "Jalen Brunson",
  "Wembanyama": "Victor Wembanyama", "Beyoncé": "Beyoncé", "Rihanna": "Rihanna", "Taylor Swift": "Taylor Swift",
  "Michael Jackson": "Michael Jackson", "Lady Gaga": "Lady Gaga", "Bruno Mars": "Bruno Mars", "The Weeknd": "The Weeknd",
  "Billie Eilish": "Billie Eilish", "Justin Bieber": "Justin Bieber", "Ed Sheeran": "Ed Sheeran", "Dua Lipa": "Dua Lipa",
  "Stromae": "Stromae", "Ariana Grande": "Ariana Grande", "Selena Gomez": "Selena Gomez", "Jennifer Lopez": "Jennifer Lopez",
  "Miley Cyrus": "Miley Cyrus", "Omar Sy": "Omar Sy", "Jamel Debbouze": "Jamel Debbouze", "Kev Adams": "Kev Adams",
  "Cyril Hanouna": "Cyril Hanouna", "Leonardo DiCaprio": "Leonardo DiCaprio", "Brad Pitt": "Brad Pitt", "Tom Cruise": "Tom Cruise",
  "Will Smith": "Will Smith", "Dwayne Johnson": "Dwayne Johnson", "Kim Kardashian": "Kim Kardashian", "Zendaya": "Zendaya",
  "Danny DeVito": "Danny DeVito", "Steven Spielberg": "Steven Spielberg", "George Lucas": "George Lucas",
  "Arnold Schwarzenegger": "Arnold Schwarzenegger", "Kevin Hart": "Kevin Hart", "Kylie Jenner": "Kylie Jenner", "Squeezie": "Squeezie",
  "Tibo InShape": "Tibo InShape", "Inoxtag": "Inoxtag", "Amixem": "Amixem", "Elon Musk": "Elon Musk", "Jeff Bezos": "Jeff Bezos",
  "Mark Zuckerberg": "Mark Zuckerberg", "Bill Gates": "Bill Gates", "Steve Jobs": "Steve Jobs", "Bernard Arnault": "Bernard Arnault",
  "Jensen Huang": "Jensen Huang", "Warren Buffett": "Warren Buffett", "Xavier Niel": "Xavier Niel", "Madonna": "Madonna",
  "Angèle": "Angèle (chanteuse)", "Cyprien": "Cyprien Iov", "Norman": "Norman Thavaud", "Michou": "Michou (vidéaste)",
};

// Drapeaux (codes ISO pour flagcdn).
export const DRAPEAUX: Record<string, string> = {
  "Inde": "in", "Chine": "cn", "États-Unis": "us", "Indonésie": "id", "Pakistan": "pk", "Nigeria": "ng", "Brésil": "br", "Bangladesh": "bd",
  "Russie": "ru", "Mexique": "mx", "Japon": "jp", "Égypte": "eg", "Philippines": "ph", "RD Congo": "cd", "Vietnam": "vn", "Iran": "ir",
  "Turquie": "tr", "Allemagne": "de", "Thaïlande": "th", "Royaume-Uni": "gb", "France": "fr", "Afrique du Sud": "za", "Italie": "it",
  "Kenya": "ke", "Colombie": "co", "Corée du Sud": "kr", "Espagne": "es", "Algérie": "dz", "Argentine": "ar", "Canada": "ca", "Maroc": "ma",
  "Pologne": "pl", "Arabie saoudite": "sa", "Côte d'Ivoire": "ci", "Cameroun": "cm", "Australie": "au", "Mali": "ml", "Sénégal": "sn",
  "Pays-Bas": "nl", "Tunisie": "tn", "Belgique": "be", "Portugal": "pt", "Grèce": "gr", "Suisse": "ch", "France métropolitaine": "fr",
  "Uruguay": "uy", "Angleterre": "gb-eng", "Kazakhstan": "kz", "Pérou": "pe", "Suède": "se", "Norvège": "no", "Irlande": "ie", "Danemark": "dk",
};

// Affiches de films (TMDB) : nom de la carte → [titre original pour la recherche, année de sortie].
export const FILMS_TMDB: Record<string, [string, number]> = {
  "Le Parrain": ["The Godfather", 1972], "Star Wars (le premier)": ["Star Wars", 1977], "E.T.": ["E.T. the Extra-Terrestrial", 1982],
  "Scarface": ["Scarface", 1983], "Retour vers le futur": ["Back to the Future", 1985], "Jurassic Park": ["Jurassic Park", 1993],
  "Les Visiteurs": ["Les Visiteurs", 1993], "Le Roi lion": ["The Lion King", 1994], "Pulp Fiction": ["Pulp Fiction", 1994],
  "La Haine": ["La Haine", 1995], "Toy Story": ["Toy Story", 1995], "Titanic": ["Titanic", 1997], "Taxi": ["Taxi", 1998],
  "Matrix": ["The Matrix", 1999], "Gladiator": ["Gladiator", 2000], "Shrek": ["Shrek", 2001],
  "Harry Potter à l'école des sorciers": ["Harry Potter and the Philosopher's Stone", 2001],
  "Astérix : Mission Cléopâtre": ["Astérix & Obélix : Mission Cléopâtre", 2002], "The Dark Knight": ["The Dark Knight", 2008],
  "Bienvenue chez les Ch'tis": ["Bienvenue chez les Ch'tis", 2008], "Avatar": ["Avatar", 2009], "Inception": ["Inception", 2010],
  "Intouchables": ["Intouchables", 2011], "Interstellar": ["Interstellar", 2014], "Avengers : Endgame": ["Avengers: Endgame", 2019],
  "Joker": ["Joker", 2019], "Oppenheimer": ["Oppenheimer", 2023], "Avatar : La Voie de l'eau": ["Avatar: The Way of Water", 2022],
  "Star Wars : Le Réveil de la Force": ["Star Wars: The Force Awakens", 2015], "Avengers : Infinity War": ["Avengers: Infinity War", 2018],
  "Spider-Man : No Way Home": ["Spider-Man: No Way Home", 2021], "Vice-versa 2": ["Inside Out 2", 2024], "Jurassic World": ["Jurassic World", 2015],
  "Le Roi lion (2019)": ["The Lion King", 2019], "Top Gun : Maverick": ["Top Gun: Maverick", 2022], "Barbie": ["Barbie", 2023],
  "La Reine des neiges 2": ["Frozen II", 2019], "Super Mario Bros, le film": ["The Super Mario Bros. Movie", 2023],
  "Black Panther": ["Black Panther", 2018], "Lucy": ["Lucy", 2014],
  "Le Seigneur des anneaux : Le Retour du roi": ["The Lord of the Rings: The Return of the King", 2003], "Forrest Gump": ["Forrest Gump", 1994],
  "Ben-Hur": ["Ben-Hur", 1959], "West Side Story": ["West Side Story", 1961], "Le Patient anglais": ["The English Patient", 1996],
  "Le Dernier Empereur": ["The Last Emperor", 1987], "Autant en emporte le vent": ["Gone with the Wind", 1939], "Amadeus": ["Amadeus", 1984],
  "Slumdog Millionaire": ["Slumdog Millionaire", 2008], "Gandhi": ["Gandhi", 1982], "Everything Everywhere All at Once": ["Everything Everywhere All at Once", 2022],
  "La La Land": ["La La Land", 2016], "The Artist": ["The Artist", 2011], "Le Silence des agneaux": ["The Silence of the Lambs", 1991],
  "Parasite": ["Parasite", 2019], "La Grande Vadrouille": ["La Grande Vadrouille", 1966],
  "Qu'est-ce qu'on a fait au Bon Dieu ?": ["Qu'est-ce qu'on a fait au Bon Dieu ?", 2014], "Un p'tit truc en plus": ["Un p'tit truc en plus", 2024],
  "Taxi 2": ["Taxi 2", 2000], "Le Dîner de cons": ["Le Dîner de cons", 1998], "Les Choristes": ["Les Choristes", 2004],
  "Avengers": ["The Avengers", 2012], "Fast & Furious 7": ["Furious 7", 2015], "Avengers : L'Ère d'Ultron": ["Avengers: Age of Ultron", 2015],
  "Harry Potter et les Reliques de la Mort, 2e partie": ["Harry Potter and the Deathly Hallows: Part 2", 2011],
  "Deadpool & Wolverine": ["Deadpool & Wolverine", 2024], "La Reine des neiges": ["Frozen", 2013], "Iron Man 3": ["Iron Man 3", 2013],
  "Les Minions": ["Minions", 2015], "Aquaman": ["Aquaman", 2018], "Skyfall": ["Skyfall", 2012], "Toy Story 4": ["Toy Story 4", 2019],
  "Vaiana 2": ["Moana 2", 2024], "Le Monde de Dory": ["Finding Dory", 2016],
};

// Thème Rap : seulement ces artistes (la base du Roland Gamos contient aussi des chanteurs et des groupes). Noms simplifiés.
const simplifier = (t: string) => t.normalize("NFD").replace(/[\u0300-\u036f]/g, "").toLowerCase().replace(/[^a-z0-9]/g, "");
export const RAPPEURS = new Set([
  // France / Belgique / Suisse
  "Jul", "Ninho", "GIMS", "Maître Gims", "Booba", "PNL", "Damso", "Niska", "Lacrim", "Soprano", "Djadja & Dinaz", "SCH", "Nekfeu", "Naps", "Orelsan",
  "Koba LaD", "Black M", "Sexion d'Assaut", "PLK", "Gazo", "Maes", "Werenoi", "Kaaris", "La Fouine", "Sofiane", "MHD", "Alonzo", "Soolking", "SDM",
  "Mister You", "Zola", "Niro", "Tiakola", "Lartiste", "Bigflo & Oli", "Vald", "Hamza", "Freeze Corleone", "Heuss L'enfoiré", "Rohff", "IAM",
  "Kery James", "Leto", "Josman", "Laylow", "Jok'air", "Kekra", "Timal", "Dinos", "Lomepal", "Médine", "Oxmo Puccino", "MC Solaar", "Diam's",
  "Kalash", "Kalash Criminel", "Hornet La Frappe", "Rim'K", "113", "Youssoupha", "Sadek", "Moha La Squale", "Guy2Bezbar", "Zkr", "Bouss",
  "Ziak", "Gradur", "Ademo", "N.O.S", "Nessbeal", "Sinik", "Kenza Farah", "Jok'Air", "Rsko", "L2B", "Favé", "Ninho & Jul",
  "Booba & Kaaris", "Big Flo & Oli", "Lefa", "Dosseh", "Seth Gueko", "Sneazzy", "Georgio", "Népal", "Alpha Wann", "Disiz", "Disiz la Peste",
  "Stomy Bugsy", "Doc Gynéco", "Suprême NTM", "NTM", "Joeystarr", "Akhenaton", "Sniper", "Fonky Family", "Psy 4 de la Rime", "Tunisiano",
  "Keblack", "Naza", "Kendji Girac & Soolking", "Dadju & Ninho", "Hatik", "Bosh", "Gambi", "Jazzy Bazz", "Caballero & JeanJass", "Damso & Hamza",
  "Shay", "Aya Nakamura & Ninho", "Morad", "Leto & Ninho", "Tayc & Ninho", "4Keus", "Sch & Jul", "Landy", "Elams", "Mig", "Le Rat Luciano",
  "Rémy", "Ninho", "Zed", "Fianso", "Benash", "Djadja", "Dinaz", "So La Lune", "Luv Resval", "La Feve", "Kerchak", "Werenoi & Ninho",
  // États-Unis / Royaume-Uni / Canada
  "Drake", "Eminem", "Snoop Dogg", "50 Cent", "Nicki Minaj", "Wiz Khalifa", "Kendrick Lamar", "Lil Wayne", "Kanye West", "Ye", "Dr. Dre", "Future",
  "JAY Z", "Jay-Z", "Tyga", "Iggy Azalea", "Travis Scott", "Migos", "J. Cole", "T.I.", "Cardi B", "Ice Cube", "A$AP Rocky", "Lil Jon", "The Game",
  "Rick Ross", "Lil Nas X", "Childish Gambino", "Big Sean", "Young Thug", "21 Savage", "Post Malone", "Juice WRLD", "XXXTENTACION", "Lil Baby",
  "Lil Uzi Vert", "Playboi Carti", "Metro Boomin", "Pop Smoke", "Polo G", "Roddy Ricch", "DaBaby", "Megan Thee Stallion", "Doja Cat",
  "Busta Rhymes", "Nas", "The Notorious B.I.G.", "Notorious B.I.G.", "2Pac", "Tupac", "Wu-Tang Clan", "OutKast", "Ludacris", "Nelly",
  "Missy Elliott", "Macklemore", "Macklemore & Ryan Lewis", "Logic", "Mac Miller", "Tyler, The Creator", "Lil Peep", "Kid Cudi", "NF", "Gunna",
  "Don Toliver", "Offset", "Quavo", "Chief Keef", "Tory Lanez", "Stormzy", "Dave", "Central Cee", "Cypress Hill", "Run-D.M.C.", "Beastie Boys",
  "Coolio", "Fat Joe", "Pitbull", "Flo Rida", "Wale", "Meek Mill", "Lil Durk", "NLE Choppa", "Lil Tecca", "Jack Harlow", "Ice Spice",
  "GloRilla", "Latto", "Saweetie", "Kodak Black", "YoungBoy Never Broke Again", "Trippie Redd", "Lil Pump", "6ix9ine", "Ski Mask the Slump God",
  "A Boogie Wit da Hoodie", "Swae Lee", "Rae Sremmurd", "French Montana", "Desiigner", "Lil Yachty", "Denzel Curry", "JID", "Vince Staples",
  "Joey Bada$$", "ScHoolboy Q", "Anderson .Paak", "Pusha T", "Common", "Mos Def", "Method Man", "Redman", "DMX", "Ja Rule", "Mase", "Diddy",
  "P. Diddy", "Puff Daddy", "Bow Wow", "Soulja Boy", "Chamillionaire", "Young Jeezy", "Jeezy", "Lil Kim", "Eve", "Salt-N-Pepa", "Queen Latifah",
  "LL Cool J", "Skepta", "AJ Tracey", "Headie One", "Aitch", "Little Simz", "Sfera Ebbasta", "Capo Plaza", "Ghali", "Capital Bra", "Apache 207",
].map(simplifier));

