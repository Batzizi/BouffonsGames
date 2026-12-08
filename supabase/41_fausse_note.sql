-- Fausse Note : secrets isolés, réponses simultanées, plusieurs thèmes et manches.
create schema if not exists fausse_note_prive;
revoke all on schema fausse_note_prive from public,anon,authenticated;

create table public.fn_themes(
 id text primary key,famille text not null,titre text not null,bas text not null,haut text not null
);
alter table public.fn_themes enable row level security;
grant select on public.fn_themes to authenticated;
create policy "Lire les themes" on public.fn_themes for select to authenticated using(true);

create table public.fn_parties(
 id uuid primary key default gen_random_uuid(),code text not null unique check(code ~ '^[A-Z]{4}
insert into public.fn_themes select * from jsonb_to_recordset($themes$[{"id":"assiette-001","famille":"assiette","titre":"Un plat de cantine","bas":"immangeable","haut":"incroyable"},{"id":"assiette-002","famille":"assiette","titre":"Une garniture de pizza","bas":"immangeable","haut":"incroyable"},{"id":"assiette-003","famille":"assiette","titre":"Un bonbon","bas":"immangeable","haut":"incroyable"},{"id":"assiette-004","famille":"assiette","titre":"Un parfum de glace","bas":"immangeable","haut":"incroyable"},{"id":"assiette-005","famille":"assiette","titre":"Un sandwich","bas":"immangeable","haut":"incroyable"},{"id":"assiette-006","famille":"assiette","titre":"Une sauce pour les frites","bas":"immangeable","haut":"incroyable"},{"id":"assiette-007","famille":"assiette","titre":"Un plat à commander à 2 h du matin","bas":"immangeable","haut":"incroyable"},{"id":"assiette-008","famille":"assiette","titre":"Un aliment à manger tous les jours","bas":"immangeable","haut":"incroyable"},{"id":"assiette-009","famille":"assiette","titre":"Un dessert de boulangerie","bas":"immangeable","haut":"incroyable"},{"id":"assiette-010","famille":"assiette","titre":"Une boisson sans alcool","bas":"immangeable","haut":"incroyable"},{"id":"assiette-011","famille":"assiette","titre":"Un petit-déjeuner","bas":"immangeable","haut":"incroyable"},{"id":"assiette-012","famille":"assiette","titre":"Une saveur de chips","bas":"immangeable","haut":"incroyable"},{"id":"assiette-013","famille":"assiette","titre":"Un plat de la cuisine française","bas":"immangeable","haut":"incroyable"},{"id":"assiette-014","famille":"assiette","titre":"Une spécialité asiatique","bas":"immangeable","haut":"incroyable"},{"id":"assiette-015","famille":"assiette","titre":"Un gâteau d’anniversaire","bas":"immangeable","haut":"incroyable"},{"id":"assiette-016","famille":"assiette","titre":"Un fromage","bas":"immangeable","haut":"incroyable"},{"id":"assiette-017","famille":"assiette","titre":"Un accompagnement de kebab","bas":"immangeable","haut":"incroyable"},{"id":"assiette-018","famille":"assiette","titre":"Un ingrédient dans un burger","bas":"immangeable","haut":"incroyable"},{"id":"assiette-019","famille":"assiette","titre":"Un fruit","bas":"immangeable","haut":"incroyable"},{"id":"assiette-020","famille":"assiette","titre":"Un légume","bas":"immangeable","haut":"incroyable"},{"id":"assiette-021","famille":"assiette","titre":"Un aliment qui sent fort","bas":"immangeable","haut":"incroyable"},{"id":"assiette-022","famille":"assiette","titre":"Un repas à cuisiner pour un premier rendez-vous","bas":"immangeable","haut":"incroyable"},{"id":"assiette-023","famille":"assiette","titre":"Un mélange sucré-salé","bas":"immangeable","haut":"incroyable"},{"id":"assiette-024","famille":"assiette","titre":"Un snack de station-service","bas":"immangeable","haut":"incroyable"},{"id":"assiette-025","famille":"assiette","titre":"Un repas de lendemain de soirée","bas":"immangeable","haut":"incroyable"},{"id":"assiette-026","famille":"assiette","titre":"Un plat à réchauffer au micro-ondes","bas":"immangeable","haut":"incroyable"},{"id":"assiette-027","famille":"assiette","titre":"Un aliment en version géante","bas":"immangeable","haut":"incroyable"},{"id":"assiette-028","famille":"assiette","titre":"Un parfum de bubble tea","bas":"immangeable","haut":"incroyable"},{"id":"assiette-029","famille":"assiette","titre":"Une viennoiserie","bas":"immangeable","haut":"incroyable"},{"id":"assiette-030","famille":"assiette","titre":"Une soupe","bas":"immangeable","haut":"incroyable"},{"id":"assiette-031","famille":"assiette","titre":"Un repas de pique-nique","bas":"immangeable","haut":"incroyable"},{"id":"assiette-032","famille":"assiette","titre":"Un aliment à tremper dans du chocolat","bas":"immangeable","haut":"incroyable"},{"id":"ecran-001","famille":"ecran","titre":"Un film à revoir dix fois","bas":"à éviter","haut":"chef-d’œuvre"},{"id":"ecran-002","famille":"ecran","titre":"Une série","bas":"à éviter","haut":"chef-d’œuvre"},{"id":"ecran-003","famille":"ecran","titre":"Un film d’animation","bas":"à éviter","haut":"chef-d’œuvre"},{"id":"ecran-004","famille":"ecran","titre":"Une saga de cinéma","bas":"à éviter","haut":"chef-d’œuvre"},{"id":"ecran-005","famille":"ecran","titre":"Un film français","bas":"à éviter","haut":"chef-d’œuvre"},{"id":"ecran-006","famille":"ecran","titre":"Un film de super-héros","bas":"à éviter","haut":"chef-d’œuvre"},{"id":"ecran-007","famille":"ecran","titre":"Une comédie","bas":"à éviter","haut":"chef-d’œuvre"},{"id":"ecran-008","famille":"ecran","titre":"Un film d’horreur","bas":"à éviter","haut":"chef-d’œuvre"},{"id":"ecran-009","famille":"ecran","titre":"Une fin de film, sans spoiler","bas":"à éviter","haut":"chef-d’œuvre"},{"id":"ecran-010","famille":"ecran","titre":"Une série à regarder en une nuit","bas":"à éviter","haut":"chef-d’œuvre"},{"id":"ecran-011","famille":"ecran","titre":"Un film pour un date","bas":"à éviter","haut":"chef-d’œuvre"},{"id":"ecran-012","famille":"ecran","titre":"Un méchant de cinéma","bas":"à éviter","haut":"chef-d’œuvre"},{"id":"ecran-013","famille":"ecran","titre":"Un héros de film","bas":"à éviter","haut":"chef-d’œuvre"},{"id":"ecran-014","famille":"ecran","titre":"Un duo de cinéma","bas":"à éviter","haut":"chef-d’œuvre"},{"id":"ecran-015","famille":"ecran","titre":"Un personnage de série","bas":"à éviter","haut":"chef-d’œuvre"},{"id":"ecran-016","famille":"ecran","titre":"Un film qui mérite une suite","bas":"à éviter","haut":"chef-d’œuvre"},{"id":"ecran-017","famille":"ecran","titre":"Un générique de série","bas":"à éviter","haut":"chef-d’œuvre"},{"id":"ecran-018","famille":"ecran","titre":"Un film à voir au cinéma","bas":"à éviter","haut":"chef-d’œuvre"},{"id":"ecran-019","famille":"ecran","titre":"Un film des années 2000","bas":"à éviter","haut":"chef-d’œuvre"},{"id":"ecran-020","famille":"ecran","titre":"Un film de science-fiction","bas":"à éviter","haut":"chef-d’œuvre"},{"id":"ecran-021","famille":"ecran","titre":"Une adaptation de jeu vidéo","bas":"à éviter","haut":"chef-d’œuvre"},{"id":"ecran-022","famille":"ecran","titre":"Une série à conseiller à tes parents","bas":"à éviter","haut":"chef-d’œuvre"},{"id":"ecran-023","famille":"ecran","titre":"Un film avec un animal","bas":"à éviter","haut":"chef-d’œuvre"},{"id":"ecran-024","famille":"ecran","titre":"Un remake","bas":"à éviter","haut":"chef-d’œuvre"},{"id":"ecran-025","famille":"ecran","titre":"Une bande originale de film","bas":"à éviter","haut":"chef-d’œuvre"},{"id":"ecran-026","famille":"ecran","titre":"Un film à regarder un dimanche pluvieux","bas":"à éviter","haut":"chef-d’œuvre"},{"id":"ecran-027","famille":"ecran","titre":"Une série dont tu aimerais vivre dans l’univers","bas":"à éviter","haut":"chef-d’œuvre"},{"id":"ecran-028","famille":"ecran","titre":"Un personnage comme colocataire","bas":"à éviter","haut":"chef-d’œuvre"},{"id":"animanga-001","famille":"animanga","titre":"Un animé","bas":"très mauvais choix","haut":"parfait"},{"id":"animanga-002","famille":"animanga","titre":"Un manga","bas":"très mauvais choix","haut":"parfait"},{"id":"animanga-003","famille":"animanga","titre":"Un personnage principal d’animé","bas":"très mauvais choix","haut":"parfait"},{"id":"animanga-004","famille":"animanga","titre":"Un antagoniste d’animé","bas":"très mauvais choix","haut":"parfait"},{"id":"animanga-005","famille":"animanga","titre":"Un pouvoir d’animé pour la vie quotidienne","bas":"très mauvais choix","haut":"parfait"},{"id":"animanga-006","famille":"animanga","titre":"Un opening d’animé","bas":"très mauvais choix","haut":"parfait"},{"id":"animanga-007","famille":"animanga","titre":"Un univers de manga où passer une semaine","bas":"très mauvais choix","haut":"parfait"},{"id":"animanga-008","famille":"animanga","titre":"Un personnage comme garde du corps","bas":"très mauvais choix","haut":"parfait"},{"id":"animanga-009","famille":"animanga","titre":"Un personnage d’animé comme professeur","bas":"très mauvais choix","haut":"parfait"},{"id":"animanga-010","famille":"animanga","titre":"Un duo d’animé","bas":"très mauvais choix","haut":"parfait"},{"id":"animanga-011","famille":"animanga","titre":"Une équipe de manga","bas":"très mauvais choix","haut":"parfait"},{"id":"animanga-012","famille":"animanga","titre":"Un combat d’animé, sans spoiler","bas":"très mauvais choix","haut":"parfait"},{"id":"animanga-013","famille":"animanga","titre":"Un personnage comme colocataire","bas":"très mauvais choix","haut":"parfait"},{"id":"animanga-014","famille":"animanga","titre":"Une transformation d’animé","bas":"très mauvais choix","haut":"parfait"},{"id":"animanga-015","famille":"animanga","titre":"Un personnage pour cuisiner ton repas","bas":"très mauvais choix","haut":"parfait"},{"id":"animanga-016","famille":"animanga","titre":"Un objet de manga à posséder","bas":"très mauvais choix","haut":"parfait"},{"id":"animanga-017","famille":"animanga","titre":"Un personnage pour garder ton chat","bas":"très mauvais choix","haut":"parfait"},{"id":"animanga-018","famille":"animanga","titre":"Une adaptation de manga en prises de vues réelles","bas":"très mauvais choix","haut":"parfait"},{"id":"animanga-019","famille":"animanga","titre":"Un personnage à inviter à ton anniversaire","bas":"très mauvais choix","haut":"parfait"},{"id":"animanga-020","famille":"animanga","titre":"Un personnage pour former une équipe de foot","bas":"très mauvais choix","haut":"parfait"},{"id":"animanga-021","famille":"animanga","titre":"Un mentor d’animé","bas":"très mauvais choix","haut":"parfait"},{"id":"animanga-022","famille":"animanga","titre":"Un monde d’animé pour partir en vacances","bas":"très mauvais choix","haut":"parfait"},{"id":"animanga-023","famille":"animanga","titre":"Un personnage d’animé comme patron","bas":"très mauvais choix","haut":"parfait"},{"id":"animanga-024","famille":"animanga","titre":"Un animé pour quelqu’un qui débute","bas":"très mauvais choix","haut":"parfait"},{"id":"gaming-001","famille":"gaming","titre":"Un jeu vidéo","bas":"le cauchemar","haut":"le rêve"},{"id":"gaming-002","famille":"gaming","titre":"Un jeu multijoueur entre amis","bas":"le cauchemar","haut":"le rêve"},{"id":"gaming-003","famille":"gaming","titre":"Une console","bas":"le cauchemar","haut":"le rêve"},{"id":"gaming-004","famille":"gaming","titre":"Une arme de jeu vidéo","bas":"le cauchemar","haut":"le rêve"},{"id":"gaming-005","famille":"gaming","titre":"Un personnage jouable","bas":"le cauchemar","haut":"le rêve"},{"id":"gaming-006","famille":"gaming","titre":"Un jeu à finir à 100 %","bas":"le cauchemar","haut":"le rêve"},{"id":"gaming-007","famille":"gaming","titre":"Une carte de jeu multijoueur","bas":"le cauchemar","haut":"le rêve"},{"id":"gaming-008","famille":"gaming","titre":"Un boss de jeu vidéo","bas":"le cauchemar","haut":"le rêve"},{"id":"gaming-009","famille":"gaming","titre":"Un jeu pour jouer en couple","bas":"le cauchemar","haut":"le rêve"},{"id":"gaming-010","famille":"gaming","titre":"Un jeu à expliquer à tes parents","bas":"le cauchemar","haut":"le rêve"},{"id":"gaming-011","famille":"gaming","titre":"Un objet de Mario Kart","bas":"le cauchemar","haut":"le rêve"},{"id":"gaming-012","famille":"gaming","titre":"Un jeu mobile","bas":"le cauchemar","haut":"le rêve"},{"id":"gaming-013","famille":"gaming","titre":"Un jeu à lancer quand tu n’as que dix minutes","bas":"le cauchemar","haut":"le rêve"},{"id":"gaming-014","famille":"gaming","titre":"Un personnage de jeu comme coéquipier","bas":"le cauchemar","haut":"le rêve"},{"id":"gaming-015","famille":"gaming","titre":"Un jeu d’enfance","bas":"le cauchemar","haut":"le rêve"},{"id":"gaming-016","famille":"gaming","titre":"Une mécanique de jeu vidéo","bas":"le cauchemar","haut":"le rêve"},{"id":"gaming-017","famille":"gaming","titre":"Un véhicule de jeu vidéo","bas":"le cauchemar","haut":"le rêve"},{"id":"gaming-018","famille":"gaming","titre":"Une musique de jeu vidéo","bas":"le cauchemar","haut":"le rêve"},{"id":"gaming-019","famille":"gaming","titre":"Un jeu à découvrir sans rien savoir","bas":"le cauchemar","haut":"le rêve"},{"id":"gaming-020","famille":"gaming","titre":"Un personnage de jeu comme colocataire","bas":"le cauchemar","haut":"le rêve"},{"id":"gaming-021","famille":"gaming","titre":"Un jeu coopératif","bas":"le cauchemar","haut":"le rêve"},{"id":"gaming-022","famille":"gaming","titre":"Un endroit de jeu vidéo où habiter","bas":"le cauchemar","haut":"le rêve"},{"id":"gaming-023","famille":"gaming","titre":"Un objet de jeu à avoir dans la vraie vie","bas":"le cauchemar","haut":"le rêve"},{"id":"gaming-024","famille":"gaming","titre":"Un jeu pour départager une dispute","bas":"le cauchemar","haut":"le rêve"},{"id":"quotidien-001","famille":"quotidien","titre":"Une façon de se réveiller","bas":"catastrophique","haut":"parfait"},{"id":"quotidien-002","famille":"quotidien","titre":"Un endroit où passer un dimanche","bas":"catastrophique","haut":"parfait"},{"id":"quotidien-003","famille":"quotidien","titre":"Un moyen de transport pour aller en cours","bas":"catastrophique","haut":"parfait"},{"id":"quotidien-004","famille":"quotidien","titre":"Une place dans une salle de cinéma","bas":"catastrophique","haut":"parfait"},{"id":"quotidien-005","famille":"quotidien","titre":"Un cadeau d’anniversaire","bas":"catastrophique","haut":"parfait"},{"id":"quotidien-006","famille":"quotidien","titre":"Une activité à faire quand il pleut","bas":"catastrophique","haut":"parfait"},{"id":"quotidien-007","famille":"quotidien","titre":"Un message à recevoir à 3 h du matin","bas":"catastrophique","haut":"parfait"},{"id":"quotidien-008","famille":"quotidien","titre":"Une excuse pour être en retard","bas":"catastrophique","haut":"parfait"},{"id":"quotidien-009","famille":"quotidien","titre":"Un endroit pour faire une sieste","bas":"catastrophique","haut":"parfait"},{"id":"quotidien-010","famille":"quotidien","titre":"Une activité pour un premier date","bas":"catastrophique","haut":"parfait"},{"id":"quotidien-011","famille":"quotidien","titre":"Une tâche ménagère","bas":"catastrophique","haut":"parfait"},{"id":"quotidien-012","famille":"quotidien","titre":"Un bruit du quotidien","bas":"catastrophique","haut":"parfait"},{"id":"quotidien-013","famille":"quotidien","titre":"Une odeur","bas":"catastrophique","haut":"parfait"},{"id":"quotidien-014","famille":"quotidien","titre":"Une façon de passer une heure sans téléphone","bas":"catastrophique","haut":"parfait"},{"id":"quotidien-015","famille":"quotidien","titre":"Un sujet de conversation avec des inconnus","bas":"catastrophique","haut":"parfait"},{"id":"quotidien-016","famille":"quotidien","titre":"Une activité pour un trajet en train","bas":"catastrophique","haut":"parfait"},{"id":"quotidien-017","famille":"quotidien","titre":"Un endroit où perdre ses clés","bas":"catastrophique","haut":"parfait"},{"id":"quotidien-018","famille":"quotidien","titre":"Un moment pour recevoir un appel","bas":"catastrophique","haut":"parfait"},{"id":"quotidien-019","famille":"quotidien","titre":"Une activité à faire en groupe","bas":"catastrophique","haut":"parfait"},{"id":"quotidien-020","famille":"quotidien","titre":"Une application sur ton téléphone","bas":"catastrophique","haut":"parfait"},{"id":"quotidien-021","famille":"quotidien","titre":"Un objet à emporter sur une île","bas":"catastrophique","haut":"parfait"},{"id":"quotidien-022","famille":"quotidien","titre":"Une météo pour sortir","bas":"catastrophique","haut":"parfait"},{"id":"quotidien-023","famille":"quotidien","titre":"Un repas à manger dans les transports","bas":"catastrophique","haut":"parfait"},{"id":"quotidien-024","famille":"quotidien","titre":"Une façon d’apprendre une bonne nouvelle","bas":"catastrophique","haut":"parfait"},{"id":"quotidien-025","famille":"quotidien","titre":"Un objet à retrouver dans une vieille veste","bas":"catastrophique","haut":"parfait"},{"id":"quotidien-026","famille":"quotidien","titre":"Un cadeau à offrir avec 10 euros","bas":"catastrophique","haut":"parfait"},{"id":"quotidien-027","famille":"quotidien","titre":"Une activité après les cours","bas":"catastrophique","haut":"parfait"},{"id":"quotidien-028","famille":"quotidien","titre":"Une façon de dépenser 100 euros","bas":"catastrophique","haut":"parfait"},{"id":"insolite-001","famille":"insolite","titre":"Un animal comme colocataire","bas":"la pire idée","haut":"l’idée du siècle"},{"id":"insolite-002","famille":"insolite","titre":"Un objet pour survivre à une apocalypse zombie","bas":"la pire idée","haut":"l’idée du siècle"},{"id":"insolite-003","famille":"insolite","titre":"Un super-pouvoir pour arriver à l’heure","bas":"la pire idée","haut":"l’idée du siècle"},{"id":"insolite-004","famille":"insolite","titre":"Un objet à offrir à un extraterrestre","bas":"la pire idée","haut":"l’idée du siècle"},{"id":"insolite-005","famille":"insolite","titre":"Un animal comme moyen de transport","bas":"la pire idée","haut":"l’idée du siècle"},{"id":"insolite-006","famille":"insolite","titre":"Un lieu pour organiser un combat de coussins","bas":"la pire idée","haut":"l’idée du siècle"},{"id":"insolite-007","famille":"insolite","titre":"Un personnage fictif pour gérer ton argent","bas":"la pire idée","haut":"l’idée du siècle"},{"id":"insolite-008","famille":"insolite","titre":"Un objet qui mérite sa propre bande-annonce","bas":"la pire idée","haut":"l’idée du siècle"},{"id":"insolite-009","famille":"insolite","titre":"Un pouvoir inutile qui deviendrait utile au travail","bas":"la pire idée","haut":"l’idée du siècle"},{"id":"insolite-010","famille":"insolite","titre":"Un animal comme chef de restaurant","bas":"la pire idée","haut":"l’idée du siècle"},{"id":"insolite-011","famille":"insolite","titre":"Un objet à emmener dans le passé","bas":"la pire idée","haut":"l’idée du siècle"},{"id":"insolite-012","famille":"insolite","titre":"Un lieu pour cacher un trésor","bas":"la pire idée","haut":"l’idée du siècle"},{"id":"insolite-013","famille":"insolite","titre":"Un personnage fictif comme avocat","bas":"la pire idée","haut":"l’idée du siècle"},{"id":"insolite-014","famille":"insolite","titre":"Un robot pour remplacer une tâche du quotidien","bas":"la pire idée","haut":"l’idée du siècle"},{"id":"insolite-015","famille":"insolite","titre":"Un nom de code pour une mission secrète","bas":"la pire idée","haut":"l’idée du siècle"},{"id":"insolite-016","famille":"insolite","titre":"Un objet pour négocier avec un dragon","bas":"la pire idée","haut":"l’idée du siècle"},{"id":"insolite-017","famille":"insolite","titre":"Un moyen de prévenir ton toi du futur","bas":"la pire idée","haut":"l’idée du siècle"},{"id":"insolite-018","famille":"insolite","titre":"Un animal comme gardien de but","bas":"la pire idée","haut":"l’idée du siècle"},{"id":"insolite-019","famille":"insolite","titre":"Un objet pour te défendre dans un film d’horreur","bas":"la pire idée","haut":"l’idée du siècle"},{"id":"insolite-020","famille":"insolite","titre":"Un endroit où ouvrir un parc d’attractions","bas":"la pire idée","haut":"l’idée du siècle"},{"id":"insolite-021","famille":"insolite","titre":"Un pouvoir pour réussir une soirée entre amis","bas":"la pire idée","haut":"l’idée du siècle"},{"id":"insolite-022","famille":"insolite","titre":"Un accessoire pour devenir un super-vilain","bas":"la pire idée","haut":"l’idée du siècle"},{"id":"insolite-023","famille":"insolite","titre":"Un animal qui ferait un bon président de club","bas":"la pire idée","haut":"l’idée du siècle"},{"id":"insolite-024","famille":"insolite","titre":"Un cadeau pour quelqu’un qui a déjà tout","bas":"la pire idée","haut":"l’idée du siècle"},{"id":"insolite-025","famille":"insolite","titre":"Un métier à confier à un fantôme","bas":"la pire idée","haut":"l’idée du siècle"},{"id":"insolite-026","famille":"insolite","titre":"Un objet dont tu aimerais comprendre les pensées","bas":"la pire idée","haut":"l’idée du siècle"},{"id":"insolite-027","famille":"insolite","titre":"Un endroit où installer un bouton « pause »","bas":"la pire idée","haut":"l’idée du siècle"},{"id":"insolite-028","famille":"insolite","titre":"Une invention à présenter dans un concours improbable","bas":"la pire idée","haut":"l’idée du siècle"},{"id":"culture-001","famille":"culture","titre":"Un style de musique","bas":"pas pour moi","haut":"j’adore"},{"id":"culture-002","famille":"culture","titre":"Un instrument à écouter pendant une heure","bas":"pas pour moi","haut":"j’adore"},{"id":"culture-003","famille":"culture","titre":"Un artiste à voir en concert","bas":"pas pour moi","haut":"j’adore"},{"id":"culture-004","famille":"culture","titre":"Une émission de télévision","bas":"pas pour moi","haut":"j’adore"},{"id":"culture-005","famille":"culture","titre":"Un personnage de dessin animé","bas":"pas pour moi","haut":"j’adore"},{"id":"culture-006","famille":"culture","titre":"Un jeu de société","bas":"pas pour moi","haut":"j’adore"},{"id":"culture-007","famille":"culture","titre":"Une attraction de fête foraine","bas":"pas pour moi","haut":"j’adore"},{"id":"culture-008","famille":"culture","titre":"Une tendance Internet","bas":"pas pour moi","haut":"j’adore"},{"id":"culture-009","famille":"culture","titre":"Un mème","bas":"pas pour moi","haut":"j’adore"},{"id":"culture-010","famille":"culture","titre":"Un livre à offrir","bas":"pas pour moi","haut":"j’adore"},{"id":"culture-011","famille":"culture","titre":"Une chanson pour entrer sur un ring","bas":"pas pour moi","haut":"j’adore"},{"id":"culture-012","famille":"culture","titre":"Un objet des années 2000","bas":"pas pour moi","haut":"j’adore"},{"id":"culture-013","famille":"culture","titre":"Un personnage de jeu télévisé","bas":"pas pour moi","haut":"j’adore"},{"id":"culture-014","famille":"culture","titre":"Une application à montrer à tes grands-parents","bas":"pas pour moi","haut":"j’adore"},{"id":"culture-015","famille":"culture","titre":"Une chaîne de vidéos pour apprendre quelque chose","bas":"pas pour moi","haut":"j’adore"},{"id":"culture-016","famille":"culture","titre":"Un déguisement","bas":"pas pour moi","haut":"j’adore"},{"id":"culture-017","famille":"culture","titre":"Un slogan publicitaire","bas":"pas pour moi","haut":"j’adore"},{"id":"culture-018","famille":"culture","titre":"Une chanson pour le générique de ta vie","bas":"pas pour moi","haut":"j’adore"},{"id":"culture-019","famille":"culture","titre":"Un lieu de fiction à visiter","bas":"pas pour moi","haut":"j’adore"},{"id":"culture-020","famille":"culture","titre":"Un jeu de cour de récréation","bas":"pas pour moi","haut":"j’adore"},{"id":"sport-001","famille":"sport","titre":"Un sport à pratiquer entre amis","bas":"mauvais choix","haut":"excellent choix"},{"id":"sport-002","famille":"sport","titre":"Un joueur de football","bas":"mauvais choix","haut":"excellent choix"},{"id":"sport-003","famille":"sport","titre":"Un poste dans une équipe de foot","bas":"mauvais choix","haut":"excellent choix"},{"id":"sport-004","famille":"sport","titre":"Une célébration après un but","bas":"mauvais choix","haut":"excellent choix"},{"id":"sport-005","famille":"sport","titre":"Un sport à découvrir aux Jeux olympiques","bas":"mauvais choix","haut":"excellent choix"},{"id":"sport-006","famille":"sport","titre":"Un équipement de sport","bas":"mauvais choix","haut":"excellent choix"},{"id":"sport-007","famille":"sport","titre":"Un exercice à la salle","bas":"mauvais choix","haut":"excellent choix"},{"id":"sport-008","famille":"sport","titre":"Une activité pour un week-end sportif","bas":"mauvais choix","haut":"excellent choix"},{"id":"sport-009","famille":"sport","titre":"Un sport à regarder à la télévision","bas":"mauvais choix","haut":"excellent choix"},{"id":"sport-010","famille":"sport","titre":"Un lieu pour faire du sport","bas":"mauvais choix","haut":"excellent choix"},{"id":"sport-011","famille":"sport","titre":"Un sport à pratiquer quand il pleut","bas":"mauvais choix","haut":"excellent choix"},{"id":"sport-012","famille":"sport","titre":"Un défi à lancer à ton meilleur ami","bas":"mauvais choix","haut":"excellent choix"},{"id":"sport-013","famille":"sport","titre":"Une activité pour un échauffement","bas":"mauvais choix","haut":"excellent choix"},{"id":"sport-014","famille":"sport","titre":"Un accessoire pour un tournoi entre amis","bas":"mauvais choix","haut":"excellent choix"},{"id":"sport-015","famille":"sport","titre":"Un sport à apprendre à un débutant","bas":"mauvais choix","haut":"excellent choix"},{"id":"sport-016","famille":"sport","titre":"Un joueur pour tirer le dernier penalty","bas":"mauvais choix","haut":"excellent choix"},{"id":"sport-017","famille":"sport","titre":"Un sport à pratiquer à la plage","bas":"mauvais choix","haut":"excellent choix"},{"id":"sport-018","famille":"sport","titre":"Une activité pour une journée sans écran","bas":"mauvais choix","haut":"excellent choix"},{"id":"sport-019","famille":"sport","titre":"Un sport qui mérite plus de supporters","bas":"mauvais choix","haut":"excellent choix"},{"id":"sport-020","famille":"sport","titre":"Un personnage fictif comme coach","bas":"mauvais choix","haut":"excellent choix"}]$themes$::jsonb) as t(id text,famille text,titre text,bas text,haut text);


-- Branchement aux invitations, à la présence et au classement existants.
do $$declare regle text;tbl text;begin
 foreach tbl in array array['resultats','invitations'] loop
  select pg_get_expr(conbin,conrelid) into regle from pg_constraint where conrelid=('public.'||tbl)::regclass and conname=tbl||'_jeu_check';
  if position('fausse-note' in regle)=0 then
   execute format('alter table public.%I drop constraint %I',tbl,tbl||'_jeu_check');
   execute format('alter table public.%I add constraint %I check ((%s) or jeu=%L)',tbl,tbl||'_jeu_check',regle,'fausse-note');
  end if;
 end loop;
end $$;
create trigger fn_resultats after update on public.fn_parties for each row execute function public.noter_resultat_generique('fausse-note');
create trigger fn_session after update on public.fn_parties for each row execute function public.session_noter();
CREATE OR REPLACE FUNCTION public.salon_table(p_page text)
 RETURNS text
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO 'public'
AS $function$
  select case p_page when 'roland-gamos' then 'rg_parties' when 'casting' then 'rg_parties' when 'undercover' then 'uc_parties'
    when 'blind-test' then 'bt_parties' when 'plus-ou-moins' then 'pm_parties' when 'gribouille' then 'gb_parties'
    when 'petit-bac' then 'pb_parties' when 'motus' then 'mo_parties'
    when 'nom-de-code' then 'nc_parties' when 'loup-garou' then 'lg_parties' when 'telephone' then 'tl_parties' when 'memes' then 'me_parties'
    when 'fausse-note' then 'fn_parties' when 'bombe-des-mots' then 'bb_parties' when 'puissance-4' then 'p4_parties' when 'morpion-foot' then 'mf_parties' end
$function$;
CREATE OR REPLACE FUNCTION public.session_jeux()
 RETURNS text[]
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO ''
AS $function$
  select array['roland-gamos', 'casting-acteurs', 'casting-films', 'undercover', 'blind-test', 'plus-ou-moins', 'gribouille', 'petit-bac', 'nom-de-code', 'loup-garou', 'memes', 'bombe-des-mots', 'fausse-note']
$function$;
CREATE OR REPLACE FUNCTION public.session_noter()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare s public.sessions; i int; res jsonb; pts jsonb; r jsonb; meilleur int;
begin
  if not (new.statut = 'finie' and old.statut is distinct from 'finie') then return new; end if;
  for s in select * from public.sessions where programme @> jsonb_build_array(jsonb_build_object('partie_id', new.id)) for update loop
    select (o - 1)::int into i from jsonb_array_elements(s.programme) with ordinality as x(e, o) where e->>'partie_id' = new.id::text limit 1;
    if s.programme->i->>'statut' = 'finie' then continue; end if;

    if tg_table_name in ('bt_parties', 'pm_parties', 'gb_parties', 'pb_parties', 'nc_parties', 'lg_parties', 'me_parties', 'bb_parties', 'fn_parties') then
      select max(coalesce((j->>'score')::int, 0)) into meilleur from jsonb_array_elements(new.joueurs) j;
      select coalesce(jsonb_agg(x order by (x->>'rang')::int, x->>'pseudo'), '[]'::jsonb) into res from (
        select jsonb_build_object('id', j->>'id', 'pseudo', j->>'pseudo', 'score', coalesce((j->>'score')::int, 0),
          'rang', rang,
          'points', case when meilleur <= 0 then 1 when rang = 1 then 10 when rang = 2 then 7 when rang = 3 then 5 when rang = 4 then 3 else 1 end) x
        from (select j, 1 + (select count(*) from jsonb_array_elements(new.joueurs) k
                             where coalesce((k->>'score')::int, 0) > coalesce((j->>'score')::int, 0)) as rang
              from jsonb_array_elements(new.joueurs) j) t) u;
    elsif tg_table_name = 'rg_parties' then
      select coalesce(jsonb_agg(x order by (x->>'rang')::int, x->>'pseudo'), '[]'::jsonb) into res from (
        select jsonb_build_object('id', j->>'id', 'pseudo', j->>'pseudo',
          'rang', case when (j->>'id') = new.gagnant::text then 1 else 2 end,
          'points', case when (j->>'id') = new.gagnant::text then 10 else 2 end) x
        from jsonb_array_elements(new.joueurs) j) u;
    else
      select coalesce(jsonb_agg(x order by (x->>'rang')::int, x->>'pseudo'), '[]'::jsonb) into res from (
        select jsonb_build_object('id', j->>'id', 'pseudo', j->>'pseudo', 'role', j->>'role',
          'rang', case when g then 1 else 2 end, 'points', case when g then 10 else 2 end) x
        from (select j, case new.vainqueur when 'civils' then j->>'role' = 'civil' when 'imposteurs' then j->>'role' <> 'civil'
                                           when 'mrwhite' then j->>'role' = 'mrwhite' else false end as g
              from jsonb_array_elements(new.joueurs) j) t) u;
    end if;

    pts := s.points;
    for r in select * from jsonb_array_elements(res) loop
      if s.joueurs @> jsonb_build_array(jsonb_build_object('id', r->>'id')) then
        pts := jsonb_set(pts, array[r->>'id'], to_jsonb(coalesce((pts->>(r->>'id'))::int, 0) + (r->>'points')::int));
      end if;
    end loop;
    update public.sessions set
      programme = jsonb_set(programme, array[i::text], (programme->i) || jsonb_build_object('statut', 'finie', 'resultats', res)),
      points = pts, version = version + 1, maj_le = now()
    where id = s.id;
  end loop;
  return new;
end $function$;
CREATE OR REPLACE FUNCTION public.session_lancer_etape(p_id uuid, p_partie uuid, p_code text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare s public.sessions; i int; v_jeu text; ok boolean; courant jsonb;
begin
  select * into s from public.sessions where id = p_id for update;
  if s.id is null then raise exception 'Session introuvable.'; end if;
  if s.hote <> auth.uid() then raise exception 'Seul l''hôte lance les jeux.'; end if;
  if s.statut = 'finie' then raise exception 'La session est terminée.'; end if;
  i := s.etape + 1;
  if i >= jsonb_array_length(s.programme) then raise exception 'Plus de jeu dans le programme : ajoutes-en un.'; end if;
  v_jeu := s.programme->i->>'jeu';
  ok := case
    when v_jeu in ('roland-gamos', 'casting-acteurs', 'casting-films') then exists (select 1 from public.rg_parties r where r.id = p_partie and r.hote = auth.uid()
      and r.jeu = case v_jeu when 'roland-gamos' then 'rap' when 'casting-acteurs' then 'cinema' else 'films' end)
    when v_jeu = 'undercover' then exists (select 1 from public.uc_parties where id = p_partie and hote = auth.uid())
    when v_jeu = 'blind-test' then exists (select 1 from public.bt_parties where id = p_partie and hote = auth.uid())
    when v_jeu = 'plus-ou-moins' then exists (select 1 from public.pm_parties where id = p_partie and hote = auth.uid())
    when v_jeu = 'gribouille' then exists (select 1 from public.gb_parties where id = p_partie and hote = auth.uid())
    when v_jeu = 'petit-bac' then exists (select 1 from public.pb_parties where id = p_partie and hote = auth.uid())
    when v_jeu = 'nom-de-code' then exists (select 1 from public.nc_parties where id = p_partie and hote = auth.uid())
    when v_jeu = 'loup-garou' then exists (select 1 from public.lg_parties where id = p_partie and hote = auth.uid())
    when v_jeu = 'memes' then exists (select 1 from public.me_parties where id = p_partie and hote = auth.uid())
    when v_jeu = 'bombe-des-mots' then exists (select 1 from public.bb_parties where id = p_partie and hote = auth.uid())
    when v_jeu = 'fausse-note' then exists(select 1 from public.fn_parties where id=p_partie and hote=auth.uid())
    else false end;
  if not ok then raise exception 'Partie introuvable pour ce jeu.'; end if;
  courant := case when s.etape >= 0 then s.programme->s.etape end;
  if courant is not null and courant->>'statut' = 'en_cours' then
    s.programme := jsonb_set(s.programme, array[s.etape::text, 'statut'], '"passee"');
  end if;
  s.programme := jsonb_set(s.programme, array[i::text], (s.programme->i) || jsonb_build_object('statut', 'en_cours', 'partie_id', p_partie, 'code', p_code));
  update public.sessions set programme = s.programme, etape = i, statut = 'en_cours', version = version + 1, maj_le = now()
  where id = p_id returning * into s;
  return to_jsonb(s);
end $function$;
CREATE OR REPLACE FUNCTION public.changer_pseudo(p text)
 RETURNS text
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  moi uuid := auth.uid();
  ancien text;
  dernier timestamptz;
  t text;
begin
  if moi is null then raise exception 'non_connecte'; end if;
  p := btrim(p);
  if p !~ '^[A-Za-z0-9À-ÿ_\-\.]{2,20}$' then raise exception 'format'; end if;
  select pseudo, pseudo_change_le into ancien, dernier from public.joueurs where id = moi for update;
  if ancien is null then raise exception 'pas_de_profil'; end if;
  if p = ancien then return p; end if;
  if lower(p) <> lower(ancien) and dernier is not null and dernier > now() - interval '24 hours' then
    raise exception 'trop_tot';
  end if;
  if exists (select 1 from public.joueurs where lower(pseudo) = lower(p) and id <> moi) then
    raise exception 'pris';
  end if;
  update public.joueurs set pseudo = p,
    pseudo_change_le = case when lower(p) = lower(ancien) then pseudo_change_le else now() end
  where id = moi;

  foreach t in array array['rg_parties', 'uc_parties', 'bt_parties', 'pm_parties', 'gb_parties', 'pb_parties', 'mo_parties', 'nc_parties', 'lg_parties', 'tl_parties', 'me_parties', 'bb_parties', 'p4_parties', 'mf_parties', 'fn_parties'] loop
    execute format(
      'update public.%I set joueurs = (
         select jsonb_agg(case when j->>''id'' = $1 then jsonb_set(j, ''{pseudo}'', to_jsonb($2)) else j end order by o)
         from jsonb_array_elements(joueurs) with ordinality as e(j, o))
       where statut <> ''finie'' and joueurs @> jsonb_build_array(jsonb_build_object(''id'', $1))', t)
    using moi::text, p;
  end loop;
  return p;
end $function$;
),
 hote uuid not null references public.joueurs(id) on delete cascade,
 statut text not null default 'salon' check(statut in('salon','ecriture','lecture','discussion','vote','resultats','finie')),
 reglages jsonb not null default '{"manches":3,"indices":2,"secondes":45,"familles":[]}',
 joueurs jsonb not null default '[]',manche int not null default 0,question int not null default 0,
 theme jsonb,indices jsonb not null default '[]',themes_utilises jsonb not null default '[]',
 rendus jsonb not null default '[]',prets jsonb not null default '[]',votants jsonb not null default '[]',
 resultat jsonb,historique jsonb not null default '[]',fin_phase timestamptz,
 numero int not null default 0,version bigint not null default 1,
 dernier_evenement text,cree_le timestamptz not null default now(),maj_le timestamptz not null default now()
);
alter table public.fn_parties enable row level security;
grant select on public.fn_parties to authenticated;
create policy "Participants seulement" on public.fn_parties for select to authenticated
 using(joueurs @> jsonb_build_array(jsonb_build_object('id',(select auth.uid())::text)));
create index fn_parties_maj on public.fn_parties(maj_le);

create table fausse_note_prive.secrets(
 partie_id uuid primary key references public.fn_parties(id) on delete cascade,
 imposteur uuid not null,commune int not null check(commune between 1 and 10),
 differente int not null check(differente between 1 and 10),
 reponses jsonb not null default '{}',votes jsonb not null default '{}',check(commune<>differente)
);
alter table fausse_note_prive.secrets enable row level security;
revoke all on fausse_note_prive.secrets from public,anon,authenticated;

create function fausse_note_prive.question_suivante(p public.fn_parties) returns public.fn_parties
 language plpgsql set search_path='' as $
declare t public.fn_themes;
begin
 select * into t from public.fn_themes
 where (jsonb_array_length(p.reglages->'familles')=0 or p.reglages->'familles' @> jsonb_build_array(famille))
 and not p.themes_utilises @> jsonb_build_array(id) order by random() limit 1;
 if not found then
  p.themes_utilises:='[]';
  select * into t from public.fn_themes where jsonb_array_length(p.reglages->'familles')=0
   or p.reglages->'familles' @> jsonb_build_array(famille) order by random() limit 1;
 end if;
 if t.id is null then raise exception 'Aucun thème disponible.';end if;
 p.themes_utilises:=p.themes_utilises||jsonb_build_array(t.id);p.theme:=to_jsonb(t);
 p.question:=p.question+1;p.statut:='ecriture';p.rendus:='[]';p.prets:='[]';p.votants:='[]';
 update fausse_note_prive.secrets set reponses='{}' where partie_id=p.id;
 p.fin_phase:=clock_timestamp()+make_interval(secs=>(p.reglages->>'secondes')::int);
 p.dernier_evenement:='À vous de jouer : '||t.titre;return p;
end $;

create function fausse_note_prive.nouvelle_manche(p public.fn_parties) returns public.fn_parties
 language plpgsql set search_path='' as $
declare cible uuid;a int;b int;
begin
 select (j->>'id')::uuid into cible from jsonb_array_elements(p.joueurs) j order by random() limit 1;
 a:=1+floor(random()*10)::int;b:=1+floor(random()*9)::int;if b>=a then b:=b+1;end if;
 insert into fausse_note_prive.secrets(partie_id,imposteur,commune,differente) values(p.id,cible,a,b)
 on conflict(partie_id) do update set imposteur=excluded.imposteur,commune=excluded.commune,differente=excluded.differente,reponses='{}',votes='{}';
 p.manche:=p.manche+1;p.question:=0;p.indices:='[]';p.resultat:=null;
 return fausse_note_prive.question_suivante(p);
end $;

create function fausse_note_prive.reveler(p public.fn_parties) returns public.fn_parties
 language plpgsql set search_path='' as $
declare reponses jsonb;
begin
 select jsonb_agg(jsonb_build_object('id',j->>'id','texte',coalesce(nullif(btrim(s.reponses->>(j->>'id')),''),'Sans réponse')) order by o)
 into reponses from fausse_note_prive.secrets s,jsonb_array_elements(p.joueurs) with ordinality x(j,o) where s.partie_id=p.id;
 p.indices:=p.indices||jsonb_build_array(jsonb_build_object('question',p.question,'theme',p.theme,'reponses',reponses));
 p.statut:='lecture';p.prets:='[]';p.fin_phase:=clock_timestamp()+interval '10 seconds';p.dernier_evenement:='Les réponses sont dévoilées.';return p;
end $;

create function fausse_note_prive.compter(p public.fn_parties) returns public.fn_parties
 language plpgsql set search_path='' as $
declare s fausse_note_prive.secrets;decompte jsonb;maxi int;nb int;condamne text;demasque boolean;points jsonb:='{}';participant jsonb;gain int;
begin
 if p.statut<>'vote' then return p;end if;
 select * into s from fausse_note_prive.secrets where partie_id=p.id;
 select jsonb_object_agg(j->>'id',(select count(*) from jsonb_each_text(s.votes) v where v.value=j->>'id')) into decompte from jsonb_array_elements(p.joueurs) j;
 select max(value::int) into maxi from jsonb_each_text(decompte);
 select count(*) into nb from jsonb_each_text(decompte) where value::int=maxi;
 if nb=1 and maxi>0 then select key into condamne from jsonb_each_text(decompte) where value::int=maxi;end if;
 demasque:=coalesce(condamne=s.imposteur::text,false);
 for participant in select * from jsonb_array_elements(p.joueurs) loop
  gain:=case when participant->>'id'=s.imposteur::text then case when demasque then 0 else 200 end else case when demasque then 100 else 0 end end;
  if participant->>'id'<>s.imposteur::text and s.votes->>(participant->>'id')=s.imposteur::text then gain:=gain+50;end if;
  points:=points||jsonb_build_object(participant->>'id',gain);
 end loop;
 select jsonb_agg(j||jsonb_build_object('score',(j->>'score')::int+(points->>(j->>'id'))::int) order by o)
 into p.joueurs from jsonb_array_elements(p.joueurs) with ordinality x(j,o);
 p.resultat:=jsonb_build_object('imposteur',s.imposteur,'commune',s.commune,'differente',s.differente,'condamne',condamne,
 'demasque',demasque,'egalite',maxi>0 and nb>1,'decompte',decompte,'points',points,'votes',s.votes);
 p.historique:=p.historique||jsonb_build_array(jsonb_build_object('manche',p.manche,'resultat',p.resultat,'indices',p.indices));
 p.statut:='resultats';p.prets:='[]';p.fin_phase:=clock_timestamp()+interval '15 seconds';
 p.dernier_evenement:=case when demasque then 'La fausse note a été trouvée !' else 'L''imposteur passe entre les notes.' end;return p;
end $;

create function fausse_note_prive.avancer(p public.fn_parties) returns public.fn_parties
 language plpgsql set search_path='' as $
declare meilleur int;
begin
 case p.statut
 when 'ecriture' then return fausse_note_prive.reveler(p);
 when 'lecture' then
  if p.question<(p.reglages->>'indices')::int then return fausse_note_prive.question_suivante(p);end if;
  p.statut:='discussion';p.prets:='[]';p.fin_phase:=clock_timestamp()+interval '30 seconds';p.dernier_evenement:='Comparez vos réponses avant de voter.';
 when 'discussion' then
  p.statut:='vote';p.votants:='[]';p.prets:='[]';p.fin_phase:=clock_timestamp()+interval '35 seconds';p.dernier_evenement:='Qui a la note différente ?';
 when 'vote' then return fausse_note_prive.compter(p);
 when 'resultats' then
  if p.manche<(p.reglages->>'manches')::int then return fausse_note_prive.nouvelle_manche(p);end if;
  select max((j->>'score')::int) into meilleur from jsonb_array_elements(p.joueurs) j;
  select jsonb_agg(j||jsonb_build_object('gagne',meilleur>0 and (j->>'score')::int=meilleur) order by o)
  into p.joueurs from jsonb_array_elements(p.joueurs) with ordinality x(j,o);
  p.statut:='finie';p.fin_phase:=null;p.dernier_evenement:='Le classement final est là.';
 else return p;
 end case;return p;
end $;

create function public.fausse_note_moi(p_id uuid) returns jsonb language sql stable security definer set search_path='' as $
 select jsonb_build_object('note',case when s.imposteur=(select auth.uid()) then s.differente else s.commune end,
 'texte',s.reponses->>((select auth.uid())::text),'vote',s.votes->>((select auth.uid())::text),
 'numero',p.numero,'manche',p.manche,'question',p.question)
 from fausse_note_prive.secrets s join public.fn_parties p on p.id=s.partie_id
 where p.id=p_id and p.statut<>'salon' and p.joueurs @> jsonb_build_array(jsonb_build_object('id',(select auth.uid())::text))
$;

create function public.fausse_note(action text,p_code text default null,options jsonb default '{}') returns jsonb
 language plpgsql security definer set search_path='' as $
declare moi uuid:=auth.uid();pseudo text;p public.fn_parties;essai text;liste jsonb;texte text;cible text;familles jsonb;n int;
begin
 if moi is null then raise exception 'Connecte-toi pour jouer.';end if;
 select q.pseudo into pseudo from public.joueurs q where id=moi;
 if pseudo is null then raise exception 'Choisis d''abord ton pseudo.';end if;
 if action='creer' then
  loop
   essai:='';for k in 1..4 loop essai:=essai||substr('ABCDEFGHJKLMNPQRSTUVWXYZ',1+floor(random()*24)::int,1);end loop;
   begin
    insert into public.fn_parties(code,hote,joueurs,dernier_evenement) values(essai,moi,jsonb_build_array(jsonb_build_object('id',moi,'pseudo',pseudo,'score',0)),pseudo||' ouvre le salon.') returning * into p;
    exit;
   exception when unique_violation then null;end;
  end loop;return to_jsonb(p);
 end if;
 select * into p from public.fn_parties where code=upper(btrim(coalesce(p_code,''))) for update;
 if p.id is null then raise exception 'Aucun salon avec ce code.';end if;
 if action='rejoindre' then
  if p.joueurs @> jsonb_build_array(jsonb_build_object('id',moi::text)) then return to_jsonb(p);end if;
  if p.statut<>'salon' then raise exception 'La partie a déjà commencé.';end if;
  if jsonb_array_length(p.joueurs)>=12 then raise exception 'Le salon est complet (12 joueurs).';end if;
  p.joueurs:=p.joueurs||jsonb_build_array(jsonb_build_object('id',moi,'pseudo',pseudo,'score',0));p.dernier_evenement:=pseudo||' rejoint le salon.';
 else
  if not p.joueurs @> jsonb_build_array(jsonb_build_object('id',moi::text)) then raise exception 'Tu ne fais pas partie de ce salon.';end if;
  if action in('ecrire','voter','pret','suivante') and (
    options->>'numero' is distinct from p.numero::text or options->>'manche' is distinct from p.manche::text
    or options->>'question' is distinct from p.question::text or options->>'statut' is distinct from p.statut) then
   if action in('pret','suivante') then return to_jsonb(p);end if;raise exception 'La phase a changé. Ta réponse n''a pas été envoyée.';
  end if;
  case action
  when 'quitter' then
   if p.statut not in('salon','finie') then raise exception 'Attends la fin de la partie pour quitter.';end if;
   select coalesce(jsonb_agg(j order by o),'[]') into liste from jsonb_array_elements(p.joueurs) with ordinality x(j,o) where j->>'id'<>moi::text;
   if jsonb_array_length(liste)=0 then delete from public.fn_parties where id=p.id;return '{}';end if;
   p.joueurs:=liste;if p.hote=moi then p.hote:=(liste->0->>'id')::uuid;end if;
  when 'configurer' then
   if p.hote<>moi or p.statut<>'salon' then raise exception 'Seul l''hôte règle le salon.';end if;
   if options ? 'familles' then
    if jsonb_typeof(options->'familles')<>'array' then raise exception 'Sélection de thèmes invalide.';end if;
    select coalesce(jsonb_agg(distinct f),'[]') into familles from jsonb_array_elements_text(options->'familles') f
     where f in('assiette','ecran','animanga','gaming','quotidien','insolite','culture','sport');
   else familles:=p.reglages->'familles';end if;
   p.reglages:=jsonb_build_object('manches',case when (options->>'manches')::int in(3,5,7) then (options->>'manches')::int else (p.reglages->>'manches')::int end,
    'indices',case when (options->>'indices')::int in(1,2,3) then (options->>'indices')::int else (p.reglages->>'indices')::int end,
    'secondes',case when (options->>'secondes')::int in(30,45,60) then (options->>'secondes')::int else (p.reglages->>'secondes')::int end,'familles',familles);
  when 'lancer' then
   if p.hote<>moi or p.statut<>'salon' then raise exception 'Seul l''hôte lance depuis le salon.';end if;
   if jsonb_array_length(p.joueurs)<3 then raise exception 'Il faut au moins trois joueurs.';end if;
   select jsonb_agg(jsonb_build_object('id',j->>'id','pseudo',j->>'pseudo','score',0) order by o) into p.joueurs from jsonb_array_elements(p.joueurs) with ordinality x(j,o);
   p.numero:=p.numero+1;p.manche:=0;p.historique:='[]';p:=fausse_note_prive.nouvelle_manche(p);
  when 'rejouer' then
   if p.hote<>moi or p.statut<>'finie' then raise exception 'L''hôte peut relancer à la fin.';end if;
   select jsonb_agg(jsonb_build_object('id',j->>'id','pseudo',j->>'pseudo','score',0) order by o) into p.joueurs from jsonb_array_elements(p.joueurs) with ordinality x(j,o);
   p.statut:='salon';p.manche:=0;p.question:=0;p.historique:='[]';p.indices:='[]';p.rendus:='[]';p.prets:='[]';p.votants:='[]';p.resultat:=null;p.theme:=null;p.fin_phase:=null;
  when 'ecrire' then
   if p.statut<>'ecriture' or clock_timestamp()>p.fin_phase+interval '2 seconds' then raise exception 'Le temps est écoulé.';end if;
   texte:=left(btrim(coalesce(options->>'texte','')),80);if texte='' then raise exception 'Écris une réponse avant d''envoyer.';end if;
   update fausse_note_prive.secrets set reponses=jsonb_set(reponses,array[moi::text],to_jsonb(texte)) where partie_id=p.id;
   if not p.rendus @> jsonb_build_array(moi::text) then p.rendus:=p.rendus||jsonb_build_array(moi::text);end if;
   if jsonb_array_length(p.rendus)=jsonb_array_length(p.joueurs) then p:=fausse_note_prive.reveler(p);end if;
  when 'voter' then
   if p.statut<>'vote' or clock_timestamp()>p.fin_phase+interval '2 seconds' then raise exception 'Le vote est terminé.';end if;
   cible:=coalesce(options->>'cible','abstention');
   if cible=moi::text then raise exception 'Tu ne peux pas voter pour toi.';end if;
   if cible<>'abstention' and not p.joueurs @> jsonb_build_array(jsonb_build_object('id',cible)) then raise exception 'Ce joueur ne fait pas partie du salon.';end if;
   update fausse_note_prive.secrets set votes=jsonb_set(votes,array[moi::text],to_jsonb(cible)) where partie_id=p.id;
   if not p.votants @> jsonb_build_array(moi::text) then p.votants:=p.votants||jsonb_build_array(moi::text);end if;
   if jsonb_array_length(p.votants)=jsonb_array_length(p.joueurs) then p:=fausse_note_prive.compter(p);end if;
  when 'pret' then
   if p.statut not in('lecture','discussion','resultats') then return to_jsonb(p);end if;
   if p.prets @> jsonb_build_array(moi::text) then return to_jsonb(p);end if;
   p.prets:=p.prets||jsonb_build_array(moi::text);
   if jsonb_array_length(p.prets)=jsonb_array_length(p.joueurs) then p:=fausse_note_prive.avancer(p);end if;
  when 'suivante' then
   if p.hote<>moi then raise exception 'Seul l''hôte peut accélérer cette phase.';end if;
   if p.statut not in('lecture','discussion','resultats') then return to_jsonb(p);end if;
   p:=fausse_note_prive.avancer(p);
  when 'temps' then
   if p.fin_phase is null or clock_timestamp()<p.fin_phase+interval '1 second' then return to_jsonb(p);end if;
   p:=fausse_note_prive.avancer(p);
  else raise exception 'Action inconnue.';
  end case;
 end if;
 update public.fn_parties set hote=p.hote,statut=p.statut,reglages=p.reglages,joueurs=p.joueurs,manche=p.manche,question=p.question,theme=p.theme,
 indices=p.indices,themes_utilises=p.themes_utilises,rendus=p.rendus,prets=p.prets,votants=p.votants,resultat=p.resultat,historique=p.historique,fin_phase=p.fin_phase,
 numero=p.numero,version=p.version+1,dernier_evenement=p.dernier_evenement,maj_le=clock_timestamp() where id=p.id returning * into p;
 return to_jsonb(p);
end $;
revoke all on all functions in schema fausse_note_prive from public,anon,authenticated;
revoke all on function public.fausse_note(text,text,jsonb),public.fausse_note_moi(uuid) from public,anon;
grant execute on function public.fausse_note(text,text,jsonb),public.fausse_note_moi(uuid) to authenticated;
do $begin
 if not exists(select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='fn_parties') then
  alter publication supabase_realtime add table public.fn_parties;
 end if;
end $;

insert into public.fn_themes select * from jsonb_to_recordset($themes$[{"id":"assiette-001","famille":"assiette","titre":"Un plat de cantine","bas":"immangeable","haut":"incroyable"},{"id":"assiette-002","famille":"assiette","titre":"Une garniture de pizza","bas":"immangeable","haut":"incroyable"},{"id":"assiette-003","famille":"assiette","titre":"Un bonbon","bas":"immangeable","haut":"incroyable"},{"id":"assiette-004","famille":"assiette","titre":"Un parfum de glace","bas":"immangeable","haut":"incroyable"},{"id":"assiette-005","famille":"assiette","titre":"Un sandwich","bas":"immangeable","haut":"incroyable"},{"id":"assiette-006","famille":"assiette","titre":"Une sauce pour les frites","bas":"immangeable","haut":"incroyable"},{"id":"assiette-007","famille":"assiette","titre":"Un plat à commander à 2 h du matin","bas":"immangeable","haut":"incroyable"},{"id":"assiette-008","famille":"assiette","titre":"Un aliment à manger tous les jours","bas":"immangeable","haut":"incroyable"},{"id":"assiette-009","famille":"assiette","titre":"Un dessert de boulangerie","bas":"immangeable","haut":"incroyable"},{"id":"assiette-010","famille":"assiette","titre":"Une boisson sans alcool","bas":"immangeable","haut":"incroyable"},{"id":"assiette-011","famille":"assiette","titre":"Un petit-déjeuner","bas":"immangeable","haut":"incroyable"},{"id":"assiette-012","famille":"assiette","titre":"Une saveur de chips","bas":"immangeable","haut":"incroyable"},{"id":"assiette-013","famille":"assiette","titre":"Un plat de la cuisine française","bas":"immangeable","haut":"incroyable"},{"id":"assiette-014","famille":"assiette","titre":"Une spécialité asiatique","bas":"immangeable","haut":"incroyable"},{"id":"assiette-015","famille":"assiette","titre":"Un gâteau d’anniversaire","bas":"immangeable","haut":"incroyable"},{"id":"assiette-016","famille":"assiette","titre":"Un fromage","bas":"immangeable","haut":"incroyable"},{"id":"assiette-017","famille":"assiette","titre":"Un accompagnement de kebab","bas":"immangeable","haut":"incroyable"},{"id":"assiette-018","famille":"assiette","titre":"Un ingrédient dans un burger","bas":"immangeable","haut":"incroyable"},{"id":"assiette-019","famille":"assiette","titre":"Un fruit","bas":"immangeable","haut":"incroyable"},{"id":"assiette-020","famille":"assiette","titre":"Un légume","bas":"immangeable","haut":"incroyable"},{"id":"assiette-021","famille":"assiette","titre":"Un aliment qui sent fort","bas":"immangeable","haut":"incroyable"},{"id":"assiette-022","famille":"assiette","titre":"Un repas à cuisiner pour un premier rendez-vous","bas":"immangeable","haut":"incroyable"},{"id":"assiette-023","famille":"assiette","titre":"Un mélange sucré-salé","bas":"immangeable","haut":"incroyable"},{"id":"assiette-024","famille":"assiette","titre":"Un snack de station-service","bas":"immangeable","haut":"incroyable"},{"id":"assiette-025","famille":"assiette","titre":"Un repas de lendemain de soirée","bas":"immangeable","haut":"incroyable"},{"id":"assiette-026","famille":"assiette","titre":"Un plat à réchauffer au micro-ondes","bas":"immangeable","haut":"incroyable"},{"id":"assiette-027","famille":"assiette","titre":"Un aliment en version géante","bas":"immangeable","haut":"incroyable"},{"id":"assiette-028","famille":"assiette","titre":"Un parfum de bubble tea","bas":"immangeable","haut":"incroyable"},{"id":"assiette-029","famille":"assiette","titre":"Une viennoiserie","bas":"immangeable","haut":"incroyable"},{"id":"assiette-030","famille":"assiette","titre":"Une soupe","bas":"immangeable","haut":"incroyable"},{"id":"assiette-031","famille":"assiette","titre":"Un repas de pique-nique","bas":"immangeable","haut":"incroyable"},{"id":"assiette-032","famille":"assiette","titre":"Un aliment à tremper dans du chocolat","bas":"immangeable","haut":"incroyable"},{"id":"ecran-001","famille":"ecran","titre":"Un film à revoir dix fois","bas":"à éviter","haut":"chef-d’œuvre"},{"id":"ecran-002","famille":"ecran","titre":"Une série","bas":"à éviter","haut":"chef-d’œuvre"},{"id":"ecran-003","famille":"ecran","titre":"Un film d’animation","bas":"à éviter","haut":"chef-d’œuvre"},{"id":"ecran-004","famille":"ecran","titre":"Une saga de cinéma","bas":"à éviter","haut":"chef-d’œuvre"},{"id":"ecran-005","famille":"ecran","titre":"Un film français","bas":"à éviter","haut":"chef-d’œuvre"},{"id":"ecran-006","famille":"ecran","titre":"Un film de super-héros","bas":"à éviter","haut":"chef-d’œuvre"},{"id":"ecran-007","famille":"ecran","titre":"Une comédie","bas":"à éviter","haut":"chef-d’œuvre"},{"id":"ecran-008","famille":"ecran","titre":"Un film d’horreur","bas":"à éviter","haut":"chef-d’œuvre"},{"id":"ecran-009","famille":"ecran","titre":"Une fin de film, sans spoiler","bas":"à éviter","haut":"chef-d’œuvre"},{"id":"ecran-010","famille":"ecran","titre":"Une série à regarder en une nuit","bas":"à éviter","haut":"chef-d’œuvre"},{"id":"ecran-011","famille":"ecran","titre":"Un film pour un date","bas":"à éviter","haut":"chef-d’œuvre"},{"id":"ecran-012","famille":"ecran","titre":"Un méchant de cinéma","bas":"à éviter","haut":"chef-d’œuvre"},{"id":"ecran-013","famille":"ecran","titre":"Un héros de film","bas":"à éviter","haut":"chef-d’œuvre"},{"id":"ecran-014","famille":"ecran","titre":"Un duo de cinéma","bas":"à éviter","haut":"chef-d’œuvre"},{"id":"ecran-015","famille":"ecran","titre":"Un personnage de série","bas":"à éviter","haut":"chef-d’œuvre"},{"id":"ecran-016","famille":"ecran","titre":"Un film qui mérite une suite","bas":"à éviter","haut":"chef-d’œuvre"},{"id":"ecran-017","famille":"ecran","titre":"Un générique de série","bas":"à éviter","haut":"chef-d’œuvre"},{"id":"ecran-018","famille":"ecran","titre":"Un film à voir au cinéma","bas":"à éviter","haut":"chef-d’œuvre"},{"id":"ecran-019","famille":"ecran","titre":"Un film des années 2000","bas":"à éviter","haut":"chef-d’œuvre"},{"id":"ecran-020","famille":"ecran","titre":"Un film de science-fiction","bas":"à éviter","haut":"chef-d’œuvre"},{"id":"ecran-021","famille":"ecran","titre":"Une adaptation de jeu vidéo","bas":"à éviter","haut":"chef-d’œuvre"},{"id":"ecran-022","famille":"ecran","titre":"Une série à conseiller à tes parents","bas":"à éviter","haut":"chef-d’œuvre"},{"id":"ecran-023","famille":"ecran","titre":"Un film avec un animal","bas":"à éviter","haut":"chef-d’œuvre"},{"id":"ecran-024","famille":"ecran","titre":"Un remake","bas":"à éviter","haut":"chef-d’œuvre"},{"id":"ecran-025","famille":"ecran","titre":"Une bande originale de film","bas":"à éviter","haut":"chef-d’œuvre"},{"id":"ecran-026","famille":"ecran","titre":"Un film à regarder un dimanche pluvieux","bas":"à éviter","haut":"chef-d’œuvre"},{"id":"ecran-027","famille":"ecran","titre":"Une série dont tu aimerais vivre dans l’univers","bas":"à éviter","haut":"chef-d’œuvre"},{"id":"ecran-028","famille":"ecran","titre":"Un personnage comme colocataire","bas":"à éviter","haut":"chef-d’œuvre"},{"id":"animanga-001","famille":"animanga","titre":"Un animé","bas":"très mauvais choix","haut":"parfait"},{"id":"animanga-002","famille":"animanga","titre":"Un manga","bas":"très mauvais choix","haut":"parfait"},{"id":"animanga-003","famille":"animanga","titre":"Un personnage principal d’animé","bas":"très mauvais choix","haut":"parfait"},{"id":"animanga-004","famille":"animanga","titre":"Un antagoniste d’animé","bas":"très mauvais choix","haut":"parfait"},{"id":"animanga-005","famille":"animanga","titre":"Un pouvoir d’animé pour la vie quotidienne","bas":"très mauvais choix","haut":"parfait"},{"id":"animanga-006","famille":"animanga","titre":"Un opening d’animé","bas":"très mauvais choix","haut":"parfait"},{"id":"animanga-007","famille":"animanga","titre":"Un univers de manga où passer une semaine","bas":"très mauvais choix","haut":"parfait"},{"id":"animanga-008","famille":"animanga","titre":"Un personnage comme garde du corps","bas":"très mauvais choix","haut":"parfait"},{"id":"animanga-009","famille":"animanga","titre":"Un personnage d’animé comme professeur","bas":"très mauvais choix","haut":"parfait"},{"id":"animanga-010","famille":"animanga","titre":"Un duo d’animé","bas":"très mauvais choix","haut":"parfait"},{"id":"animanga-011","famille":"animanga","titre":"Une équipe de manga","bas":"très mauvais choix","haut":"parfait"},{"id":"animanga-012","famille":"animanga","titre":"Un combat d’animé, sans spoiler","bas":"très mauvais choix","haut":"parfait"},{"id":"animanga-013","famille":"animanga","titre":"Un personnage comme colocataire","bas":"très mauvais choix","haut":"parfait"},{"id":"animanga-014","famille":"animanga","titre":"Une transformation d’animé","bas":"très mauvais choix","haut":"parfait"},{"id":"animanga-015","famille":"animanga","titre":"Un personnage pour cuisiner ton repas","bas":"très mauvais choix","haut":"parfait"},{"id":"animanga-016","famille":"animanga","titre":"Un objet de manga à posséder","bas":"très mauvais choix","haut":"parfait"},{"id":"animanga-017","famille":"animanga","titre":"Un personnage pour garder ton chat","bas":"très mauvais choix","haut":"parfait"},{"id":"animanga-018","famille":"animanga","titre":"Une adaptation de manga en prises de vues réelles","bas":"très mauvais choix","haut":"parfait"},{"id":"animanga-019","famille":"animanga","titre":"Un personnage à inviter à ton anniversaire","bas":"très mauvais choix","haut":"parfait"},{"id":"animanga-020","famille":"animanga","titre":"Un personnage pour former une équipe de foot","bas":"très mauvais choix","haut":"parfait"},{"id":"animanga-021","famille":"animanga","titre":"Un mentor d’animé","bas":"très mauvais choix","haut":"parfait"},{"id":"animanga-022","famille":"animanga","titre":"Un monde d’animé pour partir en vacances","bas":"très mauvais choix","haut":"parfait"},{"id":"animanga-023","famille":"animanga","titre":"Un personnage d’animé comme patron","bas":"très mauvais choix","haut":"parfait"},{"id":"animanga-024","famille":"animanga","titre":"Un animé pour quelqu’un qui débute","bas":"très mauvais choix","haut":"parfait"},{"id":"gaming-001","famille":"gaming","titre":"Un jeu vidéo","bas":"le cauchemar","haut":"le rêve"},{"id":"gaming-002","famille":"gaming","titre":"Un jeu multijoueur entre amis","bas":"le cauchemar","haut":"le rêve"},{"id":"gaming-003","famille":"gaming","titre":"Une console","bas":"le cauchemar","haut":"le rêve"},{"id":"gaming-004","famille":"gaming","titre":"Une arme de jeu vidéo","bas":"le cauchemar","haut":"le rêve"},{"id":"gaming-005","famille":"gaming","titre":"Un personnage jouable","bas":"le cauchemar","haut":"le rêve"},{"id":"gaming-006","famille":"gaming","titre":"Un jeu à finir à 100 %","bas":"le cauchemar","haut":"le rêve"},{"id":"gaming-007","famille":"gaming","titre":"Une carte de jeu multijoueur","bas":"le cauchemar","haut":"le rêve"},{"id":"gaming-008","famille":"gaming","titre":"Un boss de jeu vidéo","bas":"le cauchemar","haut":"le rêve"},{"id":"gaming-009","famille":"gaming","titre":"Un jeu pour jouer en couple","bas":"le cauchemar","haut":"le rêve"},{"id":"gaming-010","famille":"gaming","titre":"Un jeu à expliquer à tes parents","bas":"le cauchemar","haut":"le rêve"},{"id":"gaming-011","famille":"gaming","titre":"Un objet de Mario Kart","bas":"le cauchemar","haut":"le rêve"},{"id":"gaming-012","famille":"gaming","titre":"Un jeu mobile","bas":"le cauchemar","haut":"le rêve"},{"id":"gaming-013","famille":"gaming","titre":"Un jeu à lancer quand tu n’as que dix minutes","bas":"le cauchemar","haut":"le rêve"},{"id":"gaming-014","famille":"gaming","titre":"Un personnage de jeu comme coéquipier","bas":"le cauchemar","haut":"le rêve"},{"id":"gaming-015","famille":"gaming","titre":"Un jeu d’enfance","bas":"le cauchemar","haut":"le rêve"},{"id":"gaming-016","famille":"gaming","titre":"Une mécanique de jeu vidéo","bas":"le cauchemar","haut":"le rêve"},{"id":"gaming-017","famille":"gaming","titre":"Un véhicule de jeu vidéo","bas":"le cauchemar","haut":"le rêve"},{"id":"gaming-018","famille":"gaming","titre":"Une musique de jeu vidéo","bas":"le cauchemar","haut":"le rêve"},{"id":"gaming-019","famille":"gaming","titre":"Un jeu à découvrir sans rien savoir","bas":"le cauchemar","haut":"le rêve"},{"id":"gaming-020","famille":"gaming","titre":"Un personnage de jeu comme colocataire","bas":"le cauchemar","haut":"le rêve"},{"id":"gaming-021","famille":"gaming","titre":"Un jeu coopératif","bas":"le cauchemar","haut":"le rêve"},{"id":"gaming-022","famille":"gaming","titre":"Un endroit de jeu vidéo où habiter","bas":"le cauchemar","haut":"le rêve"},{"id":"gaming-023","famille":"gaming","titre":"Un objet de jeu à avoir dans la vraie vie","bas":"le cauchemar","haut":"le rêve"},{"id":"gaming-024","famille":"gaming","titre":"Un jeu pour départager une dispute","bas":"le cauchemar","haut":"le rêve"},{"id":"quotidien-001","famille":"quotidien","titre":"Une façon de se réveiller","bas":"catastrophique","haut":"parfait"},{"id":"quotidien-002","famille":"quotidien","titre":"Un endroit où passer un dimanche","bas":"catastrophique","haut":"parfait"},{"id":"quotidien-003","famille":"quotidien","titre":"Un moyen de transport pour aller en cours","bas":"catastrophique","haut":"parfait"},{"id":"quotidien-004","famille":"quotidien","titre":"Une place dans une salle de cinéma","bas":"catastrophique","haut":"parfait"},{"id":"quotidien-005","famille":"quotidien","titre":"Un cadeau d’anniversaire","bas":"catastrophique","haut":"parfait"},{"id":"quotidien-006","famille":"quotidien","titre":"Une activité à faire quand il pleut","bas":"catastrophique","haut":"parfait"},{"id":"quotidien-007","famille":"quotidien","titre":"Un message à recevoir à 3 h du matin","bas":"catastrophique","haut":"parfait"},{"id":"quotidien-008","famille":"quotidien","titre":"Une excuse pour être en retard","bas":"catastrophique","haut":"parfait"},{"id":"quotidien-009","famille":"quotidien","titre":"Un endroit pour faire une sieste","bas":"catastrophique","haut":"parfait"},{"id":"quotidien-010","famille":"quotidien","titre":"Une activité pour un premier date","bas":"catastrophique","haut":"parfait"},{"id":"quotidien-011","famille":"quotidien","titre":"Une tâche ménagère","bas":"catastrophique","haut":"parfait"},{"id":"quotidien-012","famille":"quotidien","titre":"Un bruit du quotidien","bas":"catastrophique","haut":"parfait"},{"id":"quotidien-013","famille":"quotidien","titre":"Une odeur","bas":"catastrophique","haut":"parfait"},{"id":"quotidien-014","famille":"quotidien","titre":"Une façon de passer une heure sans téléphone","bas":"catastrophique","haut":"parfait"},{"id":"quotidien-015","famille":"quotidien","titre":"Un sujet de conversation avec des inconnus","bas":"catastrophique","haut":"parfait"},{"id":"quotidien-016","famille":"quotidien","titre":"Une activité pour un trajet en train","bas":"catastrophique","haut":"parfait"},{"id":"quotidien-017","famille":"quotidien","titre":"Un endroit où perdre ses clés","bas":"catastrophique","haut":"parfait"},{"id":"quotidien-018","famille":"quotidien","titre":"Un moment pour recevoir un appel","bas":"catastrophique","haut":"parfait"},{"id":"quotidien-019","famille":"quotidien","titre":"Une activité à faire en groupe","bas":"catastrophique","haut":"parfait"},{"id":"quotidien-020","famille":"quotidien","titre":"Une application sur ton téléphone","bas":"catastrophique","haut":"parfait"},{"id":"quotidien-021","famille":"quotidien","titre":"Un objet à emporter sur une île","bas":"catastrophique","haut":"parfait"},{"id":"quotidien-022","famille":"quotidien","titre":"Une météo pour sortir","bas":"catastrophique","haut":"parfait"},{"id":"quotidien-023","famille":"quotidien","titre":"Un repas à manger dans les transports","bas":"catastrophique","haut":"parfait"},{"id":"quotidien-024","famille":"quotidien","titre":"Une façon d’apprendre une bonne nouvelle","bas":"catastrophique","haut":"parfait"},{"id":"quotidien-025","famille":"quotidien","titre":"Un objet à retrouver dans une vieille veste","bas":"catastrophique","haut":"parfait"},{"id":"quotidien-026","famille":"quotidien","titre":"Un cadeau à offrir avec 10 euros","bas":"catastrophique","haut":"parfait"},{"id":"quotidien-027","famille":"quotidien","titre":"Une activité après les cours","bas":"catastrophique","haut":"parfait"},{"id":"quotidien-028","famille":"quotidien","titre":"Une façon de dépenser 100 euros","bas":"catastrophique","haut":"parfait"},{"id":"insolite-001","famille":"insolite","titre":"Un animal comme colocataire","bas":"la pire idée","haut":"l’idée du siècle"},{"id":"insolite-002","famille":"insolite","titre":"Un objet pour survivre à une apocalypse zombie","bas":"la pire idée","haut":"l’idée du siècle"},{"id":"insolite-003","famille":"insolite","titre":"Un super-pouvoir pour arriver à l’heure","bas":"la pire idée","haut":"l’idée du siècle"},{"id":"insolite-004","famille":"insolite","titre":"Un objet à offrir à un extraterrestre","bas":"la pire idée","haut":"l’idée du siècle"},{"id":"insolite-005","famille":"insolite","titre":"Un animal comme moyen de transport","bas":"la pire idée","haut":"l’idée du siècle"},{"id":"insolite-006","famille":"insolite","titre":"Un lieu pour organiser un combat de coussins","bas":"la pire idée","haut":"l’idée du siècle"},{"id":"insolite-007","famille":"insolite","titre":"Un personnage fictif pour gérer ton argent","bas":"la pire idée","haut":"l’idée du siècle"},{"id":"insolite-008","famille":"insolite","titre":"Un objet qui mérite sa propre bande-annonce","bas":"la pire idée","haut":"l’idée du siècle"},{"id":"insolite-009","famille":"insolite","titre":"Un pouvoir inutile qui deviendrait utile au travail","bas":"la pire idée","haut":"l’idée du siècle"},{"id":"insolite-010","famille":"insolite","titre":"Un animal comme chef de restaurant","bas":"la pire idée","haut":"l’idée du siècle"},{"id":"insolite-011","famille":"insolite","titre":"Un objet à emmener dans le passé","bas":"la pire idée","haut":"l’idée du siècle"},{"id":"insolite-012","famille":"insolite","titre":"Un lieu pour cacher un trésor","bas":"la pire idée","haut":"l’idée du siècle"},{"id":"insolite-013","famille":"insolite","titre":"Un personnage fictif comme avocat","bas":"la pire idée","haut":"l’idée du siècle"},{"id":"insolite-014","famille":"insolite","titre":"Un robot pour remplacer une tâche du quotidien","bas":"la pire idée","haut":"l’idée du siècle"},{"id":"insolite-015","famille":"insolite","titre":"Un nom de code pour une mission secrète","bas":"la pire idée","haut":"l’idée du siècle"},{"id":"insolite-016","famille":"insolite","titre":"Un objet pour négocier avec un dragon","bas":"la pire idée","haut":"l’idée du siècle"},{"id":"insolite-017","famille":"insolite","titre":"Un moyen de prévenir ton toi du futur","bas":"la pire idée","haut":"l’idée du siècle"},{"id":"insolite-018","famille":"insolite","titre":"Un animal comme gardien de but","bas":"la pire idée","haut":"l’idée du siècle"},{"id":"insolite-019","famille":"insolite","titre":"Un objet pour te défendre dans un film d’horreur","bas":"la pire idée","haut":"l’idée du siècle"},{"id":"insolite-020","famille":"insolite","titre":"Un endroit où ouvrir un parc d’attractions","bas":"la pire idée","haut":"l’idée du siècle"},{"id":"insolite-021","famille":"insolite","titre":"Un pouvoir pour réussir une soirée entre amis","bas":"la pire idée","haut":"l’idée du siècle"},{"id":"insolite-022","famille":"insolite","titre":"Un accessoire pour devenir un super-vilain","bas":"la pire idée","haut":"l’idée du siècle"},{"id":"insolite-023","famille":"insolite","titre":"Un animal qui ferait un bon président de club","bas":"la pire idée","haut":"l’idée du siècle"},{"id":"insolite-024","famille":"insolite","titre":"Un cadeau pour quelqu’un qui a déjà tout","bas":"la pire idée","haut":"l’idée du siècle"},{"id":"insolite-025","famille":"insolite","titre":"Un métier à confier à un fantôme","bas":"la pire idée","haut":"l’idée du siècle"},{"id":"insolite-026","famille":"insolite","titre":"Un objet dont tu aimerais comprendre les pensées","bas":"la pire idée","haut":"l’idée du siècle"},{"id":"insolite-027","famille":"insolite","titre":"Un endroit où installer un bouton « pause »","bas":"la pire idée","haut":"l’idée du siècle"},{"id":"insolite-028","famille":"insolite","titre":"Une invention à présenter dans un concours improbable","bas":"la pire idée","haut":"l’idée du siècle"},{"id":"culture-001","famille":"culture","titre":"Un style de musique","bas":"pas pour moi","haut":"j’adore"},{"id":"culture-002","famille":"culture","titre":"Un instrument à écouter pendant une heure","bas":"pas pour moi","haut":"j’adore"},{"id":"culture-003","famille":"culture","titre":"Un artiste à voir en concert","bas":"pas pour moi","haut":"j’adore"},{"id":"culture-004","famille":"culture","titre":"Une émission de télévision","bas":"pas pour moi","haut":"j’adore"},{"id":"culture-005","famille":"culture","titre":"Un personnage de dessin animé","bas":"pas pour moi","haut":"j’adore"},{"id":"culture-006","famille":"culture","titre":"Un jeu de société","bas":"pas pour moi","haut":"j’adore"},{"id":"culture-007","famille":"culture","titre":"Une attraction de fête foraine","bas":"pas pour moi","haut":"j’adore"},{"id":"culture-008","famille":"culture","titre":"Une tendance Internet","bas":"pas pour moi","haut":"j’adore"},{"id":"culture-009","famille":"culture","titre":"Un mème","bas":"pas pour moi","haut":"j’adore"},{"id":"culture-010","famille":"culture","titre":"Un livre à offrir","bas":"pas pour moi","haut":"j’adore"},{"id":"culture-011","famille":"culture","titre":"Une chanson pour entrer sur un ring","bas":"pas pour moi","haut":"j’adore"},{"id":"culture-012","famille":"culture","titre":"Un objet des années 2000","bas":"pas pour moi","haut":"j’adore"},{"id":"culture-013","famille":"culture","titre":"Un personnage de jeu télévisé","bas":"pas pour moi","haut":"j’adore"},{"id":"culture-014","famille":"culture","titre":"Une application à montrer à tes grands-parents","bas":"pas pour moi","haut":"j’adore"},{"id":"culture-015","famille":"culture","titre":"Une chaîne de vidéos pour apprendre quelque chose","bas":"pas pour moi","haut":"j’adore"},{"id":"culture-016","famille":"culture","titre":"Un déguisement","bas":"pas pour moi","haut":"j’adore"},{"id":"culture-017","famille":"culture","titre":"Un slogan publicitaire","bas":"pas pour moi","haut":"j’adore"},{"id":"culture-018","famille":"culture","titre":"Une chanson pour le générique de ta vie","bas":"pas pour moi","haut":"j’adore"},{"id":"culture-019","famille":"culture","titre":"Un lieu de fiction à visiter","bas":"pas pour moi","haut":"j’adore"},{"id":"culture-020","famille":"culture","titre":"Un jeu de cour de récréation","bas":"pas pour moi","haut":"j’adore"},{"id":"sport-001","famille":"sport","titre":"Un sport à pratiquer entre amis","bas":"mauvais choix","haut":"excellent choix"},{"id":"sport-002","famille":"sport","titre":"Un joueur de football","bas":"mauvais choix","haut":"excellent choix"},{"id":"sport-003","famille":"sport","titre":"Un poste dans une équipe de foot","bas":"mauvais choix","haut":"excellent choix"},{"id":"sport-004","famille":"sport","titre":"Une célébration après un but","bas":"mauvais choix","haut":"excellent choix"},{"id":"sport-005","famille":"sport","titre":"Un sport à découvrir aux Jeux olympiques","bas":"mauvais choix","haut":"excellent choix"},{"id":"sport-006","famille":"sport","titre":"Un équipement de sport","bas":"mauvais choix","haut":"excellent choix"},{"id":"sport-007","famille":"sport","titre":"Un exercice à la salle","bas":"mauvais choix","haut":"excellent choix"},{"id":"sport-008","famille":"sport","titre":"Une activité pour un week-end sportif","bas":"mauvais choix","haut":"excellent choix"},{"id":"sport-009","famille":"sport","titre":"Un sport à regarder à la télévision","bas":"mauvais choix","haut":"excellent choix"},{"id":"sport-010","famille":"sport","titre":"Un lieu pour faire du sport","bas":"mauvais choix","haut":"excellent choix"},{"id":"sport-011","famille":"sport","titre":"Un sport à pratiquer quand il pleut","bas":"mauvais choix","haut":"excellent choix"},{"id":"sport-012","famille":"sport","titre":"Un défi à lancer à ton meilleur ami","bas":"mauvais choix","haut":"excellent choix"},{"id":"sport-013","famille":"sport","titre":"Une activité pour un échauffement","bas":"mauvais choix","haut":"excellent choix"},{"id":"sport-014","famille":"sport","titre":"Un accessoire pour un tournoi entre amis","bas":"mauvais choix","haut":"excellent choix"},{"id":"sport-015","famille":"sport","titre":"Un sport à apprendre à un débutant","bas":"mauvais choix","haut":"excellent choix"},{"id":"sport-016","famille":"sport","titre":"Un joueur pour tirer le dernier penalty","bas":"mauvais choix","haut":"excellent choix"},{"id":"sport-017","famille":"sport","titre":"Un sport à pratiquer à la plage","bas":"mauvais choix","haut":"excellent choix"},{"id":"sport-018","famille":"sport","titre":"Une activité pour une journée sans écran","bas":"mauvais choix","haut":"excellent choix"},{"id":"sport-019","famille":"sport","titre":"Un sport qui mérite plus de supporters","bas":"mauvais choix","haut":"excellent choix"},{"id":"sport-020","famille":"sport","titre":"Un personnage fictif comme coach","bas":"mauvais choix","haut":"excellent choix"}]$themes$::jsonb) as t(id text,famille text,titre text,bas text,haut text);


-- Branchement aux invitations, à la présence et au classement existants.
do $$declare regle text;tbl text;begin
 foreach tbl in array array['resultats','invitations'] loop
  select pg_get_expr(conbin,conrelid) into regle from pg_constraint where conrelid=('public.'||tbl)::regclass and conname=tbl||'_jeu_check';
  if position('fausse-note' in regle)=0 then
   execute format('alter table public.%I drop constraint %I',tbl,tbl||'_jeu_check');
   execute format('alter table public.%I add constraint %I check ((%s) or jeu=%L)',tbl,tbl||'_jeu_check',regle,'fausse-note');
  end if;
 end loop;
end $$;
create trigger fn_resultats after update on public.fn_parties for each row execute function public.noter_resultat_generique('fausse-note');
create trigger fn_session after update on public.fn_parties for each row execute function public.session_noter();
CREATE OR REPLACE FUNCTION public.salon_table(p_page text)
 RETURNS text
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO 'public'
AS $function$
  select case p_page when 'roland-gamos' then 'rg_parties' when 'casting' then 'rg_parties' when 'undercover' then 'uc_parties'
    when 'blind-test' then 'bt_parties' when 'plus-ou-moins' then 'pm_parties' when 'gribouille' then 'gb_parties'
    when 'petit-bac' then 'pb_parties' when 'motus' then 'mo_parties'
    when 'nom-de-code' then 'nc_parties' when 'loup-garou' then 'lg_parties' when 'telephone' then 'tl_parties' when 'memes' then 'me_parties'
    when 'fausse-note' then 'fn_parties' when 'bombe-des-mots' then 'bb_parties' when 'puissance-4' then 'p4_parties' when 'morpion-foot' then 'mf_parties' end
$function$;
CREATE OR REPLACE FUNCTION public.session_jeux()
 RETURNS text[]
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO ''
AS $function$
  select array['roland-gamos', 'casting-acteurs', 'casting-films', 'undercover', 'blind-test', 'plus-ou-moins', 'gribouille', 'petit-bac', 'nom-de-code', 'loup-garou', 'memes', 'bombe-des-mots', 'fausse-note']
$function$;
CREATE OR REPLACE FUNCTION public.session_noter()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare s public.sessions; i int; res jsonb; pts jsonb; r jsonb; meilleur int;
begin
  if not (new.statut = 'finie' and old.statut is distinct from 'finie') then return new; end if;
  for s in select * from public.sessions where programme @> jsonb_build_array(jsonb_build_object('partie_id', new.id)) for update loop
    select (o - 1)::int into i from jsonb_array_elements(s.programme) with ordinality as x(e, o) where e->>'partie_id' = new.id::text limit 1;
    if s.programme->i->>'statut' = 'finie' then continue; end if;

    if tg_table_name in ('bt_parties', 'pm_parties', 'gb_parties', 'pb_parties', 'nc_parties', 'lg_parties', 'me_parties', 'bb_parties', 'fn_parties') then
      select max(coalesce((j->>'score')::int, 0)) into meilleur from jsonb_array_elements(new.joueurs) j;
      select coalesce(jsonb_agg(x order by (x->>'rang')::int, x->>'pseudo'), '[]'::jsonb) into res from (
        select jsonb_build_object('id', j->>'id', 'pseudo', j->>'pseudo', 'score', coalesce((j->>'score')::int, 0),
          'rang', rang,
          'points', case when meilleur <= 0 then 1 when rang = 1 then 10 when rang = 2 then 7 when rang = 3 then 5 when rang = 4 then 3 else 1 end) x
        from (select j, 1 + (select count(*) from jsonb_array_elements(new.joueurs) k
                             where coalesce((k->>'score')::int, 0) > coalesce((j->>'score')::int, 0)) as rang
              from jsonb_array_elements(new.joueurs) j) t) u;
    elsif tg_table_name = 'rg_parties' then
      select coalesce(jsonb_agg(x order by (x->>'rang')::int, x->>'pseudo'), '[]'::jsonb) into res from (
        select jsonb_build_object('id', j->>'id', 'pseudo', j->>'pseudo',
          'rang', case when (j->>'id') = new.gagnant::text then 1 else 2 end,
          'points', case when (j->>'id') = new.gagnant::text then 10 else 2 end) x
        from jsonb_array_elements(new.joueurs) j) u;
    else
      select coalesce(jsonb_agg(x order by (x->>'rang')::int, x->>'pseudo'), '[]'::jsonb) into res from (
        select jsonb_build_object('id', j->>'id', 'pseudo', j->>'pseudo', 'role', j->>'role',
          'rang', case when g then 1 else 2 end, 'points', case when g then 10 else 2 end) x
        from (select j, case new.vainqueur when 'civils' then j->>'role' = 'civil' when 'imposteurs' then j->>'role' <> 'civil'
                                           when 'mrwhite' then j->>'role' = 'mrwhite' else false end as g
              from jsonb_array_elements(new.joueurs) j) t) u;
    end if;

    pts := s.points;
    for r in select * from jsonb_array_elements(res) loop
      if s.joueurs @> jsonb_build_array(jsonb_build_object('id', r->>'id')) then
        pts := jsonb_set(pts, array[r->>'id'], to_jsonb(coalesce((pts->>(r->>'id'))::int, 0) + (r->>'points')::int));
      end if;
    end loop;
    update public.sessions set
      programme = jsonb_set(programme, array[i::text], (programme->i) || jsonb_build_object('statut', 'finie', 'resultats', res)),
      points = pts, version = version + 1, maj_le = now()
    where id = s.id;
  end loop;
  return new;
end $function$;
CREATE OR REPLACE FUNCTION public.session_lancer_etape(p_id uuid, p_partie uuid, p_code text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare s public.sessions; i int; v_jeu text; ok boolean; courant jsonb;
begin
  select * into s from public.sessions where id = p_id for update;
  if s.id is null then raise exception 'Session introuvable.'; end if;
  if s.hote <> auth.uid() then raise exception 'Seul l''hôte lance les jeux.'; end if;
  if s.statut = 'finie' then raise exception 'La session est terminée.'; end if;
  i := s.etape + 1;
  if i >= jsonb_array_length(s.programme) then raise exception 'Plus de jeu dans le programme : ajoutes-en un.'; end if;
  v_jeu := s.programme->i->>'jeu';
  ok := case
    when v_jeu in ('roland-gamos', 'casting-acteurs', 'casting-films') then exists (select 1 from public.rg_parties r where r.id = p_partie and r.hote = auth.uid()
      and r.jeu = case v_jeu when 'roland-gamos' then 'rap' when 'casting-acteurs' then 'cinema' else 'films' end)
    when v_jeu = 'undercover' then exists (select 1 from public.uc_parties where id = p_partie and hote = auth.uid())
    when v_jeu = 'blind-test' then exists (select 1 from public.bt_parties where id = p_partie and hote = auth.uid())
    when v_jeu = 'plus-ou-moins' then exists (select 1 from public.pm_parties where id = p_partie and hote = auth.uid())
    when v_jeu = 'gribouille' then exists (select 1 from public.gb_parties where id = p_partie and hote = auth.uid())
    when v_jeu = 'petit-bac' then exists (select 1 from public.pb_parties where id = p_partie and hote = auth.uid())
    when v_jeu = 'nom-de-code' then exists (select 1 from public.nc_parties where id = p_partie and hote = auth.uid())
    when v_jeu = 'loup-garou' then exists (select 1 from public.lg_parties where id = p_partie and hote = auth.uid())
    when v_jeu = 'memes' then exists (select 1 from public.me_parties where id = p_partie and hote = auth.uid())
    when v_jeu = 'bombe-des-mots' then exists (select 1 from public.bb_parties where id = p_partie and hote = auth.uid())
    when v_jeu = 'fausse-note' then exists(select 1 from public.fn_parties where id=p_partie and hote=auth.uid())
    else false end;
  if not ok then raise exception 'Partie introuvable pour ce jeu.'; end if;
  courant := case when s.etape >= 0 then s.programme->s.etape end;
  if courant is not null and courant->>'statut' = 'en_cours' then
    s.programme := jsonb_set(s.programme, array[s.etape::text, 'statut'], '"passee"');
  end if;
  s.programme := jsonb_set(s.programme, array[i::text], (s.programme->i) || jsonb_build_object('statut', 'en_cours', 'partie_id', p_partie, 'code', p_code));
  update public.sessions set programme = s.programme, etape = i, statut = 'en_cours', version = version + 1, maj_le = now()
  where id = p_id returning * into s;
  return to_jsonb(s);
end $function$;
CREATE OR REPLACE FUNCTION public.changer_pseudo(p text)
 RETURNS text
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  moi uuid := auth.uid();
  ancien text;
  dernier timestamptz;
  t text;
begin
  if moi is null then raise exception 'non_connecte'; end if;
  p := btrim(p);
  if p !~ '^[A-Za-z0-9À-ÿ_\-\.]{2,20}$' then raise exception 'format'; end if;
  select pseudo, pseudo_change_le into ancien, dernier from public.joueurs where id = moi for update;
  if ancien is null then raise exception 'pas_de_profil'; end if;
  if p = ancien then return p; end if;
  if lower(p) <> lower(ancien) and dernier is not null and dernier > now() - interval '24 hours' then
    raise exception 'trop_tot';
  end if;
  if exists (select 1 from public.joueurs where lower(pseudo) = lower(p) and id <> moi) then
    raise exception 'pris';
  end if;
  update public.joueurs set pseudo = p,
    pseudo_change_le = case when lower(p) = lower(ancien) then pseudo_change_le else now() end
  where id = moi;

  foreach t in array array['rg_parties', 'uc_parties', 'bt_parties', 'pm_parties', 'gb_parties', 'pb_parties', 'mo_parties', 'nc_parties', 'lg_parties', 'tl_parties', 'me_parties', 'bb_parties', 'p4_parties', 'mf_parties', 'fn_parties'] loop
    execute format(
      'update public.%I set joueurs = (
         select jsonb_agg(case when j->>''id'' = $1 then jsonb_set(j, ''{pseudo}'', to_jsonb($2)) else j end order by o)
         from jsonb_array_elements(joueurs) with ordinality as e(j, o))
       where statut <> ''finie'' and joueurs @> jsonb_build_array(jsonb_build_object(''id'', $1))', t)
    using moi::text, p;
  end loop;
  return p;
end $function$;
