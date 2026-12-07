-- Loup-garou : chaque nuit les loups choisissent une victime, la voyante découvre un rôle, la sorcière peut sauver
-- ou tuer. Le jour, tout le village vote pour éliminer un suspect. Les loups gagnent s'ils sont autant que les villageois.
-- Tout passe par public.loup_garou(action, code, options). Les rôles restent dans lg_roles ; chacun reçoit seulement
-- ce qu'il a le droit de savoir avec public.loup_garou_moi(partie).

create table public.lg_parties (
  id uuid primary key default gen_random_uuid(),
  code text not null unique,
  hote uuid not null references public.joueurs(id) on delete cascade,
  statut text not null default 'salon' check (statut in ('salon', 'loups', 'voyante', 'sorciere', 'jour', 'verdict', 'finie')),
  reglages jsonb not null default '{"voyante": true, "sorciere": true, "secondes": 120}'::jsonb,
  joueurs jsonb not null default '[]'::jsonb,          -- [{id, pseudo, vivant, role (montré à la mort), score, gagne}]
  roles_partie jsonb not null default '{}'::jsonb,      -- {loup: 2, voyante: 1, …} : connu de tous
  nuit int not null default 0,
  morts_nuit jsonb not null default '[]'::jsonb,        -- [{id, role}] annoncés au matin
  votes jsonb not null default '{}'::jsonb,             -- jour : {votant: cible}
  elimine jsonb,                                        -- verdict : {id, role} ou null (égalité)
  vainqueur text,                                       -- loups | village
  journal jsonb not null default '[]'::jsonb,           -- [{nuit, texte}]
  fin_phase timestamptz,
  dernier_evenement text,
  numero int not null default 0,
  version int not null default 0,
  cree_le timestamptz not null default now(),
  maj_le timestamptz not null default now()
);
alter table public.lg_parties enable row level security;
create policy "Les joueurs connectés lisent les parties" on public.lg_parties for select to authenticated using (true);
alter table public.lg_parties replica identity full;
alter publication supabase_realtime add table public.lg_parties;

-- Rôles secrets et ce que chacun sait (voyante : rôles vus ; sorcière : potions restantes).
create table public.lg_roles (
  partie_id uuid references public.lg_parties(id) on delete cascade,
  joueur uuid not null,
  role text not null,                                   -- loup | voyante | sorciere | villageois
  infos jsonb not null default '{}'::jsonb,
  primary key (partie_id, joueur)
);
alter table public.lg_roles enable row level security;

-- Ce qui se passe pendant la nuit en cours.
create table public.lg_nuits (
  partie_id uuid references public.lg_parties(id) on delete cascade,
  nuit int not null,
  votes_loups jsonb not null default '{}'::jsonb,       -- {loup: cible}
  victime uuid,
  vue uuid,                                             -- joueur regardé par la voyante
  sauvee boolean not null default false,
  tuee uuid,                                            -- victime de la potion de mort
  primary key (partie_id, nuit)
);
alter table public.lg_nuits enable row level security;

create or replace function public.lg_role(p_id uuid, j uuid) returns text language sql stable security definer set search_path = '' as $$
  select role from public.lg_roles where partie_id = p_id and joueur = j
$$;
create or replace function public.lg_vivant(p public.lg_parties, j uuid) returns boolean language sql stable set search_path = '' as $$
  select exists (select 1 from jsonb_array_elements(p.joueurs) x where x->>'id' = j::text and (x->>'vivant')::boolean)
$$;
-- Le rôle existe dans la partie et son joueur est encore en vie.
create or replace function public.lg_role_vivant(p public.lg_parties, r text) returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.lg_roles l where l.partie_id = p.id and l.role = r and public.lg_vivant(p, l.joueur))
$$;

-- Fait mourir un joueur : son rôle est dévoilé à tous.
create or replace function public.lg_tuer(p public.lg_parties, j uuid) returns public.lg_parties language plpgsql security definer set search_path = '' as $$
begin
  select jsonb_agg(case when x->>'id' = j::text then x || jsonb_build_object('vivant', false, 'role', public.lg_role(p.id, j)) else x end order by o)
    into p.joueurs from jsonb_array_elements(p.joueurs) with ordinality as t(x, o);
  return p;
end $$;

