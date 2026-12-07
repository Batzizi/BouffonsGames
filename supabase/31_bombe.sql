-- La Bombe des mots (à la Bomb Party) — nouvelle version.
-- Une syllabe s'affiche : le joueur qui tient la bombe doit taper un mot qui la CONTIENT (n'importe où dans le mot).
-- Mot valide : la bombe passe au suivant avec une nouvelle syllabe. La mèche a une durée cachée : quand elle explose,
-- celui qui tient la bombe perd une vie. Utiliser toutes les lettres bonus (A à V, sauf K) rapporte une vie.
-- Le dernier en vie gagne. Dictionnaire : bb_mots (323 000 mots, conjugaisons comprises), syllabes : bb_syllabes.
-- Tout passe par public.bombe(action, code, options). L'heure de l'explosion reste secrète (bb_secrets).

create table public.bb_parties (
  id uuid primary key default gen_random_uuid(),
  code text not null unique,
  hote uuid not null references public.joueurs(id) on delete cascade,
  statut text not null default 'salon' check (statut in ('salon', 'jeu', 'finie')),
  reglages jsonb not null default '{"vies": 2, "difficulte": "normal"}'::jsonb,
  joueurs jsonb not null default '[]'::jsonb,   -- [{id, pseudo, vies, lettres, vivant, mots, dernier, score, gagne}]
  tour uuid,                                     -- qui tient la bombe
  syllabe text,
  coup int not null default 0,                   -- numéro du coup (change à chaque passage de bombe)
  allumee_le timestamptz,                        -- début de la mèche en cours (sa durée reste secrète)
  evenement jsonb,                               -- dernier évènement : {type: mot|rate|boum|vie, joueur, mot, raison}
  gagnant uuid,
  fin_phase timestamptz,
  dernier_evenement text,
  numero int not null default 0,
  version int not null default 0,
  cree_le timestamptz not null default now(),
  maj_le timestamptz not null default now()
);
alter table public.bb_parties enable row level security;
create policy "Les joueurs connectés lisent les parties" on public.bb_parties for select to authenticated using (true);
alter table public.bb_parties replica identity full;
alter publication supabase_realtime add table public.bb_parties;

create table public.bb_secrets (partie_id uuid primary key references public.bb_parties(id) on delete cascade, explosion timestamptz);
alter table public.bb_secrets enable row level security;
create table public.bb_utilises (partie_id uuid references public.bb_parties(id) on delete cascade, numero int, mot text, primary key (partie_id, numero, mot));
alter table public.bb_utilises enable row level security;

-- « Œuf-de-Pâques » → « oeufdepaques »
create or replace function public.bb_norm(t text) returns text language sql immutable set search_path = '' as $$
  select regexp_replace(translate(replace(replace(lower(coalesce(t, '')), 'œ', 'oe'), 'æ', 'ae'),
    'àâäáãåçéèêëíìîïñóòôöõúùûüýÿ', 'aaaaaaceeeeiiiinooooouuuuyy'), '[^a-z]', '', 'g')
$$;

-- Une syllabe au hasard selon la difficulté (nombre de mots qui la contiennent).
create or replace function public.bb_tirer(difficulte text, sauf text default null) returns text language sql volatile security definer set search_path = '' as $$
  select syllabe from public.bb_syllabes
  where nb >= case difficulte when 'facile' then 2500 when 'difficile' then 250 else 800 end
    and nb < case difficulte when 'difficile' then 1200 else 1000000 end
    and syllabe is distinct from sauf
  order by random() limit 1
$$;

-- Joueur vivant suivant dans l'ordre.
create or replace function public.bb_suivant(p public.bb_parties, apres uuid) returns uuid language sql stable set search_path = '' as $$
  with l as (select (j->>'id')::uuid id, o from jsonb_array_elements(p.joueurs) with ordinality as x(j, o) where (j->>'vivant')::boolean),
       moi as (select o from jsonb_array_elements(p.joueurs) with ordinality as x(j, o) where j->>'id' = apres::text)
  select coalesce((select id from l where o > (select o from moi) order by o limit 1), (select id from l order by o limit 1))
