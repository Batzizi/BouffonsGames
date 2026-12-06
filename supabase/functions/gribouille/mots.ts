// Mots à faire deviner. Le dessinateur en choisit un parmi trois : un facile, un moyen, un difficile.
// Écrits comme on les tape (accents permis, ils sont ignorés à la vérification).

export const FACILES = [
  // Animaux
  "chat", "chien", "poisson", "oiseau", "lapin", "souris", "serpent", "cheval", "vache", "cochon", "mouton", "poule", "canard",
  "lion", "tigre", "girafe", "éléphant", "singe", "ours", "requin", "baleine", "dauphin", "tortue", "escargot", "papillon",
  "abeille", "araignée", "fourmi", "grenouille", "crabe", "pieuvre", "hibou", "pingouin", "zèbre", "kangourou", "crocodile",
  // Nature
  "soleil", "lune", "étoile", "nuage", "pluie", "neige", "arbre", "fleur", "feuille", "montagne", "volcan", "île", "plage",
  "mer", "rivière", "arc-en-ciel", "éclair", "feu", "cactus", "champignon", "sapin", "palmier", "rose", "herbe",
  // Maison et objets
  "maison", "porte", "fenêtre", "chaise", "table", "lit", "lampe", "clé", "téléphone", "télévision", "ordinateur", "livre",
  "stylo", "crayon", "ciseaux", "parapluie", "lunettes", "montre", "horloge", "bougie", "ballon", "cadeau", "valise", "sac",
  "chapeau", "casquette", "chaussure", "chaussette", "pantalon", "tee-shirt", "robe", "écharpe", "gant", "bague", "couronne",
  "miroir", "brosse à dents", "savon", "douche", "baignoire", "toilettes", "frigo", "four", "fourchette", "couteau", "cuillère",
  "assiette", "verre", "tasse", "bouteille", "casserole", "balai", "seau", "échelle", "marteau", "vis", "boîte", "enveloppe",
  "guitare", "piano", "tambour", "trompette", "micro", "casque", "manette", "appareil photo", "boussole", "cerf-volant",
  // Nourriture
  "pomme", "banane", "fraise", "cerise", "citron", "orange", "raisin", "ananas", "pastèque", "carotte", "tomate", "pain",
  "fromage", "œuf", "gâteau", "pizza", "frites", "glace", "bonbon", "sucette", "croissant", "baguette", "hamburger",
  "sandwich", "chocolat", "café", "lait", "poulet", "pâtes", "soupe", "popcorn", "donut", "crêpe", "kebab", "tacos",
  // Transports
  "voiture", "vélo", "moto", "bus", "train", "avion", "bateau", "fusée", "camion", "tracteur", "hélicoptère", "trottinette",
  "skateboard", "sous-marin", "métro", "taxi", "ambulance",
  // Corps
  "œil", "nez", "bouche", "oreille", "main", "pied", "dent", "cœur", "cheveux", "bras", "jambe", "doigt", "langue", "squelette",
  // Divers
  "maison hantée", "fantôme", "robot", "pirate", "sorcière", "princesse", "roi", "clown", "bonhomme de neige", "dragon",
  "licorne", "sirène", "vampire", "zombie", "extraterrestre", "ange", "diable", "ninja", "chevalier", "cowboy",
  "but", "panier", "raquette", "piscine", "tente", "drapeau", "pont", "château", "phare", "église", "tour Eiffel",
];

