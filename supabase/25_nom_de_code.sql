-- Nom de code (à la Codenames) : deux équipes, un maître-espion par équipe qui donne un indice (un mot + un nombre),
-- ses agents retrouvent les mots de leur couleur sur une grille de 25. L'assassin fait perdre tout de suite.
-- Tout passe par public.nom_de_code(action, code, options). Les couleurs de la grille restent dans nc_secrets :
-- seuls les maîtres-espions les reçoivent (public.nom_de_code_cle).

create table public.nc_mots (mot text primary key);
alter table public.nc_mots enable row level security;

create table public.nc_parties (
  id uuid primary key default gen_random_uuid(),
  code text not null unique,
  hote uuid not null references public.joueurs(id) on delete cascade,
  statut text not null default 'salon' check (statut in ('salon', 'jeu', 'finie')),
  reglages jsonb not null default '{"secondes": 0}'::jsonb,
  joueurs jsonb not null default '[]'::jsonb,          -- [{id, pseudo, equipe: rouge|bleu, maitre, score, gagne}]
  mots text[] not null default '{}',                    -- les 25 mots de la grille
  revelees jsonb not null default '[]'::jsonb,          -- 25 cases : null ou rouge|bleu|neutre|assassin
  premiere text,                                        -- équipe qui a 9 mots (elle commence)
  tour text,                                            -- rouge|bleu
  phase text,                                           -- indice|devine
  indice jsonb,                                         -- {mot, nombre}
  essais int not null default 0,                        -- cartes encore possibles ce tour
  pointes jsonb not null default '{}'::jsonb,           -- {"case": [joueurs qui la montrent]}
  gagnant text,
  raison text,
  historique jsonb not null default '[]'::jsonb,        -- [{equipe, mot, nombre, cartes: [{i, c}]}]
  fin_phase timestamptz,
  dernier_evenement text,
  numero int not null default 0,
  version int not null default 0,
  cree_le timestamptz not null default now(),
  maj_le timestamptz not null default now()
);
alter table public.nc_parties enable row level security;
create policy "Les joueurs connectés lisent les parties" on public.nc_parties for select to authenticated using (true);
alter table public.nc_parties replica identity full;
alter publication supabase_realtime add table public.nc_parties;

create table public.nc_secrets (partie_id uuid primary key references public.nc_parties(id) on delete cascade, couleurs text[] not null);
alter table public.nc_secrets enable row level security;

-- Combien de mots de chaque couleur restent à trouver.
create or replace function public.nc_restants(p public.nc_parties, couleur text) returns int language sql stable security definer set search_path = '' as $$
  select count(*)::int from unnest((select couleurs from public.nc_secrets where partie_id = p.id)) with ordinality as c(col, i)
  where c.col = couleur and (p.revelees->>(c.i::int - 1)) is null
$$;

create or replace function public.nc_autre(e text) returns text language sql immutable set search_path = '' as $$
  select case e when 'rouge' then 'bleu' else 'rouge' end
$$;

-- Tour suivant : l'autre équipe donne un indice.
create or replace function public.nc_changer_tour(p public.nc_parties) returns public.nc_parties language plpgsql security definer set search_path = '' as $$
begin
  p.tour := public.nc_autre(p.tour);
  p.phase := 'indice'; p.indice := null; p.essais := 0; p.pointes := '{}'::jsonb;
  p.fin_phase := case when coalesce((p.reglages->>'secondes')::int, 0) > 0 then now() + make_interval(secs => (p.reglages->>'secondes')::int) end;
  return p;
end $$;

