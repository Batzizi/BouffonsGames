-- Roland Gamos : parties (lues en temps réel par les joueurs) et cache des feats.
-- Toute écriture passe par la fonction serveur "roland-gamos" (clé service_role).

create table public.rg_parties (
  id uuid primary key default gen_random_uuid(),
  code text not null unique,
  hote uuid not null references public.joueurs(id) on delete cascade,
  statut text not null default 'salon' check (statut in ('salon', 'en_cours', 'finie')),
  joueurs jsonb not null default '[]'::jsonb,      -- [{id, pseudo, elimine}]
  tour int not null default 0,                     -- index du joueur qui doit jouer
  chaine jsonb not null default '[]'::jsonb,       -- [{artiste:{id,nom,image}, par, pseudo, source}]
  vote jsonb,                                      -- vote en cours : {artiste, par, pseudo, votes:{uid:bool}}
  fin_tour timestamptz,                            -- fin du tour (ou du vote)
  gagnant uuid,
  dernier_evenement text,
  version int not null default 0,
  cree_le timestamptz not null default now(),
  maj_le timestamptz not null default now()
);

alter table public.rg_parties enable row level security;
create policy "Les joueurs connectés lisent les parties"
  on public.rg_parties for select to authenticated using (true);
-- Pas d'insert/update/delete côté site : seule la fonction serveur écrit.

alter table public.rg_parties replica identity full;
alter publication supabase_realtime add table public.rg_parties;

create table public.rg_feats (
  a bigint not null,               -- id Deezer le plus petit
  b bigint not null,               -- id Deezer le plus grand
  nom_a text not null,
  nom_b text not null,
  source text not null,            -- 'deezer' | 'vote'
  exemple text,                    -- titre du morceau trouvé
  cree_le timestamptz not null default now(),
  primary key (a, b),
  check (a < b)
);
alter table public.rg_feats enable row level security;
-- Aucune politique : lecture/écriture réservées au serveur.
