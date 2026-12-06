-- Bandeau des amis : « Salon X » / « Joue à X » seulement si l'ami a vraiment la page du jeu ouverte
-- (battement de salon_presences il y a moins de 12 s, page pas quittée). Dès qu'il revient au menu, il est juste « En ligne ».
create or replace function public.amis_activite() returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  moi uuid := auth.uid();
  r record; res jsonb := '[]'::jsonb;
  v_statut text; v_joueurs jsonb; v_jeu text;
begin
  if moi is null then return res; end if;
  for r in
    select distinct on (sp.joueur) sp.* from salon_presences sp
    where sp.vu_le > now() - interval '12 seconds' and not sp.parti
      and (sp.joueur = moi or exists (select 1 from amities a where a.statut = 'acceptee'
           and ((a.demandeur = moi and a.destinataire = sp.joueur) or (a.destinataire = moi and a.demandeur = sp.joueur))))
    order by sp.joueur, sp.vu_le desc
  loop
    v_statut := null; v_jeu := null;
    if r.tbl = 'rg_parties' then
      select statut, joueurs, jeu into v_statut, v_joueurs, v_jeu from rg_parties where code = r.code order by (statut = 'salon') desc, maj_le desc limit 1;
    else
      execute format('select statut, joueurs from %I where code = $1 order by (statut = ''salon'') desc, maj_le desc limit 1', r.tbl)
        into v_statut, v_joueurs using r.code;
      v_jeu := r.page;
    end if;
    if v_statut is null or v_statut = 'finie' then continue; end if;
    if not v_joueurs @> jsonb_build_array(jsonb_build_object('id', r.joueur::text)) then continue; end if;
    res := res || jsonb_build_object('id', r.joueur, 'jeu', v_jeu, 'code', r.code, 'salon', v_statut = 'salon',
      'nb', jsonb_array_length(v_joueurs), 'max', case when r.tbl = 'rg_parties' then 8 else 12 end,
      'moiDedans', v_joueurs @> jsonb_build_array(jsonb_build_object('id', moi::text)));
  end loop;
  return res;
end $$;
revoke all on function public.amis_activite() from public, anon;
grant execute on function public.amis_activite() to authenticated;
