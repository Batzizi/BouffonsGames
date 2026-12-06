-- Groupes (comme un groupe Fortnite) : on invite ses amis une fois, et quand le chef lance un jeu,
-- tout le groupe le suit dans la partie. Un joueur est dans un seul groupe à la fois.
--
-- groupes            : le groupe, son chef, et le dernier jeu lancé ({jeu, code, par, le}).
-- groupe_membres     : qui est dedans (un joueur = au plus un groupe).
-- groupe_invitations : invitations en attente.
-- Tout s'écrit par les fonctions groupe_* ci-dessous.

create table public.groupes (
  id uuid primary key default gen_random_uuid(),
  chef uuid not null references public.joueurs(id) on delete cascade,
  lancement jsonb,
  version int not null default 0,
  cree_le timestamptz not null default now(),
  maj_le timestamptz not null default now()
);
create table public.groupe_membres (
  joueur uuid primary key references public.joueurs(id) on delete cascade,
  groupe_id uuid not null references public.groupes(id) on delete cascade,
  arrive_le timestamptz not null default now()
);
create index groupe_membres_groupe on public.groupe_membres (groupe_id);
create table public.groupe_invitations (
  id uuid primary key default gen_random_uuid(),
  groupe_id uuid not null references public.groupes(id) on delete cascade,
  de uuid not null references public.joueurs(id) on delete cascade,
  a uuid not null references public.joueurs(id) on delete cascade,
  cree_le timestamptz not null default now(),
  unique (groupe_id, a)
);
create index groupe_invitations_a on public.groupe_invitations (a);

alter table public.groupes enable row level security;
alter table public.groupe_membres enable row level security;
alter table public.groupe_invitations enable row level security;
create policy "Les joueurs connectés voient les groupes" on public.groupes for select to authenticated using (true);
create policy "Les joueurs connectés voient les membres" on public.groupe_membres for select to authenticated using (true);
create policy "Je vois mes invitations de groupe" on public.groupe_invitations for select to authenticated using ((select auth.uid()) in (de, a));

alter table public.groupes replica identity full;
alter table public.groupe_membres replica identity full;
alter table public.groupe_invitations replica identity full;
alter publication supabase_realtime add table public.groupes, public.groupe_membres, public.groupe_invitations;

-- Mon groupe (avec les membres) et les invitations que j'ai reçues.
create or replace function public.groupe_etat() returns jsonb
language plpgsql security definer set search_path = '' as $$
declare moi uuid := auth.uid(); g public.groupes; res jsonb;
begin
  if moi is null then return null; end if;
  select x.* into g from public.groupes x join public.groupe_membres m on m.groupe_id = x.id where m.joueur = moi;
  res := jsonb_build_object('groupe', case when g.id is null then null else jsonb_build_object(
    'id', g.id, 'chef', g.chef, 'lancement', g.lancement, 'version', g.version,
    'membres', (select coalesce(jsonb_agg(jsonb_build_object('id', j.id, 'pseudo', j.pseudo, 'vu_le', j.vu_le) order by m.arrive_le), '[]'::jsonb)
                from public.groupe_membres m join public.joueurs j on j.id = m.joueur where m.groupe_id = g.id),
    'invites', (select coalesce(jsonb_agg(jsonb_build_object('id', j.id, 'pseudo', j.pseudo)), '[]'::jsonb)
                from public.groupe_invitations i join public.joueurs j on j.id = i.a where i.groupe_id = g.id)) end);
  res := res || jsonb_build_object('invitations', (
    select coalesce(jsonb_agg(jsonb_build_object('id', i.id, 'groupe_id', i.groupe_id, 'de', i.de, 'pseudo', j.pseudo,
      'nb', (select count(*) from public.groupe_membres m where m.groupe_id = i.groupe_id)) order by i.cree_le desc), '[]'::jsonb)
    from public.groupe_invitations i join public.joueurs j on j.id = i.de
    where i.a = moi and (g.id is null or i.groupe_id <> g.id)));
  return res;
end $$;

