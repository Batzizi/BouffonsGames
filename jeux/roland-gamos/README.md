# Révélation du feat final

Après la dernière élimination au chrono, l'écran de fin montre un artiste encore disponible et un morceau qui le relie au dernier rappeur de la chaîne. Les artistes déjà cités sont exclus. Les possibilités vérifiées sont classées par leur popularité Deezer connue.

L'action serveur `chaine/revelation` refuse toute partie en cours, tout autre jeu, tout non-participant et toute fin sans gagnant unique après expiration du chrono. Une élimination à quatre ou trois joueurs ne déclenche aucune recherche ; le duel à deux ne révèle rien tant qu'il continue.

La recherche utilise les liens vérifiés du catalogue et les crédits des morceaux Deezer. Les liens acceptés uniquement au vote sont exclus. Les lectures externes sont bornées ; le résultat représente la meilleure réponse trouvée dans ces sources, sans garantir l'exhaustivité du catalogue musical. Une panne propose de réessayer ; aucune réponse n'est inventée. L'écran de victoire et le bouton de revanche restent accessibles pendant la recherche.

La fonction Edge conserve l'authentification JWT et ne modifie ni le score, ni la chaîne, ni le schéma des parties. Le résultat est mis en cache par partie et version pendant trente minutes. La page conserve sa réponse lors des rafraîchissements temps réel et l'efface à la relance ; les réponses asynchrones d'une ancienne manche sont ignorées.

Tests du filtrage, du classement, des crédits et des pannes :

```sh
node supabase/functions/chaine/tests/revelation.test.mjs
```