create or replace function public.nc_finir(p public.nc_parties, gagnant text, raison text) returns public.nc_parties language plpgsql security definer set search_path = '' as $$
begin
  p.gagnant := gagnant; p.raison := raison;
  select jsonb_agg(j || jsonb_build_object('gagne', j->>'equipe' = gagnant, 'score', case when j->>'equipe' = gagnant then 1 else 0 end) order by o)
    into p.joueurs from jsonb_array_elements(p.joueurs) with ordinality as x(j, o);
  p.statut := 'finie'; p.phase := null; p.fin_phase := null; p.pointes := '{}'::jsonb;
  p.dernier_evenement := case gagnant when 'rouge' then 'Les Rouges' else 'Les Bleus' end || ' gagnent !';
  return p;
end $$;

-- On retourne une carte.
create or replace function public.nc_reveler(p public.nc_parties, idx int, qui text) returns public.nc_parties language plpgsql security definer set search_path = '' as $$
declare c text; h jsonb; n int;
begin
  select couleurs[idx + 1] into c from public.nc_secrets where partie_id = p.id;
  p.revelees := jsonb_set(p.revelees, array[idx::text], to_jsonb(c));
  p.pointes := '{}'::jsonb;
  -- On note la carte dans l'historique du tour en cours.
  n := jsonb_array_length(p.historique) - 1;
  if n >= 0 then
    h := p.historique->n;
    p.historique := jsonb_set(p.historique, array[n::text], jsonb_set(h, '{cartes}', (h->'cartes') || jsonb_build_object('i', idx, 'c', c)));
  end if;
  p.dernier_evenement := qui || ' retourne « ' || p.mots[idx + 1] || ' » : ' ||
    case c when 'assassin' then 'l''assassin !' when 'neutre' then 'neutre.' when p.tour then 'bien joué !' else 'raté, c''est à l''autre équipe.' end;
  if c = 'assassin' then return public.nc_finir(p, public.nc_autre(p.tour), 'assassin'); end if;
  if public.nc_restants(p, 'rouge') = 0 then return public.nc_finir(p, 'rouge', 'mots'); end if;
  if public.nc_restants(p, 'bleu') = 0 then return public.nc_finir(p, 'bleu', 'mots'); end if;
  if c = p.tour then
    p.essais := p.essais - 1;
    if p.essais <= 0 then p := public.nc_changer_tour(p); end if;
  else
    p := public.nc_changer_tour(p);
  end if;
  return p;
end $$;

create or replace function public.nom_de_code(action text, p_code text default null, options jsonb default '{}')
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  moi uuid := auth.uid();
  mon_pseudo text;
  p public.nc_parties;
  code_vise text := upper(btrim(coalesce(p_code, '')));
  essai text; liste jsonb; moi_j jsonb; eq text; nr int; nb int; idx int; besoin int; agents int; couleurs text[]; m text;
