-- Profil d'un ami : mêmes statistiques que mon_profil(), plus son pseudo, sa photo et sa personnalisation.
-- Visible seulement par ses amis (et par soi-même).
create or replace function public.profil_joueur(cible uuid)
returns jsonb language plpgsql stable security definer set search_path to '' as $$
declare moi uuid := auth.uid(); j record; res jsonb;
begin
  if moi is null then raise exception 'non_connecte'; end if;
  if cible <> moi and not exists (select 1 from public.amities a where a.statut = 'acceptee'
      and ((a.demandeur = moi and a.destinataire = cible) or (a.demandeur = cible and a.destinataire = moi))) then
    raise exception 'pas_ami';
  end if;
  select id, pseudo, avatar, cosmetiques, cree_le, vu_le into j from public.joueurs where id = cible;
  if not found then raise exception 'introuvable'; end if;
  with par_jeu as (
    select r.jeu, count(*) filter (where r.gagne) v, count(*) n, max(r.fini_le) dernier
    from public.resultats r where r.joueur_id = cible group by r.jeu),
  rangs as (
    select t.jeu, t.rg from (
      select r.jeu, r.joueur_id, rank() over (partition by r.jeu order by count(*) filter (where r.gagne) desc) rg
      from public.resultats r group by r.jeu, r.joueur_id) t
    where t.joueur_id = cible)
  select jsonb_build_object(
    'id', j.id, 'pseudo', j.pseudo, 'avatar', j.avatar, 'cosmetiques', j.cosmetiques, 'cree_le', j.cree_le, 'vu_le', j.vu_le,
    'parties', coalesce((select sum(n) from par_jeu), 0),
    'victoires', coalesce((select sum(v) from par_jeu), 0),
    'amis', (select count(*) from public.amities a where a.statut = 'acceptee' and (a.demandeur = cible or a.destinataire = cible)),
    'jeux', coalesce((select jsonb_agg(jsonb_build_object('jeu', p.jeu, 'victoires', p.v, 'parties', p.n,
                       'rang', case when p.v > 0 then rg.rg end, 'dernier', p.dernier) order by p.n desc)
                      from par_jeu p left join rangs rg on rg.jeu = p.jeu), '[]'::jsonb),
    'recentes', coalesce((select jsonb_agg(x order by x->>'le' desc) from (
                   select jsonb_build_object('jeu', r.jeu, 'gagne', r.gagne, 'le', r.fini_le) x
                   from public.resultats r where r.joueur_id = cible
                   order by r.fini_le desc limit 8) s), '[]'::jsonb))
  into res;
  return res;
end $$;
revoke all on function public.profil_joueur(uuid) from public, anon;
grant execute on function public.profil_joueur(uuid) to authenticated;
