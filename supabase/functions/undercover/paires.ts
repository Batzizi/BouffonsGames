// Les salons enregistrent les indices de ce tableau. Ajouter les nouveaux duos à la fin.
export const PAIRES: [string, string][] = [
  // Rap
  ["Booba", "Kaaris"], ["Jul", "SCH"], ["Gims", "Dadju"], ["Ninho", "Niska"],
  ["Aya Nakamura", "Wejdene"], ["PNL", "Hamza"], ["Nekfeu", "Orelsan"], ["Damso", "Laylow"],
  ["Gazo", "Tiakola"], ["Werenoi", "Zola"], ["Heuss l'Enfoiré", "Naps"], ["Soolking", "Lacrim"],
  ["Drake", "Kanye West"], ["Eminem", "50 Cent"],
  // Foot et sport
  ["Mbappé", "Benzema"], ["Zidane", "Deschamps"], ["Ronaldinho", "Neymar"], ["Messi", "Cristiano Ronaldo"],
  ["Griezmann", "Giroud"], ["Zlatan", "Cavani"], ["Wembanyama", "Antoine Dupont"], ["Teddy Riner", "Léon Marchand"],
  ["LeBron James", "Michael Jordan"], ["Real Madrid", "Barça"], ["OM", "OL"], ["PSG", "Manchester City"],
  ["Ligue des champions", "Coupe du monde"], ["Ballon d'Or", "Soulier d'Or"], ["Penalty", "Panenka"], ["Petit pont", "Coup du sombrero"],
  ["VAR", "Hors-jeu"], ["Mon Petit Gazon", "Fantasy"], ["Five", "City stade"], ["UFC", "Boxe"],
  ["Tour de France", "Roland-Garros"], ["Coupe du monde 98", "JO de Paris"],
  // Influenceurs, télé, people
  ["Squeezie", "Inoxtag"], ["Michou", "Amixem"], ["Mister V", "Norman"], ["Tibo InShape", "Juju Fitcats"],
  ["Nabilla", "Kim Kardashian"], ["Hanouna", "Yann Barthès"], ["Elon Musk", "Jeff Bezos"], ["Omar Sy", "Jamel Debbouze"],
  ["Gad Elmaleh", "Florence Foresti"], ["Kev Adams", "Ahmed Sylla"], ["Les Marseillais", "Les Anges"], ["Koh-Lanta", "Fort Boyard"],
  ["Influenceur", "Streamer"], ["Placement de produit", "Code promo"],
  // Films, séries, jeux
  ["Squid Game", "La Casa de Papel"], ["Dragon Ball", "Naruto"], ["One Piece", "Hunter x Hunter"], ["Fast and Furious", "Taxi"],
  ["Intouchables", "Bienvenue chez les Ch'tis"], ["Astérix", "OSS 117"], ["Kaamelott", "Les Visiteurs"], ["Plus belle la vie", "Demain nous appartient"],
  ["Les Simpson", "South Park"], ["Bob l'éponge", "Oggy et les Cafards"], ["Pokémon", "Digimon"], ["Fortnite", "GTA"],
  ["FIFA", "Rocket League"], ["Call of Duty", "Valorant"], ["Mario Kart", "Smash Bros"], ["Clash Royale", "Brawl Stars"],
  ["PS5", "Switch"], ["Rage quit", "Lag"], ["Spoiler", "Leak"],
  // Apps et internet
  ["TikTok", "Reels"], ["Snapchat", "Instagram"], ["Twitch", "Kick"], ["Netflix", "Disney+"],
  ["Vinted", "Leboncoin"], ["Shein", "Temu"], ["Amazon", "AliExpress"], ["Airbnb", "Booking"],
  ["BlaBlaCar", "Flixbus"], ["Uber Eats", "Deliveroo"], ["ChatGPT", "Siri"], ["Winamax", "Betclic"],
  ["Crypto", "Paris sportifs"],
  // Look et beauté
  ["Greffe en Turquie", "Facettes dentaires"], ["BBL", "Botox"], ["Survêt Lacoste", "TN"], ["Air Force 1", "Air Max"],
  ["Jordan", "Yeezy"], ["Lacoste", "Ralph Lauren"], ["Gucci", "Louis Vuitton"], ["Sacoche", "Banane"],
  ["Dégradé", "Mulet"], ["Ongles en gel", "Faux cils"], ["Grillz", "Chaîne en or"], ["Basic-Fit", "Fitness Park"],
  ["Créatine", "Whey"],
  // Bouffe et soirées
  ["Sauce algérienne", "Sauce samouraï"], ["Sauce blanche", "Mayo"], ["Big Mac", "Whopper"], ["McDo", "Burger King"],
  ["Tacos français", "Burrito"], ["Nutella", "Speculoos"], ["Oasis", "Ice Tea"], ["Red Bull", "Monster"],
  ["Jägermeister", "Get 27"], ["Despé", "Heineken"], ["Rosé piscine", "Spritz"], ["Chicha", "Puff"],
  ["Apéro", "Barbecue"], ["Pétanque", "Mölkky"], ["Belote", "Tarot"], ["UNO", "Skyjo"],
  ["Loup-garou", "Undercover"], ["Karaoké", "Blind test"], ["Bowling", "Karting"],
  // Voitures et transports
  ["Clio 2", "Golf 4"], ["206", "Saxo"], ["Porsche", "Ferrari"], ["Smart", "Voiture sans permis"],
  ["Scooter", "Moto cross"], ["Trottinette électrique", "Hoverboard"], ["Ouigo", "TGV"], ["RER B", "Ligne 13"],
  ["Permis", "Code de la route"],
  // Vie en France
  ["Grève SNCF", "Gilets jaunes"], ["La BAC", "Les gendarmes"], ["Parcoursup", "France Travail"], ["Bac", "Brevet"],
  ["Alternance", "Stage"], ["Erasmus", "Service civique"], ["CAF", "APL"], ["Soldes", "Black Friday"],
  ["Fête des voisins", "Fête de la musique"], ["14 juillet", "Nouvel an"], ["Galette des rois", "Chandeleur"],
  // Voyages
  ["Dubaï", "Marrakech"], ["Ibiza", "Mykonos"], ["Bali", "Thaïlande"], ["Miami", "Los Angeles"],
  ["Saint-Tropez", "Cannes"], ["Courchevel", "Val Thorens"], ["Disneyland", "Parc Astérix"], ["Center Parcs", "Club Med"],
  ["Camping", "Mobil-home"], ["Stade Vélodrome", "Parc des Princes"], ["Châtelet", "La Défense"],
  // Clins d’œil entre univers
  ["Barbe Noire", "Nasdas"], ["Gojo", "L’Infini"], ["Luffy", "Michael Scofield"],
  ["Chôji", "Obélix"], ["Zoro", "Google Maps"], ["Death Note", "Pronote"],
  ["Sharingan", "VAR"], ["Asta", "Rock Lee"], ["Saitama", "Monsieur Propre"],
  ["Light Yagami", "Hermione Granger"], ["Sukuna", "Voldemort"], ["Orochimaru", "Jafar"],
  ["Jiraya", "Tortue Géniale"], ["Levi Ackerman", "Monsieur Propre"], ["Chopper", "Docteur La Peluche"],
  ["Sanji", "Philippe Etchebest"], ["Kirby", "Pac-Man"], ["Bowser", "Shenron"],
  ["Pikachu", "Zeus"], ["Psykokwak", "Donald Duck"], ["Ronflex", "Garfield"],
  ["Team Rocket", "Les Dalton"], ["Exodia", "Les Pierres d’Infinité"], ["Sonic", "Kylian Mbappé"],
  ["Mario Kart", "Fast and Furious"], ["Mario", "Bob le bricoleur"], ["Peach", "Raiponce"],
  ["Shrek", "Hulk"], ["Frodon", "Green Lantern"], ["Gollum", "Le Bouffon vert"],
  ["Gandalf", "Dumbledore"], ["Le Chat Potté", "Zorro"], ["Rémy de Ratatouille", "Top Chef"],
  ["Kung Fu Panda", "Karaté Kid"], ["WALL-E", "R2-D2"], ["Gru", "Megamind"],
  ["Flash", "Vif-Argent"], ["Doctor Strange", "Le Docteur de Doctor Who"], ["Jack Sparrow", "Monkey D. Luffy"],
  ["Tarzan", "Mowgli"], ["Mercredi Addams", "Lydia Deetz"], ["La cape d’invisibilité", "Le mode incognito"],
  ["Le Vif d’or", "Une balle de tennis"], ["Une Poké Ball", "Une capsule de Bulma"], ["Le grappin de Batman", "La toile de Spider-Man"],
  ["Les bottes de sept lieues", "Les bottes de Sonic"], ["La chambre du temps", "La salle de sport"], ["Le nuage magique", "Le tapis d’Aladdin"],
  ["L’Animus", "La Matrice"], ["Le Choixpeau", "Parcoursup"], ["Le TARDIS", "La DeLorean"],
  ["Tony Stark", "Bruce Wayne"], ["Assurancetourix", "Les auditions de The Voice"], ["Les Tortues Ninja", "Les Power Rangers"],
  ["Professeur Layton", "Sherlock Holmes"], ["La Batmobile", "KITT"], ["Goku", "Saitama"],
  ["Dr House", "Détective Conan"], ["Totally Spies", "Charlie et ses drôles de dames"], ["Le génie d’Aladdin", "Shenron"],
  // Animés et mangas
  ["Rasengan", "Kamehameha"], ["Naruto", "Luffy"], ["Hinata Hyûga", "Neji Hyûga"],
  ["Gaara", "Crocodile"], ["Kakashi", "Gojo"], ["Sasuke", "Kurapika"],
  ["Itachi", "Byakuya Kuchiki"], ["Le Byakugan", "Le Sharingan"], ["Akatsuki", "La Brigade fantôme"],
  ["Le village de Konoha", "Le village de Suna"], ["Chakra", "Nen"], ["Le Chidori", "La Foudre de Kirua"],
  ["Zoro", "Mihawk"], ["Nami", "Bulma"], ["Ace", "Rengoku"],
  ["Le Vogue Merry", "Le Thousand Sunny"], ["Le Gear 5", "Le Super Saiyan"], ["Le Haki", "La pression spirituelle"],
  ["Un fruit du démon", "Une boule de cristal"], ["Gon", "Deku"], ["Hisoka", "Baggy le Clown"],
  ["All Might", "Endeavor"], ["Bakugo", "Inosuke"], ["Tanjiro", "Edward Elric"],
  ["Nezuko", "Alphonse Elric"], ["Le Grimoire d’Asta", "Le grimoire de Yuno"], ["Yami Sukehiro", "Shota Aizawa"],
  ["Les Taureaux Noirs", "La guilde Fairy Tail"], ["Natsu", "Portgas D. Ace"], ["Happy", "Chopper"],
  ["Ichigo Kurosaki", "Yûsuke Urameshi"], ["Aizen", "Madara"], ["Bankai", "Extension du territoire"],
  ["La Soul Society", "Le Sanctuaire d’Athéna"], ["Yuji Itadori", "Denji"], ["Power", "Nobara"],
  ["L", "Détective Conan"], ["Ryuk", "Rem de Death Note"], ["Eren Jäger", "Reiner Braun"],
  ["Le bataillon d’exploration", "Les pourfendeurs de démons"], ["Hajime no Ippo", "Ashita no Joe"], ["Blue Lock", "Olive et Tom"],
  ["Haikyû!!", "Kuroko’s Basket"], ["Gohan", "Trunks"], ["Vegeta", "Bakugo"],
  ["Goku Black", "Metal Sonic"], ["Gotenks", "Gogeta"], ["Le Senzu", "La Super Potion"],
  ["Psykokwak", "Ramoloss"], ["Mew", "Mewtwo"], ["Salamèche", "Héricendre"],
  ["Le Voyage de Chihiro", "Le Château ambulant"], ["Mon voisin Totoro", "Ponyo"], ["Un manga", "Un webtoon"],
  ["Un opening", "Un générique de fin"], ["Un épisode filler", "Une quête secondaire"],
  // Films, séries et animation
  ["Le Truman Show", "Big Brother"], ["Get Out", "Us"], ["Inception", "Matrix"],
  ["Interstellar", "Seul sur Mars"], ["Le Prestige", "Insaisissables"], ["Shutter Island", "Sixième Sens"],
  ["Avatar", "Avatar : le dernier maître de l’air"], ["Pandora", "Wakanda"], ["Neytiri", "Katniss Everdeen"],
  ["Dark Vador", "Kylo Ren"], ["Un sabre laser", "La baguette de sureau"], ["La Force", "La magie"],
  ["Yoda", "Maître Oogway"], ["Harry Potter", "Percy Jackson"], ["Poudlard", "Nevermore"],
  ["Le Seigneur des anneaux", "Le Hobbit"], ["Legolas", "Hawkeye"], ["Gimli", "Thorin"],
  ["Jurassic Park", "Jumanji"], ["Godzilla", "King Kong"], ["E.T.", "Stitch"],
  ["Alien", "Predator"], ["Ghostbusters", "Men in Black"], ["Le Joker", "Le Sphinx"],
  ["Batman", "Daredevil"], ["Peter Parker", "Miles Morales"], ["Venom", "Carnage"],
  ["Captain America", "Captain Marvel"], ["Deadpool", "Wolverine"], ["Thanos", "Darkseid"],
  ["Le bouclier de Captain America", "Le marteau de Thor"], ["Rocky Balboa", "Adonis Creed"], ["John Wick", "Jason Bourne"],
  ["James Bond", "Ethan Hunt"], ["Ocean’s Eleven", "La Casa de Papel"], ["Breaking Bad", "Ozark"],
  ["Sherlock Holmes", "Hercule Poirot"], ["Friends", "How I Met Your Mother"], ["Stranger Things", "Ça"],
  ["Prison Break", "Lupin"], ["Les Indestructibles", "Les Quatre Fantastiques"], ["Monstres et Cie", "Hôtel Transylvanie"],
  ["Là-haut", "Le Château dans le ciel"], ["Le Roi Lion", "Le Livre de la jungle"], ["Kuzco", "Aladdin"],
  ["L’Âne de Shrek", "Sid de L’Âge de glace"], ["Nemo", "Dory"], ["Buzz l’Éclair", "Woody"],
  ["Scrat", "Gollum"], ["La 4DX", "Un simulateur de vol"],
  // Jeux vidéo, stream et Internet
  ["Among Us", "Les Loups-Garous"], ["Écran partagé", "Coop en ligne"], ["Discord", "TeamSpeak"],
  ["Un emote Twitch", "Un sticker WhatsApp"], ["Un raid Twitch", "Un featuring surprise"], ["Un live TikTok", "Un space sur X"],
  ["La page Pour toi", "Les recommandations YouTube"], ["Un duo TikTok", "Un remix"], ["Un filtre Snapchat", "Un skin Fortnite"],
  ["Un vocal de sept minutes", "Un podcast"], ["Un écran de chargement", "La file d’attente Ticketmaster"], ["Un speedrun", "Un contre-la-montre"],
  ["Un boss final", "Le permis de conduire"], ["Le mode avion", "Ne pas déranger"], ["Une story privée", "Amis proches"],
  ["Un mème", "Un GIF"], ["Un GIF de réaction", "Un son de TikTok"], ["Un unboxing", "Une ouverture de boosters"],
  ["Le Joueur du Grenier", "AVGN"], ["Domingo", "Kameto"], ["Gotaga", "Squeezie"],
  ["Léna Situations", "EnjoyPhoenix"], ["Le GP Explorer", "Les 24 Heures du Mans"], ["Le ZEvent", "Le Téléthon"],
  ["Un jeu de rythme", "Un karaoké"], ["Minecraft", "Terraria"], ["Roblox", "Garry’s Mod"],
  ["Un creeper", "Un Bob-omb"], ["Une pioche Minecraft", "Une pioche Fortnite"], ["Le Nether", "Les Enfers d’Hadès"],
  ["La Route Arc-en-ciel", "Space Mountain"], ["Une carapace bleue", "Un missile téléguidé"], ["Un champignon Mario", "Une potion de soin"],
  ["Un kart", "Une auto-tamponneuse"], ["Link", "Zelda"], ["Un Korogu", "Un Toad"],
  ["Animal Crossing", "Les Sims"], ["Stardew Valley", "Hay Day"], ["FIFA Street", "NBA Street"],
  ["Un gank", "Une embuscade"], ["La faille de l’invocateur", "L’Abîme hurlant"], ["Le Baron Nashor", "Le dragon ancestral"],
  ["Une manette driftée", "Un caddie qui tire à gauche"], ["Le Tetris", "Le coffre d’une Twingo"], ["Un point de sauvegarde", "Un marque-page"],
  ["Un PNJ", "Un figurant"], ["Le double saut", "Le trampoline"], ["Un easter egg", "Une scène post-générique"],
  // Foot, sport et musique
  ["Mbappé", "Donatello"], ["Les tirs au but", "La roulette"], ["Un coup franc", "Un lancer franc"],
  ["Un triplé", "Un triple-double"], ["Le Stade de France", "Wembley"], ["Le Bernabéu", "Le Camp Nou"],
  ["Un tifo", "Une banderole"], ["Le mercato", "La draft NBA"], ["Le banc de touche", "La liste d’attente"],
  ["Un carton rouge", "Un bannissement Twitch"], ["Le futsal", "Le beach soccer"], ["La bicyclette", "La volée"],
  ["La Panenka", "Le lob"], ["Le coup du foulard", "La roulette de Zidane"], ["Vinícius Jr.", "Ronaldinho"],
  ["Haaland", "Ivan Drago"], ["Bellingham", "Lampard"], ["Thierry Henry", "Kylian Mbappé"],
  ["Buffon", "Casillas"], ["Usain Bolt", "Flash"], ["Le relais 4 × 100 m", "La passe à dix"],
  ["Le Tour de France", "Mario Kart"], ["Le tatami", "Le ring"], ["Le bowling", "Le curling"],
  ["Un skatepark", "Une piste de BMX"], ["Un dunk", "Un smash"], ["Le maillot jaune", "Le brassard de capitaine"],
  ["Le haka", "Le cri d’équipe"], ["Un cypher", "Une battle de danse"], ["Un freestyle rap", "Une impro théâtrale"],
  ["Un sample", "Une reprise"], ["Un couplet", "Un refrain"], ["Une mixtape", "Une playlist"],
  ["Un disque d’or", "Un Ballon d’Or"], ["Jul", "Un OVNI"], ["Daft Punk", "Marshmello"],
  ["Un vocodeur", "L’Auto-Tune"], ["Un feat surprise", "Une scène post-générique"], ["La fosse d’un concert", "Un virage de stade"],
  ["Un rappel de concert", "Les prolongations"],
  // France, bouffe, voyages et quotidien
  ["La ligne 13", "Une boîte de sardines"], ["Le RER B", "Les montagnes russes"], ["Le pass Navigo", "Un bracelet de festival"],
  ["Un contrôleur SNCF", "Un videur de boîte"], ["Le périphérique", "Rainbow Road"], ["Un rond-point", "Un manège"],
  ["Le dernier métro", "Le carrosse de Cendrillon"], ["La station Châtelet", "Un escape game"], ["Un Vélib’", "Une trottinette Lime"],
  ["Un péage", "Un portique de métro"], ["Roissy", "Orly"], ["Un vol avec escale", "Une correspondance de métro"],
  ["Une valise cabine", "Un sac de sport"], ["Une auberge de jeunesse", "Une colo"], ["Un bracelet all inclusive", "Un pass Disneyland"],
  ["Un passeport", "Un carnet de tampons"], ["Une borne d’arcade", "Un photomaton"], ["Le Photomaton", "Le filtre photobooth"],
  ["Un ticket de caisse", "Un parchemin"], ["Un cadenas de casier", "Un code de téléphone"], ["Le bac blanc", "Un examen blanc du code"],
  ["Le CDI du lycée", "La bibliothèque municipale"], ["Un exposé de groupe", "Une escouade Fortnite"], ["Le tableau Pronote", "Le classement FIFA"],
  ["La cantine", "Le buffet à volonté"], ["La raclette", "La fondue savoyarde"], ["La fondue au chocolat", "La fontaine de chocolat"],
  ["Le kebab", "Le gyros"], ["Le shawarma", "Le tacos français"], ["Des ramen", "Du pho"],
  ["Un onigiri", "Un sandwich triangle"], ["Un mochi", "Un macaron"], ["Le bubble tea", "Un milkshake"],
  ["Un croissant", "Un croissant de lune"], ["Un pain au chocolat", "Un chausson aux pommes"], ["Une crêpe", "Une gaufre"],
  ["Une galette bretonne", "Une quesadilla"], ["Le tiramisu", "La charlotte"], ["La crème brûlée", "La tarte Tatin"],
  ["Le piment d’Espelette", "Le wasabi"], ["Un air fryer", "Un mini-four"], ["Un cordon-bleu", "Un nugget"],
  ["Une frite de cantine", "Une frite de baraque"], ["Une madeleine", "Un financier"], ["Le sable du Sahara", "Le sable de Dune"],
  ["Le mont Fuji", "Le mont Olympe"], ["Le musée du Louvre", "Le British Museum"], ["Une carte au trésor", "Un plan de métro"],
  ["Le père Fouras", "Professeur Layton"], ["Un détective privé", "Un maître du jeu"],
];

// On épuise le répertoire du salon. Parmi les paires libres, on préfère aussi
// celles dont aucun mot n'est apparu lors des six dernières distributions.
export function tirerPaire(historique: number[] = []) {
  const valides = historique.filter(i => Number.isInteger(i) && i >= 0 && i < PAIRES.length);
  const recents = new Set(valides.slice(-6).flatMap(i => PAIRES[i]));
  const jouees = new Set(valides);
  if (jouees.size === PAIRES.length) jouees.clear();
  const libres = PAIRES.map((_, i) => i).filter(i => !jouees.has(i));
  const distinctes = libres.filter(i => PAIRES[i].every(mot => !recents.has(mot)));
  const choix = distinctes.length ? distinctes : libres;
  const index = choix[Math.floor(Math.random() * choix.length)];
  const [a, b] = PAIRES[index];
  const [motA, motB] = Math.random() < 0.5 ? [a, b] : [b, a];
  return { motA, motB, paires: [...jouees, index] };
}
