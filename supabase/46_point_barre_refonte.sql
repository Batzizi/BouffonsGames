-- Point Barre (refonte) : 2 à 5 joueurs + 1 arbitre choisi par l'hôte. Chaque joueur reçoit en secret un perso
-- tiré au sort dans un thème ; à tour de rôle il affirme « Je suis le plus… », l'arbitre (qui voit tous les persos)
-- donne le point au(x) perso(s) qui correspondent le mieux. En fin de manche, chacun devine les persos des autres
-- (+1 par bonne réponse), puis tout est révélé. 2 persos « leurres » sont ajoutés pour brouiller les pistes.
begin;

create schema if not exists ptb_prive;
revoke all on schema ptb_prive from public, anon, authenticated;

create table if not exists ptb_prive.persos (
  id text primary key,
  theme text not null,
  nom text not null,
  univers text not null
);

create table public.ptb_parties (
  id uuid primary key default gen_random_uuid(),
  code text not null unique,
  hote uuid not null references public.joueurs(id) on delete cascade,
  statut text not null default 'salon' check (statut in ('salon', 'jeu', 'finie')),
  reglages jsonb not null default '{"theme": "mix", "manches": 2, "tours": 2, "temps": 45}'::jsonb,
  arbitre uuid,
  joueurs jsonb not null default '[]'::jsonb,      -- [{id, pseudo, score, gagne}]
  ordre jsonb not null default '[]'::jsonb,        -- ids des joueurs (sans l'arbitre) dans l'ordre de passage de la manche
  phase text,                                      -- decouverte | affirmation | verdict | resultat | devinettes | revelation
  manche int not null default 0,
  tour int not null default 0,                     -- 0 .. tours*n - 1 dans la manche
  courant uuid,
  affirmation text,
  gagnants jsonb,                                  -- verdict du tour : ids qui marquent
  en_jeu jsonb not null default '[]'::jsonb,       -- persos de la manche (mélangés, sans propriétaire) : [{id, nom, univers}]
  historique jsonb not null default '[]'::jsonb,   -- [{manche, joueur, texte, gagnants, passe}]
  devines jsonb not null default '[]'::jsonb,      -- ids de ceux qui ont envoyé leurs devinettes
  pret jsonb not null default '[]'::jsonb,
  revelation jsonb,                                -- [{joueur, perso, bonnes, choix: {cible: perso_id}}]
  gagnant uuid,
  fin_phase timestamptz,
  dernier_evenement text,
  numero int not null default 0,
  version int not null default 0,
  cree_le timestamptz not null default now(),
  maj_le timestamptz not null default now()
);
alter table public.ptb_parties enable row level security;
create policy "Les joueurs connectés lisent les parties" on public.ptb_parties for select to authenticated using (true);
alter table public.ptb_parties replica identity full;
alter publication supabase_realtime add table public.ptb_parties;

create table ptb_prive.secrets (
  partie_id uuid primary key references public.ptb_parties(id) on delete cascade,
  attribution jsonb not null default '{}'::jsonb,  -- {joueur_id: {id, nom, univers}}
  devinettes jsonb not null default '{}'::jsonb,   -- {joueur_id: {cible_id: perso_id}}
  deja text[] not null default '{}'
);

-- ---------------------------------------------------------------- Outils

create or replace function ptb_prive.pseudo(p public.ptb_parties, j uuid) returns text language sql stable set search_path = '' as $$
  select x->>'pseudo' from jsonb_array_elements(p.joueurs) x where x->>'id' = j::text limit 1
$$;

create or replace function ptb_prive.ajouter_points(p public.ptb_parties, ids jsonb, n int) returns public.ptb_parties language plpgsql set search_path = '' as $$
begin
  select jsonb_agg(case when ids ? (j->>'id') then j || jsonb_build_object('score', coalesce((j->>'score')::int, 0) + n) else j end order by o)
    into p.joueurs from jsonb_array_elements(p.joueurs) with ordinality x(j, o);
  return p;
end $$;

create or replace function ptb_prive.nouvelle_manche(p public.ptb_parties) returns public.ptb_parties language plpgsql set search_path = '' as $$
declare s ptb_prive.secrets; n int; th text := coalesce(p.reglages->>'theme', 'mix'); tirage jsonb; att jsonb := '{}'::jsonb; i int;
begin
  select * into s from ptb_prive.secrets where partie_id = p.id for update;
  n := jsonb_array_length(p.ordre);
  -- n persos pour les joueurs + 2 leurres, pas encore sortis dans cette partie si possible
  select jsonb_agg(jsonb_build_object('id', id, 'nom', nom, 'univers', univers) order by r) into tirage from (
    select id, nom, univers, random() r from ptb_prive.persos
    where (th = 'mix' or theme = th) and not id = any(s.deja)
    order by random() limit n + 2) t;
  if coalesce(jsonb_array_length(tirage), 0) < n + 2 then
    s.deja := '{}';
    select jsonb_agg(jsonb_build_object('id', id, 'nom', nom, 'univers', univers)) into tirage from (
      select id, nom, univers from ptb_prive.persos where (th = 'mix' or theme = th) order by random() limit n + 2) t;
  end if;
  for i in 0..n - 1 loop
    att := att || jsonb_build_object(p.ordre->>i, tirage->i);
  end loop;
  update ptb_prive.secrets set attribution = att, devinettes = '{}'::jsonb,
    deja = s.deja || array(select x->>'id' from jsonb_array_elements(tirage) x) where partie_id = p.id;
  select jsonb_agg(x order by random()) into p.en_jeu from jsonb_array_elements(tirage) x;
  p.manche := p.manche + 1; p.tour := 0; p.courant := null; p.affirmation := null; p.gagnants := null;
  p.devines := '[]'::jsonb; p.pret := '[]'::jsonb; p.revelation := null;
  p.phase := 'decouverte'; p.fin_phase := now() + interval '7 seconds';
  p.dernier_evenement := 'Manche ' || p.manche || ' : découvre ton perso.';
  return p;
end $$;

create or replace function ptb_prive.lancer_tour(p public.ptb_parties) returns public.ptb_parties language plpgsql set search_path = '' as $$
declare n int := jsonb_array_length(p.ordre);
begin
  p.courant := (p.ordre->>(p.tour % n))::uuid;
  p.affirmation := null; p.gagnants := null;
  p.phase := 'affirmation';
  p.fin_phase := now() + make_interval(secs => coalesce((p.reglages->>'temps')::int, 45));
  p.dernier_evenement := 'À ' || ptb_prive.pseudo(p, p.courant) || ' d''affirmer.';
  return p;
end $$;

-- Après le résultat d'un tour : tour suivant, ou devinettes en fin de manche.
create or replace function ptb_prive.suite(p public.ptb_parties) returns public.ptb_parties language plpgsql set search_path = '' as $$
declare n int := jsonb_array_length(p.ordre);
begin
  p.tour := p.tour + 1;
  if p.tour >= n * coalesce((p.reglages->>'tours')::int, 2) then
    p.phase := 'devinettes'; p.courant := null; p.affirmation := null; p.gagnants := null;
    p.devines := '[]'::jsonb;
    p.fin_phase := now() + interval '75 seconds';
    p.dernier_evenement := 'Devinettes : qui avait quel perso ?';
    return p;
  end if;
  return ptb_prive.lancer_tour(p);
end $$;

create or replace function ptb_prive.juger(p public.ptb_parties, ids jsonb, passe boolean) returns public.ptb_parties language plpgsql set search_path = '' as $$
begin
  p := ptb_prive.ajouter_points(p, ids, 1);
  p.gagnants := ids;
  p.historique := p.historique || jsonb_build_object('manche', p.manche, 'joueur', p.courant, 'texte', p.affirmation, 'gagnants', ids, 'passe', passe);
  p.phase := 'resultat'; p.fin_phase := now() + interval '4 seconds';
  p.dernier_evenement := case when passe then ptb_prive.pseudo(p, p.courant) || ' passe son tour.'
    when jsonb_array_length(ids) = 0 then 'Personne ne marque.'
    else 'Point pour ' || (select string_agg(ptb_prive.pseudo(p, (x #>> '{}')::uuid), ' et ') from jsonb_array_elements(ids) x) || ' !' end;
  return p;
end $$;

create or replace function ptb_prive.reveler(p public.ptb_parties) returns public.ptb_parties language plpgsql set search_path = '' as $$
declare s ptb_prive.secrets; rev jsonb := '[]'::jsonb; j text; bonnes int; choix jsonb; cible text; bons jsonb := '{}'::jsonb;
begin
  select * into s from ptb_prive.secrets where partie_id = p.id;
  for j in select x #>> '{}' from jsonb_array_elements(p.ordre) x loop
    choix := coalesce(s.devinettes->j, '{}'::jsonb);
    bonnes := 0;
    for cible in select x #>> '{}' from jsonb_array_elements(p.ordre) x where x #>> '{}' <> j loop
      if choix->>cible is not null and choix->>cible = s.attribution->cible->>'id' then bonnes := bonnes + 1; end if;
    end loop;
    if bonnes > 0 then
      select jsonb_agg(case when x->>'id' = j then x || jsonb_build_object('score', coalesce((x->>'score')::int, 0) + bonnes) else x end order by o)
        into p.joueurs from jsonb_array_elements(p.joueurs) with ordinality t(x, o);
    end if;
    rev := rev || jsonb_build_object('joueur', j, 'perso', s.attribution->j, 'bonnes', bonnes, 'choix', choix);
  end loop;
  p.revelation := rev;
  p.phase := 'revelation'; p.pret := '[]'::jsonb;
  p.fin_phase := now() + interval '40 seconds';
  p.dernier_evenement := 'Révélation des persos !';
  return p;
end $$;

create or replace function ptb_prive.finir(p public.ptb_parties) returns public.ptb_parties language plpgsql set search_path = '' as $$
declare meilleur int;
begin
  select max(coalesce((j->>'score')::int, 0)) into meilleur from jsonb_array_elements(p.joueurs) j where p.ordre ? (j->>'id');
  select jsonb_agg(j || jsonb_build_object('gagne', p.ordre ? (j->>'id') and coalesce((j->>'score')::int, 0) = meilleur) order by o)
    into p.joueurs from jsonb_array_elements(p.joueurs) with ordinality x(j, o);
  select (j->>'id')::uuid into p.gagnant from jsonb_array_elements(p.joueurs) j where (j->>'gagne')::boolean limit 1;
  p.statut := 'finie'; p.phase := null; p.fin_phase := null; p.courant := null;
  p.dernier_evenement := coalesce((select string_agg(j->>'pseudo', ' et ') from jsonb_array_elements(p.joueurs) j where (j->>'gagne')::boolean), 'Personne') || case when (select count(*) from jsonb_array_elements(p.joueurs) j where (j->>'gagne')::boolean) > 1 then ' gagnent !' else ' gagne !' end;
  return p;
end $$;

-- Fin de la révélation : manche suivante ou fin de partie.
create or replace function ptb_prive.apres_revelation(p public.ptb_parties) returns public.ptb_parties language plpgsql set search_path = '' as $$
begin
  if p.manche >= coalesce((p.reglages->>'manches')::int, 2) then return ptb_prive.finir(p); end if;
  -- le premier à parler change à chaque manche
  select jsonb_agg(x order by case when o = 1 then 1 else 0 end, o) into p.ordre from jsonb_array_elements(p.ordre) with ordinality t(x, o);
  return ptb_prive.nouvelle_manche(p);
end $$;

-- ---------------------------------------------------------------- RPC principale

create or replace function public.point_barre(action text, p_code text default null, options jsonb default '{}')
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  moi uuid := auth.uid();
  mon_pseudo text;
  p public.ptb_parties;
  code_vise text := upper(btrim(coalesce(p_code, '')));
  essai text; liste jsonb; moi_j jsonb; v int; t text; ids jsonb; s ptb_prive.secrets; choix jsonb; k text;
  joue boolean;
begin
  select pseudo into mon_pseudo from public.joueurs where id = moi;
  if moi is null or mon_pseudo is null then raise exception 'Choisis d''abord ton pseudo.'; end if;

  if action = 'creer' then
    loop
      essai := '';
      for i in 1..4 loop essai := essai || substr('ABCDEFGHJKLMNPQRSTUVWXYZ', 1 + floor(random() * 24)::int, 1); end loop;
      begin
        insert into public.ptb_parties (code, hote, arbitre, joueurs, dernier_evenement)
          values (essai, moi, moi, jsonb_build_array(jsonb_build_object('id', moi, 'pseudo', mon_pseudo, 'score', 0)), mon_pseudo || ' a créé la partie.')
          returning * into p;
        exit;
      exception when unique_violation then null;
      end;
    end loop;
    insert into ptb_prive.secrets (partie_id) values (p.id);
    return to_jsonb(p);
  end if;

  select * into p from public.ptb_parties where code = code_vise order by (statut = 'salon') desc, maj_le desc limit 1 for update;
  if not found then raise exception 'Aucune partie avec ce code.'; end if;
  select j into moi_j from jsonb_array_elements(p.joueurs) j where j->>'id' = moi::text;
  joue := p.ordre ? moi::text;

  if action = 'rejoindre' then
    if moi_j is not null then return to_jsonb(p); end if;
    if jsonb_array_length(p.joueurs) >= 10 then raise exception 'La partie est pleine.'; end if;
    p.joueurs := p.joueurs || jsonb_build_object('id', moi, 'pseudo', mon_pseudo, 'score', 0);
    p.dernier_evenement := mon_pseudo || case when p.statut = 'jeu' then ' regarde la partie.' else ' a rejoint.' end;

  elsif moi_j is null then
    raise exception 'Tu ne joues pas dans cette partie.';

  elsif action = 'quitter' then
    select coalesce(jsonb_agg(j order by o), '[]'::jsonb) into liste from jsonb_array_elements(p.joueurs) with ordinality as x(j, o) where j->>'id' <> moi::text;
    if jsonb_array_length(liste) = 0 then delete from public.ptb_parties where id = p.id; return '{}'::jsonb; end if;
    p.joueurs := liste;
    if p.hote = moi then p.hote := (liste->0->>'id')::uuid; end if;
    p.dernier_evenement := mon_pseudo || ' est parti.';
    if p.statut = 'salon' then
      if p.arbitre = moi then p.arbitre := p.hote; end if;
    elsif p.statut = 'jeu' and (p.arbitre = moi or joue) then
      p.ordre := p.ordre - moi::text;
      p.devines := p.devines - moi::text; p.pret := p.pret - moi::text;
      if p.arbitre = moi or jsonb_array_length(p.ordre) < 2 then
        p := ptb_prive.finir(p);
        p.dernier_evenement := mon_pseudo || ' est parti. ' || p.dernier_evenement;
      elsif p.courant = moi and p.phase in ('affirmation', 'verdict') then
        p.tour := p.tour - 1;
        p := ptb_prive.suite(p);
      elsif p.phase in ('affirmation', 'verdict', 'resultat') then
        -- le tour en cours reste valable ; on recale l'index pour que l'ordre suive
        p.tour := greatest(0, (select (o - 1)::int from jsonb_array_elements(p.ordre) with ordinality x(e, o) where e #>> '{}' = p.courant::text) + (p.tour / (jsonb_array_length(p.ordre) + 1)) * jsonb_array_length(p.ordre));
      elsif p.phase = 'devinettes' and jsonb_array_length(p.devines) >= jsonb_array_length(p.ordre) then
        p := ptb_prive.reveler(p);
      elsif p.phase = 'revelation' and jsonb_array_length(p.pret) >= jsonb_array_length(p.ordre) + 1 then
        p := ptb_prive.apres_revelation(p);
      end if;
    end if;

  elsif action = 'configurer' then
    if p.hote <> moi or p.statut <> 'salon' then raise exception 'Seul l''hôte règle la partie.'; end if;
    p.reglages := jsonb_build_object(
      'theme', case when options->>'theme' in ('mix', 'anime', 'heros', 'jeux', 'animation', 'films') then options->>'theme' else p.reglages->>'theme' end,
      'manches', case when (options->>'manches')::int in (1, 2, 3) then (options->>'manches')::int else (p.reglages->>'manches')::int end,
      'tours', case when (options->>'tours')::int in (1, 2, 3) then (options->>'tours')::int else (p.reglages->>'tours')::int end,
      'temps', case when (options->>'temps')::int in (30, 45, 60) then (options->>'temps')::int else (p.reglages->>'temps')::int end);

  elsif action = 'arbitre' then
    if p.hote <> moi or p.statut <> 'salon' then raise exception 'Seul l''hôte choisit l''arbitre.'; end if;
    if not exists (select 1 from jsonb_array_elements(p.joueurs) j where j->>'id' = options->>'id') then raise exception 'Joueur introuvable.'; end if;
    p.arbitre := (options->>'id')::uuid;
    p.dernier_evenement := ptb_prive.pseudo(p, p.arbitre) || ' sera l''arbitre.';

  elsif action in ('lancer', 'rejouer') then
    if p.hote <> moi then raise exception 'Seul l''hôte peut lancer.'; end if;
    if action = 'rejouer' then
      if p.statut <> 'finie' then raise exception 'La partie n''est pas finie.'; end if;
      select jsonb_agg((j - 'gagne') || jsonb_build_object('score', 0) order by o) into p.joueurs from jsonb_array_elements(p.joueurs) with ordinality x(j, o);
      if not exists (select 1 from jsonb_array_elements(p.joueurs) j where j->>'id' = p.arbitre::text) then p.arbitre := p.hote; end if;
      p.statut := 'salon'; p.phase := null; p.manche := 0; p.tour := 0; p.courant := null; p.affirmation := null; p.gagnants := null;
      p.en_jeu := '[]'::jsonb; p.historique := '[]'::jsonb; p.devines := '[]'::jsonb; p.pret := '[]'::jsonb; p.revelation := null;
      p.gagnant := null; p.fin_phase := null; p.ordre := '[]'::jsonb;
      update ptb_prive.secrets set attribution = '{}'::jsonb, devinettes = '{}'::jsonb, deja = '{}' where partie_id = p.id;
      p.dernier_evenement := 'Nouvelle partie : en attente de l''hôte.';
    else
      if p.statut <> 'salon' then raise exception 'La partie est déjà lancée.'; end if;
      if not exists (select 1 from jsonb_array_elements(p.joueurs) j where j->>'id' = p.arbitre::text) then p.arbitre := p.hote; end if;
      v := jsonb_array_length(p.joueurs) - 1;
      if v < 2 then raise exception 'Il faut au moins 2 joueurs en plus de l''arbitre.'; end if;
      if v > 5 then raise exception 'Maximum 5 joueurs en plus de l''arbitre.'; end if;
      select jsonb_agg(j->'id' order by random()) into p.ordre from jsonb_array_elements(p.joueurs) j where j->>'id' <> p.arbitre::text;
      select jsonb_agg((j - 'gagne') || jsonb_build_object('score', 0) order by o) into p.joueurs from jsonb_array_elements(p.joueurs) with ordinality x(j, o);
      p.statut := 'jeu'; p.numero := p.numero + 1; p.manche := 0; p.historique := '[]'::jsonb; p.gagnant := null;
      update ptb_prive.secrets set deja = '{}' where partie_id = p.id;
      p := ptb_prive.nouvelle_manche(p);
    end if;

  elsif action = 'affirmer' then
    if p.statut <> 'jeu' or p.phase <> 'affirmation' then return to_jsonb(p); end if;
    if p.courant <> moi then raise exception 'Ce n''est pas ton tour.'; end if;
    t := btrim(regexp_replace(coalesce(options->>'texte', ''), '\s+', ' ', 'g'));
    if char_length(t) < 4 then raise exception 'Écris une affirmation complète.'; end if;
    p.affirmation := left(t, 140);
    p.phase := 'verdict'; p.fin_phase := now() + interval '60 seconds';
    p.dernier_evenement := 'L''arbitre réfléchit…';

  elsif action = 'juger' then
    if p.statut <> 'jeu' or p.phase <> 'verdict' then return to_jsonb(p); end if;
    if p.arbitre <> moi then raise exception 'Seul l''arbitre donne les points.'; end if;
    select coalesce(jsonb_agg(distinct x), '[]'::jsonb) into ids from jsonb_array_elements(coalesce(options->'gagnants', '[]'::jsonb)) x where p.ordre ? (x #>> '{}');
    p := ptb_prive.juger(p, ids, false);

  elsif action = 'deviner' then
    if p.statut <> 'jeu' or p.phase <> 'devinettes' then return to_jsonb(p); end if;
    if not joue then raise exception 'Seuls les joueurs devinent.'; end if;
    choix := '{}'::jsonb;
    for k in select x #>> '{}' from jsonb_array_elements(p.ordre) x where x #>> '{}' <> moi::text loop
      if options->'choix'->>k is not null and exists (select 1 from jsonb_array_elements(p.en_jeu) e where e->>'id' = options->'choix'->>k) then
        choix := choix || jsonb_build_object(k, options->'choix'->>k);
      end if;
    end loop;
    update ptb_prive.secrets set devinettes = devinettes || jsonb_build_object(moi::text, choix) where partie_id = p.id;
    if not p.devines ? moi::text then p.devines := p.devines || to_jsonb(moi::text); end if;
    if jsonb_array_length(p.devines) >= jsonb_array_length(p.ordre) then p := ptb_prive.reveler(p); end if;

  elsif action = 'pret' then
    if p.statut <> 'jeu' or p.phase <> 'revelation' then return to_jsonb(p); end if;
    if not (joue or p.arbitre = moi) then return to_jsonb(p); end if;
    if not p.pret ? moi::text then p.pret := p.pret || to_jsonb(moi::text); end if;
    if jsonb_array_length(p.pret) >= jsonb_array_length(p.ordre) + 1 then p := ptb_prive.apres_revelation(p); end if;

  elsif action = 'temps' then
    if p.statut <> 'jeu' or p.fin_phase is null or now() < p.fin_phase + interval '1500 milliseconds' then return to_jsonb(p); end if;
    if p.phase = 'decouverte' then p := ptb_prive.lancer_tour(p);
    elsif p.phase = 'affirmation' then p := ptb_prive.juger(p, '[]'::jsonb, true);
    elsif p.phase = 'verdict' then p := ptb_prive.juger(p, '[]'::jsonb, false); p.dernier_evenement := 'L''arbitre n''a pas tranché : personne ne marque.';
    elsif p.phase = 'resultat' then p := ptb_prive.suite(p);
    elsif p.phase = 'devinettes' then p := ptb_prive.reveler(p);
    elsif p.phase = 'revelation' then p := ptb_prive.apres_revelation(p);
    end if;

  else
    raise exception 'Action inconnue.';
  end if;

  p.version := p.version + 1; p.maj_le := now();
  update public.ptb_parties set
    hote = p.hote, statut = p.statut, reglages = p.reglages, arbitre = p.arbitre, joueurs = p.joueurs, ordre = p.ordre, phase = p.phase,
    manche = p.manche, tour = p.tour, courant = p.courant, affirmation = p.affirmation, gagnants = p.gagnants, en_jeu = p.en_jeu,
    historique = p.historique, devines = p.devines, pret = p.pret, revelation = p.revelation, gagnant = p.gagnant, fin_phase = p.fin_phase,
    dernier_evenement = p.dernier_evenement, numero = p.numero, version = p.version, maj_le = p.maj_le
  where id = p.id;
  return to_jsonb(p);
end $$;
revoke execute on function public.point_barre(text, text, jsonb) from public, anon;
grant execute on function public.point_barre(text, text, jsonb) to authenticated;

-- Le secret de chacun : son perso, et tous les persos pour l'arbitre. Mes devinettes envoyées aussi.
create or replace function public.point_barre_secret(p_code text) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare moi uuid := auth.uid(); p public.ptb_parties; s ptb_prive.secrets;
begin
  select * into p from public.ptb_parties where code = upper(btrim(coalesce(p_code, ''))) order by (statut = 'salon') desc, maj_le desc limit 1;
  if not found or not exists (select 1 from jsonb_array_elements(p.joueurs) j where j->>'id' = moi::text) then return null; end if;
  select * into s from ptb_prive.secrets where partie_id = p.id;
  return jsonb_build_object('manche', p.manche, 'numero', p.numero,
    'moi', s.attribution->(moi::text),
    'tous', case when p.arbitre = moi and p.statut = 'jeu' then s.attribution end,
    'choix', s.devinettes->(moi::text));
end $$;
revoke execute on function public.point_barre_secret(text) from public, anon;
grant execute on function public.point_barre_secret(text) to authenticated;

-- ---------------------------------------------------------------- Résultats, salons, pseudos, sessions

create or replace function public.ptb_noter_resultat() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if new.statut = 'finie' and old.statut is distinct from 'finie' then
    insert into public.resultats (jeu, partie_id, joueur_id, gagne)
    select 'point-barre', new.id, (j->>'id')::uuid, coalesce((j->>'gagne')::boolean, false)
    from jsonb_array_elements(new.joueurs) j
    where new.ordre ? (j->>'id') and exists (select 1 from public.joueurs x where x.id = (j->>'id')::uuid);
  end if;
  return new;
end $$;
revoke execute on function public.ptb_noter_resultat() from public, anon, authenticated;
create trigger ptb_parties_resultat after update on public.ptb_parties for each row execute function public.ptb_noter_resultat();
create trigger ptb_session after update on public.ptb_parties for each row execute function public.session_noter();

do $$
declare def text;
begin
  def := pg_get_functiondef('public.salon_table(text)'::regprocedure);
  if position('''point-barre'' then ''tj_parties''' in def) = 0 then raise exception 'salon_table : motif introuvable'; end if;
  execute replace(def, '''point-barre'' then ''tj_parties''', '''point-barre'' then ''ptb_parties''');

  def := pg_get_functiondef('public.changer_pseudo(text)'::regprocedure);
  if position('ptb_parties' in def) = 0 then
    if position('''tj_parties''] loop' in def) = 0 then raise exception 'changer_pseudo : motif introuvable'; end if;
    execute replace(def, '''tj_parties''] loop', '''tj_parties'', ''ptb_parties''] loop');
  end if;

  def := replace(pg_get_functiondef('public.session_noter()'::regprocedure), E'\r\n', E'\n');
  if position('ptb_parties' in def) = 0 then
    if position('''fn_parties'') then' in def) = 0 then raise exception 'session_noter : motif introuvable'; end if;
    -- l'arbitre (absent de « ordre ») ne compte pas dans le classement de la session
    def := replace(def, '''fn_parties'') then', '''fn_parties'', ''ptb_parties'') then');
    def := replace(def, $r$from jsonb_array_elements(new.joueurs) j) t) u;$r$,
      $r$from jsonb_array_elements(new.joueurs) j where tg_table_name <> 'ptb_parties' or (to_jsonb(new)->'ordre') ? (j->>'id')) t) u;$r$);
    execute def;
  end if;
end $$;

insert into ptb_prive.persos (id, theme, nom, univers) values
  ('goku', 'anime', 'Goku', 'Dragon Ball'),
  ('vegeta', 'anime', 'Vegeta', 'Dragon Ball'),
  ('luffy', 'anime', 'Luffy', 'One Piece'),
  ('zoro', 'anime', 'Zoro', 'One Piece'),
  ('sanji', 'anime', 'Sanji', 'One Piece'),
  ('naruto', 'anime', 'Naruto', 'Naruto'),
  ('sasuke', 'anime', 'Sasuke', 'Naruto'),
  ('kakashi', 'anime', 'Kakashi', 'Naruto'),
  ('itachi', 'anime', 'Itachi', 'Naruto'),
  ('gojo', 'anime', 'Gojo', 'Jujutsu Kaisen'),
  ('saitama', 'anime', 'Saitama', 'One Punch Man'),
  ('light-yagami', 'anime', 'Light Yagami', 'Death Note'),
  ('l', 'anime', 'L', 'Death Note'),
  ('eren-jager', 'anime', 'Eren Jäger', 'L''Attaque des Titans'),
  ('livai', 'anime', 'Livaï', 'L''Attaque des Titans'),
  ('tanjiro', 'anime', 'Tanjiro', 'Demon Slayer'),
  ('deku', 'anime', 'Deku', 'My Hero Academia'),
  ('all-might', 'anime', 'All Might', 'My Hero Academia'),
  ('ichigo', 'anime', 'Ichigo', 'Bleach'),
  ('killua', 'anime', 'Killua', 'Hunter x Hunter'),
  ('edward-elric', 'anime', 'Edward Elric', 'Fullmetal Alchemist'),
  ('jotaro', 'anime', 'Jotaro', 'JoJo''s Bizarre Adventure'),
  ('frieren', 'anime', 'Frieren', 'Frieren'),
  ('batman', 'heros', 'Batman', 'DC'),
  ('superman', 'heros', 'Superman', 'DC'),
  ('wonder-woman', 'heros', 'Wonder Woman', 'DC'),
  ('flash', 'heros', 'Flash', 'DC'),
  ('aquaman', 'heros', 'Aquaman', 'DC'),
  ('joker', 'heros', 'Joker', 'DC'),
  ('spider-man', 'heros', 'Spider-Man', 'Marvel'),
  ('iron-man', 'heros', 'Iron Man', 'Marvel'),
  ('hulk', 'heros', 'Hulk', 'Marvel'),
  ('thor', 'heros', 'Thor', 'Marvel'),
  ('captain-america', 'heros', 'Captain America', 'Marvel'),
  ('wolverine', 'heros', 'Wolverine', 'Marvel'),
  ('deadpool', 'heros', 'Deadpool', 'Marvel'),
  ('black-panther', 'heros', 'Black Panther', 'Marvel'),
  ('doctor-strange', 'heros', 'Doctor Strange', 'Marvel'),
  ('black-widow', 'heros', 'Black Widow', 'Marvel'),
  ('thanos', 'heros', 'Thanos', 'Marvel'),
  ('venom', 'heros', 'Venom', 'Marvel'),
  ('magneto', 'heros', 'Magneto', 'Marvel'),
  ('harley-quinn', 'heros', 'Harley Quinn', 'DC'),
  ('mario', 'jeux', 'Mario', 'Super Mario'),
  ('luigi', 'jeux', 'Luigi', 'Super Mario'),
  ('bowser', 'jeux', 'Bowser', 'Super Mario'),
  ('link', 'jeux', 'Link', 'Zelda'),
  ('sonic', 'jeux', 'Sonic', 'Sonic'),
  ('pikachu', 'jeux', 'Pikachu', 'Pokémon'),
  ('kratos', 'jeux', 'Kratos', 'God of War'),
  ('master-chief', 'jeux', 'Master Chief', 'Halo'),
  ('lara-croft', 'jeux', 'Lara Croft', 'Tomb Raider'),
  ('pac-man', 'jeux', 'Pac-Man', 'Pac-Man'),
  ('kirby', 'jeux', 'Kirby', 'Kirby'),
  ('donkey-kong', 'jeux', 'Donkey Kong', 'Donkey Kong'),
  ('steve', 'jeux', 'Steve', 'Minecraft'),
  ('geralt', 'jeux', 'Geralt', 'The Witcher'),
  ('crash-bandicoot', 'jeux', 'Crash Bandicoot', 'Crash Bandicoot'),
  ('samus', 'jeux', 'Samus', 'Metroid'),
  ('ezio', 'jeux', 'Ezio', 'Assassin''s Creed'),
  ('solid-snake', 'jeux', 'Solid Snake', 'Metal Gear'),
  ('rayman', 'jeux', 'Rayman', 'Rayman'),
  ('cj', 'jeux', 'CJ', 'GTA San Andreas'),
  ('arthur-morgan', 'jeux', 'Arthur Morgan', 'Red Dead Redemption 2'),
  ('bob-l-eponge', 'animation', 'Bob l''éponge', 'Bob l''éponge'),
  ('patrick', 'animation', 'Patrick', 'Bob l''éponge'),
  ('homer-simpson', 'animation', 'Homer Simpson', 'Les Simpson'),
  ('bart-simpson', 'animation', 'Bart Simpson', 'Les Simpson'),
  ('shrek', 'animation', 'Shrek', 'Shrek'),
  ('l-ane', 'animation', 'L''Âne', 'Shrek'),
  ('scooby-doo', 'animation', 'Scooby-Doo', 'Scooby-Doo'),
  ('bugs-bunny', 'animation', 'Bugs Bunny', 'Looney Tunes'),
  ('mickey', 'animation', 'Mickey', 'Disney'),
  ('picsou', 'animation', 'Picsou', 'Disney'),
  ('stitch', 'animation', 'Stitch', 'Lilo et Stitch'),
  ('olaf', 'animation', 'Olaf', 'La Reine des neiges'),
  ('buzz-l-eclair', 'animation', 'Buzz l''Éclair', 'Toy Story'),
  ('woody', 'animation', 'Woody', 'Toy Story'),
  ('simba', 'animation', 'Simba', 'Le Roi lion'),
  ('tom', 'animation', 'Tom', 'Tom et Jerry'),
  ('jerry', 'animation', 'Jerry', 'Tom et Jerry'),
  ('rick', 'animation', 'Rick', 'Rick et Morty'),
  ('peter-griffin', 'animation', 'Peter Griffin', 'Les Griffin'),
  ('garfield', 'animation', 'Garfield', 'Garfield'),
  ('titeuf', 'animation', 'Titeuf', 'Titeuf'),
  ('gru', 'animation', 'Gru', 'Moi, moche et méchant'),
  ('harry-potter', 'films', 'Harry Potter', 'Harry Potter'),
  ('hermione', 'films', 'Hermione', 'Harry Potter'),
  ('voldemort', 'films', 'Voldemort', 'Harry Potter'),
  ('dark-vador', 'films', 'Dark Vador', 'Star Wars'),
  ('yoda', 'films', 'Yoda', 'Star Wars'),
  ('jack-sparrow', 'films', 'Jack Sparrow', 'Pirates des Caraïbes'),
  ('james-bond', 'films', 'James Bond', 'James Bond'),
  ('indiana-jones', 'films', 'Indiana Jones', 'Indiana Jones'),
  ('gandalf', 'films', 'Gandalf', 'Le Seigneur des anneaux'),
  ('gollum', 'films', 'Gollum', 'Le Seigneur des anneaux'),
  ('terminator', 'films', 'Terminator', 'Terminator'),
  ('rocky', 'films', 'Rocky', 'Rocky'),
  ('walter-white', 'films', 'Walter White', 'Breaking Bad'),
  ('sherlock-holmes', 'films', 'Sherlock Holmes', 'Sherlock'),
  ('neo', 'films', 'Neo', 'Matrix'),
  ('onze', 'films', 'Onze', 'Stranger Things'),
  ('john-wick', 'films', 'John Wick', 'John Wick'),
  ('tony-montana', 'films', 'Tony Montana', 'Scarface'),
  ('jon-snow', 'films', 'Jon Snow', 'Game of Thrones'),
  ('mercredi-addams', 'films', 'Mercredi Addams', 'Mercredi'),
  ('le-professeur', 'films', 'Le Professeur', 'La Casa de papel'),
  ('forrest-gump', 'films', 'Forrest Gump', 'Forrest Gump')
on conflict (id) do update set theme = excluded.theme, nom = excluded.nom, univers = excluded.univers;

commit;

-- Sessions : l'étape « Point Barre » vérifie maintenant la nouvelle table.
do $$ declare d text := pg_get_functiondef('public.session_lancer_etape'::regproc); begin
  if position($q$v_jeu = 'point-barre' then exists(select 1 from public.tj_parties$q$ in d) > 0 then
    execute replace(d, $q$v_jeu = 'point-barre' then exists(select 1 from public.tj_parties$q$, $q$v_jeu = 'point-barre' then exists(select 1 from public.ptb_parties$q$);
  end if;
end $$;
