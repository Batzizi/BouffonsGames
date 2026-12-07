-- Petit Bac : beaucoup plus de catégories, catégories perso illimitées (12), et de nouveaux réglages :
-- temps par manche (60 à 180 s), nombre de catégories par manche (5, 8 ou toutes), lettres difficiles (K Q W X Y Z).
-- Le Petit Bac entre aussi dans les sessions (jeu à score : 10, 7, 5, 3, 1 points selon le rang).

alter table public.pb_parties alter column reglages set default
  '{"manches": 5, "secondes": 90, "par_manche": 0, "difficiles": false, "perso": [],
    "categories": ["Prénom", "Ville ou pays", "Animal", "Métier", "Marque", "Rappeur", "Footballeur", "Film ou série"]}'::jsonb;

-- Nouvelle manche : une lettre pas encore tirée, et les catégories choisies (toutes, ou 5 / 8 au hasard).
create or replace function public.pb_nouvelle_manche(p public.pb_parties) returns public.pb_parties
language plpgsql security definer set search_path = '' as $$
declare
  base text := 'A B C D E F G H I J L M N O P R S T U V';
  dispo text[]; pool text[]; nb int;
begin
  if coalesce((p.reglages->>'difficiles')::boolean, false) then base := base || ' K Q W X Y Z'; end if;
  select array_agg(l) into dispo from unnest(string_to_array(base, ' ')) l where not l = any(p.lettres_jouees);
  if dispo is null then dispo := string_to_array(base, ' '); p.lettres_jouees := '{}'; end if;
  p.lettre := dispo[1 + floor(random() * array_length(dispo, 1))::int];
  p.lettres_jouees := p.lettres_jouees || p.lettre;

  select array_agg(c order by o) into pool from (
    select c, min(o) as o from (
      select btrim(x) as c, o from jsonb_array_elements_text(coalesce(p.reglages->'categories', '[]'::jsonb)) with ordinality as t(x, o)
      union all
      select btrim(x), 1000 + o from jsonb_array_elements_text(coalesce(p.reglages->'perso', '[]'::jsonb)) with ordinality as t(x, o)
    ) a where c <> '' group by c) u;
  nb := coalesce((p.reglages->>'par_manche')::int, 5);
  if nb > 0 and nb < coalesce(array_length(pool, 1), 0) then
    select array_agg(c order by random()) into pool from unnest(pool) c;
    pool := pool[1:nb];
  end if;
  p.categories := coalesce(pool, '{}');

  p.manche := p.manche + 1;
  p.statut := 'ecriture';
  p.debut := now() + interval '3 seconds';
  p.fin_phase := p.debut + make_interval(secs => coalesce((p.reglages->>'secondes')::int, 60));
  p.stop_par := null;
  p.ont_fini := '[]'::jsonb;
  p.revue := null;
  p.contestations := '{}'::jsonb;
  p.resultat := null;
  p.dernier_evenement := 'Manche ' || p.manche || ' : lettre ' || p.lettre || ' !';
  return p;
end $$;
revoke all on function public.pb_nouvelle_manche(public.pb_parties) from public, anon, authenticated;

-- La fonction du jeu : nouveaux réglages, autant de réponses que de catégories, vote plus long s'il y a plus de catégories.
do $$
declare
  def text; a int; b int;
  nouveau text := $bloc$elsif action = 'configurer' then
    if p.hote <> moi or p.statut <> 'salon' then raise exception 'Seul l''hôte règle la partie.'; end if;
    select coalesce(jsonb_agg(c order by o), '[]'::jsonb) into cats from (
      select left(btrim(x), 30) as c, min(o) as o
      from jsonb_array_elements_text(coalesce(options->'categories', p.reglages->'categories', '[]'::jsonb)) with ordinality as t(x, o)
      where btrim(x) <> '' group by left(btrim(x), 30)) u;
    select coalesce(jsonb_agg(c order by o), '[]'::jsonb) into perso from (
      select left(btrim(x), 30) as c, min(o) as o
      from jsonb_array_elements_text(coalesce(options->'perso', p.reglages->'perso', '[]'::jsonb)) with ordinality as t(x, o)
      where length(btrim(x)) >= 2 group by left(btrim(x), 30) order by min(o) limit 12) u;
    if jsonb_array_length(cats) + jsonb_array_length(perso) < 3 then raise exception 'Il faut au moins 3 catégories.'; end if;
    if jsonb_array_length(cats) + jsonb_array_length(perso) > 40 then raise exception 'Trop de catégories (40 au maximum).'; end if;
    p.reglages := jsonb_build_object(
      'manches', case when (options->>'manches')::int in (3, 5, 8, 10) then (options->>'manches')::int else coalesce((p.reglages->>'manches')::int, 5) end,
      'secondes', case when (options->>'secondes')::int in (60, 90, 120, 180) then (options->>'secondes')::int else coalesce((p.reglages->>'secondes')::int, 60) end,
      'par_manche', case when (options->>'par_manche')::int in (0, 5, 8) then (options->>'par_manche')::int else coalesce((p.reglages->>'par_manche')::int, 5) end,
      'difficiles', coalesce((options->>'difficiles')::boolean, (p.reglages->>'difficiles')::boolean, false),
      'categories', cats, 'perso', perso);

  $bloc$;
begin
  def := pg_get_functiondef('public.petit_bac(text, text, jsonb)'::regprocedure);
  if position('par_manche' in def) = 0 then
    a := position('elsif action = ''configurer'' then' in def);
    b := position('elsif action in (''lancer'', ''rejouer'') then' in def);
    if a = 0 or b = 0 or b < a then raise exception 'petit_bac : bloc configurer introuvable'; end if;
    def := substr(def, 1, a - 1) || nouveau || substr(def, b);
    def := replace(def, 'with ordinality as t(x, o) where o <= 5;', 'with ordinality as t(x, o) where o <= coalesce(array_length(p.categories, 1), 5);');
    def := replace(def, 'p.fin_phase := now() + interval ''45 seconds'';',
      'p.fin_phase := now() + make_interval(secs => least(90, 25 + 4 * coalesce(array_length(p.categories, 1), 5)));');
    execute def;
  end if;
end $$;

-- Sessions : le Petit Bac peut être ajouté au programme.
create trigger pb_session after update on public.pb_parties for each row execute function public.session_noter();

do $$
declare def text;
begin
  def := pg_get_functiondef('public.session_noter()'::regprocedure);
  if position('pb_parties' in def) = 0 then
    execute replace(def, '(''bt_parties'', ''pm_parties'', ''gb_parties'')', '(''bt_parties'', ''pm_parties'', ''gb_parties'', ''pb_parties'')');
  end if;
  def := pg_get_functiondef('public.session_jeux()'::regprocedure);
  if position('petit-bac' in def) = 0 then
    execute replace(def, '''gribouille'']', '''gribouille'', ''petit-bac'']');
  end if;
  def := pg_get_functiondef('public.session_lancer_etape(uuid, uuid, text)'::regprocedure);
  if position('pb_parties' in def) = 0 then
    execute replace(def, '    else false end;',
      '    when v_jeu = ''petit-bac'' then exists (select 1 from public.pb_parties where id = p_partie and hote = auth.uid())' || chr(10) || '    else false end;');
  end if;
end $$;

-- STOP : 3 secondes pour finir (au lieu de 5), appliqué le 7 décembre 2026 dans public.petit_bac.

-- Roue des lettres : 4 secondes de tirage avant l'écriture (au lieu de 3), appliqué dans public.pb_nouvelle_manche.
