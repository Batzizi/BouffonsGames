-- Vérifie le moment du paiement et l’ordre des enchères. À exécuter sur une base de test.
begin;
create or replace function ile_fortune.des() returns integer[] language sql volatile set search_path='' as $$
  select array[1,3]
$$;
do $$
declare
  t timestamptz := clock_timestamp();
  source jsonb;
  s jsonb;
  choix integer;
  offre_id text;
  presents jsonb := '{"a":{"vu":"2100-01-01"},"b":{"vu":"2100-01-01"},"c":{"vu":"2100-01-01"}}';
begin
  source := jsonb_build_object('phase','avant','actif','a','ordre','["a","b","c"]'::jsonb,
    'limite',t+interval '30 seconds','fin',t+interval '1 hour','premier',true,
    'joueurs','{"a":{"solde":1500,"position":0,"liberte":[]},"b":{"solde":1500,"position":0,"liberte":[]},"c":{"solde":1500,"position":0,"liberte":[]}}'::jsonb,
    'biens','{}'::jsonb,'maisons',32,'hotels',12,'planque',0,'paquets','{"CH":["CH06","CH12","CH11"],"CC":["CC02","CC03","CC05"]}'::jsonb);
  s := ile_fortune.moteur(source,'lancer','a','{}',t);
  assert s->>'phase'='deplacement' and s#>>'{joueurs,a,position}'='0' and s#>>'{joueurs,a,solde}'='1500';
  assert ile_fortune.moteur(s,'tic',null,presents,(s->>'limite')::timestamptz-interval '1 millisecond')=s;
  s := ile_fortune.moteur(s,'tic',null,presents,(s->>'limite')::timestamptz);
  assert s#>>'{joueurs,a,position}'='4' and s#>>'{joueurs,a,solde}'='1300';

  s := ile_fortune.moteur(jsonb_set(source,'{joueurs,a,position}','39'),'lancer','a','{}',t);
  assert s#>>'{joueurs,a,solde}'='1500';
  s := ile_fortune.moteur(s,'tic',null,presents,(s->>'limite')::timestamptz);
  assert s->>'phase'='deplacement' and s#>>'{joueurs,a,position}'='0' and s#>>'{joueurs,a,solde}'='1700';
  s := ile_fortune.moteur(s,'tic',null,presents,(s->>'limite')::timestamptz);
  assert s#>>'{joueurs,a,position}'='3' and s#>>'{joueurs,a,solde}'='1700';

  s := ile_fortune.moteur(jsonb_set(source,'{joueurs,a,position}','3'),'lancer','a','{}',t);
  s := ile_fortune.moteur(s,'tic',null,presents,(s->>'limite')::timestamptz);
  assert s->>'phase'='choix-carte' and s#>>'{joueurs,a,solde}'='1500';
  assert jsonb_array_length(s#>'{pioche,cartes}')=3;
  begin
    perform ile_fortune.moteur(s,'choisir-carte','b','{"index":0}',t);
    raise exception 'Un autre joueur a choisi la carte.';
  exception when raise_exception then
    if sqlerrm <> 'Ce n’est pas ton tour.' then raise; end if;
  end;
  select (ord-1)::int into choix
    from jsonb_array_elements_text(s#>'{pioche,cartes}') with ordinality q(id,ord) where id='CH06';
  s := ile_fortune.moteur(s,'choisir-carte','a',jsonb_build_object('index',choix),(s->>'limite')::timestamptz-interval '15 seconds');
  assert s->>'phase'='revelation' and s->>'carte'='CH06' and s#>>'{joueurs,a,solde}'='1500';
  s := ile_fortune.moteur(s,'tic',null,presents,(s->>'limite')::timestamptz);
  assert s#>>'{joueurs,a,solde}'='1550' and s->>'phase'='gestion' and s->>'limite' is null;
  assert ile_fortune.moteur(s,'tic',null,presents,t+interval '2 minutes')->>'actif'='a';
  assert ile_fortune.moteur(s,'terminer','a','{}',t+interval '2 minutes')->>'actif'='b';

  s := ile_fortune.moteur(jsonb_set(source,'{joueurs,a,position}','13'),'lancer','a','{}',t);
  s := ile_fortune.moteur(s,'tic',null,presents,(s->>'limite')::timestamptz);
  assert s->>'phase'='choix-carte' and s#>>'{pioche,paquet}'='CC';
  s := ile_fortune.moteur(s,'tic',null,presents,(s->>'limite')::timestamptz);
  assert s->>'phase'='revelation' and s->>'carte' like 'CC%';

  s := jsonb_set(source,'{joueurs,a,position}','16')||'{"planque":260}'::jsonb;
  s := ile_fortune.moteur(s,'lancer','a','{}',t);
  assert s->>'planque'='260' and s#>>'{joueurs,a,solde}'='1500';
  s := ile_fortune.moteur(s,'tic',null,presents,(s->>'limite')::timestamptz);
  assert s->>'planque'='0' and s#>>'{joueurs,a,solde}'='1760';

  s := jsonb_set(source,'{joueurs,a,position}','1')||'{"biens":{"5":{"proprio":"b","niveau":0,"hypotheque":false}}}'::jsonb;
  s := ile_fortune.moteur(s,'lancer','a','{}',t);
  assert s#>>'{joueurs,a,solde}'='1500' and s#>>'{joueurs,b,solde}'='1500';
  s := ile_fortune.moteur(s,'tic',null,presents,(s->>'limite')::timestamptz);
  assert s->>'signal'='loyer' and s#>>'{joueurs,a,solde}'='1475' and s#>>'{joueurs,b,solde}'='1525';

  s := ile_fortune.moteur(source||'{"phase":"achat","case":1}','refuser','a','{}',t);
  assert s#>>'{enchere,tour}'='b';
  begin
    perform ile_fortune.moteur(s,'encherir','c','{"increment":10}',t);
    raise exception 'Une enchère hors tour a été acceptée.';
  exception when raise_exception then
    if sqlerrm <> 'Ce n’est pas ton tour d’enchérir.' then raise; end if;
  end;
  s := ile_fortune.moteur(s,'encherir','b','{"increment":10}',t);
  assert s#>>'{enchere,tour}'='c' and s#>>'{enchere,meneur}'='b';
  s := ile_fortune.moteur(s,'tic',null,presents,(s->>'limite')::timestamptz);
  assert s#>>'{enchere,tour}'='a';
  s := ile_fortune.moteur(s,'passer-enchere','a','{}',t+interval '16 seconds');
  assert s#>>'{biens,1,proprio}'='b' and s#>>'{joueurs,b,solde}'='1490';

  s := source||'{"biens":{"1":{"proprio":"b","niveau":0,"hypotheque":false}}}'::jsonb;
  s := ile_fortune.moteur(s,'offrir','a','{"vers":"b","donne":{"argent":100,"biens":[],"cartes":[]},"recoit":{"argent":0,"biens":[1],"cartes":[]}}',t);
  offre_id := s#>>'{offre,id}';
  assert s#>>'{biens,1,proprio}'='b' and s#>>'{joueurs,a,solde}'='1500';
  s := ile_fortune.moteur(s,'contre-offre','b','{"donne":{"argent":0,"biens":[1],"cartes":[]},"recoit":{"argent":120,"biens":[],"cartes":[]}}',t+interval '1 second');
  assert s#>>'{biens,1,proprio}'='b' and s#>>'{offre,vers}'='a';
  begin
    perform ile_fortune.moteur(s,'accepter-offre','a',jsonb_build_object('offre',offre_id),t+interval '2 seconds');
    raise exception 'L’ancienne offre a été acceptée.';
  exception when raise_exception then
    if sqlerrm <> 'L’offre a changé.' then raise; end if;
  end;
  s := ile_fortune.moteur(s,'accepter-offre','a',jsonb_build_object('offre',s#>>'{offre,id}'),t+interval '2 seconds');
  assert s#>>'{biens,1,proprio}'='a' and s#>>'{joueurs,a,solde}'='1380' and s#>>'{joueurs,b,solde}'='1620';

end
$$;
rollback;
