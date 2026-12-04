-- Plus ou moins : état public de la partie (temps réel) et questions secrètes (lues seulement par la fonction serveur).
create table public.pm_parties (
  id uuid primary key default gen_random_uuid(),
  code text not null unique,
  hote uuid not null references public.joueurs(id) on delete cascade,
  statut text not null default 'salon' check (statut in ('salon', 'question', 'revelation', 'finie')),
  reglages jsonb not null default '{"theme": "melange"}'::jsonb,
  joueurs jsonb not null default '[]'::jsonb,        -- [{id, pseudo, vies, score, mort_a, gagne}]
  numero_q int not null default 0,                    -- numéro de la question en cours
  question jsonb,                                     -- question en cours, sans les chiffres
  debut timestamptz,
  fin_phase timestamptz,
  ont_repondu jsonb not null default '[]'::jsonb,     -- qui a déjà répondu (pas sa réponse)
  revelation jsonb,                                   -- après la question : chiffres, bonne réponse, choix de chacun
  historique jsonb not null default '[]'::jsonb,
  dernier_evenement text,
  numero int not null default 0,
  version int not null default 0,
  cree_le timestamptz not null default now(),
  maj_le timestamptz not null default now()
);
alter table public.pm_parties enable row level security;
create policy "Les joueurs connectés lisent les parties" on public.pm_parties for select to authenticated using (true);
alter table public.pm_parties replica identity full;
alter publication supabase_realtime add table public.pm_parties;

create table public.pm_secrets (
  partie_id uuid primary key references public.pm_parties(id) on delete cascade,
  questions jsonb not null default '[]'::jsonb,       -- toutes les questions de la partie, chiffres compris
  choix jsonb not null default '{}'::jsonb            -- réponses : {"numéro de question:joueur": "a" | "b"}
);
alter table public.pm_secrets enable row level security;   -- aucune règle : personne ne lit, sauf le serveur

-- Une seule réponse par joueur et par question, enregistrée d'un coup (deux clics rapides ne comptent qu'une fois).
create or replace function public.pm_enregistrer_choix(p_partie uuid, p_cle text, p_choix text) returns boolean
language sql security definer set search_path = '' as $$
  update public.pm_secrets set choix = choix || jsonb_build_object(p_cle, p_choix)
  where partie_id = p_partie and not (choix ? p_cle)
  returning true;
$$;
revoke execute on function public.pm_enregistrer_choix(uuid, text, text) from public, anon, authenticated;

-- Classement : compte à partir de 2 joueurs ; le gagnant est le dernier en vie (le serveur le marque « gagne »).
alter table public.resultats drop constraint if exists resultats_jeu_check;
alter table public.resultats add constraint resultats_jeu_check
  check (jeu in ('roland-gamos', 'casting', 'undercover', 'blind-test', 'plus-ou-moins'));

create or replace function public.noter_resultat_plus_ou_moins() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if new.statut = 'finie' and old.statut is distinct from 'finie' and jsonb_array_length(new.joueurs) >= 2 then
    insert into public.resultats (jeu, partie_id, joueur_id, gagne)
    select 'plus-ou-moins', new.id, (j->>'id')::uuid, coalesce((j->>'gagne')::boolean, false)
    from jsonb_array_elements(new.joueurs) j where exists (select 1 from public.joueurs p where p.id = (j->>'id')::uuid);
  end if;
  return new;
end $$;
create trigger pm_parties_resultat after update on public.pm_parties for each row execute function public.noter_resultat_plus_ou_moins();
revoke execute on function public.noter_resultat_plus_ou_moins() from public, anon, authenticated;

-- Changement de pseudo : aussi propagé aux parties de Plus ou moins en cours.
create or replace function public.changer_pseudo(p text)
returns text language plpgsql security definer set search_path = ''
as $$
declare
  moi uuid := auth.uid();
  ancien text;
  dernier timestamptz;
begin
  if moi is null then raise exception 'non_connecte'; end if;
  p := btrim(p);
  if p !~ '^[A-Za-z0-9À-ÿ_\-\.]{2,20}$' then raise exception 'format'; end if;
  select pseudo, pseudo_change_le into ancien, dernier from public.joueurs where id = moi for update;
  if ancien is null then raise exception 'pas_de_profil'; end if;
  if p = ancien then return p; end if;
  if lower(p) <> lower(ancien) and dernier is not null and dernier > now() - interval '24 hours' then
    raise exception 'trop_tot';
  end if;
  if exists (select 1 from public.joueurs where lower(pseudo) = lower(p) and id <> moi) then
    raise exception 'pris';
  end if;
  update public.joueurs set pseudo = p,
    pseudo_change_le = case when lower(p) = lower(ancien) then pseudo_change_le else now() end
  where id = moi;

  update public.rg_parties set joueurs = (
    select jsonb_agg(case when j->>'id' = moi::text then jsonb_set(j, '{pseudo}', to_jsonb(p)) else j end order by o)
    from jsonb_array_elements(joueurs) with ordinality as e(j, o))
  where statut <> 'finie' and joueurs @> jsonb_build_array(jsonb_build_object('id', moi::text));
  update public.uc_parties set joueurs = (
    select jsonb_agg(case when j->>'id' = moi::text then jsonb_set(j, '{pseudo}', to_jsonb(p)) else j end order by o)
    from jsonb_array_elements(joueurs) with ordinality as e(j, o))
  where statut <> 'finie' and joueurs @> jsonb_build_array(jsonb_build_object('id', moi::text));
  update public.bt_parties set joueurs = (
    select jsonb_agg(case when j->>'id' = moi::text then jsonb_set(j, '{pseudo}', to_jsonb(p)) else j end order by o)
    from jsonb_array_elements(joueurs) with ordinality as e(j, o))
  where statut <> 'finie' and joueurs @> jsonb_build_array(jsonb_build_object('id', moi::text));
  update public.pm_parties set joueurs = (
    select jsonb_agg(case when j->>'id' = moi::text then jsonb_set(j, '{pseudo}', to_jsonb(p)) else j end order by o)
    from jsonb_array_elements(joueurs) with ordinality as e(j, o))
  where statut <> 'finie' and joueurs @> jsonb_build_array(jsonb_build_object('id', moi::text));
  return p;
end $$;

-- Invitations d'amis : le Blind Test et Plus ou moins manquaient dans la liste des jeux autorisés.
alter table public.invitations drop constraint if exists invitations_jeu_check;
alter table public.invitations add constraint invitations_jeu_check
  check (jeu in ('roland-gamos', 'casting', 'undercover', 'blind-test', 'plus-ou-moins'));
