begin;

create schema chrono_mots;
revoke all on schema chrono_mots from public, anon, authenticated;

create table chrono_mots.cartes (
  id integer generated always as identity primary key,
  theme text not null,
  mot text unique not null,
  alias text[] not null default '{}'
);

create table chrono_mots.salons (
  code text primary key,
  hote uuid not null,
  mode integer not null default 2 check (mode in (2, 4)),
  themes text[] not null default array['Football', 'Manga et Anime', 'Objets du quotidien', 'League of Legends'],
  taille integer not null default 20 check (taille in (20, 30, 40, 50)),
  phase text not null default 'salon',
  manche integer not null default 1,
  tour integer not null default 0,
  echeance timestamptz,
  paquet integer[] not null default '{}',
  pile integer[] not null default '{}',
  scores integer[] not null default array[0, 0, 0, 0],
  version integer not null default 0,
  evenement text not null default '',
  activite timestamptz not null default clock_timestamp()
);

create table chrono_mots.joueurs (
  code text references chrono_mots.salons on delete cascade,
  id uuid references public.joueurs on delete cascade,
  place integer not null check (place between 0 and 3),
  vu timestamptz not null default clock_timestamp(),
  dernier_essai timestamptz,
  primary key (code, id),
  unique (code, place) deferrable
);

alter table chrono_mots.cartes enable row level security;
alter table chrono_mots.salons enable row level security;
alter table chrono_mots.joueurs enable row level security;

-- Le flux Realtime ne transporte qu'un signal. Chaque client relit sa propre vue.
create table public.chrono_mots_signaux (
  code text primary key references chrono_mots.salons on delete cascade,
  version integer not null
);
alter table public.chrono_mots_signaux enable row level security;
revoke all on public.chrono_mots_signaux from public, anon, authenticated;
grant select on public.chrono_mots_signaux to authenticated;

create function chrono_mots.est_membre(salon text)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select from chrono_mots.joueurs where code = salon and id = auth.uid())
$$;
revoke all on function chrono_mots.est_membre(text) from public;
grant execute on function chrono_mots.est_membre(text) to authenticated;
create policy chrono_mots_membres on public.chrono_mots_signaux for select to authenticated
  using (chrono_mots.est_membre(code));

create function chrono_mots.signaler()
returns trigger language plpgsql set search_path = '' as $$
begin
  if tg_op = 'INSERT' or new.version <> old.version then
    insert into public.chrono_mots_signaux values (new.code, new.version)
      on conflict (code) do update set version = excluded.version;
  end if;
  return new;
end
$$;
create trigger chrono_mots_signal after insert or update of version on chrono_mots.salons
  for each row execute function chrono_mots.signaler();
alter publication supabase_realtime add table public.chrono_mots_signaux;

create function chrono_mots.normaliser(texte text)
returns text language sql immutable strict set search_path = '' as $$
  select regexp_replace(
    translate(lower(replace(replace(normalize(texte, NFC), 'œ', 'oe'), 'Œ', 'oe')),
      'àáâäãåçéèêëíìîïñóòôöõúùûüýÿ', 'aaaaaaceeeeiiiinooooouuuuyy'),
    '[^a-z0-9]', '', 'g')
$$;

-- Un seul point d'entrée authentifié. Les écritures et le changement de carte
-- sont sérialisés par le verrou du salon. La réponse ne contient jamais la pile.
create function public.chrono_mots_partie(action text, salon text default null, options jsonb default '{}')
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  moi uuid := auth.uid();
  s chrono_mots.salons%rowtype;
  c chrono_mots.cartes%rowtype;
  instant timestamptz;
  code_vise text := upper(btrim(salon));
  participants jsonb;
  place_libre integer;
  place_cible integer;
  equipe integer;
  indice integer;
  guide uuid;
  repondant uuid;
  bonne boolean := false;
  changement_joueurs boolean := false;
  themes_selection text[];
  code_essai text;
