-- Mèmes : au début de chaque manche, chacun choisit son mème parmi 3 propositions (action « choisir »).
-- Appliqué le 7 décembre 2026 : colonnes propositions et choix, me_nouvelle_manche réécrite, action « choisir » ajoutée
-- dans public.memes (avec modele = null pour revenir au choix). Le temps de création compte 10 s de plus pour choisir.
alter table public.me_parties add column if not exists propositions jsonb not null default '{}'::jsonb;
alter table public.me_parties add column if not exists choix jsonb not null default '[]'::jsonb;
