-- Vérifications de transitions pures. À lancer dans la base locale après les migrations 35, 37, 38 et 41.
begin;
create or replace function ile_fortune.des() returns integer[] language sql volatile set search_path='' as $$
  select array[3,3]
$$;
do $$
declare
  catalogue jsonb := public.fortune_catalogue();
  t timestamptz := clock_timestamp();
  source jsonb;
  s jsonb;
  offres jsonb := '{"a":{"vu":"2100-01-01"},"b":{"vu":"2100-01-01"},"c":{"vu":"2100-01-01"}}';
  carte record;
  i integer;
begin
  assert jsonb_array_length(catalogue->'cases')=40;
  assert (select count(*)=40 and count(distinct x->>'id')=40 from jsonb_array_elements(catalogue->'cases') q(x));
  assert (select count(*)=22 from jsonb_array_elements(catalogue->'cases') q(x) where x->>'type'='ville');
  assert (select count(*)=4 from jsonb_array_elements(catalogue->'cases') q(x) where x->>'type'='gare');
  assert (select count(*)=2 from jsonb_array_elements(catalogue->'cases') q(x) where x->>'type'='compagnie');
  assert (select count(*)=16 from jsonb_object_keys(catalogue->'cartes') c where c like 'CH%');
  assert (select count(*)=16 from jsonb_object_keys(catalogue->'cartes') c where c like 'CC%');

  source := jsonb_build_object('phase','gestion','actif','a','ordre','["a","b","c"]'::jsonb,
    'limite',t+interval '60 seconds','fin',t+interval '1 hour','premier',true,'total',9,
    'joueurs','{"a":{"solde":1500,"position":0,"liberte":[]},"b":{"solde":1500,"position":0,"liberte":[]},"c":{"solde":1500,"position":0,"liberte":[]}}'::jsonb,
    'biens','{}'::jsonb,'maisons',32,'hotels',12,'planque',0,'paquets','{"CH":[],"CC":[]}'::jsonb);
  for carte in select key id,value c from jsonb_each(catalogue->'cartes') loop
    s := source||jsonb_build_object('carte',carte.id);
    s := jsonb_set(s,'{joueurs,a,position}',case when left(carte.id,2)='CH' then '7'::jsonb else '17'::jsonb end);
    s := ile_fortune.moteur(s,'carte','a','{}',t);
    assert s->>'phase' not in ('resolution','fin');
    assert (s->'joueurs'->'a'->>'solde')::int >=0;
    if s->>'phase'='deplacement' then
      s := ile_fortune.moteur(s,'tic',null,offres,(s->>'limite')::timestamptz);
    end if;
    if carte.c->>'action'='gain' then
      assert (s->'joueurs'->'a'->>'solde')::int = 1500+(carte.c->>'valeur')::int;
    elsif carte.c->>'action'='anniversaire' then
      assert (s->'joueurs'->'a'->>'solde')::int = 1520;
    elsif carte.c->>'action'='liberte' then
      assert s->'joueurs'->'a'->'liberte' ? carte.id;
    elsif carte.c->>'action'='prison' then
      assert (s->'joueurs'->'a'->>'prison')::boolean;
    elsif carte.c->>'action'='avance' and carte.c->>'valeur'='0' then
      assert (s->'joueurs'->'a'->>'solde')::int=1700;
    end if;
  end loop;

  s := jsonb_set(source,'{joueurs,a,position}','34')||'{"phase":"avant","doubles":0}'::jsonb;
  s := ile_fortune.moteur(s,'lancer','a','{}',t);
  assert s->>'phase'='deplacement' and (s#>>'{joueurs,a,solde}')::int=1500;
  s := ile_fortune.moteur(s,'tic',null,offres,(s->>'limite')::timestamptz);
  assert (s->'joueurs'->'a'->>'position')::int=0;
  assert (s->'joueurs'->'a'->>'solde')::int=1700 and (s->>'bonus')::boolean;
  s := jsonb_set(source,'{joueurs,a,position}','37')||'{"phase":"avant","doubles":2}'::jsonb;
  s := ile_fortune.moteur(s,'lancer','a','{}',t);
  assert s->>'phase'='deplacement' and (s#>>'{joueurs,a,solde}')::int=1500;
  s := ile_fortune.moteur(s,'tic',null,offres,(s->>'limite')::timestamptz);
  assert (s->'joueurs'->'a'->>'position')::int=10 and (s->'joueurs'->'a'->>'prison')::boolean;
  assert (s->'joueurs'->'a'->>'solde')::int=1500 and s->>'actif'='b';
  s := jsonb_set(source,'{joueurs,a,position}','10')||'{"phase":"avant"}'::jsonb;
  s := jsonb_set(s,'{joueurs,a,prison}','true');
  s := ile_fortune.moteur(s,'lancer','a','{}',t);
  assert s->>'phase'='deplacement' and (s#>>'{joueurs,a,solde}')::int=1500;
  s := ile_fortune.moteur(s,'tic',null,offres,(s->>'limite')::timestamptz);
  assert (s->'joueurs'->'a'->>'position')::int=16 and not (s->'joueurs'->'a'->>'prison')::boolean;
  assert not (s->>'bonus')::boolean;

  s := source||'{"phase":"achat","case":1}'::jsonb;
  s := ile_fortune.moteur(s,'refuser','a','{}',t);
  assert s->>'phase'='enchere' and s#>>'{enchere,tour}'='b';
  s := ile_fortune.moteur(s,'encherir','b','{"increment":10}',t);
  assert s#>>'{enchere,tour}'='c';
  s := ile_fortune.moteur(s,'passer-enchere','c','{}',t);
  s := ile_fortune.moteur(s,'passer-enchere','a','{}',t);
  assert s->'biens'->'1'->>'proprio'='b';
  assert (s->'joueurs'->'b'->>'solde')::int=1490;

  s := source||'{"biens":{"1":{"proprio":"a","niveau":0,"hypotheque":false},"3":{"proprio":"a","niveau":0,"hypotheque":false}}}'::jsonb;
  for i in 1..4 loop
    s := ile_fortune.moteur(s,'construire','a','{"case":1}',t);
    s := ile_fortune.moteur(s,'construire','a','{"case":3}',t);
  end loop;
  assert (s->>'maisons')::int=24;
  s := ile_fortune.moteur(s,'construire','a','{"case":1}',t);
  assert (s->>'maisons')::int=28 and (s->>'hotels')::int=11;
  s := ile_fortune.moteur(s,'vendre','a','{"case":1}',t);
  for i in 1..4 loop
    s := ile_fortune.moteur(s,'vendre','a','{"case":1}',t);
    s := ile_fortune.moteur(s,'vendre','a','{"case":3}',t);
  end loop;
  assert (s->>'maisons')::int=32 and (s->>'hotels')::int=12;
  s := ile_fortune.moteur(s,'hypothequer','a','{"case":1}',t);
  assert (s->'biens'->'1'->>'hypotheque')::boolean;
  s := ile_fortune.moteur(s,'lever','a','{"case":1}',t);
  assert not (s->'biens'->'1'->>'hypotheque')::boolean;

  s := jsonb_set(source,'{joueurs,a,position}','20')||'{"planque":260}'::jsonb;
  s := ile_fortune.moteur(s,'case','a','{}',t);
  assert (s->>'planque')::int=0 and (s->'joueurs'->'a'->>'solde')::int=1760;

  s := jsonb_set(source,'{joueurs,a,solde}','0')||'{"dette":{"joueur":"a","montant":20,"crediteur":"b","suite":"gestion"},"biens":{"1":{"proprio":"a","niveau":0,"hypotheque":false}}}'::jsonb;
  s := ile_fortune.moteur(s,'payer','a','{}',t);
  assert s->>'phase'='dette';
  s := ile_fortune.moteur(s,'hypothequer','a','{"case":1}',t);
  assert (s->'joueurs'->'a'->>'solde')::int=10 and (s->'joueurs'->'b'->>'solde')::int=1520;

  s := jsonb_set(source,'{joueurs,a,afk}','2')||'{"biens":{"1":{"proprio":"a","niveau":1,"hypotheque":false}},"maisons":31}'::jsonb;
  s := ile_fortune.moteur(s,'tic',null,offres,t+interval '61 seconds');
  assert (s->'joueurs'->'a'->>'elimine')::boolean;
  assert not (s->'biens' ? '1') and (s->>'maisons')::int=32;
  s := ile_fortune.moteur(s,'tic',null,offres,t+interval '61 minutes');
  assert s->>'phase'='fin' and jsonb_array_length(s->'classement')=3;
  assert ile_fortune.moteur(s,'tic',null,offres,t+interval '62 minutes')=s;
end
$$;
rollback;
