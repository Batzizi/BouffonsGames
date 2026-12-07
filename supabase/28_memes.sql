-- Mèmes (à la Make It Meme) : chacun reçoit un modèle de mème et écrit la légende la plus drôle possible.
-- Ensuite tout le monde vote (anonymement) pour son préféré : 100 points par vote. Le meilleur total gagne.
-- Tout passe par public.memes(action, code, options). Les légendes restent dans me_creations jusqu'au vote,
-- et l'auteur de chaque mème n'est dévoilé qu'aux résultats. Les images viennent de i.imgflip.com.

create table public.me_modeles (
  id text primary key,          -- code imgflip (l'image est https://i.imgflip.com/<id>.<ext>)
  url text not null,
  nom text not null,
  largeur int not null,
  hauteur int not null,
  zones text not null default 'haut-bas'    -- haut-bas | drake | trois | cerveau | gru
);
alter table public.me_modeles enable row level security;
create policy "Tout joueur connecté voit les modèles" on public.me_modeles for select to authenticated using (true);

create table public.me_parties (
  id uuid primary key default gen_random_uuid(),
  code text not null unique,
  hote uuid not null references public.joueurs(id) on delete cascade,
  statut text not null default 'salon' check (statut in ('salon', 'creation', 'vote', 'resultats', 'finie')),
  reglages jsonb not null default '{"manches": 3, "secondes": 90}'::jsonb,
  joueurs jsonb not null default '[]'::jsonb,          -- [{id, pseudo, score, gagne}]
  manche int not null default 0,
  modeles jsonb not null default '{}'::jsonb,           -- création : {joueur: id du modèle}
  relances jsonb not null default '{}'::jsonb,          -- {joueur: nombre de changements de modèle}
  rendus jsonb not null default '[]'::jsonb,            -- création : qui a fini ; vote : qui a voté
  memes jsonb not null default '[]'::jsonb,             -- vote : [{modele, textes}] dans un ordre mélangé, sans l'auteur
  votes jsonb not null default '{}'::jsonb,             -- {votant: n° du mème}
  resultat jsonb,                                       -- résultats : {auteurs: [...], voix: [...], points: {joueur: pts}}
  historique jsonb not null default '[]'::jsonb,        -- meilleur mème de chaque manche
  fin_phase timestamptz,
  dernier_evenement text,
  numero int not null default 0,
  version int not null default 0,
  cree_le timestamptz not null default now(),
  maj_le timestamptz not null default now()
);
alter table public.me_parties enable row level security;
create policy "Les joueurs connectés lisent les parties" on public.me_parties for select to authenticated using (true);
alter table public.me_parties replica identity full;
alter publication supabase_realtime add table public.me_parties;

create table public.me_creations (
  partie_id uuid references public.me_parties(id) on delete cascade,
  manche int not null,
  joueur uuid not null,
  modele text not null,
  textes jsonb not null default '[]'::jsonb,
  rang int,                                             -- position dans la liste du vote
  primary key (partie_id, manche, joueur)
);
alter table public.me_creations enable row level security;

-- Un modèle au hasard, pas déjà utilisé dans la partie si possible.
create or replace function public.me_tirer(p public.me_parties, sauf text default null) returns text language sql volatile security definer set search_path = '' as $$
  select id from public.me_modeles m
  order by (exists (select 1 from public.me_creations c where c.partie_id = p.id and c.modele = m.id)
            or exists (select 1 from jsonb_each_text(p.modeles) e where e.value = m.id) or m.id is not distinct from sauf), random()
  limit 1
$$;

create or replace function public.me_nouvelle_manche(p public.me_parties) returns public.me_parties language plpgsql security definer set search_path = '' as $$
declare j jsonb;
begin
  p.manche := p.manche + 1;
  p.statut := 'creation'; p.modeles := '{}'::jsonb; p.relances := '{}'::jsonb; p.rendus := '[]'::jsonb;
  p.memes := '[]'::jsonb; p.votes := '{}'::jsonb; p.resultat := null;
  for j in select * from jsonb_array_elements(p.joueurs) loop
    p.modeles := p.modeles || jsonb_build_object(j->>'id', public.me_tirer(p));
  end loop;
  p.fin_phase := now() + make_interval(secs => coalesce((p.reglages->>'secondes')::int, 90));
  p.dernier_evenement := 'Manche ' || p.manche || ' : à vos légendes !';
  return p;
end $$;

-- Fin de la création : les mèmes (même vides) passent au vote, dans un ordre mélangé.
create or replace function public.me_vers_vote(p public.me_parties) returns public.me_parties language plpgsql security definer set search_path = '' as $$
begin
  insert into public.me_creations (partie_id, manche, joueur, modele, textes)
    select p.id, p.manche, (e.key)::uuid, e.value, '[]'::jsonb from jsonb_each_text(p.modeles) e
    on conflict (partie_id, manche, joueur) do nothing;
  update public.me_creations c set rang = t.r - 1 from (
    select joueur, row_number() over (order by random()) r from public.me_creations where partie_id = p.id and manche = p.manche) t
  where c.partie_id = p.id and c.manche = p.manche and c.joueur = t.joueur;
  select coalesce(jsonb_agg(jsonb_build_object('modele', modele, 'textes', textes) order by rang), '[]'::jsonb) into p.memes
    from public.me_creations where partie_id = p.id and manche = p.manche;
  p.statut := 'vote'; p.rendus := '[]'::jsonb; p.votes := '{}'::jsonb;
  p.fin_phase := now() + make_interval(secs => least(90, 20 + 6 * jsonb_array_length(p.memes)));
  p.dernier_evenement := 'Votez pour le meilleur mème !';
  return p;
end $$;

-- Fin du vote : 100 points par vote reçu.
create or replace function public.me_compter(p public.me_parties) returns public.me_parties language plpgsql security definer set search_path = '' as $$
declare auteurs jsonb; voix jsonb; points jsonb := '{}'::jsonb; meilleur int; idx int;
begin
  select jsonb_agg(joueur order by rang) into auteurs from public.me_creations where partie_id = p.id and manche = p.manche;
  select jsonb_agg((select count(*) from jsonb_each_text(p.votes) v where v.value::int = i) order by i) into voix
    from generate_series(0, jsonb_array_length(auteurs) - 1) i;
  for idx in 0 .. jsonb_array_length(auteurs) - 1 loop
    points := points || jsonb_build_object(auteurs->>idx, 100 * (voix->>idx)::int);
  end loop;
  select jsonb_agg(j || jsonb_build_object('score', coalesce((j->>'score')::int, 0) + coalesce((points->>(j->>'id'))::int, 0)) order by o)
    into p.joueurs from jsonb_array_elements(p.joueurs) with ordinality as x(j, o);
  p.resultat := jsonb_build_object('auteurs', auteurs, 'voix', voix, 'points', points);
  -- Le mème le plus voté de la manche part dans l'historique (pour la fin).
  select max((v #>> '{}')::int) into meilleur from jsonb_array_elements(voix) v;
  if meilleur > 0 then
    select (o - 1)::int into idx from jsonb_array_elements(voix) with ordinality as x(v, o) where (v #>> '{}')::int = meilleur order by random() limit 1;
    p.historique := p.historique || jsonb_build_object('manche', p.manche, 'meme', p.memes->idx, 'auteur', auteurs->>idx, 'voix', meilleur);
  end if;
  p.statut := 'resultats';
  p.fin_phase := now() + interval '10 seconds';
  p.dernier_evenement := 'Manche ' || p.manche || ' : résultats !';
  return p;
end $$;

create or replace function public.memes(action text, p_code text default null, options jsonb default '{}')
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  moi uuid := auth.uid();
  mon_pseudo text;
  p public.me_parties;
  code_vise text := upper(btrim(coalesce(p_code, '')));
  essai text; liste jsonb; moi_j jsonb; n int; idx int; meilleur int; textes jsonb; mien int;
begin
  select pseudo into mon_pseudo from public.joueurs where id = moi;
  if moi is null or mon_pseudo is null then raise exception 'Choisis d''abord ton pseudo.'; end if;

  if action = 'creer' then
    loop
      essai := '';
      for k in 1..4 loop essai := essai || substr('ABCDEFGHJKLMNPQRSTUVWXYZ', 1 + floor(random() * 24)::int, 1); end loop;
      begin
        insert into public.me_parties (code, hote, joueurs, dernier_evenement)
          values (essai, moi, jsonb_build_array(jsonb_build_object('id', moi, 'pseudo', mon_pseudo, 'score', 0)), mon_pseudo || ' a créé la partie.')
          returning * into p;
        exit;
      exception when unique_violation then null;
      end;
    end loop;
    return to_jsonb(p);
  end if;

  select * into p from public.me_parties where code = code_vise order by (statut = 'salon') desc, maj_le desc limit 1 for update;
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
    if jsonb_array_length(liste) = 0 then delete from public.me_parties where id = p.id; return '{}'::jsonb; end if;
    p.joueurs := liste;
    if p.hote = moi then p.hote := (liste->0->>'id')::uuid; end if;
    p.dernier_evenement := mon_pseudo || ' est parti.';

  elsif action = 'configurer' then
    if p.hote <> moi or p.statut <> 'salon' then raise exception 'Seul l''hôte règle la partie.'; end if;
    p.reglages := jsonb_build_object(
      'manches', case when (options->>'manches')::int in (2, 3, 4, 5) then (options->>'manches')::int else coalesce((p.reglages->>'manches')::int, 3) end,
      'secondes', case when (options->>'secondes')::int in (60, 90, 120) then (options->>'secondes')::int else coalesce((p.reglages->>'secondes')::int, 90) end);

  elsif action in ('lancer', 'rejouer') then
    if p.hote <> moi then raise exception 'Seul l''hôte peut lancer.'; end if;
    if action = 'rejouer' then
      if p.statut <> 'finie' then raise exception 'La partie n''est pas finie.'; end if;
      select jsonb_agg(jsonb_build_object('id', j->>'id', 'pseudo', j->>'pseudo', 'score', 0) order by o) into p.joueurs
        from jsonb_array_elements(p.joueurs) with ordinality as x(j, o);
      p.statut := 'salon'; p.manche := 0; p.historique := '[]'::jsonb; p.memes := '[]'::jsonb; p.resultat := null; p.fin_phase := null;
      p.modeles := '{}'::jsonb; p.votes := '{}'::jsonb; p.rendus := '[]'::jsonb;
      p.dernier_evenement := 'Nouvelle partie : en attente de l''hôte.';
    else
      if p.statut <> 'salon' then raise exception 'La partie est déjà lancée.'; end if;
      if jsonb_array_length(p.joueurs) < 3 then raise exception 'Il faut au moins 3 joueurs.'; end if;
      delete from public.me_creations where partie_id = p.id;
      select jsonb_agg(jsonb_build_object('id', j->>'id', 'pseudo', j->>'pseudo', 'score', 0) order by o) into p.joueurs
        from jsonb_array_elements(p.joueurs) with ordinality as x(j, o);
      p.numero := p.numero + 1; p.manche := 0; p.historique := '[]'::jsonb;
      p := public.me_nouvelle_manche(p);
    end if;

  elsif action = 'changer' then
    -- Un autre modèle (2 fois par manche), tant qu'on n'a pas validé.
    if p.statut <> 'creation' then raise exception 'Trop tard !'; end if;
    if coalesce((p.relances->>moi::text)::int, 0) >= 2 then raise exception 'Plus de changement possible cette manche.'; end if;
    p.modeles := jsonb_set(p.modeles, array[moi::text], to_jsonb(public.me_tirer(p, p.modeles->>moi::text)));
    p.relances := jsonb_set(p.relances, array[moi::text], to_jsonb(coalesce((p.relances->>moi::text)::int, 0) + 1));
    select coalesce(jsonb_agg(x), '[]'::jsonb) into p.rendus from jsonb_array_elements(p.rendus) x where x <> to_jsonb(moi::text);
    delete from public.me_creations where partie_id = p.id and manche = p.manche and joueur = moi;

  elsif action = 'ecrire' then
    if p.statut <> 'creation' or now() > p.fin_phase + interval '3 seconds' then raise exception 'Trop tard !'; end if;
    select coalesce(jsonb_agg(left(btrim(coalesce(x, '')), 90) order by o), '[]'::jsonb) into textes
      from jsonb_array_elements_text(coalesce(options->'textes', '[]'::jsonb)) with ordinality as t(x, o) where o <= 4;
    insert into public.me_creations (partie_id, manche, joueur, modele, textes) values (p.id, p.manche, moi, p.modeles->>moi::text, textes)
      on conflict (partie_id, manche, joueur) do update set textes = excluded.textes, modele = excluded.modele;
    if coalesce((options->>'fini')::boolean, true) then
      if not p.rendus @> jsonb_build_array(moi::text) then p.rendus := p.rendus || to_jsonb(moi::text); end if;
    else
      select coalesce(jsonb_agg(x), '[]'::jsonb) into p.rendus from jsonb_array_elements(p.rendus) x where x <> to_jsonb(moi::text);
    end if;
    if jsonb_array_length(p.rendus) >= jsonb_array_length(p.joueurs) then p := public.me_vers_vote(p); end if;

  elsif action = 'voter' then
    if p.statut <> 'vote' then raise exception 'Le vote est terminé.'; end if;
    idx := (options->>'meme')::int;
    if idx is null or idx < 0 or idx >= jsonb_array_length(p.memes) then raise exception 'Vote impossible.'; end if;
    select rang into mien from public.me_creations where partie_id = p.id and manche = p.manche and joueur = moi;
    if mien = idx then raise exception 'Pas pour ton propre mème !'; end if;
    p.votes := jsonb_set(p.votes, array[moi::text], to_jsonb(idx));
    if (select count(*) from jsonb_each(p.votes)) >= jsonb_array_length(p.joueurs) then p := public.me_compter(p); end if;

  elsif action = 'temps' then
    if p.fin_phase is null or now() < p.fin_phase + interval '2 seconds' then return to_jsonb(p); end if;
    if p.statut = 'creation' then p := public.me_vers_vote(p);
    elsif p.statut = 'vote' then p := public.me_compter(p);
    elsif p.statut = 'resultats' then
      if p.manche >= coalesce((p.reglages->>'manches')::int, 3) then
        select max((j->>'score')::int) into meilleur from jsonb_array_elements(p.joueurs) j;
        select jsonb_agg(j || jsonb_build_object('gagne', meilleur > 0 and (j->>'score')::int = meilleur) order by o) into p.joueurs
          from jsonb_array_elements(p.joueurs) with ordinality as x(j, o);
        p.statut := 'finie'; p.fin_phase := null;
        p.dernier_evenement := 'Partie terminée !';
      else
        p := public.me_nouvelle_manche(p);
      end if;
    else
      return to_jsonb(p);
    end if;

  else
    raise exception 'Action inconnue.';
  end if;

  update public.me_parties set
    hote = p.hote, statut = p.statut, reglages = p.reglages, joueurs = p.joueurs, manche = p.manche, modeles = p.modeles, relances = p.relances,
    rendus = p.rendus, memes = p.memes, votes = p.votes, resultat = p.resultat, historique = p.historique, fin_phase = p.fin_phase,
    dernier_evenement = p.dernier_evenement, numero = p.numero, version = p.version + 1, maj_le = now()
  where id = p.id returning * into p;
  return to_jsonb(p);
end $$;

-- Mon mème de la manche : mes légendes (pour les retrouver après un rechargement) et sa place dans le vote.
create or replace function public.memes_moi(p_id uuid) returns jsonb language sql stable security definer set search_path = '' as $$
  select jsonb_build_object('textes', c.textes, 'rang', c.rang, 'modele', c.modele)
  from public.me_creations c join public.me_parties p on p.id = c.partie_id and c.manche = p.manche
  where c.partie_id = p_id and c.joueur = (select auth.uid())
$$;

revoke all on function public.memes(text, text, jsonb), public.memes_moi(uuid) from public, anon;
grant execute on function public.memes(text, text, jsonb), public.memes_moi(uuid) to authenticated;
revoke all on function public.me_tirer(public.me_parties, text), public.me_nouvelle_manche(public.me_parties),
  public.me_vers_vote(public.me_parties), public.me_compter(public.me_parties) from public, anon, authenticated;

insert into public.me_modeles (id, url, nom, largeur, hauteur, zones) values
('30b1gx','https://i.imgflip.com/30b1gx.jpg','Drake',1200,1200,'drake'),
('1iruch','https://i.imgflip.com/1iruch.jpg','Drake (vide)',717,717,'drake'),
('1g8my4','https://i.imgflip.com/1g8my4.jpg','Les deux boutons',600,908,'haut-bas'),
('1ur9b0','https://i.imgflip.com/1ur9b0.jpg','Le copain distrait',1200,800,'haut-bas'),
('3lmzyx','https://i.imgflip.com/3lmzyx.jpg','UNO : pioche 25 cartes',500,494,'haut-bas'),
('46e43q','https://i.imgflip.com/46e43q.png','Ça l''a toujours été',960,540,'haut-bas'),
('5c7lwq','https://i.imgflip.com/5c7lwq.png','Anakin et Padmé',768,768,'haut-bas'),
('22bdq6','https://i.imgflip.com/22bdq6.jpg','La sortie d''autoroute',804,767,'haut-bas'),
('26jxvz','https://i.imgflip.com/26jxvz.jpg','Le plan de Gru',700,449,'gru'),
('28j0te','https://i.imgflip.com/28j0te.jpg','La poignée de main',900,645,'haut-bas'),
('23ls','https://i.imgflip.com/23ls.jpg','La fille et l''incendie',500,375,'haut-bas'),
('261o3j','https://i.imgflip.com/261o3j.jpg','Le ballon qui s''envole',761,1024,'haut-bas'),
('1c1uej','https://i.imgflip.com/1c1uej.jpg','Pablo triste',720,709,'haut-bas'),
('2fm6x','https://i.imgflip.com/2fm6x.jpg','Le squelette qui attend',298,403,'haut-bas'),
('1ihzfe','https://i.imgflip.com/1ihzfe.jpg','Des X partout',2118,1440,'haut-bas'),
('54hjww','https://i.imgflip.com/54hjww.jpg','Offre d''échange',607,794,'haut-bas'),
('3oevdk','https://i.imgflip.com/3oevdk.jpg','Je vous demande encore',750,750,'haut-bas'),
('345v97','https://i.imgflip.com/345v97.jpg','La femme qui crie sur le chat',680,438,'haut-bas'),
('24y43o','https://i.imgflip.com/24y43o.jpg','Change d''avis',482,361,'haut-bas'),
('21uy0f','https://i.imgflip.com/21uy0f.jpg','Vous en avez encore ?',600,471,'haut-bas'),
('9ehk','https://i.imgflip.com/9ehk.jpg','La gifle de Batman',400,387,'haut-bas'),
('1bij','https://i.imgflip.com/1bij.jpg','On ne fait pas simplement',568,335,'haut-bas'),
('145qvv','https://i.imgflip.com/145qvv.jpg','Carlo à la fenêtre',598,420,'haut-bas'),
('1otk96','https://i.imgflip.com/1otk96.jpg','Bob l''éponge moqueur',502,353,'haut-bas'),
('1o00in','https://i.imgflip.com/1o00in.jpg','C''est un pigeon ?',1587,1425,'haut-bas'),
('26am','https://i.imgflip.com/26am.jpg','Les aliens',500,437,'haut-bas'),
('8d317n','https://i.imgflip.com/8d317n.png','Du grand cinéma',936,725,'haut-bas'),
('1jwhww','https://i.imgflip.com/1jwhww.jpg','Le cerveau qui grandit',857,1202,'cerveau'),
('1b42wl','https://i.imgflip.com/1b42wl.jpg','La chute à vélo',500,680,'haut-bas'),
('2xscjb','https://i.imgflip.com/2xscjb.png','Vous êtes payés ?',520,358,'haut-bas'),
('43a45p','https://i.imgflip.com/43a45p.png','Doge musclé contre Cheems',937,720,'haut-bas'),
('2za3u1','https://i.imgflip.com/2za3u1.jpg','C''est la même image',1363,1524,'haut-bas'),
('gtj5t','https://i.imgflip.com/gtj5t.jpg','Oprah : vous avez tous',620,465,'haut-bas'),
('2ybua0','https://i.imgflip.com/2ybua0.png','Winnie en smoking',800,582,'drake'),
('wxica','https://i.imgflip.com/wxica.jpg','Tout va bien',580,282,'haut-bas'),
('64sz4u','https://i.imgflip.com/64sz4u.png','Megamind qui regarde',540,540,'haut-bas'),
('gk5el','https://i.imgflip.com/gk5el.jpg','Harold qui cache sa douleur',480,601,'haut-bas'),
('4pn1an','https://i.imgflip.com/4pn1an.png','Ils ne savent pas',671,673,'haut-bas'),
('1h7in3','https://i.imgflip.com/1h7in3.jpg','Réfléchis bien',702,395,'haut-bas'),
('1tl71a','https://i.imgflip.com/1tl71a.jpg','Il pense à une autre',1654,930,'haut-bas'),
('2gnnjh','https://i.imgflip.com/2gnnjh.jpg','La marionnette singe',923,768,'haut-bas'),
('38el31','https://i.imgflip.com/38el31.jpg','Le clown qui se maquille',750,798,'cerveau'),
('5v6gwj','https://i.imgflip.com/5v6gwj.jpg','Deux gars dans le bus',762,675,'haut-bas'),
('3eqjd8','https://i.imgflip.com/3eqjd8.jpg','Trois Spider-Man',600,551,'haut-bas'),
('3i7p','https://i.imgflip.com/3i7p.jpg','Bob l''éponge imagination',500,366,'haut-bas'),
('1bip','https://i.imgflip.com/1bip.jpg','Pas de chance Brian',475,562,'haut-bas'),
('1e7ql7','https://i.imgflip.com/1e7ql7.jpg','Kermit maléfique',700,325,'haut-bas'),
('29v4rt','https://i.imgflip.com/29v4rt.jpg','Amitié terminée',800,600,'haut-bas'),
('m78d','https://i.imgflip.com/m78d.jpg','La réunion',500,649,'haut-bas'),
('2reqtg','https://i.imgflip.com/2reqtg.png','Le scotch magique',510,572,'haut-bas'),
('1nck6k','https://i.imgflip.com/1nck6k.jpg','Shaq qui dort',640,631,'drake'),
('24zoa8','https://i.imgflip.com/24zoa8.jpg','Non… Oui',429,343,'drake'),
('3qqcim','https://i.imgflip.com/3qqcim.png','Panique, calme, panique',640,881,'trois'),
('2kbn1e','https://i.imgflip.com/2kbn1e.jpg','Pikachu surpris',1893,1893,'haut-bas'),
('1tkjq9','https://i.imgflip.com/1tkjq9.jpg','Spider-Man qui pointe',800,450,'haut-bas'),
('1bhw','https://i.imgflip.com/1bhw.jpg','Mamie découvre Internet',640,480,'haut-bas'),
('1qg8fp','https://i.imgflip.com/1qg8fp.jpg','La Mort frappe à la porte',500,312,'haut-bas'),
('27qxmb','https://i.imgflip.com/27qxmb.jpg','Moi aussi je suis un scientifique',1200,600,'haut-bas'),
('1bgw','https://i.imgflip.com/1bgw.jpg','Fry qui doute',552,414,'haut-bas'),
('21tqf4','https://i.imgflip.com/21tqf4.jpg','Le parchemin de vérité',1280,1236,'haut-bas'),
('39t1o','https://i.imgflip.com/39t1o.jpg','Leo qui trinque',600,400,'haut-bas'),
('9sw43','https://i.imgflip.com/9sw43.jpg','Mais ça ne me regarde pas',600,600,'haut-bas'),
('hlmst','https://i.imgflip.com/hlmst.jpg','Le capitaine maintenant',478,350,'haut-bas'),
('grr','https://i.imgflip.com/grr.jpg','The Rock au volant',568,700,'haut-bas'),
('4acd7j','https://i.imgflip.com/4acd7j.png','Leo qui rigole',470,470,'haut-bas'),
('2eeunw','https://i.imgflip.com/2eeunw.jpg','Le masque de Scooby-Doo',720,960,'haut-bas'),
('1yxkcp','https://i.imgflip.com/1yxkcp.jpg','Le bouton',600,446,'haut-bas'),
('8tw3vb','https://i.imgflip.com/8tw3vb.png','La courbe en cloche',675,499,'haut-bas')
on conflict (id) do nothing;