begin
  if moi is null or not exists (select from public.joueurs where id = moi) then
    raise exception 'Connecte-toi pour jouer.';
  end if;

  if action = 'creer' then
    -- Le verrou par compte borne les créations concurrentes et les salons abandonnés.
    perform pg_advisory_xact_lock(hashtextextended(moi::text, 0));
    delete from chrono_mots.salons
      where hote = moi and activite < clock_timestamp() - interval '1 day';
    if (select count(*) from chrono_mots.salons where hote = moi) >= 20 then
      raise exception 'Trop de salons créés. Réutilise un salon existant.';
    end if;
    loop
      code_essai := '';
      for i in 1..4 loop
        code_essai := code_essai || chr(65 + floor(random() * 26)::integer);
      end loop;
      insert into chrono_mots.salons (code, hote) values (code_essai, moi)
        on conflict do nothing returning * into s;
      exit when found;
    end loop;
    insert into chrono_mots.joueurs (code, id, place) values (s.code, moi, 0);
  else
    select * into s from chrono_mots.salons where code = code_vise for update;
    if not found then raise exception 'Salon introuvable.'; end if;
  end if;

  instant := clock_timestamp();
  if action = 'rejoindre' and not exists
    (select from chrono_mots.joueurs where code = s.code and id = moi) then
    if s.phase <> 'salon' then raise exception 'La partie a déjà commencé.'; end if;
    select n into place_libre from generate_series(0, s.mode - 1) n
      where not exists (select from chrono_mots.joueurs where code = s.code and place = n)
      order by n limit 1;
    if place_libre is null then raise exception 'Le salon est complet.'; end if;
    insert into chrono_mots.joueurs (code, id, place) values (s.code, moi, place_libre);
    changement_joueurs := true;
  end if;

  if not exists (select from chrono_mots.joueurs where code = s.code and id = moi) then
    raise exception 'Tu ne fais plus partie de ce salon.';
  end if;

  update chrono_mots.joueurs set vu = instant
    where code = s.code and id = moi and vu < instant - interval '4 seconds';

  if action = 'quitter' then
    delete from chrono_mots.joueurs where code = s.code and id = moi;
    select id into guide from chrono_mots.joueurs where code = s.code order by place limit 1;
    if guide is null then
      delete from chrono_mots.salons where code = s.code;
    else
      update chrono_mots.salons set hote = case when hote = moi then guide else hote end,
        phase = 'salon', echeance = null, version = version + 1, evenement = 'depart', activite = instant
        where code = s.code;
    end if;
    return '{}'::jsonb;
  end if;

  if action in ('configurer', 'melanger', 'placer', 'retirer', 'lancer', 'rejouer') then
    if s.hote <> moi then raise exception 'Seul le créateur peut modifier le salon.'; end if;
    if (action = 'rejouer' and s.phase <> 'fin')
      or (action <> 'rejouer' and s.phase <> 'salon') then
      raise exception 'Cette action est indisponible.';
    end if;
  end if;

  if action = 'configurer' then
    select array_agg(distinct t order by t) into themes_selection
      from jsonb_array_elements_text(options->'themes') t;
    if themes_selection is null or not themes_selection <@
      array['Football', 'Manga et Anime', 'Objets du quotidien', 'League of Legends'] then
      raise exception 'Choisis au moins un thème valide.';
    end if;
    place_cible := (options->>'mode')::integer;
    if place_cible is null or place_cible not in (2, 4)
      or (select count(*) from chrono_mots.joueurs where code = s.code) > place_cible then
      raise exception 'Le mode doit correspondre au nombre de joueurs.';
    end if;
    if place_cible = 2 and s.mode = 4 then
      with ordre as (
        select id, (row_number() over (order by place) - 1)::integer as nouvelle
        from chrono_mots.joueurs where code = s.code
      )
      update chrono_mots.joueurs j set place = ordre.nouvelle from ordre
        where j.code = s.code and j.id = ordre.id;
    end if;
    s.mode := place_cible;
    s.taille := (options->>'taille')::integer;
    s.themes := themes_selection;
  elsif action = 'retirer' then
    delete from chrono_mots.joueurs where code = s.code and id = (options->>'joueur')::uuid
      and id <> moi and vu < instant - interval '30 seconds';
    changement_joueurs := found;
  elsif action = 'melanger' and s.mode = 4 then
    with ordre as (
      select id, place, row_number() over (order by id) as rang,
        row_number() over (order by random()) as tirage
      from chrono_mots.joueurs where code = s.code
    )
    update chrono_mots.joueurs j set place = cible.place
      from ordre source join ordre cible on source.rang = cible.tirage
      where j.code = s.code and j.id = source.id;
  elsif action = 'placer' and s.mode = 4 then
    place_cible := (options->>'place')::integer;
    if place_cible is null or place_cible not between 0 and 3 then
      raise exception 'Place invalide.';
    end if;
    select place into place_libre from chrono_mots.joueurs
      where code = s.code and id = (options->>'joueur')::uuid;
    if not found then raise exception 'Joueur introuvable.'; end if;
    update chrono_mots.joueurs set place = case when place = place_libre then place_cible else place_libre end
      where code = s.code and place in (place_libre, place_cible);
  elsif action in ('lancer', 'rejouer') then
    if (select count(*) from chrono_mots.joueurs where code = s.code
         and vu >= instant - interval '30 seconds') <> s.mode then
      raise exception 'Attends que tous les joueurs soient présents.';
    end if;
    s.paquet := array(select id from chrono_mots.cartes where theme = any(s.themes) order by random() limit s.taille);
    s.pile := s.paquet;
    s.scores := array[0, 0, 0, 0];
    s.phase := 'transition';
    s.manche := 1;
    s.tour := 0;
    s.echeance := null;
    s.evenement := 'pret';
  end if;

  equipe := case when s.mode = 4 then (s.tour % 2) else 0 end;
  indice := case when s.mode = 4 then (s.tour / 2) % 2 else s.tour % 2 end;
  select id into guide from chrono_mots.joueurs where code = s.code and place = equipe * 2 + indice;
  select id into repondant from chrono_mots.joueurs where code = s.code and place = equipe * 2 + 1 - indice;

  if s.phase = 'jeu' and s.echeance <= instant then
    s.phase := 'transition';
    s.tour := s.tour + 1;
    s.echeance := null;
    s.evenement := 'temps';
  elsif action = 'commencer' and s.phase = 'transition'
    and (options->>'version')::integer = s.version then
    if moi not in (guide, repondant) then raise exception 'Attends ton tour.'; end if;
    if (select count(*) from chrono_mots.joueurs where code = s.code and id in (guide, repondant)
        and vu >= instant - interval '30 seconds') <> 2 then
      raise exception 'Attends le retour de ton partenaire.';
    end if;
    s.phase := 'jeu';
    s.echeance := instant + interval '60 seconds';
    s.evenement := 'debut';
  elsif action = 'sauter-tour' and s.phase = 'transition'
    and (options->>'version')::integer = s.version and s.mode = 4
    and exists (select from chrono_mots.joueurs where code = s.code
      and id in (guide, repondant) and vu < instant - interval '30 seconds')
    and exists (select from chrono_mots.joueurs where code = s.code and place / 2 <> equipe and id = moi) then
    s.tour := s.tour + 1;
    s.evenement := 'absence';
  elsif s.phase = 'jeu' and action in ('repondre', 'passer')
    and (options->>'version')::integer = s.version then
    select * into c from chrono_mots.cartes where id = s.pile[1];
    if action = 'repondre' and moi = repondant and length(options->>'texte') between 1 and 100 then
      update chrono_mots.joueurs set dernier_essai = instant
        where code = s.code and id = moi
          and (dernier_essai is null or dernier_essai <= instant - interval '140 milliseconds');
      if found then
        bonne := exists (
          select from unnest(array[c.mot] || c.alias) as reponse
          where chrono_mots.normaliser(reponse) = chrono_mots.normaliser(options->>'texte')
        );
      end if;
    end if;

    if bonne then
      indice := (s.manche - 1) * 2 + equipe + 1;
      s.scores[indice] := s.scores[indice] + 1;
      s.pile := s.pile[2:];
      s.evenement := 'trouve';
      if cardinality(s.pile) = 0 then
        s.echeance := null;
        if s.manche = 1 then
          s.manche := 2;
          s.pile := array(select id from unnest(s.paquet) id order by random());
          s.phase := 'transition';
          s.tour := s.tour + 1;
        else
          s.phase := 'fin';
        end if;
      end if;
    elsif action = 'passer' and moi = guide and cardinality(s.pile) > 1 then
      s.pile := s.pile[2:] || s.pile[1];
      s.evenement := 'passe';
    end if;
  elsif action not in ('creer', 'rejoindre', 'etat', 'configurer', 'melanger', 'placer', 'retirer',
    'lancer', 'rejouer', 'commencer', 'sauter-tour', 'repondre', 'passer') then
    raise exception 'Action inconnue.';
  end if;

  update chrono_mots.salons db
    set (mode, themes, taille, phase, manche, tour, echeance, paquet, pile, scores, evenement, version, activite)
      = (s.mode, s.themes, s.taille, s.phase, s.manche, s.tour, s.echeance, s.paquet,
         s.pile, s.scores, s.evenement, db.version + 1, instant)
    where db.code = s.code and
      (row(db.mode, db.themes, db.taille, db.phase, db.manche, db.tour, db.echeance,
           db.paquet, db.pile, db.scores, db.evenement)
        is distinct from row(s.mode, s.themes, s.taille, s.phase, s.manche, s.tour, s.echeance,
           s.paquet, s.pile, s.scores, s.evenement)
        or changement_joueurs or action in ('placer', 'melanger'))
    returning db.version into place_libre;
  s.version := coalesce(place_libre, s.version);
  update chrono_mots.salons set activite = instant
    where code = s.code and activite < instant - interval '1 minute';

  equipe := case when s.mode = 4 then s.tour % 2 else 0 end;
  indice := case when s.mode = 4 then (s.tour / 2) % 2 else s.tour % 2 end;
  select id into guide from chrono_mots.joueurs where code = s.code and place = equipe * 2 + indice;
  select id into repondant from chrono_mots.joueurs where code = s.code and place = equipe * 2 + 1 - indice;
  select jsonb_agg(jsonb_build_object('id', j.id, 'pseudo', p.pseudo, 'place', j.place,
    'present', j.vu >= instant - interval '30 seconds') order by j.place)
    into participants from chrono_mots.joueurs j join public.joueurs p using (id) where j.code = s.code;

  if s.phase = 'jeu' and (moi = guide or (moi = repondant and s.manche = 2)) then
    select * into c from chrono_mots.cartes where id = s.pile[1];
  end if;
  return jsonb_build_object(
    'code', s.code, 'hote', s.hote, 'moi', moi, 'mode', s.mode, 'themes', s.themes,
    'taille', s.taille, 'phase', s.phase, 'manche', s.manche, 'tour', s.tour, 'equipe', equipe,
    'echeance', s.echeance, 'serveur', clock_timestamp(), 'joueurs', participants, 'scores', s.scores,
    'guide', guide, 'repondant', repondant, 'reste', cardinality(s.pile), 'version', s.version,
    'evenement', s.evenement, 'mot', case when s.phase = 'jeu' and moi = guide then c.mot end,
    'theme', case when s.phase = 'jeu' and s.manche = 2 and moi in (guide, repondant) then c.theme end
  );
