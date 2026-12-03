-- Mode « Films » de Casting : chaîne de films reliés par un acteur commun.
alter table public.rg_parties drop constraint if exists rg_parties_jeu_check;
alter table public.rg_parties add constraint rg_parties_jeu_check check (jeu in ('rap', 'cinema', 'films'));
