-- Plusieurs jeux "en chaîne" (rap, cinéma…) partagent la table des parties et un cache de liens.
alter table public.rg_parties add column jeu text not null default 'rap' check (jeu in ('rap', 'cinema'));

create table public.chaine_liens (
  jeu text not null,          -- 'rap' (ids Deezer) | 'cinema' (ids Wikidata)
  a text not null,            -- id le plus petit (ordre texte)
  b text not null,
  nom_a text not null,
  nom_b text not null,
  source text not null,       -- 'deezer' | 'wikidata' | 'vote'
  exemple text,               -- morceau ou film trouvé
  cree_le timestamptz not null default now(),
  primary key (jeu, a, b),
  check (a < b)
);
alter table public.chaine_liens enable row level security;
-- (les feats déjà mémorisés de rg_feats ont été copiés ici, puis rg_feats supprimée)
