-- Point Barre : tours de parole. Chaque joueur fait 2 ou 3 affirmations par manche (réglage « affirmations »).
-- L'ordre est tiré au sort à chaque manche ; « courant » = celui qui doit parler.
-- Quand l'arbitre donne un point (ou passe le tour), c'est au suivant. Après la dernière affirmation, les persos sont révélés.

create or replace function ptb_prive.reveler_simple(p public.ptb_parties) returns public.ptb_parties language plpgsql set search_path = '' as $$
declare s ptb_prive.secrets;
begin
  select * into s from ptb_prive.secrets where partie_id = p.id;
  select coalesce(jsonb_agg(jsonb_build_object('joueur', x #>> '{}', 'perso', s.attribution->(x #>> '{}')) order by o), '[]'::jsonb)
    into p.revelation from jsonb_array_elements(p.ordre) with ordinality t(x, o);
  p.phase := 'revelation'; p.courant := null;
  p.dernier_evenement := 'Révélation des persos !';
  return p;
end $$;

-- Tour suivant (après un point donné ou un tour passé)
create or replace function ptb_prive.tour_suivant(p public.ptb_parties) returns public.ptb_parties language plpgsql set search_path = '' as $$
declare n int := jsonb_array_length(p.ordre); i int;
begin
  p.tour := p.tour + 1;
  if n = 0 or p.tour >= n * coalesce((p.reglages->>'affirmations')::int, 2) then return ptb_prive.reveler_simple(p); end if;
  -- au joueur qui suit le joueur courant dans l'ordre de parole
  select (o - 1)::int into i from jsonb_array_elements(p.ordre) with ordinality t(x, o) where x #>> '{}' = p.courant::text;
  p.courant := (p.ordre->>((coalesce(i, -1) + 1) % n))::uuid;
  return p;
end $$;

do $$
declare d text;
begin
  -- Nouvelle manche : ordre de parole tiré au sort, on commence au premier
  d := pg_get_functiondef('ptb_prive.nouvelle_manche(public.ptb_parties)'::regprocedure);
  if position('p.phase := ''manche''; p.fin_phase := null;' in d) = 0 then raise exception 'nouvelle_manche : motif introuvable'; end if;
  d := replace(d, 'p.phase := ''manche''; p.fin_phase := null;',
    'p.phase := ''manche''; p.fin_phase := null; p.tour := 0;
  select jsonb_agg(x order by random()) into p.ordre from jsonb_array_elements(p.ordre) x;
  p.courant := (p.ordre->>0)::uuid;');
  -- l'ordre est mélangé après l'attribution : l'attribution est faite par id, elle ne dépend pas de l'ordre
  execute d;

  d := pg_get_functiondef('public.point_barre(text, text, jsonb)'::regprocedure);
  -- réglage « affirmations » (2 ou 3)
  if position($q$'arbitre', choix);$q$ in d) = 0 then raise exception 'point_barre : réglages introuvables'; end if;
  d := replace(d, $q$'arbitre', choix);$q$,
    $q$'arbitre', choix,
      'affirmations', case when (options->>'affirmations')::int in (2, 3) then (options->>'affirmations')::int else coalesce((p.reglages->>'affirmations')::int, 2) end);$q$);
  d := replace(d, $q$'{"theme": "mix", "manches": 2, "arbitre": "hasard"}'::jsonb,$q$, $q$'{"theme": "mix", "manches": 2, "arbitre": "hasard", "affirmations": 2}'::jsonb,$q$);
  -- un point donné (+1) fait passer au joueur suivant
  if position($q$|| case when d > 0 then ' !' else '.' end;$q$ in d) = 0 then raise exception 'point_barre : point introuvable'; end if;
  d := replace(d, $q$|| case when d > 0 then ' !' else '.' end;$q$,
    $q$|| case when d > 0 then ' !' else '.' end;
    if d > 0 then p := ptb_prive.tour_suivant(p); end if;$q$);
  -- l'arbitre peut passer le tour (personne ne marque) ; « terminer » révèle tout de suite
  if position($q$  elsif action = 'suivante' then$q$ in d) = 0 then raise exception 'point_barre : suivante introuvable'; end if;
  d := replace(d, $q$  elsif action = 'suivante' then$q$,
    $q$  elsif action = 'passer' then
    if p.statut <> 'jeu' or p.phase <> 'manche' then return to_jsonb(p); end if;
    if p.arbitre <> moi then raise exception 'Seul l''arbitre passe le tour.'; end if;
    p.historique := p.historique || jsonb_build_object('manche', p.manche, 'joueur', p.courant, 'delta', 0, 'passe', true, 'n', jsonb_array_length(p.historique) + 1);
    p.dernier_evenement := ptb_prive.pseudo(p, p.courant) || ' passe son tour.';
    p := ptb_prive.tour_suivant(p);

  elsif action = 'suivante' then$q$);
  -- un joueur qui part pendant son tour : la parole passe à celui qui le suit
  if position($q$      p.ordre := p.ordre - moi::text;$q$ in d) = 0 then raise exception 'point_barre : quitter introuvable'; end if;
  d := replace(d, $q$      p.ordre := p.ordre - moi::text;$q$, $q$      if p.phase = 'manche' and p.courant = moi then
        select x #>> '{}' into cible from jsonb_array_elements(p.ordre) with ordinality t(x, o)
          where o = 1 + (select o2 % jsonb_array_length(p.ordre) from jsonb_array_elements(p.ordre) with ordinality t2(y, o2) where y #>> '{}' = moi::text);
        p.courant := cible::uuid;
      end if;
      p.ordre := p.ordre - moi::text;$q$);
  execute d;
end $$;

update public.ptb_parties set reglages = reglages || '{"affirmations": 2}'::jsonb where statut = 'salon' and not reglages ? 'affirmations';
