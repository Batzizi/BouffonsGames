-- Undercover : jusqu'à 3 tours d'indices avant le vote.
-- Après chaque tour, les joueurs choisissent entre voter tout de suite ou refaire un tour d'indices.
alter table uc_parties add column if not exists sous_tour int not null default 1;
alter table uc_parties add column if not exists choix jsonb not null default '{}'::jsonb;

alter table uc_parties drop constraint if exists uc_parties_statut_check;
alter table uc_parties add constraint uc_parties_statut_check
  check (statut in ('salon', 'indices', 'choix', 'vote', 'devine', 'finie'));
