// Données fixes du jeu Plus ou moins (le thème Rap, lui, lit les fans Deezer dans la base).
// Chaque famille = une question ; on ne compare que des éléments d'une même famille.
// Les chiffres approximatifs ne sont comparés que s'ils sont assez éloignés (voir ECART_MIN dans index.ts).

export type Element = { nom: string; valeur: number; affichage: string; detail?: string; emoji?: string };
export type Famille = { theme: string; question: string; unite: "date" | "nombre"; elements: Element[] };

// ---------------------------------------------------------------- Âge des stars (dates de naissance)
// Dates des personnalités françaises vérifiées une par une.

const ne = (nom: string, date: string, emoji: string): Element => {
  const [a, m, j] = date.split("-").map(Number);
  const mois = ["janv.", "févr.", "mars", "avr.", "mai", "juin", "juil.", "août", "sept.", "oct.", "nov.", "déc."][m - 1];
  return { nom, valeur: Date.UTC(a, m - 1, j), affichage: `${j} ${mois} ${a}`, emoji };
};
const RAP = "🎤", FOOT = "⚽", SPORT = "🏆", ECRAN = "🎬", MUSIQUE = "🎵", NET = "📱", BUSINESS = "💼";

export const AGES: Famille = {
  theme: "ages",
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
    hab("Qatar", 3, "🇶🇦"), hab("Islande", 0.4, "🇮🇸"),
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
    ville("Paris", 2_130_000), ville("Marseille", 873_000), ville("Lyon", 522_000), ville("Toulouse", 504_000),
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
  theme: "argent",
  question: "Quel transfert a coûté le plus cher ?",
  unite: "nombre",
  elements: [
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
  theme: "argent",
  question: "Qu'est-ce qui coûtait le plus cher à sa sortie en France ?",
  unite: "nombre",
  elements: [
    prix("PS5", 499, "2020", "🎮"), prix("PS4", 399, "2013", "🎮"), prix("Nintendo Switch", 330, "2017", "🎮"),
    prix("Nintendo Switch 2", 470, "2025", "🎮"), prix("Xbox Series S", 300, "2020", "🎮"), prix("Steam Deck", 419, "2022", "🎮"),
    prix("Apple Vision Pro", 3999, "2024", "🥽"), prix("iPhone 16 Pro", 1229, "2024", "📱"), prix("AirPods Pro 2", 299, "2022", "🎧"),
    prix("MacBook Air M1", 1129, "2020", "💻"),
  ],
};

const bo = (nom: string, milliards: number, annee: string): Element =>
  ({ nom, valeur: milliards, affichage: `${String(milliards).replace(".", ",")} Md$`, detail: annee, emoji: "🎬" });

// Recettes mondiales au box-office.
export const BOX_OFFICE: Famille = {
  theme: "argent",
  question: "Quel film a rapporté le plus au box-office mondial ?",
  unite: "nombre",
  elements: [
    bo("Avatar", 2.92, "2009"), bo("Avengers : Endgame", 2.8, "2019"), bo("Avatar : La Voie de l'eau", 2.32, "2022"),
    bo("Titanic", 2.26, "1997"), bo("Star Wars : Le Réveil de la Force", 2.07, "2015"), bo("Avengers : Infinity War", 2.05, "2018"),
    bo("Spider-Man : No Way Home", 1.92, "2021"), bo("Vice-versa 2", 1.7, "2024"), bo("Jurassic World", 1.67, "2015"),
    bo("Le Roi lion (2019)", 1.66, "2019"), bo("Top Gun : Maverick", 1.5, "2022"), bo("Barbie", 1.45, "2023"),
    bo("La Reine des neiges 2", 1.45, "2019"), bo("Super Mario Bros, le film", 1.36, "2023"), bo("Black Panther", 1.35, "2018"),
    bo("Joker", 1.08, "2019"), bo("Oppenheimer", 0.98, "2023"), bo("Lucy", 0.46, "2014"), bo("Intouchables", 0.43, "2011"),
  ],
};

export const FAMILLES_FIXES: Famille[] = [AGES, PAYS, VILLES, TRANSFERTS, PRIX_SORTIE, BOX_OFFICE];
