-- Undercover : état public (temps réel), mots secrets (chacun ne lit que le sien), secrets serveur.
create table public.uc_parties (
  id uuid primary key default gen_random_uuid(),
  code text not null unique,
  hote uuid not null references public.joueurs(id) on delete cascade,
  statut text not null default 'salon' check (statut in ('salon', 'indices', 'vote', 'devine', 'finie')),
  reglages jsonb not null default '{"undercovers": 1, "mrWhite": false}'::jsonb,
  joueurs jsonb not null default '[]'::jsonb,
  manche int not null default 0,
  tour int not null default 0,
  indices jsonb not null default '[]'::jsonb,
  ont_vote jsonb not null default '[]'::jsonb,
  dernier_vote jsonb,
  fin_phase timestamptz,
  vainqueur text,
  revelation jsonb,
  dernier_evenement text,
  numero int not null default 0,
  version int not null default 0,
  cree_le timestamptz not null default now(),
  maj_le timestamptz not null default now()
);
alter table public.uc_parties enable row level security;
create policy "Les joueurs connectés lisent les parties" on public.uc_parties for select to authenticated using (true);
alter table public.uc_parties replica identity full;
alter publication supabase_realtime add table public.uc_parties;

create table public.uc_mots (
  partie_id uuid not null references public.uc_parties(id) on delete cascade,
  joueur_id uuid not null,
  manche_distrib int not null default 0,
  mot text,
  mr_white boolean not null default false,
  primary key (partie_id, joueur_id)
);
alter table public.uc_mots enable row level security;
create policy "Chacun lit seulement son mot" on public.uc_mots for select to authenticated using (joueur_id = (select auth.uid()));

create table public.uc_secrets (
  partie_id uuid primary key references public.uc_parties(id) on delete cascade,
  mot_civil text,
  mot_undercover text,
  roles jsonb not null default '{}'::jsonb,
  votes jsonb not null default '{}'::jsonb,      -- {"manche:votant": cible}
  paires_jouees jsonb not null default '[]'::jsonb
);
alter table public.uc_secrets enable row level security;

create or replace function public.uc_voter_manche(p_partie uuid, p_cle text, p_cible uuid)
returns jsonb language sql set search_path = ''
as $$
  update public.uc_secrets set votes = votes || jsonb_build_object(p_cle, p_cible::text)
   where partie_id = p_partie and not (votes ? p_cle)
  returning votes
$$;
revoke execute on function public.uc_voter_manche(uuid, text, uuid) from public, anon, authenticated;