export const MOYENS = [
  // Objets et lieux
  "aspirateur", "machine à laver", "radiateur", "ventilateur", "climatiseur", "cheminée", "escalier", "ascenseur", "balcon",
  "boîte aux lettres", "poubelle", "réveil", "calendrier", "thermomètre", "aimant", "loupe", "microscope", "télescope",
  "cadenas", "chaîne", "ampoule", "prise électrique", "batterie", "chargeur", "clavier", "souris d'ordinateur", "imprimante",
  "écouteurs", "enceinte", "télécommande", "console", "jeu vidéo", "manette de jeu", "drone", "satellite", "parachute",
  "montgolfière", "sablier", "boussole", "carte au trésor", "coffre", "trésor", "pièce de monnaie", "billet", "carte bancaire",
  "distributeur", "caisse", "caddie", "ticket", "passeport", "avion en papier", "origami", "bulle", "toboggan", "balançoire",
  "manège", "grande roue", "cirque", "zoo", "aquarium", "musée", "hôpital", "école", "prison", "stade", "aéroport", "gare",
  "station-service", "boulangerie", "pharmacie", "cinéma", "bibliothèque", "plage de sable", "désert", "jungle", "grotte",
  "cascade", "igloo", "pyramide", "moulin", "barrage", "autoroute", "rond-point", "feu rouge", "passage piéton", "parking",
  // Actions et situations
  "dormir", "courir", "nager", "danser", "chanter", "pleurer", "rire", "éternuer", "bâiller", "sauter", "tomber", "voler",
  "pêcher", "cuisiner", "lire", "écrire", "peindre", "jardiner", "bronzer", "ronfler", "applaudir", "se battre", "se marier",
  "faire du ski", "faire du surf", "faire la vaisselle", "prendre une douche", "se brosser les dents", "faire un selfie",
  // Sport
  "football", "basket", "tennis", "rugby", "boxe", "judo", "golf", "ping-pong", "bowling", "fléchettes", "billard", "ski",
  "surf", "plongée", "escalade", "marathon", "haltère", "carton rouge", "penalty", "arbitre", "gardien de but", "coupe",
  "médaille", "podium", "sifflet", "patins à glace", "roller", "vélo d'appartement", "trampoline",
  // Métiers et personnages
  "pompier", "policier", "docteur", "infirmière", "boulanger", "cuisinier", "facteur", "astronaute", "plombier", "dentiste",
  "professeur", "agriculteur", "magicien", "chanteur", "DJ", "rappeur", "footballeur", "pilote", "plongeur", "détective",
  "voleur", "juge", "boucher", "coiffeur", "serveur", "livreur", "caissière", "électricien", "jardinier",
  // Nourriture
  "spaghetti", "sushi", "brochette", "barbecue", "raclette", "fondue", "couscous", "omelette", "salade", "yaourt", "miel",
  "confiture", "nutella", "brioche", "macaron", "éclair au chocolat", "tarte", "flan", "gaufre", "smoothie", "milkshake",
  "cornichon", "avocat", "brocoli", "aubergine", "champagne", "chips", "cacahuète", "noix de coco", "kiwi", "mangue",
  // Animaux plus durs
  "hérisson", "écureuil", "castor", "chauve-souris", "paon", "flamant rose", "perroquet", "aigle", "méduse", "hippocampe",
  "étoile de mer", "homard", "scorpion", "caméléon", "koala", "panda", "paresseux", "lama", "chameau", "rhinocéros",
  "hippopotame", "gorille", "loup", "renard", "cerf", "sanglier", "dinosaure", "mammouth", "coccinelle", "moustique",
  // Bouffons
  "trottinette électrique", "survêtement", "doudoune", "sneakers", "casquette à l'envers", "chicha", "kebab frites",
  "grec", "sandwich américain", "Uber Eats", "PlayStation", "story Instagram", "like", "hashtag", "wifi", "batterie faible",
  "téléphone cassé", "réveil qui sonne", "embouteillage", "contrôleur", "amende", "radar", "permis de conduire",
];

export const DIFFICILES = [
  // Idées et expressions
  "jalousie", "amour", "colère", "peur", "rêve", "cauchemar", "souvenir", "secret", "mensonge", "chance", "liberté", "silence",
  "vitesse", "gravité", "électricité", "magnétisme", "évolution", "réchauffement climatique", "recyclage", "pollution",
  "inflation", "anniversaire", "mariage", "divorce", "enterrement", "naissance", "retraite", "vacances", "rentrée",
  "réveillon", "Halloween", "Noël", "Pâques", "Saint-Valentin", "jour de l'an", "feu d'artifice", "carnaval",
  "poisson d'avril", "lune de miel", "coup de foudre", "coup de soleil", "coup de vent", "tomber dans les pommes",
  "avoir le cafard", "poser un lapin", "casser les pieds", "mettre les pieds dans le plat", "avoir un chat dans la gorge",
  "être dans la lune", "tirer la langue", "prendre la porte", "avoir la tête dans les nuages", "pleuvoir des cordes",
  "donner sa langue au chat", "faire la grasse matinée", "faire la queue", "chercher une aiguille dans une botte de foin",
  // Choses précises
  "Statue de la Liberté", "Arc de Triomphe", "Joconde", "Big Ben", "Colisée", "Grande Muraille de Chine", "Mont Saint-Michel",
  "Titanic", "Pise", "Taj Mahal", "Stonehenge", "Sphinx", "Atlantide", "Père Noël", "Petit Chaperon rouge", "Pinocchio",
  "Cendrillon", "Blanche-Neige", "Robin des Bois", "Dracula", "Frankenstein", "Tarzan", "Gargamel", "Superman", "Batman",
  "Spider-Man", "Hulk", "Pikachu", "Mario", "Sonic", "Pac-Man", "Tetris", "Minecraft", "Fortnite", "Among Us",
  "photosynthèse", "éclipse", "trou noir", "système solaire", "voie lactée", "comète", "tremblement de terre", "tsunami",
  "tornade", "avalanche", "marée", "aurore boréale", "mirage", "oasis", "sables mouvants", "iceberg", "glacier", "geyser",
  "ADN", "atome", "virus", "vaccin", "radiographie", "pansement", "béquilles", "fauteuil roulant", "stéthoscope", "seringue",
  "guillotine", "catapulte", "armure", "chevalier noir", "momie", "sarcophage", "hiéroglyphe", "fossile", "archéologue",
  "brainstorming", "télétravail", "réunion", "entretien d'embauche", "PowerPoint", "mot de passe", "bug", "capture d'écran",
  "copier-coller", "mise à jour", "écran bleu", "chargement", "buffering", "mode avion", "notification", "spoiler",
  // Bouffons
  "Roland Gamos", "freestyle", "battle de rap", "disque d'or", "featuring", "clip", "concert", "fosse", "pogo", "playback",
  "autotune", "beatmaker", "studio", "tournée", "pochette d'album", "Ballon d'Or", "VAR", "hors-jeu", "remontada",
  "Coupe du monde", "Ligue des champions", "mercato", "tifo", "ultras", "panenka", "retourné acrobatique", "petit pont",
  "aile de pigeon", "coup franc", "corner", "mur", "sortie aérienne", "prolongations", "tirs au but",
];