-- Quitter son groupe (interne) : le chef passe au plus ancien membre ; un groupe vide disparaît.
create or replace function public.groupe_sortir(p_joueur uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare v_groupe uuid; v_chef uuid; suivant uuid;
begin
  delete from public.groupe_membres where joueur = p_joueur returning groupe_id into v_groupe;
  if v_groupe is null then return; end if;
  select chef into v_chef from public.groupes where id = v_groupe;
  select joueur into suivant from public.groupe_membres where groupe_id = v_groupe order by arrive_le limit 1;
  if suivant is null then
    delete from public.groupes where id = v_groupe;
  else
    update public.groupes set chef = case when v_chef = p_joueur then suivant else chef end,
      version = version + 1, maj_le = now() where id = v_groupe;
  end if;
end $$;
revoke execute on function public.groupe_sortir(uuid) from public, anon, authenticated;

-- Créer mon groupe (si je n'en ai pas déjà un).
create or replace function public.groupe_creer() returns jsonb
language plpgsql security definer set search_path = '' as $$
declare moi uuid := auth.uid(); v_id uuid;
begin
  if moi is null or not exists (select 1 from public.joueurs where id = moi) then raise exception 'Choisis d''abord ton pseudo.'; end if;
  if not exists (select 1 from public.groupe_membres where joueur = moi) then
    insert into public.groupes (chef) values (moi) returning id into v_id;
    insert into public.groupe_membres (joueur, groupe_id) values (moi, v_id);
  end if;
  return public.groupe_etat();
end $$;

-- Inviter un ami dans mon groupe (le groupe est créé s'il n'existe pas encore).
create or replace function public.groupe_inviter(p_ami uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare moi uuid := auth.uid(); v_groupe uuid;
begin
  if moi is null or not exists (select 1 from public.joueurs where id = moi) then raise exception 'Choisis d''abord ton pseudo.'; end if;
  if not public.sont_amis(moi, p_ami) then raise exception 'Tu ne peux inviter que tes amis.'; end if;
  perform public.groupe_creer();
  select groupe_id into v_groupe from public.groupe_membres where joueur = moi;
  if exists (select 1 from public.groupe_membres where joueur = p_ami and groupe_id = v_groupe) then raise exception 'Il est déjà dans ton groupe.'; end if;
  if (select count(*) from public.groupe_membres where groupe_id = v_groupe) >= 12 then raise exception 'Le groupe est plein (12 joueurs).'; end if;
  insert into public.groupe_invitations (groupe_id, de, a) values (v_groupe, moi, p_ami)
    on conflict (groupe_id, a) do update set de = excluded.de, cree_le = now();
  update public.groupes set version = version + 1, maj_le = now() where id = v_groupe;
  return public.groupe_etat();
end $$;

-- Accepter ou refuser une invitation. Accepter fait quitter l'ancien groupe.
create or replace function public.groupe_repondre(p_invitation uuid, p_oui boolean) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare moi uuid := auth.uid(); inv public.groupe_invitations;
begin
  delete from public.groupe_invitations where id = p_invitation and a = moi returning * into inv;
  if inv.id is null then raise exception 'Cette invitation n''existe plus.'; end if;
  if p_oui then
    if not exists (select 1 from public.groupes where id = inv.groupe_id) then raise exception 'Ce groupe n''existe plus.'; end if;
    if (select count(*) from public.groupe_membres where groupe_id = inv.groupe_id) >= 12 then raise exception 'Le groupe est plein.'; end if;
    perform public.groupe_sortir(moi);
    insert into public.groupe_membres (joueur, groupe_id) values (moi, inv.groupe_id);
  end if;
  update public.groupes set version = version + 1, maj_le = now() where id = inv.groupe_id;
  return public.groupe_etat();
end $$;

-- Quitter mon groupe.
create or replace function public.groupe_quitter() returns jsonb
language plpgsql security definer set search_path = '' as $$
begin
  perform public.groupe_sortir(auth.uid());
  return public.groupe_etat();
end $$;

-- Le chef retire un membre, ou annule une invitation pas encore acceptée.
create or replace function public.groupe_exclure(p_joueur uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare moi uuid := auth.uid(); v_groupe uuid;
begin
  select id into v_groupe from public.groupes where chef = moi and id = (select groupe_id from public.groupe_membres where joueur = moi);
  if v_groupe is null then raise exception 'Seul le chef du groupe peut faire ça.'; end if;
  if p_joueur = moi then raise exception 'Utilise « Quitter » pour sortir du groupe.'; end if;
  delete from public.groupe_invitations where groupe_id = v_groupe and a = p_joueur;
  if exists (select 1 from public.groupe_membres where joueur = p_joueur and groupe_id = v_groupe) then
    perform public.groupe_sortir(p_joueur);
  end if;
  update public.groupes set version = version + 1, maj_le = now() where id = v_groupe;
  return public.groupe_etat();
end $$;

-- Le chef donne la couronne à un autre membre.
create or replace function public.groupe_nommer_chef(p_joueur uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare moi uuid := auth.uid(); v_groupe uuid;
begin
  select id into v_groupe from public.groupes where chef = moi and id = (select groupe_id from public.groupe_membres where joueur = moi);
  if v_groupe is null then raise exception 'Seul le chef du groupe peut faire ça.'; end if;
  if not exists (select 1 from public.groupe_membres where joueur = p_joueur and groupe_id = v_groupe) then raise exception 'Ce joueur n''est pas dans le groupe.'; end if;
  update public.groupes set chef = p_joueur, version = version + 1, maj_le = now() where id = v_groupe;
  return public.groupe_etat();
end $$;

-- Le chef vient d'ouvrir une partie : tout le groupe va la rejoindre.
create or replace function public.groupe_lancer(p_jeu text, p_code text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare moi uuid := auth.uid(); g public.groupes;
begin
  select x.* into g from public.groupes x join public.groupe_membres m on m.groupe_id = x.id where m.joueur = moi and x.chef = moi;
  if g.id is null then raise exception 'Seul le chef du groupe lance les jeux.'; end if;
  if p_jeu !~ '^[a-z-]{2,20}$' or p_code !~ '^[A-Z0-9]{3,8}$' then raise exception 'Jeu ou code invalide.'; end if;
  if g.lancement->>'code' is distinct from p_code or g.lancement->>'jeu' is distinct from p_jeu then
    update public.groupes set lancement = jsonb_build_object('jeu', p_jeu, 'code', p_code, 'par', moi, 'le', now()),
      version = version + 1, maj_le = now() where id = g.id;
  end if;
  return public.groupe_etat();
end $$;

revoke execute on function public.groupe_etat(), public.groupe_creer(), public.groupe_inviter(uuid), public.groupe_repondre(uuid, boolean),
  public.groupe_quitter(), public.groupe_exclure(uuid), public.groupe_nommer_chef(uuid), public.groupe_lancer(text, text) from public, anon;
grant execute on function public.groupe_etat(), public.groupe_creer(), public.groupe_inviter(uuid), public.groupe_repondre(uuid, boolean),
  public.groupe_quitter(), public.groupe_exclure(uuid), public.groupe_nommer_chef(uuid), public.groupe_lancer(text, text) to authenticated;
