# Point Barre

Jeu du mentaliste pour Bouffons Games : trois personnages reliés par un thème, des affirmations comparatives et des points qui servent d’indices. Le catalogue contient 48 trios dans six univers.

## Règles

- Mode humain : quatre amis dans le salon, dont un arbitre qui voit les identités.
- Mode IA : un à trois joueurs ; des adversaires virtuels complètent les trois places. Leurs affirmations viennent des pistes du trio, et tous les verdicts sont rendus par le modèle.
- Par défaut, trois manches de trois tours par joueur. L’hôte peut choisir 1/3/5 manches, 2/3/4 tours et 30/45/60 secondes.
- Chaque verdict donne un point par personnage retenu. Une égalité peut avoir plusieurs gagnants. Un critère impossible à départager ne donne aucun point.
- Après les affirmations, chacun cherche son personnage parmi les trois candidats. Une bonne identité rapporte deux points.
- Les points s’additionnent entre manches. Révélations, motifs des verdicts, podium et relance restent dans le même salon.
- Le classement global exclut l’arbitre et les adversaires virtuels. Une partie solo ne rapporte pas de victoire globale.

## Installation

1. Appliquer `supabase/45_point_barre.sql`.
2. Déployer la fonction Supabase `triple-jeu` avec `index.ts`, `arbitre.ts` et `deno.json`.
3. Le contrôle JWT de la passerelle est désactivé pour cette fonction : chaque POST vérifie explicitement le JWT utilisateur via `auth.getUser`. Le GET anonyme ne donne que la disponibilité du service.
4. Le jeu est servi depuis `/jeux/point-barre/`.

## Activer l’arbitre gratuit avec Groq

La création du compte et de la clé appartient au propriétaire du site.

1. Créer un compte sur https://console.groq.com/ et conserver le plan Free.
2. Créer une clé sur https://console.groq.com/keys.
3. Dans Supabase → Edge Functions → Secrets, enregistrer cette clé sous `GROQ_API_KEY`.
4. Recharger le salon. Le mode IA devient disponible.

Le modèle par défaut est `openai/gpt-oss-120b`, exécuté chez Groq. Le nom du modèle ne signifie pas un appel à l’API payante OpenAI. Il se change avec `TRIPLE_JEU_MODELE`.

La documentation Groq consultée lors de l’intégration affiche, pour le plan gratuit, 30 requêtes/minute, 1 000 requêtes/jour, 8 000 tokens/minute et 200 000 tokens/jour. Les limites exactes du compte restent celles de sa console. Le jeu ajoute une limite serveur de 120 appels/jour par hôte et de 500 appels/jour pour le projet. Un quota atteint interrompt l’arbitrage ; aucun fournisseur payant de secours n’est utilisé.

Un adaptateur Gemini est également disponible si le propriétaire choisit explicitement `TRIPLE_JEU_FOURNISSEUR=gemini` et ajoute `GEMINI_API_KEY`. Son éligibilité et ses quotas gratuits doivent être vérifiés dans le compte avant activation.

## Contrôles et données

Les identités, les devinettes et les motifs avant révélation vivent dans le schéma non exposé `triple_jeu_prive`. Le navigateur lit uniquement les salons dont il est membre. L’arbitre humain reçoit les rôles par une RPC distincte, limitée à son compte.

La fonction IA authentifie le joueur puis réserve une tâche atomique en base. Les appels concurrents, réponses tardives et doubles livraisons ne peuvent pas doubler les points. Les RPC de réservation et de livraison ne sont exécutables que par le service serveur.

Seuls les trois personnages, leurs versions et l’affirmation sont envoyés au fournisseur. Les identifiants de compte, pseudos et données Supabase ne font pas partie du prompt. Les affirmations sont traitées comme des citations, et la réponse structurée est validée avant d’attribuer un point. Le verdict reste une interprétation ludique des œuvres, sans recherche web en direct.

## Vérifications

`node --experimental-strip-types jeux/point-barre/tests/arbitre.test.mjs`

Le scénario SQL `tests/serveur.sql` crée ses joueurs dans une sous-transaction annulée à la fin. Il vérifie les manches, points, égalités, bonus, permissions, sessions, classement, adversaire virtuel et verrou de l’arbitre IA. Il doit être exécuté avec un compte d’administration, jamais depuis le navigateur.

Les vérifications visuelles utilisent un serveur local avec des joueurs simulés ; les règles et permissions sont testées séparément sur PostgreSQL. La musique est une composition WebAudio originale, jouée après un geste et réglable depuis le bouton Studio radio.

## Sources techniques

- https://console.groq.com/docs/rate-limits
- https://console.groq.com/docs/structured-outputs
- https://console.groq.com/docs/quickstart
- https://aistudio.google.com/docs/openai