-- Victoire ? Plus de loups : le village gagne. Autant de loups que d'autres : les loups gagnent.
create or replace function public.lg_verifier(p public.lg_parties) returns public.lg_parties language plpgsql security definer set search_path = '' as $$
declare loups int; autres int;
begin
  select count(*) filter (where l.role = 'loup'), count(*) filter (where l.role <> 'loup') into loups, autres
    from public.lg_roles l where l.partie_id = p.id and public.lg_vivant(p, l.joueur);
  if loups > 0 and loups < autres then return p; end if;
  p.vainqueur := case when loups = 0 then 'village' else 'loups' end;
  -- À la fin, tout le monde découvre tous les rôles.
  select jsonb_agg(x || jsonb_build_object('role', public.lg_role(p.id, (x->>'id')::uuid),
      'gagne', (public.lg_role(p.id, (x->>'id')::uuid) = 'loup') = (p.vainqueur = 'loups'),
      'score', case when (public.lg_role(p.id, (x->>'id')::uuid) = 'loup') = (p.vainqueur = 'loups') then 1 else 0 end) order by o)
    into p.joueurs from jsonb_array_elements(p.joueurs) with ordinality as t(x, o);
  p.statut := 'finie'; p.fin_phase := null;
  p.dernier_evenement := case p.vainqueur when 'village' then 'Le village a éliminé tous les loups !' else 'Les loups-garous ont dévoré le village !' end;
  return p;
end $$;

-- Passage à la phase suivante (fin du chrono, ou tout le monde a joué).
create or replace function public.lg_suite(p public.lg_parties) returns public.lg_parties language plpgsql security definer set search_path = '' as $$
declare
  n public.lg_nuits; cible uuid; meilleur int; ex int; nom text; morts jsonb := '[]'::jsonb;
  existe_voyante boolean := coalesce((p.roles_partie->>'voyante')::int, 0) > 0;
  existe_sorciere boolean := coalesce((p.roles_partie->>'sorciere')::int, 0) > 0;