end
$$;

revoke all on function public.chrono_mots_partie(text, text, jsonb) from public, anon, authenticated;
grant execute on function public.chrono_mots_partie(text, text, jsonb) to authenticated;

insert into chrono_mots.cartes (theme, mot, alias) values
  ('Football', 'Messi', '{}'),
  ('Football', 'Cristiano Ronaldo', array['CR7', 'Cristiano']),
  ('Football', 'Neymar', '{}'),
  ('Football', 'Mbappé', '{}'),
  ('Football', 'Zidane', '{}'),
  ('Football', 'Ronaldinho', '{}'),
  ('Football', 'Benzema', '{}'),
  ('Football', 'Haaland', '{}'),
  ('Football', 'Salah', '{}'),
  ('Football', 'Mané', '{}'),
  ('Football', 'Griezmann', '{}'),
  ('Football', 'Pogba', '{}'),
  ('Football', 'Kanté', '{}'),
  ('Football', 'Dembélé', '{}'),
  ('Football', 'Vinícius', '{}'),
  ('Football', 'Bellingham', '{}'),
  ('Football', 'Modrić', '{}'),
  ('Football', 'Kroos', '{}'),
  ('Football', 'Iniesta', '{}'),
  ('Football', 'Xavi', '{}'),
  ('Football', 'Busquets', '{}'),
  ('Football', 'Ramos', '{}'),
  ('Football', 'Piqué', '{}'),
  ('Football', 'Marcelo', '{}'),
  ('Football', 'Pepe', '{}'),
  ('Football', 'Casillas', '{}'),
  ('Football', 'Neuer', '{}'),
  ('Football', 'Buffon', '{}'),
  ('Football', 'Courtois', '{}'),
  ('Football', 'Hakimi', '{}'),
  ('Football', 'Mahrez', '{}'),
  ('Football', 'Son', '{}'),
  ('Football', 'Kane', '{}'),
  ('Football', 'Lewandowski', '{}'),
  ('Football', 'Suárez', '{}'),
  ('Football', 'Cavani', '{}'),
  ('Football', 'Ibrahimović', '{}'),
  ('Football', 'Beckham', '{}'),
  ('Football', 'Rooney', '{}'),
  ('Football', 'Henry', '{}'),
  ('Football', 'Ribéry', '{}'),
  ('Football', 'Robben', '{}'),
  ('Football', 'Drogba', '{}'),
  ('Football', 'Eto''o', '{}'),
  ('Football', 'Pelé', '{}'),
  ('Football', 'Maradona', '{}'),
  ('Football', 'Kaká', '{}'),
  ('Football', 'Rivaldo', '{}'),
  ('Football', 'Ronaldo Nazário', array['R9', 'Ronaldo Fenomeno']),
  ('Football', 'Figo', '{}'),
  ('Football', 'Pirlo', '{}'),
  ('Football', 'Maldini', '{}'),
  ('Football', 'Totti', '{}'),
  ('Football', 'Balotelli', '{}'),
  ('Football', 'Özil', '{}'),
  ('Football', 'Giroud', '{}'),
  ('Football', 'Payet', '{}'),
  ('Football', 'Coman', '{}'),
  ('Football', 'Saka', '{}'),
  ('Football', 'Palmer', '{}'),
  ('Football', 'Yamal', '{}'),
  ('Football', 'Gavi', '{}'),
  ('Football', 'Pedri', '{}'),
  ('Football', 'Rodri', '{}'),
  ('Football', 'Foden', '{}'),
  ('Football', 'De Bruyne', '{}'),
  ('Football', 'Dybala', '{}'),
  ('Football', 'Agüero', '{}'),
  ('Football', 'Di María', '{}'),
  ('Football', 'Valverde', '{}'),
  ('Football', 'Rashford', '{}'),
  ('Football', 'Van Dijk', '{}'),
  ('Football', 'Alisson', '{}'),
  ('Football', 'Gattuso', '{}'),
  ('Football', 'Makelele', '{}'),
  ('Manga et Anime', 'Naruto', '{}'),
  ('Manga et Anime', 'Sasuke', '{}'),
  ('Manga et Anime', 'Sakura', '{}'),
  ('Manga et Anime', 'Kakashi', '{}'),
  ('Manga et Anime', 'Itachi', '{}'),
  ('Manga et Anime', 'Madara', '{}'),
  ('Manga et Anime', 'Obito', '{}'),
  ('Manga et Anime', 'Gaara', '{}'),
  ('Manga et Anime', 'Jiraya', array['Jiraiya']),
  ('Manga et Anime', 'Pain', '{}'),
  ('Manga et Anime', 'Hinata', '{}'),
  ('Manga et Anime', 'Minato', '{}'),
  ('Manga et Anime', 'Hashirama', '{}'),
  ('Manga et Anime', 'Luffy', '{}'),
  ('Manga et Anime', 'Zoro', '{}'),
  ('Manga et Anime', 'Sanji', '{}'),
  ('Manga et Anime', 'Nami', '{}'),
  ('Manga et Anime', 'Usopp', '{}'),
  ('Manga et Anime', 'Chopper', '{}'),
  ('Manga et Anime', 'Shanks', '{}'),
  ('Manga et Anime', 'Ace', '{}'),
  ('Manga et Anime', 'Barbe Blanche', array['Whitebeard']),
  ('Manga et Anime', 'Barbe Noire', array['Blackbeard']),
  ('Manga et Anime', 'Kaido', '{}'),
  ('Manga et Anime', 'Doflamingo', '{}'),
  ('Manga et Anime', 'Law', '{}'),
  ('Manga et Anime', 'Goku', array['Sangoku', 'Son Goku']),
  ('Manga et Anime', 'Vegeta', '{}'),
  ('Manga et Anime', 'Gohan', '{}'),
  ('Manga et Anime', 'Piccolo', '{}'),
  ('Manga et Anime', 'Freezer', array['Frieza']),
  ('Manga et Anime', 'Cell', '{}'),
  ('Manga et Anime', 'Broly', '{}'),
  ('Manga et Anime', 'Beerus', '{}'),
  ('Manga et Anime', 'Trunks', '{}'),
  ('Manga et Anime', 'Krilin', array['Krillin']),
  ('Manga et Anime', 'Ichigo', '{}'),
  ('Manga et Anime', 'Aizen', '{}'),
  ('Manga et Anime', 'Rukia', '{}'),
  ('Manga et Anime', 'Byakuya', '{}'),
  ('Manga et Anime', 'Kenpachi', '{}'),
  ('Manga et Anime', 'Ulquiorra', '{}'),
  ('Manga et Anime', 'Grimmjow', '{}'),
  ('Manga et Anime', 'Yhwach', '{}'),
  ('Manga et Anime', 'Yamamoto', '{}'),
  ('Manga et Anime', 'Urahara', '{}'),
  ('Manga et Anime', 'Asta', '{}'),
  ('Manga et Anime', 'Yuno', '{}'),
  ('Manga et Anime', 'Yami', '{}'),
  ('Manga et Anime', 'Noelle', '{}'),
  ('Manga et Anime', 'Tanjiro', '{}'),
  ('Manga et Anime', 'Nezuko', '{}'),
  ('Manga et Anime', 'Zenitsu', '{}'),
  ('Manga et Anime', 'Inosuke', '{}'),
  ('Manga et Anime', 'Muzan', '{}'),
  ('Manga et Anime', 'Rengoku', '{}'),
  ('Manga et Anime', 'Akaza', '{}'),
  ('Manga et Anime', 'Gojo', '{}'),
  ('Manga et Anime', 'Sukuna', '{}'),
  ('Manga et Anime', 'Yuji', '{}'),
  ('Manga et Anime', 'Megumi', '{}'),
  ('Manga et Anime', 'Toji', '{}'),
  ('Manga et Anime', 'Geto', '{}'),
  ('Manga et Anime', 'Eren', '{}'),
  ('Manga et Anime', 'Mikasa', '{}'),
  ('Manga et Anime', 'Livaï', array['Levi', 'Levi Ackerman']),
  ('Manga et Anime', 'Armin', '{}'),
  ('Manga et Anime', 'Saitama', '{}'),
  ('Manga et Anime', 'Genos', '{}'),
  ('Manga et Anime', 'Gon', '{}'),
  ('Manga et Anime', 'Killua', '{}'),
  ('Manga et Anime', 'Hisoka', '{}'),
  ('Manga et Anime', 'Light Yagami', '{}'),
  ('Manga et Anime', 'L', '{}'),
  ('Manga et Anime', 'Sung Jinwoo', array['Sung Jin-Woo']),
  ('Objets du quotidien', 'Téléphone', array['Portable', 'Téléphone portable']),
  ('Objets du quotidien', 'Ordinateur', '{}'),
  ('Objets du quotidien', 'Clavier', '{}'),
  ('Objets du quotidien', 'Souris', '{}'),
  ('Objets du quotidien', 'Écran', '{}'),
  ('Objets du quotidien', 'Casque', '{}'),
  ('Objets du quotidien', 'Chargeur', '{}'),
  ('Objets du quotidien', 'Télécommande', '{}'),
  ('Objets du quotidien', 'Télévision', array['TV']),
  ('Objets du quotidien', 'Manette', '{}'),
  ('Objets du quotidien', 'Console', '{}'),
  ('Objets du quotidien', 'Canapé', '{}'),
  ('Objets du quotidien', 'Chaise', '{}'),
  ('Objets du quotidien', 'Table', '{}'),
  ('Objets du quotidien', 'Lit', '{}'),
  ('Objets du quotidien', 'Oreiller', '{}'),
  ('Objets du quotidien', 'Couverture', '{}'),
  ('Objets du quotidien', 'Matelas', '{}'),
  ('Objets du quotidien', 'Miroir', '{}'),
  ('Objets du quotidien', 'Lampe', '{}'),
  ('Objets du quotidien', 'Rideau', '{}'),
  ('Objets du quotidien', 'Tapis', '{}'),
  ('Objets du quotidien', 'Armoire', '{}'),
  ('Objets du quotidien', 'Frigo', array['Réfrigérateur']),
  ('Objets du quotidien', 'Four', '{}'),
  ('Objets du quotidien', 'Micro-ondes', '{}'),
  ('Objets du quotidien', 'Grille-pain', '{}'),
  ('Objets du quotidien', 'Bouilloire', '{}'),
  ('Objets du quotidien', 'Casserole', '{}'),
  ('Objets du quotidien', 'Poêle', '{}'),
  ('Objets du quotidien', 'Fourchette', '{}'),
  ('Objets du quotidien', 'Cuillère', '{}'),
  ('Objets du quotidien', 'Couteau', '{}'),
  ('Objets du quotidien', 'Assiette', '{}'),
  ('Objets du quotidien', 'Verre', '{}'),
  ('Objets du quotidien', 'Bouteille', '{}'),
  ('Objets du quotidien', 'Tasse', '{}'),
  ('Objets du quotidien', 'Éponge', '{}'),
  ('Objets du quotidien', 'Savon', '{}'),
  ('Objets du quotidien', 'Serviette', '{}'),
  ('Objets du quotidien', 'Dentifrice', '{}'),
  ('Objets du quotidien', 'Brosse à dents', '{}'),
  ('Objets du quotidien', 'Shampoing', '{}'),
  ('Objets du quotidien', 'Rasoir', '{}'),
  ('Objets du quotidien', 'Peigne', '{}'),
  ('Objets du quotidien', 'Parfum', '{}'),
  ('Objets du quotidien', 'Ciseaux', '{}'),
  ('Objets du quotidien', 'Stylo', '{}'),
  ('Objets du quotidien', 'Crayon', '{}'),
  ('Objets du quotidien', 'Gomme', '{}'),
  ('Objets du quotidien', 'Règle', '{}'),
  ('Objets du quotidien', 'Cahier', '{}'),
  ('Objets du quotidien', 'Livre', '{}'),
  ('Objets du quotidien', 'Cartable', '{}'),
  ('Objets du quotidien', 'Montre', '{}'),
  ('Objets du quotidien', 'Lunettes', '{}'),
  ('Objets du quotidien', 'Parapluie', '{}'),
  ('Objets du quotidien', 'Valise', '{}'),
  ('Objets du quotidien', 'Portefeuille', '{}'),
  ('Objets du quotidien', 'Clé', '{}'),
  ('Objets du quotidien', 'Cadenas', '{}'),
  ('Objets du quotidien', 'Marteau', '{}'),
  ('Objets du quotidien', 'Tournevis', '{}'),
  ('Objets du quotidien', 'Perceuse', '{}'),
  ('Objets du quotidien', 'Échelle', '{}'),
  ('Objets du quotidien', 'Aspirateur', '{}'),
  ('Objets du quotidien', 'Balai', '{}'),
  ('Objets du quotidien', 'Poubelle', '{}'),
  ('Objets du quotidien', 'Ballon', '{}'),
  ('Objets du quotidien', 'Raquette', '{}'),
  ('Objets du quotidien', 'Vélo', '{}'),
  ('Objets du quotidien', 'Skateboard', array['Skate']),
  ('Objets du quotidien', 'Bougie', '{}'),
  ('Objets du quotidien', 'Briquet', '{}'),
  ('Objets du quotidien', 'Ceinture', '{}'),
  ('League of Legends', 'Ahri', '{}'),
  ('League of Legends', 'Akali', '{}'),
  ('League of Legends', 'Akshan', '{}'),
  ('League of Legends', 'Alistar', '{}'),
  ('League of Legends', 'Amumu', '{}'),
  ('League of Legends', 'Anivia', '{}'),
  ('League of Legends', 'Annie', '{}'),
  ('League of Legends', 'Ashe', '{}'),
  ('League of Legends', 'Aurelion Sol', '{}'),
  ('League of Legends', 'Azir', '{}'),
  ('League of Legends', 'Blitzcrank', '{}'),
  ('League of Legends', 'Brand', '{}'),
  ('League of Legends', 'Caitlyn', '{}'),
  ('League of Legends', 'Camille', '{}'),
  ('League of Legends', 'Cho''Gath', '{}'),
  ('League of Legends', 'Darius', '{}'),
  ('League of Legends', 'Diana', '{}'),
  ('League of Legends', 'Draven', '{}'),
  ('League of Legends', 'Ekko', '{}'),
  ('League of Legends', 'Evelynn', '{}'),
  ('League of Legends', 'Ezreal', '{}'),
  ('League of Legends', 'Fiddlesticks', '{}'),
  ('League of Legends', 'Fiora', '{}'),
  ('League of Legends', 'Fizz', '{}'),
  ('League of Legends', 'Galio', '{}'),
  ('League of Legends', 'Gangplank', '{}'),
  ('League of Legends', 'Garen', '{}'),
  ('League of Legends', 'Gragas', '{}'),
  ('League of Legends', 'Graves', '{}'),
  ('League of Legends', 'Gwen', '{}'),
  ('League of Legends', 'Heimerdinger', '{}'),
  ('League of Legends', 'Illaoi', '{}'),
  ('League of Legends', 'Irelia', '{}'),
  ('League of Legends', 'Janna', '{}'),
  ('League of Legends', 'Jarvan IV', '{}'),
  ('League of Legends', 'Jax', '{}'),
  ('League of Legends', 'Jayce', '{}'),
  ('League of Legends', 'Jhin', '{}'),
  ('League of Legends', 'Jinx', '{}'),
  ('League of Legends', 'Kai''Sa', '{}'),
  ('League of Legends', 'Karma', '{}'),
  ('League of Legends', 'Katarina', '{}'),
  ('League of Legends', 'Kayle', '{}'),
  ('League of Legends', 'Kayn', '{}'),
  ('League of Legends', 'Kha''Zix', '{}'),
  ('League of Legends', 'LeBlanc', '{}'),
  ('League of Legends', 'Lee Sin', '{}'),
  ('League of Legends', 'Leona', '{}'),
  ('League of Legends', 'Lucian', '{}'),
  ('League of Legends', 'Lulu', '{}'),
  ('League of Legends', 'Lux', '{}'),
  ('League of Legends', 'Malphite', '{}'),
  ('League of Legends', 'Master Yi', '{}'),
  ('League of Legends', 'Miss Fortune', '{}'),
  ('League of Legends', 'Mordekaiser', '{}'),
  ('League of Legends', 'Morgana', '{}'),
  ('League of Legends', 'Nasus', '{}'),
  ('League of Legends', 'Nautilus', '{}'),
  ('League of Legends', 'Nocturne', '{}'),
  ('League of Legends', 'Pantheon', '{}'),
  ('League of Legends', 'Pyke', '{}'),
  ('League of Legends', 'Rammus', '{}'),
  ('League of Legends', 'Renekton', '{}'),
  ('League of Legends', 'Rengar', '{}'),
  ('League of Legends', 'Ryze', '{}'),
  ('League of Legends', 'Sett', '{}'),
  ('League of Legends', 'Shaco', '{}'),
  ('League of Legends', 'Teemo', '{}'),
  ('League of Legends', 'Thresh', '{}'),
  ('League of Legends', 'Tristana', '{}'),
  ('League of Legends', 'Veigar', '{}'),
  ('League of Legends', 'Vi', '{}'),
  ('League of Legends', 'Yasuo', '{}'),
  ('League of Legends', 'Yone', '{}'),
  ('League of Legends', 'Zed', '{}');

-- Conserver la liste déjà autorisée sur le projet.
do $$
declare regle text;
begin
  select pg_get_expr(conbin, conrelid) into strict regle
    from pg_constraint where conrelid = 'public.invitations'::regclass
      and conname = 'invitations_jeu_check';
  alter table public.invitations drop constraint invitations_jeu_check;
  execute format('alter table public.invitations add constraint invitations_jeu_check check ((%s) or jeu = %L)',
    regle, 'chrono-mots');
end
$$;

commit;
