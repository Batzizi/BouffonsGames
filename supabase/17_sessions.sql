-- Sessions : une soirée de jeux enchaînés avec un classement commun.
-- L'hôte compose un programme (les jeux dans l'ordre voulu, plusieurs fois le même si on veut), lance chaque jeu,
-- et à la fin de chaque partie les points de session sont ajoutés automatiquement (déclencheur sur les tables de jeux).
--
-- programme : [{ jeu, statut: a_venir | en_cours | finie | passee, partie_id, code, resultats: [{id, pseudo, rang, points}] }]
-- points    : { "<joueur_id>": total }
--
-- Points d'un jeu : jeux à score (Blind Test, Plus ou moins, Gribouille) : 1er 10, 2e 7, 3e 5, 4e 3, ensuite 1 ;
--                   jeux à gagnant (Roland Gamos, Casting, Undercover) : gagnant(s) 10, les autres 2.

create table public.sessions (
  id uuid primary key default gen_random_uuid(),
  code text not null unique,
  hote uuid not null references public.joueurs(id) on delete cascade,
  statut text not null default 'salon' check (statut in ('salon', 'en_cours', 'finie')),
  joueurs jsonb not null default '[]'::jsonb,
  programme jsonb not null default '[]'::jsonb,
  etape int not null default -1,
  points jsonb not null default '{}'::jsonb,
  version int not null default 0,
  cree_le timestamptz not null default now(),
  maj_le timestamptz not null default now()
);
alter table public.sessions enable row level security;
create policy "Les joueurs connectés lisent les sessions" on public.sessions for select to authenticated using (true);
alter table public.sessions replica identity full;
alter publication supabase_realtime add table public.sessions;
create index sessions_programme on public.sessions using gin (programme jsonb_path_ops);

-- Les jeux possibles dans un programme
create or replace function public.session_jeux() returns text[] language sql immutable as $$
  select array['roland-gamos', 'casting-acteurs', 'casting-films', 'undercover', 'blind-test', 'plus-ou-moins', 'gribouille']
$$;

create or replace function public.session_moi() returns jsonb language sql stable security definer set search_path = '' as $$
  select jsonb_build_object('id', id, 'pseudo', pseudo) from public.joueurs where id = (select auth.uid())
$$;
revoke execute on function public.session_moi() from public, anon;

create or replace function public.session_creer() returns jsonb language plpgsql security definer set search_path = '' as $$
declare moi jsonb := public.session_moi(); s public.sessions; essai int;
begin
  if moi is null then raise exception 'Choisis d''abord un pseudo.'; end if;
  for essai in 1..8 loop
    begin
      insert into public.sessions (code, hote, joueurs)
      values ((select string_agg(substr('ABCDEFGHJKLMNPQRSTUVWXYZ', 1 + floor(random() * 24)::int, 1), '') from generate_series(1, 4)),
              (moi->>'id')::uuid, jsonb_build_array(moi))
      returning * into s;
      return to_jsonb(s);
    exception when unique_violation then null;
    end;
  end loop;
  raise exception 'Impossible de créer la session.';
end $$;

create or replace function public.session_rejoindre(p_code text) returns jsonb language plpgsql security definer set search_path = '' as $$
declare moi jsonb := public.session_moi(); s public.sessions;
begin
  if moi is null then raise exception 'Choisis d''abord un pseudo.'; end if;
  select * into s from public.sessions where code = upper(btrim(p_code)) for update;
  if s.id is null then raise exception 'Aucune session avec ce code.'; end if;
  if s.joueurs @> jsonb_build_array(jsonb_build_object('id', moi->>'id')) then return to_jsonb(s); end if;
  if s.statut = 'finie' then raise exception 'Cette session est terminée.'; end if;
  if jsonb_array_length(s.joueurs) >= 16 then raise exception 'La session est pleine.'; end if;
  update public.sessions set joueurs = joueurs || jsonb_build_array(moi), version = version + 1, maj_le = now()
  where id = s.id returning * into s;
  return to_jsonb(s);
end $$;

create or replace function public.session_quitter(p_id uuid) returns void language plpgsql security definer set search_path = '' as $$
declare moi uuid := auth.uid(); s public.sessions; reste jsonb;
begin
  select * into s from public.sessions where id = p_id for update;
  if s.id is null then return; end if;
  select coalesce(jsonb_agg(j), '[]'::jsonb) into reste from jsonb_array_elements(s.joueurs) j where j->>'id' <> moi::text;
  if jsonb_array_length(reste) = 0 then delete from public.sessions where id = p_id; return; end if;
  update public.sessions set joueurs = reste,
    hote = case when hote = moi then (reste->0->>'id')::uuid else hote end,
    version = version + 1, maj_le = now()
  where id = p_id;
