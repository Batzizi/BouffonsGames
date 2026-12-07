-- Téléphone dessiné (à la Gartic Phone) : chacun écrit une phrase, le suivant la dessine, le suivant décrit le dessin,
-- et ainsi de suite. À la fin, on découvre ensemble chaque chaîne, étape par étape.
-- Tout passe par public.telephone(action, code, options). Les phrases et dessins restent dans tl_etapes : chacun ne reçoit
-- que l'étape précédente de sa chaîne (public.telephone_moi), puis tout l'album à la fin (public.telephone_album).

create table public.tl_parties (
  id uuid primary key default gen_random_uuid(),
  code text not null unique,
  hote uuid not null references public.joueurs(id) on delete cascade,
  statut text not null default 'salon' check (statut in ('salon', 'ecrire', 'dessiner', 'decrire', 'album', 'finie')),
  reglages jsonb not null default '{"dessin": 90, "texte": 45}'::jsonb,
  joueurs jsonb not null default '[]'::jsonb,          -- [{id, pseudo, score}]
  ordre jsonb not null default '[]'::jsonb,             -- ordre des joueurs, fixé au lancement
  etape int not null default 0,                         -- étape en cours (0 = écrire)
  nb_etapes int not null default 0,
  rendus jsonb not null default '[]'::jsonb,            -- qui a déjà envoyé son étape
  album jsonb,                                          -- {chaine, etape} : où on en est dans la révélation
  fin_phase timestamptz,
  dernier_evenement text,
  numero int not null default 0,
  version int not null default 0,
  cree_le timestamptz not null default now(),
  maj_le timestamptz not null default now()
);
alter table public.tl_parties enable row level security;
create policy "Les joueurs connectés lisent les parties" on public.tl_parties for select to authenticated using (true);
alter table public.tl_parties replica identity full;
alter publication supabase_realtime add table public.tl_parties;

create table public.tl_etapes (
  partie_id uuid references public.tl_parties(id) on delete cascade,
  numero int not null,
  chaine int not null,
  etape int not null,
  auteur uuid not null,
  type text not null,                                   -- texte | dessin
  contenu text not null default '',
  cree_le timestamptz not null default now(),
  primary key (partie_id, numero, chaine, etape)
);
alter table public.tl_etapes enable row level security;

-- Type de l'étape : 0 = écrire, impaire = dessiner, paire = décrire.
create or replace function public.tl_type(k int) returns text language sql immutable set search_path = '' as $$
  select case when k % 2 = 1 then 'dessin' else 'texte' end