$$;

-- Nouvelle mèche (au lancement et après chaque explosion) : 12 à 28 secondes, secrètes.
create or replace function public.bb_allumer(p public.bb_parties) returns public.bb_parties language plpgsql security definer set search_path = '' as $$
begin
  p.allumee_le := now();
  insert into public.bb_secrets (partie_id, explosion) values (p.id, now() + make_interval(secs => 12 + random() * 16))
    on conflict (partie_id) do update set explosion = excluded.explosion;
  return p;
end $$;

create or replace function public.bombe(action text, p_code text default null, options jsonb default '{}')
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  moi uuid := auth.uid();
  mon_pseudo text;
  p public.bb_parties;
  code_vise text := upper(btrim(coalesce(p_code, '')));
  essai text; liste jsonb; moi_j jsonb; m text; brut text; explosion timestamptz; vivants int; morts int; nv int; vmax int;
  alphabet constant text := 'abcdefghijlmnopqrstuv';
  lettres text; bonus boolean := false;
begin
  select pseudo into mon_pseudo from public.joueurs where id = moi;
  if moi is null or mon_pseudo is null then raise exception 'Choisis d''abord ton pseudo.'; end if;

  if action = 'creer' then
    loop
      essai := '';
      for k in 1..4 loop essai := essai || substr('ABCDEFGHJKLMNPQRSTUVWXYZ', 1 + floor(random() * 24)::int, 1); end loop;
      begin
        insert into public.bb_parties (code, hote, joueurs, dernier_evenement)
          values (essai, moi, jsonb_build_array(jsonb_build_object('id', moi, 'pseudo', mon_pseudo, 'vies', 2, 'lettres', '', 'vivant', true, 'mots', 0, 'score', 0)),
                  mon_pseudo || ' a créé la partie.')
          returning * into p;
        exit;
      exception when unique_violation then null;
      end;
    end loop;
    return to_jsonb(p);
  end if;

  select * into p from public.bb_parties where code = code_vise order by (statut = 'salon') desc, maj_le desc limit 1 for update;
  if not found then raise exception 'Aucune partie avec ce code.'; end if;
  select j into moi_j from jsonb_array_elements(p.joueurs) j where j->>'id' = moi::text;

  if action = 'rejoindre' then
    if moi_j is not null then return to_jsonb(p); end if;
    if p.statut <> 'salon' then raise exception 'La partie a déjà commencé.'; end if;
    if jsonb_array_length(p.joueurs) >= 12 then raise exception 'La partie est pleine (12 joueurs).'; end if;
    p.joueurs := p.joueurs || jsonb_build_object('id', moi, 'pseudo', mon_pseudo, 'vies', 2, 'lettres', '', 'vivant', true, 'mots', 0, 'score', 0);
    p.dernier_evenement := mon_pseudo || ' a rejoint.';

  elsif moi_j is null then
    raise exception 'Tu ne joues pas dans cette partie.';

  elsif action = 'quitter' then
    if p.statut <> 'salon' and p.statut <> 'finie' then raise exception 'On ne quitte pas une partie en cours.'; end if;
    select coalesce(jsonb_agg(j order by o), '[]'::jsonb) into liste from jsonb_array_elements(p.joueurs) with ordinality as x(j, o) where j->>'id' <> moi::text;
    if jsonb_array_length(liste) = 0 then delete from public.bb_parties where id = p.id; return '{}'::jsonb; end if;
    p.joueurs := liste;
    if p.hote = moi then p.hote := (liste->0->>'id')::uuid; end if;
    p.dernier_evenement := mon_pseudo || ' est parti.';

  elsif action = 'configurer' then
    if p.hote <> moi or p.statut <> 'salon' then raise exception 'Seul l''hôte règle la partie.'; end if;
    p.reglages := jsonb_build_object(
      'vies', case when (options->>'vies')::int in (1, 2, 3) then (options->>'vies')::int else coalesce((p.reglages->>'vies')::int, 2) end,
      'difficulte', case when options->>'difficulte' in ('facile', 'normal', 'difficile') then options->>'difficulte' else coalesce(p.reglages->>'difficulte', 'normal') end);

  elsif action in ('lancer', 'rejouer') then
    if p.hote <> moi then raise exception 'Seul l''hôte peut lancer.'; end if;
    if action = 'rejouer' then
      if p.statut <> 'finie' then raise exception 'La partie n''est pas finie.'; end if;
      p.statut := 'salon'; p.tour := null; p.syllabe := null; p.evenement := null; p.gagnant := null; p.allumee_le := null;
      p.dernier_evenement := 'Nouvelle partie : en attente de l''hôte.';
    else
      if p.statut <> 'salon' then raise exception 'La partie est déjà lancée.'; end if;
      if jsonb_array_length(p.joueurs) < 2 then raise exception 'Il faut au moins 2 joueurs.'; end if;
      nv := coalesce((p.reglages->>'vies')::int, 2);
      -- Ordre de passage au hasard, tout le monde repart à zéro.
      select jsonb_agg(jsonb_build_object('id', j->>'id', 'pseudo', j->>'pseudo', 'vies', nv, 'lettres', '', 'vivant', true, 'mots', 0, 'score', 0) order by random())
        into p.joueurs from jsonb_array_elements(p.joueurs) j;
      p.numero := p.numero + 1; p.statut := 'jeu'; p.gagnant := null; p.coup := 1;
      p.tour := (p.joueurs->0->>'id')::uuid;
      p.syllabe := public.bb_tirer(p.reglages->>'difficulte');
      p.evenement := jsonb_build_object('type', 'debut');
      p := public.bb_allumer(p);
      p.dernier_evenement := 'La bombe est allumée !';
    end if;

  elsif action = 'mot' then
    -- Le joueur qui tient la bombe propose un mot.
    if p.statut <> 'jeu' then raise exception 'La partie n''est pas en cours.'; end if;
    if p.tour <> moi then raise exception 'Ce n''est pas ton tour.'; end if;
    if coalesce((options->>'coup')::int, p.coup) <> p.coup then return to_jsonb(p); end if;
    select s.explosion into explosion from public.bb_secrets s where s.partie_id = p.id;
    brut := left(btrim(coalesce(options->>'mot', '')), 40);
    m := public.bb_norm(brut);
    if now() >= explosion then
      return to_jsonb(p);   -- trop tard : la bombe a déjà sauté (le prochain « temps » s'en occupe)
    elsif position(p.syllabe in m) = 0 then
      p.evenement := jsonb_build_object('type', 'rate', 'joueur', moi, 'mot', brut, 'raison', 'syllabe');
    elsif not exists (select 1 from public.bb_mots where mot = m) then
      p.evenement := jsonb_build_object('type', 'rate', 'joueur', moi, 'mot', brut, 'raison', 'dico');
    elsif exists (select 1 from public.bb_utilises where partie_id = p.id and numero = p.numero and mot = m) then
      p.evenement := jsonb_build_object('type', 'rate', 'joueur', moi, 'mot', brut, 'raison', 'deja');
    else
      insert into public.bb_utilises (partie_id, numero, mot) values (p.id, p.numero, m);
      -- Lettres bonus : toutes les lettres de A à V (sauf K) → une vie en plus.
      lettres := coalesce(moi_j->>'lettres', '');
      for i in 1..length(m) loop
        if position(substr(m, i, 1) in alphabet) > 0 and position(substr(m, i, 1) in lettres) = 0 then lettres := lettres || substr(m, i, 1); end if;
      end loop;
      vmax := greatest(3, coalesce((p.reglages->>'vies')::int, 2));
      nv := (moi_j->>'vies')::int;
      if length(lettres) >= length(alphabet) then
        lettres := ''; bonus := true;
        nv := least(vmax, nv + 1);
      end if;
      select jsonb_agg(case when j->>'id' = moi::text then j || jsonb_build_object('lettres', lettres, 'vies', nv,
          'mots', (j->>'mots')::int + 1, 'dernier', jsonb_build_object('mot', brut, 'ok', true)) else j end order by o)
        into p.joueurs from jsonb_array_elements(p.joueurs) with ordinality as x(j, o);
      p.evenement := jsonb_build_object('type', 'mot', 'joueur', moi, 'mot', brut, 'syllabe', p.syllabe, 'bonus', bonus);
      p.tour := public.bb_suivant(p, moi);
      p.syllabe := public.bb_tirer(p.reglages->>'difficulte', p.syllabe);
      p.coup := p.coup + 1;
      -- Chaque joueur a au moins 3 secondes devant lui.
      update public.bb_secrets s set explosion = greatest(s.explosion, now() + interval '3 seconds') where s.partie_id = p.id;
      p.dernier_evenement := mon_pseudo || ' : « ' || brut || ' »';
    end if;
    if (p.evenement->>'type') = 'rate' then
      select jsonb_agg(case when j->>'id' = moi::text then j || jsonb_build_object('dernier', jsonb_build_object('mot', brut, 'ok', false)) else j end order by o)
        into p.joueurs from jsonb_array_elements(p.joueurs) with ordinality as x(j, o);
    end if;

  elsif action = 'temps' then
    -- Appelé régulièrement par les pages : la bombe a-t-elle sauté ?
    if p.statut <> 'jeu' then return to_jsonb(p); end if;
    select s.explosion into explosion from public.bb_secrets s where s.partie_id = p.id;
    if explosion is null or now() < explosion then return to_jsonb(p); end if;
    select count(*) filter (where not (j->>'vivant')::boolean) into morts from jsonb_array_elements(p.joueurs) j;
    select jsonb_agg(case when j->>'id' = p.tour::text then j || jsonb_build_object('vies', greatest(0, (j->>'vies')::int - 1),
        'vivant', (j->>'vies')::int > 1, 'score', case when (j->>'vies')::int > 1 then 0 else morts + 1 end) else j end order by o)
      into p.joueurs from jsonb_array_elements(p.joueurs) with ordinality as x(j, o);
    select x->>'pseudo' into m from jsonb_array_elements(p.joueurs) x where x->>'id' = p.tour::text;
    p.evenement := jsonb_build_object('type', 'boum', 'joueur', p.tour, 'syllabe', p.syllabe);
    p.dernier_evenement := 'BOUM ! ' || m || ' perd une vie.';
    select count(*) into vivants from jsonb_array_elements(p.joueurs) j where (j->>'vivant')::boolean;
    if vivants <= 1 then
      select (j->>'id')::uuid into p.gagnant from jsonb_array_elements(p.joueurs) j where (j->>'vivant')::boolean limit 1;
      select jsonb_agg(j || jsonb_build_object('gagne', (j->>'id')::uuid = p.gagnant,
          'score', case when (j->>'id')::uuid = p.gagnant then jsonb_array_length(p.joueurs) else (j->>'score')::int end) order by o)
        into p.joueurs from jsonb_array_elements(p.joueurs) with ordinality as x(j, o);
      p.statut := 'finie'; p.tour := null; p.allumee_le := null;
      select x->>'pseudo' into m from jsonb_array_elements(p.joueurs) x where x->>'id' = p.gagnant::text;
      p.dernier_evenement := coalesce(m, '?') || ' remporte la partie !';
    else
      p.tour := public.bb_suivant(p, p.tour);
      p.syllabe := public.bb_tirer(p.reglages->>'difficulte', p.syllabe);
      p.coup := p.coup + 1;
      p := public.bb_allumer(p);
    end if;

  else
    raise exception 'Action inconnue.';
  end if;

  update public.bb_parties set
    hote = p.hote, statut = p.statut, reglages = p.reglages, joueurs = p.joueurs, tour = p.tour, syllabe = p.syllabe, coup = p.coup,
    allumee_le = p.allumee_le, evenement = p.evenement, gagnant = p.gagnant, fin_phase = p.fin_phase, dernier_evenement = p.dernier_evenement,
    numero = p.numero, version = p.version + 1, maj_le = now()
  where id = p.id returning * into p;
  return to_jsonb(p);
end $$;

-- Pour la fin de partie : un exemple de mot possible pour une syllabe (« il y avait PRESQUE »).
create or replace function public.bombe_exemple(p_syllabe text) returns text language sql stable security definer set search_path = '' as $$
  select mot from public.bb_mots where mot like '%' || public.bb_norm(p_syllabe) || '%' and length(mot) between 5 and 10 order by random() limit 1
$$;

revoke all on function public.bombe(text, text, jsonb), public.bombe_exemple(text) from public, anon;
grant execute on function public.bombe(text, text, jsonb), public.bombe_exemple(text) to authenticated;
revoke all on function public.bb_tirer(text, text), public.bb_suivant(public.bb_parties, uuid), public.bb_allumer(public.bb_parties) from public, anon, authenticated;

-- Branchement au site (classement, invitations, salons, pseudo, sessions)
create trigger bb_parties_resultat after update on public.bb_parties for each row execute function public.noter_resultat_generique('bombe-des-mots');
create trigger bb_session after update on public.bb_parties for each row execute function public.session_noter();
do $$
declare regle text; def text;
begin
  select pg_get_expr(conbin, conrelid) into strict regle from pg_constraint where conrelid = 'public.resultats'::regclass and conname = 'resultats_jeu_check';
  alter table public.resultats drop constraint resultats_jeu_check;
  execute format('alter table public.resultats add constraint resultats_jeu_check check ((%s) or jeu = %L)', regle, 'bombe-des-mots');
  def := pg_get_functiondef('public.changer_pseudo(text)'::regprocedure);
  if position('''bb_parties''' in def) = 0 then execute replace(def, '''me_parties''] loop', '''me_parties'', ''bb_parties''] loop'); end if;
  def := pg_get_functiondef('public.session_noter()'::regprocedure);
  if position('bb_parties' in def) = 0 then execute replace(def, '''me_parties'')', '''me_parties'', ''bb_parties'')'); end if;
  def := pg_get_functiondef('public.session_jeux()'::regprocedure);
  if position('bombe-des-mots' in def) = 0 then execute replace(def, '''memes'']', '''memes'', ''bombe-des-mots'']'); end if;
  def := pg_get_functiondef('public.session_lancer_etape(uuid, uuid, text)'::regprocedure);
  if position('bb_parties' in def) = 0 then
    execute replace(def, '    else false end;',
      '    when v_jeu = ''bombe-des-mots'' then exists (select 1 from public.bb_parties where id = p_partie and hote = auth.uid())' || chr(10) || '    else false end;');
  end if;
end $$;

create or replace function public.salon_table(p_page text) returns text language sql immutable set search_path = public as $$
  select case p_page when 'roland-gamos' then 'rg_parties' when 'casting' then 'rg_parties' when 'undercover' then 'uc_parties'
    when 'blind-test' then 'bt_parties' when 'plus-ou-moins' then 'pm_parties' when 'gribouille' then 'gb_parties'
    when 'petit-bac' then 'pb_parties' when 'motus' then 'mo_parties'
    when 'nom-de-code' then 'nc_parties' when 'loup-garou' then 'lg_parties' when 'telephone' then 'tl_parties' when 'memes' then 'me_parties'
    when 'bombe-des-mots' then 'bb_parties' end
$$;
