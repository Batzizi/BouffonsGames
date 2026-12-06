-- Gribouille (dessine et fais deviner, façon skribbl.io).
-- gb_parties : état public de la partie (temps réel). Le mot n'y est jamais, seulement l'indice (« _ _ a _ _ »).
-- gb_secrets : le mot et les mots proposés, lus seulement par la fonction serveur « gribouille ».
-- gb_dessins : le dessin de chaque tour (pour retrouver le dessin après un rechargement). En direct, les traits passent
--              par un canal « broadcast » du temps réel, sans toucher à la base.
-- gb_messages : le tchat et les « X a trouvé ! », écrits seulement par la fonction serveur.

create table public.gb_parties (
  id uuid primary key default gen_random_uuid(),
  code text not null unique,
  hote uuid not null references public.joueurs(id) on delete cascade,
  statut text not null default 'salon' check (statut in ('salon', 'choix', 'dessin', 'revelation', 'finie')),
  reglages jsonb not null default '{"manches": 3, "secondes": 80}'::jsonb,
  joueurs jsonb not null default '[]'::jsonb,      -- [{id, pseudo, score, gagne}]
  manche int not null default 0,
  tour int not null default 0,                     -- numéro du tour depuis le début de la partie
  rang_dessin int not null default 0,              -- position du dessinateur dans « joueurs »
  dessinateur uuid,
  indice text,                                     -- le mot masqué, avec les lettres déjà dévoilées
  debut timestamptz,
  fin_phase timestamptz,
  prochain_indice timestamptz,
  trouves jsonb not null default '[]'::jsonb,      -- [{id, points}] dans l'ordre où ils ont trouvé
  revelation jsonb,                                -- fin du tour : {mot, gains: {id: points}}
  dernier_evenement text,
  numero int not null default 0,
  version int not null default 0,
  cree_le timestamptz not null default now(),
  maj_le timestamptz not null default now()
);
alter table public.gb_parties enable row level security;
create policy "Les joueurs connectés lisent les parties" on public.gb_parties for select to authenticated using (true);
alter table public.gb_parties replica identity full;
alter publication supabase_realtime add table public.gb_parties;

create table public.gb_secrets (
  partie_id uuid primary key references public.gb_parties(id) on delete cascade,
  mot text,
  propositions jsonb not null default '[]'::jsonb,
  deja_vus jsonb not null default '[]'::jsonb      -- mots déjà sortis dans la partie
);
alter table public.gb_secrets enable row level security;   -- aucune règle : seul le serveur lit

create table public.gb_dessins (
  partie_id uuid not null references public.gb_parties(id) on delete cascade,
  tour int not null,
  traits jsonb not null default '[]'::jsonb,
  primary key (partie_id, tour)
);
alter table public.gb_dessins enable row level security;
create policy "Les joueurs connectés voient les dessins" on public.gb_dessins for select to authenticated using (true);

create table public.gb_messages (
  id bigint generated always as identity primary key,
  partie_id uuid not null references public.gb_parties(id) on delete cascade,
  tour int not null default 0,
  joueur uuid,
  pseudo text,
  texte text not null,
  genre text not null default 'message' check (genre in ('message', 'trouve', 'equipe', 'systeme')),
  cree_le timestamptz not null default now()
);
create index gb_messages_partie on public.gb_messages (partie_id, id);
alter table public.gb_messages enable row level security;
create policy "Les joueurs connectés lisent le tchat" on public.gb_messages for select to authenticated using (true);
alter publication supabase_realtime add table public.gb_messages;

-- Le dessinateur enregistre ses traits (par petits paquets). Seulement pendant son tour, et pas plus de 6000 éléments.
create or replace function public.gb_ajouter_traits(p_partie uuid, p_tour int, p_traits jsonb) returns boolean
language plpgsql security definer set search_path = '' as $$
begin
  if jsonb_typeof(p_traits) <> 'array' or jsonb_array_length(p_traits) > 400 then return false; end if;
  if not exists (select 1 from public.gb_parties where id = p_partie and tour = p_tour
                 and dessinateur = (select auth.uid()) and statut = 'dessin') then return false; end if;
  insert into public.gb_dessins (partie_id, tour, traits) values (p_partie, p_tour, p_traits)
  on conflict (partie_id, tour) do update set traits = public.gb_dessins.traits || excluded.traits
  where jsonb_array_length(public.gb_dessins.traits) < 6000;
  return true;
end $$;
revoke execute on function public.gb_ajouter_traits(uuid, int, jsonb) from public, anon;
grant execute on function public.gb_ajouter_traits(uuid, int, jsonb) to authenticated;

-- Classement et invitations : nouveau jeu « gribouille ».
alter table public.resultats drop constraint if exists resultats_jeu_check;
alter table public.resultats add constraint resultats_jeu_check
  check (jeu in ('roland-gamos', 'casting', 'undercover', 'blind-test', 'plus-ou-moins', 'gribouille'));
alter table public.invitations drop constraint if exists invitations_jeu_check;
alter table public.invitations add constraint invitations_jeu_check
  check (jeu in ('roland-gamos', 'casting', 'undercover', 'blind-test', 'plus-ou-moins', 'gribouille'));

create or replace function public.noter_resultat_gribouille() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if new.statut = 'finie' and old.statut is distinct from 'finie' and jsonb_array_length(new.joueurs) >= 2 then
    insert into public.resultats (jeu, partie_id, joueur_id, gagne)
    select 'gribouille', new.id, (j->>'id')::uuid, coalesce((j->>'gagne')::boolean, false)
    from jsonb_array_elements(new.joueurs) j where exists (select 1 from public.joueurs p where p.id = (j->>'id')::uuid);
  end if;
  return new;
end $$;
create trigger gb_parties_resultat after update on public.gb_parties for each row execute function public.noter_resultat_gribouille();
revoke execute on function public.noter_resultat_gribouille() from public, anon, authenticated;

-- Changement de pseudo : propagé à toutes les parties en cours, de tous les jeux (liste unique ci-dessous).
create or replace function public.changer_pseudo(p text)
returns text language plpgsql security definer set search_path = ''
as $$
declare
  moi uuid := auth.uid();
  ancien text;
  dernier timestamptz;
  t text;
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

  foreach t in array array['rg_parties', 'uc_parties', 'bt_parties', 'pm_parties', 'gb_parties'] loop
    execute format(
      'update public.%I set joueurs = (
         select jsonb_agg(case when j->>''id'' = $1 then jsonb_set(j, ''{pseudo}'', to_jsonb($2)) else j end order by o)
         from jsonb_array_elements(joueurs) with ordinality as e(j, o))
       where statut <> ''finie'' and joueurs @> jsonb_build_array(jsonb_build_object(''id'', $1))', t)
    using moi::text, p;
  end loop;
  return p;
end $$;
