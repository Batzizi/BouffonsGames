-- Undercover : annonces en grand des décisions, et exclusion des joueurs inactifs par vote.
alter table uc_parties add column if not exists annonce jsonb;
alter table uc_parties add column if not exists inactifs jsonb not null default '{}'::jsonb;
alter table uc_parties add column if not exists exclusion jsonb;

alter table uc_parties drop constraint if exists uc_parties_statut_check;
alter table uc_parties add constraint uc_parties_statut_check
  check (statut in ('salon', 'indices', 'choix', 'vote', 'devine', 'exclusion', 'finie'));