begin
  select * into n from public.lg_nuits where partie_id = p.id and nuit = p.nuit for update;

  if p.statut = 'loups' then
    -- La victime : la plus votée par les loups (au hasard en cas d'égalité).
    select (v.value #>> '{}')::uuid into cible from jsonb_each(n.votes_loups) v
      group by v.value order by count(*) desc, random() limit 1;
    update public.lg_nuits set victime = cible where partie_id = p.id and nuit = p.nuit;
    if existe_voyante then
      p.statut := 'voyante';
      p.fin_phase := now() + case when public.lg_role_vivant(p, 'voyante') then interval '25 seconds' else interval '8 seconds' end;
      p.dernier_evenement := 'La voyante se réveille…';
      return p;
    end if;
    p.statut := 'voyante';   -- on enchaîne directement
  end if;

  if p.statut = 'voyante' then
    if existe_sorciere then
      p.statut := 'sorciere';
      p.fin_phase := now() + case when public.lg_role_vivant(p, 'sorciere') then interval '25 seconds' else interval '8 seconds' end;
      p.dernier_evenement := 'La sorcière se réveille…';
      return p;
    end if;
    p.statut := 'sorciere';
  end if;

  if p.statut = 'sorciere' then
    -- Le matin : on compte les morts de la nuit.
    select * into n from public.lg_nuits where partie_id = p.id and nuit = p.nuit;
    if n.victime is not null and not n.sauvee and public.lg_vivant(p, n.victime) then
      morts := morts || jsonb_build_object('id', n.victime, 'role', public.lg_role(p.id, n.victime));
      p := public.lg_tuer(p, n.victime);
    end if;
    if n.tuee is not null and public.lg_vivant(p, n.tuee) then
      morts := morts || jsonb_build_object('id', n.tuee, 'role', public.lg_role(p.id, n.tuee));
      p := public.lg_tuer(p, n.tuee);
    end if;
    p.morts_nuit := morts;
    select string_agg(x->>'pseudo', ' et ') into nom from jsonb_array_elements(p.joueurs) x
      where exists (select 1 from jsonb_array_elements(morts) m where m->>'id' = x->>'id');
    p.journal := p.journal || jsonb_build_object('nuit', p.nuit, 'texte',
      case when nom is null then 'Nuit ' || p.nuit || ' : personne n''est mort.' else 'Nuit ' || p.nuit || ' : ' || nom || ' ' ||
        case when jsonb_array_length(morts) > 1 then 'sont morts.' else 'est mort.' end end);
    p := public.lg_verifier(p);
    if p.statut = 'finie' then return p; end if;
    p.statut := 'jour'; p.votes := '{}'::jsonb; p.elimine := null;
    p.fin_phase := now() + make_interval(secs => coalesce((p.reglages->>'secondes')::int, 120));
    p.dernier_evenement := case when nom is null then 'Le jour se lève : personne n''est mort cette nuit !' else 'Le jour se lève… ' || nom || case when jsonb_array_length(morts) > 1 then ' ont été tués.' else ' a été tué.' end end;
    return p;
  end if;

  if p.statut = 'jour' then
    -- Le plus voté est éliminé ; égalité : personne.
    select max(c) into meilleur from (select count(*) c from jsonb_each(p.votes) v group by v.value) t;
    select count(*) into ex from (select v.value from jsonb_each(p.votes) v group by v.value having count(*) = meilleur) t;
    if meilleur is not null and ex = 1 then
      select (v.value #>> '{}')::uuid into cible from jsonb_each(p.votes) v group by v.value having count(*) = meilleur;
      p := public.lg_tuer(p, cible);
      p.elimine := jsonb_build_object('id', cible, 'role', public.lg_role(p.id, cible), 'voix', meilleur);
      select x->>'pseudo' into nom from jsonb_array_elements(p.joueurs) x where x->>'id' = cible::text;
      p.dernier_evenement := 'Le village a éliminé ' || nom || '.';
      p.journal := p.journal || jsonb_build_object('nuit', p.nuit, 'texte', 'Jour ' || p.nuit || ' : le village élimine ' || nom || '.');
    else
      p.elimine := null;
      p.dernier_evenement := 'Égalité : personne n''est éliminé.';
      p.journal := p.journal || jsonb_build_object('nuit', p.nuit, 'texte', 'Jour ' || p.nuit || ' : pas d''élimination.');
    end if;
    p.statut := 'verdict';
    p.fin_phase := now() + interval '7 seconds';
    return p;
  end if;

  if p.statut = 'verdict' then
    p := public.lg_verifier(p);
    if p.statut = 'finie' then return p; end if;
    return public.lg_nouvelle_nuit(p);
  end if;
  return p;
end $$;

create or replace function public.lg_nouvelle_nuit(p public.lg_parties) returns public.lg_parties language plpgsql security definer set search_path = '' as $$
begin
  p.nuit := p.nuit + 1;
  insert into public.lg_nuits (partie_id, nuit) values (p.id, p.nuit) on conflict do nothing;
  p.statut := 'loups'; p.votes := '{}'::jsonb; p.morts_nuit := '[]'::jsonb; p.elimine := null;
  p.fin_phase := now() + interval '45 seconds';
  p.dernier_evenement := 'La nuit tombe sur le village… Les loups-garous se réveillent.';
  return p;
end $$;

create or replace function public.loup_garou(action text, p_code text default null, options jsonb default '{}')
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  moi uuid := auth.uid();
  mon_pseudo text;
  p public.lg_parties;
  code_vise text := upper(btrim(coalesce(p_code, '')));
  essai text; liste jsonb; moi_j jsonb; mon_role text; cible uuid; nb int; nl int; mes_infos jsonb; n public.lg_nuits; roles text[];
begin
  select pseudo into mon_pseudo from public.joueurs where id = moi;
  if moi is null or mon_pseudo is null then raise exception 'Choisis d''abord ton pseudo.'; end if;

  if action = 'creer' then
    loop
      essai := '';
      for k in 1..4 loop essai := essai || substr('ABCDEFGHJKLMNPQRSTUVWXYZ', 1 + floor(random() * 24)::int, 1); end loop;
      begin
        insert into public.lg_parties (code, hote, joueurs, dernier_evenement)
          values (essai, moi, jsonb_build_array(jsonb_build_object('id', moi, 'pseudo', mon_pseudo, 'vivant', true, 'score', 0)), mon_pseudo || ' a créé la partie.')
          returning * into p;
        exit;
      exception when unique_violation then null;
      end;
    end loop;
    return to_jsonb(p);
  end if;

  select * into p from public.lg_parties where code = code_vise order by (statut = 'salon') desc, maj_le desc limit 1 for update;
  if not found then raise exception 'Aucune partie avec ce code.'; end if;
  select j into moi_j from jsonb_array_elements(p.joueurs) j where j->>'id' = moi::text;

  if action = 'rejoindre' then
    if moi_j is not null then return to_jsonb(p); end if;
    if p.statut <> 'salon' then raise exception 'La partie a déjà commencé.'; end if;
    if jsonb_array_length(p.joueurs) >= 16 then raise exception 'La partie est pleine (16 joueurs).'; end if;
    p.joueurs := p.joueurs || jsonb_build_object('id', moi, 'pseudo', mon_pseudo, 'vivant', true, 'score', 0);
    p.dernier_evenement := mon_pseudo || ' a rejoint.';

  elsif moi_j is null then
    raise exception 'Tu ne joues pas dans cette partie.';

  elsif action = 'quitter' then
    if p.statut not in ('salon', 'finie') then raise exception 'On ne quitte pas une partie en cours.'; end if;
    select coalesce(jsonb_agg(j order by o), '[]'::jsonb) into liste from jsonb_array_elements(p.joueurs) with ordinality as x(j, o) where j->>'id' <> moi::text;
    if jsonb_array_length(liste) = 0 then delete from public.lg_parties where id = p.id; return '{}'::jsonb; end if;
    p.joueurs := liste;
    if p.hote = moi then p.hote := (liste->0->>'id')::uuid; end if;
    p.dernier_evenement := mon_pseudo || ' est parti.';

  elsif action = 'configurer' then
    if p.hote <> moi or p.statut <> 'salon' then raise exception 'Seul l''hôte règle la partie.'; end if;
    p.reglages := jsonb_build_object(
      'voyante', coalesce((options->>'voyante')::boolean, (p.reglages->>'voyante')::boolean, true),
      'sorciere', coalesce((options->>'sorciere')::boolean, (p.reglages->>'sorciere')::boolean, true),
      'secondes', case when (options->>'secondes')::int in (60, 90, 120, 180, 240) then (options->>'secondes')::int else coalesce((p.reglages->>'secondes')::int, 120) end);

  elsif action in ('lancer', 'rejouer') then
    if p.hote <> moi then raise exception 'Seul l''hôte peut lancer.'; end if;
    if action = 'rejouer' then
      if p.statut <> 'finie' then raise exception 'La partie n''est pas finie.'; end if;
      select jsonb_agg(jsonb_build_object('id', j->>'id', 'pseudo', j->>'pseudo', 'vivant', true, 'score', 0) order by o) into p.joueurs
        from jsonb_array_elements(p.joueurs) with ordinality as x(j, o);
      p.statut := 'salon'; p.nuit := 0; p.morts_nuit := '[]'::jsonb; p.votes := '{}'::jsonb; p.elimine := null; p.vainqueur := null;
      p.journal := '[]'::jsonb; p.fin_phase := null; p.roles_partie := '{}'::jsonb;
      p.dernier_evenement := 'Nouvelle partie : en attente de l''hôte.';
    else
      if p.statut <> 'salon' then raise exception 'La partie est déjà lancée.'; end if;
      nb := jsonb_array_length(p.joueurs);
      if nb < 4 then raise exception 'Il faut au moins 4 joueurs.'; end if;
      nl := case when nb <= 6 then 1 when nb <= 10 then 2 else 3 end;
      roles := array_fill('loup'::text, array[nl]);
      if coalesce((p.reglages->>'voyante')::boolean, true) then roles := roles || 'voyante'::text; end if;
      if coalesce((p.reglages->>'sorciere')::boolean, true) and nb >= 5 then roles := roles || 'sorciere'::text; end if;
      roles := roles || array_fill('villageois'::text, array[greatest(0, nb - coalesce(array_length(roles, 1), 0))]);
      delete from public.lg_roles where partie_id = p.id;
      delete from public.lg_nuits where partie_id = p.id;
      insert into public.lg_roles (partie_id, joueur, role, infos)
        select p.id, (j->>'id')::uuid, r.role, case when r.role = 'sorciere' then '{"vie": true, "mort": true}'::jsonb else '{}'::jsonb end
        from (select j, row_number() over (order by random()) o from jsonb_array_elements(p.joueurs) j) a
        join (select role, row_number() over () o from unnest(roles) role) r on r.o = a.o;
      select jsonb_object_agg(role, c) into p.roles_partie from (select role, count(*) c from public.lg_roles where partie_id = p.id group by role) t;
      select jsonb_agg(jsonb_build_object('id', j->>'id', 'pseudo', j->>'pseudo', 'vivant', true, 'score', 0) order by o) into p.joueurs
        from jsonb_array_elements(p.joueurs) with ordinality as x(j, o);
      p.numero := p.numero + 1; p.nuit := 0; p.journal := '[]'::jsonb; p.vainqueur := null;
      p := public.lg_nouvelle_nuit(p);
      -- Première nuit : quelques secondes de plus pour découvrir son rôle.
      p.fin_phase := now() + interval '55 seconds';
    end if;

  elsif action = 'agir' then
    -- Toutes les actions de nuit et le vote du jour : options = {cible, potion}.
    if not (moi_j->>'vivant')::boolean then raise exception 'Tu es mort… tu ne peux plus agir.'; end if;
    mon_role := public.lg_role(p.id, moi);
    cible := nullif(options->>'cible', '')::uuid;
    if cible is not null and not public.lg_vivant(p, cible) then raise exception 'Ce joueur n''est plus en vie.'; end if;
    select * into n from public.lg_nuits where partie_id = p.id and nuit = p.nuit for update;

    if p.statut = 'loups' then
      if mon_role <> 'loup' then raise exception 'Ce n''est pas ton tour.'; end if;
      if cible is not null and public.lg_role(p.id, cible) = 'loup' then raise exception 'On ne mange pas un autre loup !'; end if;
      update public.lg_nuits set votes_loups = case when cible is null then votes_loups - moi::text else jsonb_set(votes_loups, array[moi::text], to_jsonb(cible::text)) end
        where partie_id = p.id and nuit = p.nuit returning * into n;
      -- Tous les loups vivants d'accord : la nuit avance.
      select count(*) into nl from public.lg_roles l where l.partie_id = p.id and l.role = 'loup' and public.lg_vivant(p, l.joueur);
      if (select count(*) from jsonb_each(n.votes_loups)) >= nl and (select count(distinct value) from jsonb_each(n.votes_loups)) = 1 then
        p.fin_phase := least(p.fin_phase, now() + interval '2 seconds');
      end if;

    elsif p.statut = 'voyante' then
      if mon_role <> 'voyante' then raise exception 'Ce n''est pas ton tour.'; end if;
      if n.vue is not null then raise exception 'Tu as déjà regardé quelqu''un cette nuit.'; end if;
      if cible is null or cible = moi then raise exception 'Choisis un joueur.'; end if;
      update public.lg_nuits set vue = cible where partie_id = p.id and nuit = p.nuit;
      update public.lg_roles set infos = jsonb_set(infos, '{vus}', coalesce(infos->'vus', '[]'::jsonb) ||
          jsonb_build_object('id', cible, 'role', public.lg_role(p.id, cible), 'nuit', p.nuit))
        where partie_id = p.id and joueur = moi;
      p.fin_phase := least(p.fin_phase, now() + interval '4 seconds');

    elsif p.statut = 'sorciere' then
      if mon_role <> 'sorciere' then raise exception 'Ce n''est pas ton tour.'; end if;
      select l.infos into mes_infos from public.lg_roles l where l.partie_id = p.id and l.joueur = moi;
      if options->>'potion' = 'vie' then
        if not coalesce((mes_infos->>'vie')::boolean, false) then raise exception 'Potion de vie déjà utilisée.'; end if;
        if n.victime is null or n.sauvee then raise exception 'Personne à sauver.'; end if;
        update public.lg_nuits set sauvee = true where partie_id = p.id and nuit = p.nuit;
        update public.lg_roles set infos = infos || '{"vie": false}'::jsonb where partie_id = p.id and joueur = moi;
      elsif options->>'potion' = 'mort' then
        if not coalesce((mes_infos->>'mort')::boolean, false) then raise exception 'Potion de mort déjà utilisée.'; end if;
        if cible is null or cible = moi then raise exception 'Choisis qui empoisonner.'; end if;
        if n.tuee is not null then raise exception 'Déjà fait cette nuit.'; end if;
        update public.lg_nuits set tuee = cible where partie_id = p.id and nuit = p.nuit;
        update public.lg_roles set infos = infos || '{"mort": false}'::jsonb where partie_id = p.id and joueur = moi;
      elsif options->>'potion' = 'fini' then
        p.fin_phase := least(p.fin_phase, now() + interval '3 seconds');
      else
        raise exception 'Action inconnue.';
      end if;

    elsif p.statut = 'jour' then
      if cible = moi then raise exception 'Tu ne peux pas voter contre toi.'; end if;
      p.votes := case when cible is null then p.votes - moi::text else jsonb_set(p.votes, array[moi::text], to_jsonb(cible::text)) end;
      -- Tous les vivants ont voté : verdict dans 5 secondes.
      select count(*) into nb from jsonb_array_elements(p.joueurs) x where (x->>'vivant')::boolean;
      if (select count(*) from jsonb_each(p.votes)) >= nb then p.fin_phase := least(p.fin_phase, now() + interval '5 seconds'); end if;
    else
      raise exception 'Ce n''est pas le moment.';
    end if;

  elsif action = 'temps' then
    if p.fin_phase is null or now() < p.fin_phase + interval '1 second' then return to_jsonb(p); end if;
    p := public.lg_suite(p);

  else
    raise exception 'Action inconnue.';
  end if;

  update public.lg_parties set
    hote = p.hote, statut = p.statut, reglages = p.reglages, joueurs = p.joueurs, roles_partie = p.roles_partie, nuit = p.nuit,
    morts_nuit = p.morts_nuit, votes = p.votes, elimine = p.elimine, vainqueur = p.vainqueur, journal = p.journal,
    fin_phase = p.fin_phase, dernier_evenement = p.dernier_evenement, numero = p.numero, version = p.version + 1, maj_le = now()
  where id = p.id returning * into p;
  return to_jsonb(p);
end $$;

-- Ce que je sais : mon rôle, mes complices loups (et leurs votes), mes visions de voyante, mes potions et la victime.
create or replace function public.loup_garou_moi(p_id uuid) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare moi uuid := auth.uid(); p public.lg_parties; r public.lg_roles; n public.lg_nuits; res jsonb;
begin
  select * into p from public.lg_parties where id = p_id;
  select * into r from public.lg_roles where partie_id = p_id and joueur = moi;
  if p.id is null or r.joueur is null then return null; end if;
  select * into n from public.lg_nuits where partie_id = p_id and nuit = p.nuit;
  res := jsonb_build_object('role', r.role, 'numero', p.numero);
  if r.role = 'loup' then
    res := res || jsonb_build_object('loups', (select jsonb_agg(joueur) from public.lg_roles where partie_id = p_id and role = 'loup'),
      'votes_loups', case when p.statut = 'loups' then coalesce(n.votes_loups, '{}'::jsonb) else '{}'::jsonb end);
  elsif r.role = 'voyante' then
    res := res || jsonb_build_object('vus', coalesce(r.infos->'vus', '[]'::jsonb), 'a_vu', n.vue is not null);
  elsif r.role = 'sorciere' then
    res := res || jsonb_build_object('vie', coalesce((r.infos->>'vie')::boolean, false), 'mort', coalesce((r.infos->>'mort')::boolean, false),
      'victime', case when p.statut = 'sorciere' then n.victime end, 'sauvee', coalesce(n.sauvee, false), 'tuee', n.tuee);
  end if;
  return res;
end $$;

revoke all on function public.loup_garou(text, text, jsonb), public.loup_garou_moi(uuid) from public, anon;
grant execute on function public.loup_garou(text, text, jsonb), public.loup_garou_moi(uuid) to authenticated;
revoke all on function public.lg_role(uuid, uuid), public.lg_role_vivant(public.lg_parties, text), public.lg_tuer(public.lg_parties, uuid),
  public.lg_verifier(public.lg_parties), public.lg_suite(public.lg_parties), public.lg_nouvelle_nuit(public.lg_parties) from public, anon, authenticated;