begin
  select pseudo into mon_pseudo from public.joueurs where id = moi;
  if moi is null or mon_pseudo is null then raise exception 'Choisis d''abord ton pseudo.'; end if;

  if action = 'creer' then
    loop
      essai := '';
      for k in 1..4 loop essai := essai || substr('ABCDEFGHJKLMNPQRSTUVWXYZ', 1 + floor(random() * 24)::int, 1); end loop;
      begin
        insert into public.nc_parties (code, hote, joueurs, dernier_evenement)
          values (essai, moi, jsonb_build_array(jsonb_build_object('id', moi, 'pseudo', mon_pseudo, 'equipe', 'rouge', 'maitre', false, 'score', 0)),
                  mon_pseudo || ' a créé la partie.')
          returning * into p;
        exit;
      exception when unique_violation then null;
      end;
    end loop;
    return to_jsonb(p);
  end if;

  select * into p from public.nc_parties where code = code_vise order by (statut = 'salon') desc, maj_le desc limit 1 for update;
  if not found then raise exception 'Aucune partie avec ce code.'; end if;
  select j into moi_j from jsonb_array_elements(p.joueurs) j where j->>'id' = moi::text;

  if action = 'rejoindre' then
    if moi_j is not null then return to_jsonb(p); end if;
    if p.statut <> 'salon' then raise exception 'La partie a déjà commencé.'; end if;
    if jsonb_array_length(p.joueurs) >= 12 then raise exception 'La partie est pleine (12 joueurs).'; end if;
    select count(*) filter (where j->>'equipe' = 'rouge') into nr from jsonb_array_elements(p.joueurs) j;
    eq := case when nr * 2 > jsonb_array_length(p.joueurs) then 'bleu' else 'rouge' end;
    p.joueurs := p.joueurs || jsonb_build_object('id', moi, 'pseudo', mon_pseudo, 'equipe', eq, 'maitre', false, 'score', 0);
    p.dernier_evenement := mon_pseudo || ' a rejoint.';

  elsif moi_j is null then
    raise exception 'Tu ne joues pas dans cette partie.';

  elsif action = 'quitter' then
    if p.statut not in ('salon', 'finie') then raise exception 'On ne quitte pas une partie en cours.'; end if;
    select coalesce(jsonb_agg(j order by o), '[]'::jsonb) into liste from jsonb_array_elements(p.joueurs) with ordinality as x(j, o) where j->>'id' <> moi::text;
    if jsonb_array_length(liste) = 0 then delete from public.nc_parties where id = p.id; return '{}'::jsonb; end if;
    p.joueurs := liste;
    if p.hote = moi then p.hote := (liste->0->>'id')::uuid; end if;
    p.dernier_evenement := mon_pseudo || ' est parti.';

  elsif action = 'equipe' then
    -- Dans le salon : je choisis mon équipe, et si je veux être maître-espion (l'ancien redevient agent).
    if p.statut <> 'salon' then raise exception 'La partie a déjà commencé.'; end if;
    eq := case when options->>'equipe' in ('rouge', 'bleu') then options->>'equipe' else moi_j->>'equipe' end;
    select jsonb_agg(case
        when j->>'id' = moi::text then j || jsonb_build_object('equipe', eq, 'maitre', coalesce((options->>'maitre')::boolean, false))
        when coalesce((options->>'maitre')::boolean, false) and j->>'equipe' = eq then j || jsonb_build_object('maitre', false)
        else j end order by o)
      into p.joueurs from jsonb_array_elements(p.joueurs) with ordinality as x(j, o);

  elsif action = 'melanger' then
    if p.hote <> moi or p.statut <> 'salon' then raise exception 'Seul l''hôte mélange les équipes.'; end if;
    select jsonb_agg(j || jsonb_build_object('equipe', case when r % 2 = 0 then 'rouge' else 'bleu' end, 'maitre', r < 2) order by r)
      into p.joueurs from (select j, (row_number() over (order by random()) - 1)::int r from jsonb_array_elements(p.joueurs) j) t;

  elsif action = 'configurer' then
    if p.hote <> moi or p.statut <> 'salon' then raise exception 'Seul l''hôte règle la partie.'; end if;
    p.reglages := jsonb_build_object('secondes', case when (options->>'secondes')::int in (0, 60, 90, 120, 180) then (options->>'secondes')::int else 0 end);

  elsif action in ('lancer', 'rejouer') then
    if p.hote <> moi then raise exception 'Seul l''hôte peut lancer.'; end if;
    if action = 'rejouer' then
      if p.statut <> 'finie' then raise exception 'La partie n''est pas finie.'; end if;
      select jsonb_agg((j - 'gagne') || jsonb_build_object('score', 0) order by o) into p.joueurs from jsonb_array_elements(p.joueurs) with ordinality as x(j, o);
      p.statut := 'salon'; p.mots := '{}'; p.revelees := '[]'::jsonb; p.tour := null; p.phase := null; p.indice := null;
      p.gagnant := null; p.raison := null; p.historique := '[]'::jsonb; p.fin_phase := null; p.pointes := '{}'::jsonb;
      p.dernier_evenement := 'Nouvelle partie : en attente de l''hôte.';
    else
      if p.statut <> 'salon' then raise exception 'La partie est déjà lancée.'; end if;
      if jsonb_array_length(p.joueurs) < 4 then raise exception 'Il faut au moins 4 joueurs.'; end if;
      foreach eq in array array['rouge', 'bleu'] loop
        select count(*) into nb from jsonb_array_elements(p.joueurs) j where j->>'equipe' = eq;
        if nb < 2 then raise exception 'Il faut au moins 2 joueurs dans chaque équipe.'; end if;
        -- Pas de maître-espion choisi : le premier de l'équipe le devient.
        if not exists (select 1 from jsonb_array_elements(p.joueurs) j where j->>'equipe' = eq and (j->>'maitre')::boolean) then
          select j->>'id' into m from jsonb_array_elements(p.joueurs) with ordinality as x(j, o) where j->>'equipe' = eq order by o limit 1;
          select jsonb_agg(case when j->>'id' = m then j || '{"maitre": true}'::jsonb else j end order by o)
            into p.joueurs from jsonb_array_elements(p.joueurs) with ordinality as x(j, o);
        end if;
      end loop;
      -- 25 mots au hasard ; l'équipe qui commence en a 9, l'autre 8, 7 neutres, 1 assassin.
      select array_agg(mot) into p.mots from (select mot from public.nc_mots order by random() limit 25) t;
      p.premiere := case when random() < 0.5 then 'rouge' else 'bleu' end;
      select array_agg(c order by random()) into couleurs from (
        select p.premiere c from generate_series(1, 9) union all select public.nc_autre(p.premiere) from generate_series(1, 8)
        union all select 'neutre' from generate_series(1, 7) union all select 'assassin') t;
      insert into public.nc_secrets (partie_id, couleurs) values (p.id, couleurs)
        on conflict (partie_id) do update set couleurs = excluded.couleurs;
      select jsonb_agg(null::text) into p.revelees from generate_series(1, 25);
      p.statut := 'jeu'; p.numero := p.numero + 1; p.historique := '[]'::jsonb; p.gagnant := null; p.raison := null;
      p.tour := public.nc_autre(p.premiere);
      p := public.nc_changer_tour(p);
      p.dernier_evenement := case p.tour when 'rouge' then 'Les Rouges' else 'Les Bleus' end || ' commencent.';
    end if;

  elsif action = 'indice' then
    if p.statut <> 'jeu' or p.phase <> 'indice' then raise exception 'Ce n''est pas le moment de donner un indice.'; end if;
    if not ((moi_j->>'maitre')::boolean and moi_j->>'equipe' = p.tour) then raise exception 'C''est au maître-espion de l''équipe de donner l''indice.'; end if;
    m := upper(btrim(regexp_replace(coalesce(options->>'mot', ''), '\s+', ' ', 'g')));
    nb := (options->>'nombre')::int;
    if length(m) < 2 or length(m) > 30 then raise exception 'Indice : un mot de 2 à 30 lettres.'; end if;
    if nb is null or nb < 0 or nb > 9 then raise exception 'Choisis un nombre.'; end if;
    if exists (select 1 from unnest(p.mots) with ordinality as w(x, i)
               where (p.revelees->>(w.i::int - 1)) is null and public.pb_normaliser(w.x) = public.pb_normaliser(m)) then
      raise exception 'L''indice ne peut pas être un mot de la grille.';
    end if;
    p.indice := jsonb_build_object('mot', m, 'nombre', nb);
    p.essais := case when nb = 0 then 25 else nb + 1 end;
    p.phase := 'devine'; p.pointes := '{}'::jsonb;
    p.historique := p.historique || jsonb_build_object('equipe', p.tour, 'mot', m, 'nombre', nb, 'cartes', '[]'::jsonb);
    p.fin_phase := case when coalesce((p.reglages->>'secondes')::int, 0) > 0 then now() + make_interval(secs => (p.reglages->>'secondes')::int) end;
    p.dernier_evenement := mon_pseudo || ' : « ' || m || ' » en ' || case when nb = 0 then '∞' else nb::text end || '.';

  elsif action = 'pointer' then
    -- Un agent montre une carte. Elle se retourne quand la moitié des agents de l'équipe la montrent.
    if p.statut <> 'jeu' or p.phase <> 'devine' then return to_jsonb(p); end if;
    if (moi_j->>'maitre')::boolean or moi_j->>'equipe' <> p.tour then raise exception 'Ce n''est pas à toi de jouer.'; end if;
    idx := (options->>'case')::int;
    if idx is null or idx < 0 or idx > 24 or (p.revelees->>idx) is not null then return to_jsonb(p); end if;
    liste := coalesce(p.pointes->(idx::text), '[]'::jsonb);
    if liste @> jsonb_build_array(moi::text) then
      select coalesce(jsonb_agg(x), '[]'::jsonb) into liste from jsonb_array_elements(liste) x where x <> to_jsonb(moi::text);
      p.pointes := jsonb_set(p.pointes, array[idx::text], liste);
    else
      -- Une seule carte montrée à la fois par joueur.
      select coalesce(jsonb_object_agg(k, (select coalesce(jsonb_agg(x), '[]'::jsonb) from jsonb_array_elements(v) x where x <> to_jsonb(moi::text))), '{}'::jsonb)
        into p.pointes from jsonb_each(p.pointes) e(k, v);
      liste := liste || to_jsonb(moi::text);
      p.pointes := jsonb_set(p.pointes, array[idx::text], liste);
      select count(*) into agents from jsonb_array_elements(p.joueurs) j where j->>'equipe' = p.tour and not (j->>'maitre')::boolean;
      besoin := greatest(1, ceil(agents / 2.0)::int);
      if jsonb_array_length(liste) >= besoin then p := public.nc_reveler(p, idx, mon_pseudo); end if;
    end if;

  elsif action = 'passer' then
    if p.statut <> 'jeu' or p.phase <> 'devine' then return to_jsonb(p); end if;
    if (moi_j->>'maitre')::boolean or moi_j->>'equipe' <> p.tour then raise exception 'Ce n''est pas à toi de jouer.'; end if;
    p := public.nc_changer_tour(p);
    p.dernier_evenement := mon_pseudo || ' passe : à l''autre équipe.';

  elsif action = 'temps' then
    if p.statut <> 'jeu' or p.fin_phase is null or now() < p.fin_phase + interval '1500 milliseconds' then return to_jsonb(p); end if;
    p := public.nc_changer_tour(p);
    p.dernier_evenement := 'Temps écoulé : à l''autre équipe.';

  else
    raise exception 'Action inconnue.';
  end if;

  update public.nc_parties set
    hote = p.hote, statut = p.statut, reglages = p.reglages, joueurs = p.joueurs, mots = p.mots, revelees = p.revelees, premiere = p.premiere,
    tour = p.tour, phase = p.phase, indice = p.indice, essais = p.essais, pointes = p.pointes, gagnant = p.gagnant, raison = p.raison,
    historique = p.historique, fin_phase = p.fin_phase, dernier_evenement = p.dernier_evenement, numero = p.numero,
    version = p.version + 1, maj_le = now()
  where id = p.id returning * into p;
  return to_jsonb(p);
end $$;

-- La grille des couleurs : pour les maîtres-espions pendant la partie, pour tout le monde à la fin.
create or replace function public.nom_de_code_cle(p_id uuid) returns text[] language sql stable security definer set search_path = '' as $$
  select s.couleurs from public.nc_secrets s join public.nc_parties p on p.id = s.partie_id
  where s.partie_id = p_id and (p.statut = 'finie' or exists (select 1 from jsonb_array_elements(p.joueurs) j
        where j->>'id' = (select auth.uid())::text and (j->>'maitre')::boolean))
$$;

revoke all on function public.nom_de_code(text, text, jsonb), public.nom_de_code_cle(uuid) from public, anon;
grant execute on function public.nom_de_code(text, text, jsonb), public.nom_de_code_cle(uuid) to authenticated;
revoke all on function public.nc_restants(public.nc_parties, text), public.nc_changer_tour(public.nc_parties),
  public.nc_finir(public.nc_parties, text, text), public.nc_reveler(public.nc_parties, int, text) from public, anon, authenticated;

insert into public.nc_mots (mot) values
('ABEILLE'),('AFRIQUE'),('AIGLE'),('AIGUILLE'),('ALBUM'),('ALIEN'),('AMOUR'),('ANGE'),('ANNEAU'),('ARAIGNÉE'),('ARBRE'),('ARC'),('ARGENT'),('ARMÉE'),
('ASTRONAUTE'),('AVION'),('AVOCAT'),('BAGUE'),('BALEINE'),('BALLE'),('BALLON'),('BANANE'),('BANQUE'),('BARBE'),('BATEAU'),('BATTERIE'),('BÉBÉ'),
('BIBLIOTHÈQUE'),('BIÈRE'),('BLÉ'),('BOMBE'),('BOTTE'),('BOUCHE'),('BOUGIE'),('BOULANGER'),('BOUTEILLE'),('BOXE'),('BRAS'),('BUREAU'),('CACTUS'),
('CADEAU'),('CAFÉ'),('CAMÉRA'),('CANARD'),('CANON'),('CAPITAINE'),('CARTE'),('CASINO'),('CASQUE'),('CERVEAU'),('CHAÎNE'),('CHAISE'),('CHAMPAGNE'),
('CHAMPIGNON'),('CHAPEAU'),('CHAT'),('CHÂTEAU'),('CHAUSSETTE'),('CHEF'),('CHEMIN'),('CHEVAL'),('CHIEN'),('CHOCOLAT'),('CINÉMA'),('CIRQUE'),('CLÉ'),
('CLOWN'),('CŒUR'),('COLLE'),('COMÈTE'),('CONCERT'),('COQ'),('CORDE'),('CORNE'),('COURONNE'),('COUTEAU'),('CRABE'),('CRAYON'),('CRÈME'),('CROCODILE'),
('CUISINE'),('DAME'),('DÉ'),('DENT'),('DÉSERT'),('DIAMANT'),('DINOSAURE'),('DOCTEUR'),('DRAGON'),('DRAPEAU'),('DOUCHE'),('ÉCHELLE'),('ÉCOLE'),
('ÉCRAN'),('ÉGLISE'),('ÉLÉPHANT'),('ENFER'),('ÉPÉE'),('ÉPICE'),('ESPION'),('ÉTOILE'),('FANTÔME'),('FÉE'),('FER'),('FERME'),('FEU'),('FEUILLE'),
('FILM'),('FLÈCHE'),('FLEUR'),('FOOT'),('FORÊT'),('FOUR'),('FRAISE'),('FROMAGE'),('FUSÉE'),('GANT'),('GARAGE'),('GÂTEAU'),('GÉANT'),('GLACE'),
('GOLF'),('GORILLE'),('GRAINE'),('GRENOUILLE'),('GUERRE'),('GUITARE'),('HÉLICOPTÈRE'),('HÉROS'),('HIVER'),('HÔPITAL'),('HÔTEL'),('HUILE'),('ÎLE'),
('INDIEN'),('INTERNET'),('JARDIN'),('JEU'),('JOURNAL'),('JUPITER'),('KANGOUROU'),('LAIT'),('LAMPE'),('LAPIN'),('LASER'),('LETTRE'),('LICORNE'),
('LION'),('LIT'),('LIVRE'),('LOUP'),('LUNE'),('LUNETTES'),('MACHINE'),('MAGIE'),('MAIN'),('MAISON'),('MARCHÉ'),('MARIAGE'),('MASQUE'),('MÉDECIN'),
('MER'),('MÉTRO'),('MICRO'),('MIEL'),('MILLIONNAIRE'),('MINE'),('MIROIR'),('MODE'),('MOMIE'),('MONTAGNE'),('MONTRE'),('MORT'),('MOTO'),('MOUCHE'),
('MOUSTACHE'),('MUR'),('MUSÉE'),('NEIGE'),('NEZ'),('NINJA'),('NOËL'),('NUAGE'),('NUIT'),('ŒIL'),('ŒUF'),('OISEAU'),('OMBRE'),('OPÉRA'),('OR'),
('ORAGE'),('ORANGE'),('OREILLE'),('OS'),('OURS'),('PAIN'),('PALAIS'),('PANDA'),('PAPIER'),('PARACHUTE'),('PARIS'),('PÊCHE'),('PEINTURE'),('PIANO'),
('PIED'),('PIERRE'),('PILOTE'),('PINGOUIN'),('PIRATE'),('PISCINE'),('PISTOLET'),('PIZZA'),('PLAGE'),('PLANÈTE'),('PLUME'),('PNEU'),('POCHE'),
('POISON'),('POISSON'),('POLICE'),('POMME'),('POMPIER'),('PONT'),('PORTE'),('POSTE'),('POUBELLE'),('POULE'),('PRINCESSE'),('PRISON'),('PYRAMIDE'),
('RADIO'),('RAP'),('REINE'),('REQUIN'),('RESTAURANT'),('RÊVE'),('RHUME'),('RIVIÈRE'),('ROBOT'),('ROI'),('ROME'),('ROSE'),('ROUE'),('RUBAN'),
('SABLE'),('SAC'),('SAPIN'),('SATELLITE'),('SAVON'),('SCÈNE'),('SECRET'),('SEL'),('SERPENT'),('SINGE'),('SIRÈNE'),('SKI'),('SOLDAT'),('SOLEIL'),
('SORCIÈRE'),('SOURIS'),('SOUS-MARIN'),('SPORT'),('STADE'),('STAR'),('STYLO'),('SUCRE'),('TABLE'),('TABLEAU'),('TACHE'),('TAPIS'),('TAXI'),
('TÉLÉPHONE'),('TEMPLE'),('TENNIS'),('TENTE'),('TÊTE'),('THÉ'),('TIGRE'),('TOILE'),('TOMATE'),('TONNERRE'),('TORTUE'),('TOUR'),('TRAIN'),('TRÉSOR'),
('TROU'),('TRUFFE'),('USINE'),('VACHE'),('VAISSEAU'),('VALISE'),('VAMPIRE'),('VELO'),('VENT'),('VER'),('VERRE'),('VIDÉO'),('VILLAGE'),('VIN'),
('VIRUS'),('VOITURE'),('VOLCAN'),('VOLEUR'),('YAOURT'),('ZÈBRE'),('ZOMBIE'),('ZOO'),('BOULE'),('CANNE'),('CHAMP'),('COMPTE'),('COUP'),('CRÉDIT'),
('ÉCLAIR'),('FILET'),('GRUE'),('LIGNE'),('MANCHE'),('NOTE'),('PALME'),('PAGE'),('PILE'),('PLATEAU'),('POINT'),('POMPE'),('RAYON'),('SCIE'),('TIMBRE'),
('TOURNOI'),('VAGUE'),('BOUCHON'),('BUS'),('CAVE'),('CIRCUIT'),('CORNET'),('COURANT'),('FIGURE'),('GRAIN'),('LANGUE'),('LUNETTE'),('MOULE'),('ORDRE'),
('PIQUE'),('PLAN'),('PRESSE'),('SIÈGE'),('TALON'),('TITRE'),('TRIANGLE'),('BARRE'),('BOUTON'),('CABLE'),('COLONNE'),('CROIX'),('ÉTAT'),('FORCE')
on conflict do nothing;
