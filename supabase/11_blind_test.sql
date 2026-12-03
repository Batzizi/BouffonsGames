-- Blind Test : état public de la partie (temps réel) et pistes secrètes (lues seulement par la fonction serveur).
create table public.bt_parties (
  id uuid primary key default gen_random_uuid(),
  code text not null unique,
  hote uuid not null references public.joueurs(id) on delete cascade,
  statut text not null default 'salon' check (statut in ('salon', 'manche', 'revelation', 'finie')),
  reglages jsonb not null default '{"theme": "rap-fr", "manches": 10}'::jsonb,
  joueurs jsonb not null default '[]'::jsonb,        -- [{id, pseudo, score}]
  manche int not null default 0,
  nb_manches int not null default 0,
  debut timestamptz,                                  -- début de l'extrait de la manche en cours
  fin_phase timestamptz,                              -- fin de l'écoute ou de la révélation
  extrait text,                                       -- adresse de l'extrait audio de la manche en cours
  trouve jsonb not null default '{}'::jsonb,          -- manche en cours : {joueur: {a: ms, t: ms, pts}}
  historique jsonb not null default '[]'::jsonb,      -- manches passées : réponse + qui a trouvé quoi
  dernier_evenement text,
  numero int not null default 0,
  version int not null default 0,
  cree_le timestamptz not null default now(),
  maj_le timestamptz not null default now()
);
alter table public.bt_parties enable row level security;
create policy "Les joueurs connectés lisent les parties" on public.bt_parties for select to authenticated using (true);
alter table public.bt_parties replica identity full;
alter publication supabase_realtime add table public.bt_parties;

create table public.bt_secrets (
  partie_id uuid primary key references public.bt_parties(id) on delete cascade,
  pistes jsonb not null default '[]'::jsonb           -- réponses de chaque manche (titre, artistes…)
);
alter table public.bt_secrets enable row level security;   -- aucune règle : personne ne lit, sauf le serveur

-- Classement : le Blind Test compte à partir de 2 joueurs (le meilleur score gagne, égalités comprises).
alter table public.resultats drop constraint if exists resultats_jeu_check;
alter table public.resultats add constraint resultats_jeu_check check (jeu in ('roland-gamos', 'casting', 'undercover', 'blind-test'));

create or replace function public.noter_resultat_blind_test() returns trigger language plpgsql security definer set search_path = '' as $$
declare meilleur int;
begin
  if new.statut = 'finie' and old.statut is distinct from 'finie' and jsonb_array_length(new.joueurs) >= 2 then
    select max((j->>'score')::int) into meilleur from jsonb_array_elements(new.joueurs) j;
    insert into public.resultats (jeu, partie_id, joueur_id, gagne)
    select 'blind-test', new.id, (j->>'id')::uuid, meilleur > 0 and (j->>'score')::int = meilleur
    from jsonb_array_elements(new.joueurs) j where exists (select 1 from public.joueurs p where p.id = (j->>'id')::uuid);
  end if;
  return new;
end $$;
create trigger bt_parties_resultat after update on public.bt_parties for each row execute function public.noter_resultat_blind_test();

-- Changement de pseudo : aussi propagé aux parties de Blind Test en cours.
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

  -- Parties pas encore finies : le nouveau pseudo apparaît tout de suite (même version, le serveur du jeu garde la main).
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
  return p;
end $$;
revoke execute on function public.noter_resultat_blind_test() from public, anon, authenticated;