end $$;

-- L'hôte change la suite du programme (les jeux déjà joués ou en cours ne bougent pas).
create or replace function public.session_programme(p_id uuid, p_suite text[]) returns jsonb language plpgsql security definer set search_path = '' as $$
declare s public.sessions; garde jsonb; suite jsonb; j text;
begin
  select * into s from public.sessions where id = p_id for update;
  if s.id is null then raise exception 'Session introuvable.'; end if;
  if s.hote <> auth.uid() then raise exception 'Seul l''hôte compose le programme.'; end if;
  if s.statut = 'finie' then raise exception 'La session est terminée.'; end if;
  if coalesce(array_length(p_suite, 1), 0) + s.etape + 1 > 30 then raise exception '30 jeux maximum par session.'; end if;
  foreach j in array coalesce(p_suite, '{}') loop
    if not (j = any (public.session_jeux())) then raise exception 'Jeu inconnu : %', j; end if;
  end loop;
  select coalesce(jsonb_agg(e order by o), '[]'::jsonb) into garde
    from jsonb_array_elements(s.programme) with ordinality as x(e, o) where o <= s.etape + 1;
  select coalesce(jsonb_agg(jsonb_build_object('jeu', u, 'statut', 'a_venir') order by o), '[]'::jsonb) into suite
    from unnest(coalesce(p_suite, '{}')) with ordinality as y(u, o);
  update public.sessions set programme = garde || suite, version = version + 1, maj_le = now()
  where id = p_id returning * into s;
  return to_jsonb(s);
end $$;

-- L'hôte vient de créer la partie du jeu suivant : on la relie à la session.
create or replace function public.session_lancer_etape(p_id uuid, p_partie uuid, p_code text) returns jsonb language plpgsql security definer set search_path = '' as $$
declare s public.sessions; i int; v_jeu text; ok boolean; courant jsonb;
begin
  select * into s from public.sessions where id = p_id for update;
  if s.id is null then raise exception 'Session introuvable.'; end if;
  if s.hote <> auth.uid() then raise exception 'Seul l''hôte lance les jeux.'; end if;
  if s.statut = 'finie' then raise exception 'La session est terminée.'; end if;
  i := s.etape + 1;
  if i >= jsonb_array_length(s.programme) then raise exception 'Plus de jeu dans le programme : ajoutes-en un.'; end if;
  v_jeu := s.programme->i->>'jeu';
  ok := case
    when v_jeu in ('roland-gamos', 'casting-acteurs', 'casting-films') then exists (select 1 from public.rg_parties r where r.id = p_partie and r.hote = auth.uid()
      and r.jeu = case v_jeu when 'roland-gamos' then 'rap' when 'casting-acteurs' then 'cinema' else 'films' end)
    when v_jeu = 'undercover' then exists (select 1 from public.uc_parties where id = p_partie and hote = auth.uid())
    when v_jeu = 'blind-test' then exists (select 1 from public.bt_parties where id = p_partie and hote = auth.uid())
    when v_jeu = 'plus-ou-moins' then exists (select 1 from public.pm_parties where id = p_partie and hote = auth.uid())
    when v_jeu = 'gribouille' then exists (select 1 from public.gb_parties where id = p_partie and hote = auth.uid())
    else false end;
  if not ok then raise exception 'Partie introuvable pour ce jeu.'; end if;
  -- Jeu précédent pas fini (abandonné) : on le marque « passé », sans points.
  courant := case when s.etape >= 0 then s.programme->s.etape end;
  if courant is not null and courant->>'statut' = 'en_cours' then
    s.programme := jsonb_set(s.programme, array[s.etape::text, 'statut'], '"passee"');
  end if;
  s.programme := jsonb_set(s.programme, array[i::text], (s.programme->i) || jsonb_build_object('statut', 'en_cours', 'partie_id', p_partie, 'code', p_code));
  update public.sessions set programme = s.programme, etape = i, statut = 'en_cours', version = version + 1, maj_le = now()
  where id = p_id returning * into s;
  return to_jsonb(s);
end $$;

create or replace function public.session_terminer(p_id uuid) returns jsonb language plpgsql security definer set search_path = '' as $$
declare s public.sessions;
begin
  update public.sessions set statut = 'finie', version = version + 1, maj_le = now()
  where id = p_id and hote = auth.uid() returning * into s;
  if s.id is null then raise exception 'Seul l''hôte termine la session.'; end if;
  return to_jsonb(s);
end $$;

grant execute on function public.session_creer(), public.session_rejoindre(text), public.session_quitter(uuid),
  public.session_programme(uuid, text[]), public.session_lancer_etape(uuid, uuid, text), public.session_terminer(uuid) to authenticated;
