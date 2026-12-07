-- Personnalisation (page profil) + jeux favoris (accueil).
-- joueurs.cosmetiques : { theme, nom, cadre, bombe, des } -> identifiants du catalogue (js/perso.js).
--   Tout le monde peut lire ceux des autres (pseudo coloré, cadre, skin de bombe visibles en partie).
--   Plus tard (monnaie gagnée en jouant), changer_cosmetiques vérifiera que l'objet est bien acheté.
-- joueurs.favoris : liste des jeux mis en favori (ex. ["motus", "blind-test"]).

alter table public.joueurs add column if not exists cosmetiques jsonb not null default '{}'::jsonb;
alter table public.joueurs add column if not exists favoris jsonb not null default '[]'::jsonb;

-- Un nouveau compte part toujours des réglages de base (on ne s'offre rien à l'inscription).
create or replace function public.joueurs_perso_defaut()
returns trigger language plpgsql set search_path to '' as $$
begin
  new.cosmetiques := '{}'::jsonb;
  new.favoris := '[]'::jsonb;
  return new;
end $$;
drop trigger if exists joueurs_perso_defaut on public.joueurs;
create trigger joueurs_perso_defaut before insert on public.joueurs
  for each row execute function public.joueurs_perso_defaut();

-- Change un ou plusieurs choix : {"theme": "ocean"}, {"cadre": null} pour revenir au défaut…
create or replace function public.changer_cosmetiques(p jsonb)
returns jsonb language plpgsql security definer set search_path to '' as $$
declare
  moi uuid := auth.uid();
  actuel jsonb;
  k text; v jsonb;
begin
  if moi is null then raise exception 'non_connecte'; end if;
  if jsonb_typeof(p) is distinct from 'object' then raise exception 'format'; end if;
  select cosmetiques into actuel from public.joueurs where id = moi;
  if actuel is null then raise exception 'non_connecte'; end if;
  for k, v in select * from jsonb_each(p) loop
    if k not in ('theme', 'nom', 'cadre', 'bombe', 'des') then raise exception 'categorie'; end if;
    if v = 'null'::jsonb then
      actuel := actuel - k;
    elsif jsonb_typeof(v) = 'string' and (v #>> '{}') ~ '^[a-z0-9-]{1,24}$' then
      actuel := actuel || jsonb_build_object(k, v);
    else
      raise exception 'valeur';
    end if;
  end loop;
  update public.joueurs set cosmetiques = actuel where id = moi;
  return actuel;
end $$;
revoke all on function public.changer_cosmetiques(jsonb) from public, anon;
grant execute on function public.changer_cosmetiques(jsonb) to authenticated;

-- Remplace la liste des favoris (30 jeux au plus).
create or replace function public.changer_favoris(p jsonb)
returns jsonb language plpgsql security definer set search_path to '' as $$
declare moi uuid := auth.uid(); propre jsonb;
begin
  if moi is null then raise exception 'non_connecte'; end if;
  if jsonb_typeof(p) is distinct from 'array' or jsonb_array_length(p) > 30 then raise exception 'format'; end if;
  select coalesce(jsonb_agg(x order by o), '[]'::jsonb) into propre from (
    select distinct on (e #>> '{}') e x, n o from jsonb_array_elements(p) with ordinality t(e, n)
    where jsonb_typeof(e) = 'string' and (e #>> '{}') ~ '^[a-z0-9-]{1,32}$'
    order by e #>> '{}', n) s;
  update public.joueurs set favoris = propre where id = moi;
  return propre;
end $$;
revoke all on function public.changer_favoris(jsonb) from public, anon;
grant execute on function public.changer_favoris(jsonb) to authenticated;
