-- Comptes "par ordinateur" (déjà appliqué sur le projet Supabase Bouffons Games)
create table public.joueurs (
  id uuid primary key references auth.users(id) on delete cascade,
  pseudo text not null check (pseudo ~ '^[A-Za-z0-9À-ÿ_\-\.]{2,20}$'),
  cree_le timestamptz not null default now()
);
create unique index joueurs_pseudo_unique on public.joueurs (lower(pseudo));
alter table public.joueurs enable row level security;
create policy "Tout joueur connecté voit les pseudos" on public.joueurs for select to authenticated using (true);
create policy "Chacun crée son propre profil" on public.joueurs for insert to authenticated with check (id = (select auth.uid()));
create or replace function public.pseudo_disponible(p text)
returns boolean language sql stable security definer set search_path = ''
as $$ select not exists (select 1 from public.joueurs where lower(pseudo) = lower(p)) $$;
grant execute on function public.pseudo_disponible(text) to anon, authenticated;
