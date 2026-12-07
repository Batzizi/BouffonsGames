-- Gribouille : les dessins ne servent qu'à retrouver le tour en cours après un rechargement.
-- Ils sont effacés dès que la partie est finie, et ceux des parties abandonnées depuis plus d'un jour aussi.
create or replace function public.gb_effacer_dessins() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if new.statut = 'finie' and old.statut is distinct from 'finie' then
    delete from public.gb_dessins where partie_id = new.id;
    delete from public.gb_dessins d using public.gb_parties p
      where d.partie_id = p.id and p.maj_le < now() - interval '1 day';
  end if;
  return new;
end $$;
revoke execute on function public.gb_effacer_dessins() from public, anon, authenticated;
create trigger gb_parties_effacer_dessins after update on public.gb_parties
  for each row execute function public.gb_effacer_dessins();

-- Ménage des dessins déjà enregistrés : parties finies ou abandonnées.
delete from public.gb_dessins d using public.gb_parties p
  where d.partie_id = p.id and (p.statut = 'finie' or p.maj_le < now() - interval '1 day');
