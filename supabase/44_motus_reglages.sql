-- Motus : mots de 5 lettres, longueur 5 / 6 / au hasard (5 ou 6), manches à gagner 1 / 2 / 3.
insert into public.mo_solutions (mot) values ('ARBRE'),('AVION'),('BALLE'),('BANDE'),('BARBE'),('BATON'),('BIERE'),('BOITE'),('BOULE'),('BRAVO'),('BRUIT'),('CABLE'),('CADRE'),('CALME'),('CANAL'),('CANOT'),('CARTE'),('CHAIR'),('CHAMP'),('CHANT'),('CHAOS'),('CHIEN'),('CHOSE'),('CIDRE'),('CLOWN'),('COEUR'),('COLLE'),('CONTE'),('CORDE'),('CORPS'),('COUPE'),('COURS'),('CRABE'),('CREME'),('CRISE'),('CROIX'),('DANSE'),('DEBUT'),('DECOR'),('DROLE'),('ECOLE'),('ENFER'),('ENVIE'),('EPICE'),('ETAGE'),('FABLE'),('FARCE'),('FEMME'),('FERME'),('FIBRE'),('FILLE'),('FLEUR'),('FLUTE'),('FOLIE'),('FORET'),('FORME'),('FORCE'),('FOULE'),('FRAIS'),('FRERE'),('FRITE'),('FRUIT'),('FUMEE'),('GARDE'),('GENOU'),('GLACE'),('GLOBE'),('GOMME'),('GORGE'),('GRAIN'),('GUIDE'),('HERBE'),('HEROS'),('HOTEL'),('HUILE'),('IMAGE'),('JAMBE'),('JOUET'),('JUPON'),('LAPIN'),('LARME'),('LIBRE'),('LIVRE'),('LOUPE'),('LUNDI'),('MAGIE'),('MAIRE'),('MARDI'),('MARIN'),('MATCH'),('MERCI'),('METRO'),('MONDE'),('MOULE'),('MUSEE'),('NEIGE'),('NUAGE'),('OCEAN'),('OMBRE'),('ONCLE'),('OPERA'),('ORAGE'),('ORDRE'),('PAIRE'),('PANDA'),('PAUSE'),('PEINE'),('PELLE'),('PERLE'),('PHARE'),('PIANO'),('PIECE'),('PIEGE'),('PISTE'),('PIZZA'),('PLAGE'),('PLUIE'),('POELE'),('POEME'),('POMME'),('PONEY'),('PORTE'),('POSTE'),('POULE'),('PRISE'),('PROIE'),('RADIO'),('RECIT'),('REGLE'),('REINE'),('REPAS'),('RIVAL'),('ROBOT'),('ROCHE'),('ROUTE'),('RUCHE'),('SABLE'),('SAUCE'),('SALON'),('SIGNE'),('SINGE'),('SIROP'),('SPORT'),('STADE'),('STYLO'),('SUCRE'),('TABLE'),('TACHE'),('TANTE'),('TAPIS'),('TARTE'),('TEMPS'),('TERRE'),('TIGRE'),('TITRE'),('TORSE'),('TOTEM'),('TRAIN'),('USINE'),('VACHE'),('VALSE'),('VENTE'),('VERRE'),('VIDEO'),('VILLE'),('VIRUS'),('VITRE'),('VOILE'),('ZEBRE') on conflict do nothing;

do $$
declare d text;
begin
  d := pg_get_functiondef('public.mo_nouvelle_manche'::regproc);
  if position('6 + floor(random() * 3)::int' in d) = 0 then raise exception 'mo_nouvelle_manche : motif introuvable'; end if;
  execute replace(d, '6 + floor(random() * 3)::int', '5 + floor(random() * 2)::int');

  d := pg_get_functiondef('public.motus'::regproc);
  if position('in (0, 6, 7, 8)' in d) = 0 or position('in (2, 3, 5)' in d) = 0 then raise exception 'motus : motif introuvable'; end if;
  d := replace(d, 'in (0, 6, 7, 8)', 'in (0, 5, 6)');
  d := replace(d, 'in (2, 3, 5)', 'in (1, 2, 3)');
  execute d;
end $$;

-- Salons existants : on ramène les anciens réglages dans les nouvelles valeurs.
update public.mo_parties set reglages = reglages
  || jsonb_build_object('longueur', case when (reglages->>'longueur')::int in (0, 5, 6) then (reglages->>'longueur')::int else 0 end)
  || jsonb_build_object('objectif', least(coalesce((reglages->>'objectif')::int, 3), 3))
  where statut = 'salon';
