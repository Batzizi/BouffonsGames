-- Classement : résultat de chaque joueur à chaque fin de partie, noté automatiquement par des déclencheurs.
create table public.resultats (
  id bigint generated always as identity primary key,
  jeu text not null check (jeu in ('roland-gamos', 'casting', 'undercover')),
  partie_id uuid not null,
  joueur_id uuid not null references public.joueurs(id) on delete cascade,
  gagne boolean not null,
  fini_le timestamptz not null default now()
);
create index resultats_jeu_joueur on public.resultats (jeu, joueur_id);
alter table public.resultats enable row level security;
create policy "Tout le monde voit le classement" on public.resultats for select to anon, authenticated using (true);

create or replace function public.noter_resultat_chaine() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if new.statut = 'finie' and old.statut is distinct from 'finie' then
    insert into public.resultats (jeu, partie_id, joueur_id, gagne)
    select case when new.jeu = 'rap' then 'roland-gamos' else 'casting' end, new.id, (j->>'id')::uuid, (j->>'id')::uuid = new.gagnant
    from jsonb_array_elements(new.joueurs) j where exists (select 1 from public.joueurs p where p.id = (j->>'id')::uuid);
  end if;
  return new;
end $$;
create trigger rg_parties_resultat after update on public.rg_parties for each row execute function public.noter_resultat_chaine();

create or replace function public.noter_resultat_undercover() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if new.statut = 'finie' and old.statut is distinct from 'finie' then
    insert into public.resultats (jeu, partie_id, joueur_id, gagne)
    select 'undercover', new.id, (j->>'id')::uuid,
           case new.vainqueur when 'civils' then j->>'role' = 'civil' when 'imposteurs' then j->>'role' <> 'civil'
                              when 'mrwhite' then j->>'role' = 'mrwhite' else false end
    from jsonb_array_elements(new.joueurs) j where exists (select 1 from public.joueurs p where p.id = (j->>'id')::uuid);
  end if;
  return new;
end $$;
create trigger uc_parties_resultat after update on public.uc_parties for each row execute function public.noter_resultat_undercover();

create or replace function public.classement(p_jeu text, p_limite int default 5)
returns table (rang bigint, joueur_id uuid, pseudo text, victoires bigint, parties bigint)
language sql stable set search_path = '' as $$
  select rank() over (order by count(*) filter (where r.gagne) desc), r.joueur_id, j.pseudo, count(*) filter (where r.gagne), count(*)
  from public.resultats r join public.joueurs j on j.id = r.joueur_id
  where r.jeu = p_jeu group by r.joueur_id, j.pseudo having count(*) filter (where r.gagne) > 0
  order by 4 desc, 5 asc, j.pseudo limit p_limite
$$;
grant execute on function public.classement(text, int) to anon, authenticated;

create or replace function public.mon_rang(p_jeu text)
returns table (rang bigint, victoires bigint, parties bigint)
language sql stable set search_path = '' as $$
  with t as (select r.joueur_id, count(*) filter (where r.gagne) v, count(*) n, rank() over (order by count(*) filter (where r.gagne) desc) rg
             from public.resultats r where r.jeu = p_jeu group by r.joueur_id)
  select rg, v, n from t where joueur_id = (select auth.uid())
$$;
grant execute on function public.mon_rang(text) to authenticated;
-- (les parties déjà terminées au moment de la création ont été reprises une fois)