revoke execute on function public.session_creer(), public.session_rejoindre(text), public.session_quitter(uuid),
  public.session_programme(uuid, text[]), public.session_lancer_etape(uuid, uuid, text), public.session_terminer(uuid) from anon;

-- Fin d'une partie reliée à une session : classement du jeu et points ajoutés au total.
create or replace function public.session_noter() returns trigger language plpgsql security definer set search_path = '' as $$
declare s public.sessions; i int; res jsonb; pts jsonb; r jsonb; meilleur int;
begin
  if not (new.statut = 'finie' and old.statut is distinct from 'finie') then return new; end if;
  for s in select * from public.sessions where programme @> jsonb_build_array(jsonb_build_object('partie_id', new.id)) for update loop
    select (o - 1)::int into i from jsonb_array_elements(s.programme) with ordinality as x(e, o) where e->>'partie_id' = new.id::text limit 1;
    if s.programme->i->>'statut' = 'finie' then continue; end if;

    if tg_table_name in ('bt_parties', 'pm_parties', 'gb_parties') then
      select max(coalesce((j->>'score')::int, 0)) into meilleur from jsonb_array_elements(new.joueurs) j;
      select coalesce(jsonb_agg(x order by (x->>'rang')::int, x->>'pseudo'), '[]'::jsonb) into res from (
        select jsonb_build_object('id', j->>'id', 'pseudo', j->>'pseudo', 'score', coalesce((j->>'score')::int, 0),
          'rang', rang,
          'points', case when meilleur <= 0 then 1 when rang = 1 then 10 when rang = 2 then 7 when rang = 3 then 5 when rang = 4 then 3 else 1 end) x
        from (select j, 1 + (select count(*) from jsonb_array_elements(new.joueurs) k
                             where coalesce((k->>'score')::int, 0) > coalesce((j->>'score')::int, 0)) as rang
              from jsonb_array_elements(new.joueurs) j) t) u;
    elsif tg_table_name = 'rg_parties' then
      select coalesce(jsonb_agg(x order by (x->>'rang')::int, x->>'pseudo'), '[]'::jsonb) into res from (
        select jsonb_build_object('id', j->>'id', 'pseudo', j->>'pseudo',
          'rang', case when (j->>'id') = new.gagnant::text then 1 else 2 end,
          'points', case when (j->>'id') = new.gagnant::text then 10 else 2 end) x
        from jsonb_array_elements(new.joueurs) j) u;
    else -- uc_parties
      select coalesce(jsonb_agg(x order by (x->>'rang')::int, x->>'pseudo'), '[]'::jsonb) into res from (
        select jsonb_build_object('id', j->>'id', 'pseudo', j->>'pseudo', 'role', j->>'role',
          'rang', case when g then 1 else 2 end, 'points', case when g then 10 else 2 end) x
        from (select j, case new.vainqueur when 'civils' then j->>'role' = 'civil' when 'imposteurs' then j->>'role' <> 'civil'
                                           when 'mrwhite' then j->>'role' = 'mrwhite' else false end as g
              from jsonb_array_elements(new.joueurs) j) t) u;
    end if;

    -- Seuls les membres de la session marquent des points de session.
    pts := s.points;
    for r in select * from jsonb_array_elements(res) loop
      if s.joueurs @> jsonb_build_array(jsonb_build_object('id', r->>'id')) then
        pts := jsonb_set(pts, array[r->>'id'], to_jsonb(coalesce((pts->>(r->>'id'))::int, 0) + (r->>'points')::int));
      end if;
    end loop;
    update public.sessions set
      programme = jsonb_set(programme, array[i::text], (programme->i) || jsonb_build_object('statut', 'finie', 'resultats', res)),
      points = pts, version = version + 1, maj_le = now()
    where id = s.id;
  end loop;
  return new;
end $$;
revoke execute on function public.session_noter() from public, anon, authenticated;
create trigger rg_session after update on public.rg_parties for each row execute function public.session_noter();
create trigger uc_session after update on public.uc_parties for each row execute function public.session_noter();
create trigger bt_session after update on public.bt_parties for each row execute function public.session_noter();
create trigger pm_session after update on public.pm_parties for each row execute function public.session_noter();
create trigger gb_session after update on public.gb_parties for each row execute function public.session_noter();

-- Invitations : on peut aussi inviter à une session.
alter table public.invitations drop constraint if exists invitations_jeu_check;
alter table public.invitations add constraint invitations_jeu_check
  check (jeu in ('roland-gamos', 'casting', 'undercover', 'blind-test', 'plus-ou-moins', 'gribouille', 'session'));
