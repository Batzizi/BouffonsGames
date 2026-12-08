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
  presents jsonb := '{"a":{"vu":"2100-01-01"},"b":{"vu":"2100-01-01"},"c":{"vu":"2100-01-01"}}';
begin
  source := jsonb_build_object('phase','avant','actif','a','ordre','["a","b","c"]'::jsonb,
    'limite',t+interval '30 seconds','fin',t+interval '1 hour','premier',true,
    'joueurs','{"a":{"solde":1500,"position":0,"liberte":[]},"b":{"solde":1500,"position":0,"liberte":[]},"c":{"solde":1500,"position":0,"liberte":[]}}'::jsonb,
    'biens','{}'::jsonb,'maisons',32,'hotels',12,'planque',0,'paquets','{"CH":["CH06"],"CC":[]}'::jsonb);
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
  assert s->>'phase'='revelation' and s#>>'{joueurs,a,solde}'='1500';
  s := ile_fortune.moteur(s,'tic',null,presents,(s->>'limite')::timestamptz);
  assert s#>>'{joueurs,a,solde}'='1550';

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
end
$$;
rollback;
