-- Blind Test : historique des parties lancées (tous salons confondus), pour qu'un morceau ne ressorte pas avant 3 parties.
create table if not exists public.bt_lancements (
  id bigint generated always as identity primary key,
  partie_id uuid,
  pistes text[] not null,
  cree_le timestamptz not null default now()
);
alter table public.bt_lancements enable row level security;   -- lu et écrit seulement par la fonction serveur
revoke all on public.bt_lancements from anon, authenticated;

-- Départ : les 10 dernières parties connues (de la plus ancienne à la plus récente).
insert into public.bt_lancements (partie_id, pistes, cree_le)
select partie_id, pistes, maj_le from (
  select s.partie_id, array(select x->>'id' from jsonb_array_elements(s.pistes) x) pistes, p.maj_le
  from public.bt_secrets s join public.bt_parties p on p.id = s.partie_id
  where jsonb_array_length(coalesce(s.pistes, '[]'::jsonb)) > 0 and p.numero > 0
  order by p.maj_le desc limit 10) t
order by maj_le;
