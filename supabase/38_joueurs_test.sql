-- Joueurs test (bouton « + Joueur test » des salons, js/testeurs.js) : pseudos T1_… à T8_…
alter table public.joueurs add column if not exists testeur boolean generated always as (pseudo ~ '^T[1-8]_') stored;

-- Une partie jouée avec au moins un joueur test ne compte pas : ni classement, ni stats de profil.
create or replace function public.resultats_sans_testeurs() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  delete from public.resultats r
  where r.partie_id in (select n.partie_id from nouveaux n join public.joueurs j on j.id = n.joueur_id where j.testeur);
  return null;
end $$;
revoke execute on function public.resultats_sans_testeurs() from public, anon, authenticated;
drop trigger if exists resultats_sans_testeurs on public.resultats;
create trigger resultats_sans_testeurs after insert on public.resultats
  referencing new table as nouveaux for each statement execute function public.resultats_sans_testeurs();
