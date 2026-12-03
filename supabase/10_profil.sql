-- Profil : changer de pseudo (une fois toutes les 24 h), propagé aux parties en cours.
alter table public.joueurs add column if not exists pseudo_change_le timestamptz;

create or replace function public.changer_pseudo(p text)
returns text language plpgsql security definer set search_path = ''
as $$
declare
  moi uuid := auth.uid();
  ancien text;
  dernier timestamptz;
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

  -- Parties pas encore finies : le nouveau pseudo apparaît tout de suite (même version, le serveur du jeu garde la main).
  update public.rg_parties set joueurs = (
    select jsonb_agg(case when j->>'id' = moi::text then jsonb_set(j, '{pseudo}', to_jsonb(p)) else j end order by o)
    from jsonb_array_elements(joueurs) with ordinality as e(j, o))
  where statut <> 'finie' and joueurs @> jsonb_build_array(jsonb_build_object('id', moi::text));
  update public.uc_parties set joueurs = (
    select jsonb_agg(case when j->>'id' = moi::text then jsonb_set(j, '{pseudo}', to_jsonb(p)) else j end order by o)
    from jsonb_array_elements(joueurs) with ordinality as e(j, o))
  where statut <> 'finie' and joueurs @> jsonb_build_array(jsonb_build_object('id', moi::text));
  return p;
end $$;
revoke execute on function public.changer_pseudo(text) from public, anon;
grant execute on function public.changer_pseudo(text) to authenticated;