$$;
-- Quelle chaîne le joueur n°i (dans l'ordre) traite à l'étape k.
create or replace function public.tl_chaine(i int, k int, n int) returns int language sql immutable set search_path = '' as $$
  select ((i - k) % n + n) % n
$$;

create or replace function public.tl_lancer_etape(p public.tl_parties) returns public.tl_parties language plpgsql security definer set search_path = '' as $$
begin
  p.statut := case when p.etape = 0 then 'ecrire' when p.etape % 2 = 1 then 'dessiner' else 'decrire' end;
  p.rendus := '[]'::jsonb;
  p.fin_phase := now() + make_interval(secs => case when p.etape % 2 = 1 then coalesce((p.reglages->>'dessin')::int, 90) else coalesce((p.reglages->>'texte')::int, 45) end);
  p.dernier_evenement := case p.statut when 'ecrire' then 'Écrivez une phrase !' when 'dessiner' then 'Dessinez !' else 'Décrivez le dessin !' end;
  return p;
end $$;

-- Étape suivante (tout le monde a envoyé, ou le temps est écoulé). Les absents reçoivent une étape vide.
create or replace function public.tl_suite(p public.tl_parties) returns public.tl_parties language plpgsql security definer set search_path = '' as $$
declare n int := jsonb_array_length(p.ordre); i int;
begin
  for i in 0 .. n - 1 loop
    insert into public.tl_etapes (partie_id, numero, chaine, etape, auteur, type, contenu)
      values (p.id, p.numero, public.tl_chaine(i, p.etape, n), p.etape, (p.ordre->>i)::uuid, public.tl_type(p.etape), '')
      on conflict do nothing;
  end loop;
  p.etape := p.etape + 1;
  if p.etape >= p.nb_etapes then
    p.statut := 'album'; p.fin_phase := null; p.rendus := '[]'::jsonb;
    p.album := jsonb_build_object('chaine', 0, 'etape', 0);
    p.dernier_evenement := 'Place à l''album !';
    return p;
  end if;
  return public.tl_lancer_etape(p);
end $$;

create or replace function public.telephone(action text, p_code text default null, options jsonb default '{}')
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  moi uuid := auth.uid();
  mon_pseudo text;
  p public.tl_parties;
  code_vise text := upper(btrim(coalesce(p_code, '')));
  essai text; liste jsonb; moi_j jsonb; n int; i int; c text;
begin
  select pseudo into mon_pseudo from public.joueurs where id = moi;
  if moi is null or mon_pseudo is null then raise exception 'Choisis d''abord ton pseudo.'; end if;

  if action = 'creer' then
    -- Ménage : les dessins des parties de plus d'un jour ne servent plus.
    delete from public.tl_etapes where cree_le < now() - interval '1 day';
    loop
      essai := '';
      for k in 1..4 loop essai := essai || substr('ABCDEFGHJKLMNPQRSTUVWXYZ', 1 + floor(random() * 24)::int, 1); end loop;
      begin
        insert into public.tl_parties (code, hote, joueurs, dernier_evenement)
          values (essai, moi, jsonb_build_array(jsonb_build_object('id', moi, 'pseudo', mon_pseudo, 'score', 0)), mon_pseudo || ' a créé la partie.')
          returning * into p;
        exit;
      exception when unique_violation then null;
      end;
    end loop;
    return to_jsonb(p);
  end if;

  select * into p from public.tl_parties where code = code_vise order by (statut = 'salon') desc, maj_le desc limit 1 for update;
  if not found then raise exception 'Aucune partie avec ce code.'; end if;
  select j into moi_j from jsonb_array_elements(p.joueurs) j where j->>'id' = moi::text;

  if action = 'rejoindre' then
    if moi_j is not null then return to_jsonb(p); end if;
    if p.statut <> 'salon' then raise exception 'La partie a déjà commencé.'; end if;
    if jsonb_array_length(p.joueurs) >= 12 then raise exception 'La partie est pleine (12 joueurs).'; end if;
    p.joueurs := p.joueurs || jsonb_build_object('id', moi, 'pseudo', mon_pseudo, 'score', 0);
    p.dernier_evenement := mon_pseudo || ' a rejoint.';

  elsif moi_j is null then
    raise exception 'Tu ne joues pas dans cette partie.';

  elsif action = 'quitter' then
    if p.statut not in ('salon', 'finie') then raise exception 'On ne quitte pas une partie en cours.'; end if;
    select coalesce(jsonb_agg(j order by o), '[]'::jsonb) into liste from jsonb_array_elements(p.joueurs) with ordinality as x(j, o) where j->>'id' <> moi::text;
    if jsonb_array_length(liste) = 0 then delete from public.tl_parties where id = p.id; return '{}'::jsonb; end if;
    p.joueurs := liste;
    if p.hote = moi then p.hote := (liste->0->>'id')::uuid; end if;
    p.dernier_evenement := mon_pseudo || ' est parti.';

  elsif action = 'configurer' then
    if p.hote <> moi or p.statut <> 'salon' then raise exception 'Seul l''hôte règle la partie.'; end if;
    p.reglages := jsonb_build_object(
      'dessin', case when (options->>'dessin')::int in (60, 90, 120, 180) then (options->>'dessin')::int else coalesce((p.reglages->>'dessin')::int, 90) end,
      'texte', case when (options->>'texte')::int in (30, 45, 60, 90) then (options->>'texte')::int else coalesce((p.reglages->>'texte')::int, 45) end);

  elsif action in ('lancer', 'rejouer') then
    if p.hote <> moi then raise exception 'Seul l''hôte peut lancer.'; end if;
    if action = 'rejouer' then
      if p.statut <> 'finie' then raise exception 'La partie n''est pas finie.'; end if;
      p.statut := 'salon'; p.etape := 0; p.nb_etapes := 0; p.rendus := '[]'::jsonb; p.album := null; p.fin_phase := null;
      p.dernier_evenement := 'Nouvelle partie : en attente de l''hôte.';
    else
      if p.statut <> 'salon' then raise exception 'La partie est déjà lancée.'; end if;
      n := jsonb_array_length(p.joueurs);
      if n < 3 then raise exception 'Il faut au moins 3 joueurs.'; end if;
      select jsonb_agg(j->>'id' order by random()) into p.ordre from jsonb_array_elements(p.joueurs) j;
      -- Chaque chaîne passe par tout le monde (8 étapes au maximum, et un nombre impair pour finir sur une phrase).
      p.nb_etapes := least(n, 9);
      if p.nb_etapes % 2 = 0 then p.nb_etapes := p.nb_etapes - 1; end if;
      p.numero := p.numero + 1; p.etape := 0; p.album := null;
      p := public.tl_lancer_etape(p);
    end if;

  elsif action = 'envoyer' then
    if p.statut not in ('ecrire', 'dessiner', 'decrire') then raise exception 'Trop tard !'; end if;
    if now() > p.fin_phase + interval '3 seconds' then raise exception 'Trop tard !'; end if;
    select (o - 1)::int into i from jsonb_array_elements_text(p.ordre) with ordinality as x(id, o) where id = moi::text;
    if i is null then raise exception 'Tu ne joues pas dans cette partie.'; end if;
    n := jsonb_array_length(p.ordre);
    c := coalesce(options->>'contenu', '');
    if public.tl_type(p.etape) = 'texte' then
      c := left(btrim(regexp_replace(c, '\s+', ' ', 'g')), 120);
    elsif c <> '' and (c !~ '^data:image/(webp|png|jpeg);base64,' or length(c) > 400000) then
      raise exception 'Dessin trop lourd.';
    end if;
    insert into public.tl_etapes (partie_id, numero, chaine, etape, auteur, type, contenu)
      values (p.id, p.numero, public.tl_chaine(i, p.etape, n), p.etape, moi, public.tl_type(p.etape), c)
      on conflict (partie_id, numero, chaine, etape) do update set contenu = excluded.contenu, cree_le = now();
    if not p.rendus @> jsonb_build_array(moi::text) then p.rendus := p.rendus || to_jsonb(moi::text); end if;
    if jsonb_array_length(p.rendus) >= n then p := public.tl_suite(p); end if;

  elsif action = 'suivant' then
    -- Album : l'hôte fait avancer la révélation pour tout le monde.
    if p.statut <> 'album' then return to_jsonb(p); end if;
    if p.hote <> moi then raise exception 'C''est l''hôte qui fait défiler l''album.'; end if;
    if (p.album->>'etape')::int + 1 < p.nb_etapes then
      p.album := jsonb_set(p.album, '{etape}', to_jsonb((p.album->>'etape')::int + 1));
    elsif (p.album->>'chaine')::int + 1 < jsonb_array_length(p.ordre) then
      p.album := jsonb_build_object('chaine', (p.album->>'chaine')::int + 1, 'etape', 0);
    else
      p.statut := 'finie';
      p.dernier_evenement := 'Fin de l''album !';
    end if;

  elsif action = 'temps' then
    if p.statut not in ('ecrire', 'dessiner', 'decrire') or now() < p.fin_phase + interval '3 seconds' then return to_jsonb(p); end if;
    p := public.tl_suite(p);

  else
    raise exception 'Action inconnue.';
  end if;

  update public.tl_parties set
    hote = p.hote, statut = p.statut, reglages = p.reglages, joueurs = p.joueurs, ordre = p.ordre, etape = p.etape, nb_etapes = p.nb_etapes,
    rendus = p.rendus, album = p.album, fin_phase = p.fin_phase, dernier_evenement = p.dernier_evenement, numero = p.numero,
    version = p.version + 1, maj_le = now()
  where id = p.id returning * into p;
  return to_jsonb(p);
end $$;

-- Mon étape : ce que je dois dessiner ou décrire (l'étape précédente de ma chaîne), et si j'ai déjà envoyé.
create or replace function public.telephone_moi(p_id uuid) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare moi uuid := auth.uid(); p public.tl_parties; i int; n int; ch int; prec public.tl_etapes; mien public.tl_etapes;
begin
  select * into p from public.tl_parties where id = p_id;
  if p.id is null or p.statut not in ('ecrire', 'dessiner', 'decrire') then return null; end if;
  select (o - 1)::int into i from jsonb_array_elements_text(p.ordre) with ordinality as x(id, o) where id = moi::text;
  if i is null then return null; end if;
  n := jsonb_array_length(p.ordre);
  ch := public.tl_chaine(i, p.etape, n);
  select * into prec from public.tl_etapes where partie_id = p.id and numero = p.numero and chaine = ch and etape = p.etape - 1;
  select * into mien from public.tl_etapes where partie_id = p.id and numero = p.numero and chaine = ch and etape = p.etape;
  return jsonb_build_object('etape', p.etape, 'chaine', ch, 'type', public.tl_type(p.etape),
    'precedent', case when prec.partie_id is null then null else jsonb_build_object('type', prec.type, 'contenu', prec.contenu) end,
    'mien', mien.contenu);
end $$;

-- L'album complet, seulement une fois la partie dans l'album (ou finie).
create or replace function public.telephone_album(p_id uuid) returns jsonb language sql stable security definer set search_path = '' as $$
  select coalesce(jsonb_agg(jsonb_build_object('chaine', e.chaine, 'etape', e.etape, 'auteur', e.auteur, 'type', e.type, 'contenu', e.contenu)
    order by e.chaine, e.etape), '[]'::jsonb)
  from public.tl_etapes e join public.tl_parties p on p.id = e.partie_id and e.numero = p.numero
  where e.partie_id = p_id and p.statut in ('album', 'finie')
    and p.joueurs @> jsonb_build_array(jsonb_build_object('id', (select auth.uid())::text))
$$;

revoke all on function public.telephone(text, text, jsonb), public.telephone_moi(uuid), public.telephone_album(uuid) from public, anon;
grant execute on function public.telephone(text, text, jsonb), public.telephone_moi(uuid), public.telephone_album(uuid) to authenticated;
revoke all on function public.tl_lancer_etape(public.tl_parties), public.tl_suite(public.tl_parties) from public, anon, authenticated;
