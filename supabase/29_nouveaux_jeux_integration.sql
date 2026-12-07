-- Nom de code, Loup-garou, Téléphone dessiné, Mèmes : branchement au reste du site
-- (classement, invitations, présence dans les salons, changement de pseudo, sessions).

create or replace function public.noter_resultat_generique() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if new.statut = 'finie' and old.statut is distinct from 'finie' and jsonb_array_length(new.joueurs) >= 2 then
    insert into public.resultats (jeu, partie_id, joueur_id, gagne)
    select tg_argv[0], new.id, (j->>'id')::uuid, coalesce((j->>'gagne')::boolean, false)
    from jsonb_array_elements(new.joueurs) j where exists (select 1 from public.joueurs p where p.id = (j->>'id')::uuid);
  end if;
  return new;
end $$;
revoke execute on function public.noter_resultat_generique() from public, anon, authenticated;
create trigger nc_parties_resultat after update on public.nc_parties for each row execute function public.noter_resultat_generique('nom-de-code');
create trigger lg_parties_resultat after update on public.lg_parties for each row execute function public.noter_resultat_generique('loup-garou');
create trigger me_parties_resultat after update on public.me_parties for each row execute function public.noter_resultat_generique('memes');
-- (Téléphone dessiné : pas de gagnant, donc pas de classement.)

do $$
declare regle text;
begin
  select pg_get_expr(conbin, conrelid) into strict regle from pg_constraint where conrelid = 'public.resultats'::regclass and conname = 'resultats_jeu_check';
  alter table public.resultats drop constraint resultats_jeu_check;
  execute format('alter table public.resultats add constraint resultats_jeu_check check ((%s) or jeu in (%L, %L, %L))', regle, 'nom-de-code', 'loup-garou', 'memes');
  select pg_get_expr(conbin, conrelid) into strict regle from pg_constraint where conrelid = 'public.invitations'::regclass and conname = 'invitations_jeu_check';
  alter table public.invitations drop constraint invitations_jeu_check;
  execute format('alter table public.invitations add constraint invitations_jeu_check check ((%s) or jeu in (%L, %L, %L, %L))', regle, 'nom-de-code', 'loup-garou', 'telephone', 'memes');
end $$;

create or replace function public.salon_table(p_page text) returns text language sql immutable set search_path = public as $$
  select case p_page when 'roland-gamos' then 'rg_parties' when 'casting' then 'rg_parties' when 'undercover' then 'uc_parties'
    when 'blind-test' then 'bt_parties' when 'plus-ou-moins' then 'pm_parties' when 'gribouille' then 'gb_parties'
    when 'petit-bac' then 'pb_parties' when 'motus' then 'mo_parties'
    when 'nom-de-code' then 'nc_parties' when 'loup-garou' then 'lg_parties' when 'telephone' then 'tl_parties' when 'memes' then 'me_parties' end
$$;

do $$
declare def text;
begin
  def := pg_get_functiondef('public.changer_pseudo(text)'::regprocedure);
  if position('''nc_parties''' in def) = 0 then
    def := replace(def, '''mo_parties''] loop', '''mo_parties'', ''nc_parties'', ''lg_parties'', ''tl_parties'', ''me_parties''] loop');
    execute def;
  end if;
end $$;

-- Sessions : Nom de code, Loup-garou et Mèmes (points selon le score ; aux jeux d'équipe, 1 point aux gagnants).
create trigger nc_session after update on public.nc_parties for each row execute function public.session_noter();
create trigger lg_session after update on public.lg_parties for each row execute function public.session_noter();
create trigger me_session after update on public.me_parties for each row execute function public.session_noter();
do $$
declare def text;
begin
  def := pg_get_functiondef('public.session_noter()'::regprocedure);
  if position('nc_parties' in def) = 0 then
    execute replace(def, '''gb_parties'', ''pb_parties'')', '''gb_parties'', ''pb_parties'', ''nc_parties'', ''lg_parties'', ''me_parties'')');
  end if;
  def := pg_get_functiondef('public.session_jeux()'::regprocedure);
  if position('nom-de-code' in def) = 0 then
    execute replace(def, '''petit-bac'']', '''petit-bac'', ''nom-de-code'', ''loup-garou'', ''memes'']');
  end if;
  def := pg_get_functiondef('public.session_lancer_etape(uuid, uuid, text)'::regprocedure);
  if position('nc_parties' in def) = 0 then
    execute replace(def, '    else false end;',
      '    when v_jeu = ''nom-de-code'' then exists (select 1 from public.nc_parties where id = p_partie and hote = auth.uid())' || chr(10) ||
      '    when v_jeu = ''loup-garou'' then exists (select 1 from public.lg_parties where id = p_partie and hote = auth.uid())' || chr(10) ||
      '    when v_jeu = ''memes'' then exists (select 1 from public.me_parties where id = p_partie and hote = auth.uid())' || chr(10) || '    else false end;');
  end if;
end $$;
