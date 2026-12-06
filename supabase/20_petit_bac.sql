-- Petit Bac Express : une lettre, 5 catégories, le premier qui a tout rempli peut dire STOP.
-- Tout passe par la fonction public.petit_bac(action, code, options). Les réponses restent cachées (pb_reponses)
-- jusqu'à la fin de l'écriture ; ensuite elles s'affichent pour le vote (on peut contester une réponse).

create table public.pb_parties (
  id uuid primary key default gen_random_uuid(),
  code text not null unique,
  hote uuid not null references public.joueurs(id) on delete cascade,
  statut text not null default 'salon' check (statut in ('salon', 'ecriture', 'vote', 'resultats', 'finie')),
  reglages jsonb not null default '{"manches": 5, "categories": ["Rappeur", "Footballeur", "Perso de manga", "Marque", "Ville ou pays", "Film ou série", "YouTubeur ou streamer", "Champion LoL", "Bouffe", "Un truc dans une chambre"], "perso": []}'::jsonb,
  joueurs jsonb not null default '[]'::jsonb,          -- [{id, pseudo, score, gagne}]
  manche int not null default 0,
  lettre text,
  lettres_jouees text[] not null default '{}',
  categories text[] not null default '{}',             -- les 5 catégories de la manche en cours
  debut timestamptz,                                    -- fin de la roulette : on peut écrire
  fin_phase timestamptz,
  stop_par uuid,
  ont_fini jsonb not null default '[]'::jsonb,          -- écriture : qui a tout rempli ; vote : qui a fini de voter
  revue jsonb,                                          -- vote : réponses de chacun par catégorie
  contestations jsonb not null default '{}'::jsonb,     -- {"catégorie:joueur": [qui conteste]}
  resultat jsonb,                                       -- fin de manche : points de chacun, réponses refusées
  historique jsonb not null default '[]'::jsonb,
  dernier_evenement text,
  numero int not null default 0,
  version int not null default 0,
  cree_le timestamptz not null default now(),
  maj_le timestamptz not null default now()
);
alter table public.pb_parties enable row level security;
create policy "Les joueurs connectés lisent les parties" on public.pb_parties for select to authenticated using (true);
alter table public.pb_parties replica identity full;
alter publication supabase_realtime add table public.pb_parties;

-- Réponses de la manche : personne ne les lit directement, seule la fonction les montre au moment du vote.
create table public.pb_reponses (
  partie_id uuid references public.pb_parties(id) on delete cascade,
  manche int not null,
  joueur uuid not null,
  reponses jsonb not null default '[]'::jsonb,
  primary key (partie_id, manche, joueur)
);
alter table public.pb_reponses enable row level security;

-- « Le Havre » = « havre », « Éclair » = « eclair » : minuscules, sans accents, sans article, lettres et chiffres seulement.
create or replace function public.pb_simple(t text) returns text language sql immutable set search_path = '' as $$
  select regexp_replace(translate(lower(replace(replace(coalesce(t, ''), 'œ', 'oe'), 'Œ', 'oe')),
    'àáâäãåçéèêëíìîïñóòôöõúùûüýÿ', 'aaaaaaceeeeiiiinooooouuuuyy'), '[^a-z0-9]', '', 'g')
$$;
create or replace function public.pb_normaliser(t text) returns text language sql immutable set search_path = '' as $$
  select public.pb_simple(regexp_replace(lower(btrim(coalesce(t, ''))), '^(les |le |la |l''|l’|un |une |des |the )', ''))
$$;
-- La réponse commence par la lettre (avec ou sans son article : « Le Havre » marche pour H et pour L).
create or replace function public.pb_lettre_ok(t text, l text) returns boolean language sql immutable set search_path = '' as $$
  select public.pb_simple(t) <> '' and (left(public.pb_simple(t), 1) = lower(l) or left(public.pb_normaliser(t), 1) = lower(l))
$$;

-- Fin de l'écriture : on rassemble les réponses de chacun, catégorie par catégorie.
create or replace function public.pb_revue(p public.pb_parties) returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  res jsonb := '[]'::jsonb; cat text; i int := 0; lignes jsonb; j jsonb; rep text;
begin
  foreach cat in array p.categories loop
    lignes := '[]'::jsonb;
    for j in select * from jsonb_array_elements(p.joueurs) loop
      select left(btrim(coalesce(r.reponses->>i, '')), 40) into rep from public.pb_reponses r
        where r.partie_id = p.id and r.manche = p.manche and r.joueur = (j->>'id')::uuid;
      rep := coalesce(rep, '');
      lignes := lignes || jsonb_build_object('j', j->>'id', 'r', rep, 'lettre', public.pb_lettre_ok(rep, p.lettre));
    end loop;
    res := res || jsonb_build_object('nom', cat, 'reponses', lignes);
    i := i + 1;
  end loop;
  return res;
end $$;

-- Fin du vote : 2 points pour une réponse unique, 1 si quelqu'un a la même, 0 si vide, mauvaise lettre ou refusée.
-- Refusée = contestée par plus de la moitié des autres joueurs. +1 au joueur qui a dit STOP s'il n'a rien de refusé.
create or replace function public.pb_compter(p public.pb_parties) returns public.pb_parties language plpgsql security definer set search_path = '' as $$
declare
  n int := jsonb_array_length(p.joueurs);
  cat jsonb; ligne jsonb; i int := 0; nb_contest int; valide boolean; cle text;
  points jsonb := '{}'::jsonb; refusees jsonb := '[]'::jsonb; details jsonb := '[]'::jsonb;
  valides jsonb; norm text; meme int; pts int; stop_ok boolean := true; joueurs jsonb := '[]'::jsonb; j jsonb;
begin
  for j in select * from jsonb_array_elements(p.joueurs) loop points := points || jsonb_build_object(j->>'id', 0); end loop;
  for cat in select * from jsonb_array_elements(p.revue) loop
    valides := '[]'::jsonb;
    for ligne in select * from jsonb_array_elements(cat->'reponses') loop
      cle := i || ':' || (ligne->>'j');
      nb_contest := coalesce(jsonb_array_length(p.contestations->cle), 0);
      valide := (ligne->>'lettre')::boolean and nb_contest * 2 <= (n - 1);
      if (ligne->>'lettre')::boolean and not valide then
        refusees := refusees || jsonb_build_object('cat', i, 'j', ligne->>'j');
        if (ligne->>'j')::uuid = p.stop_par then stop_ok := false; end if;
      end if;
      if (ligne->>'r') <> '' and not (ligne->>'lettre')::boolean and (ligne->>'j')::uuid = p.stop_par then stop_ok := false; end if;
      if valide then valides := valides || jsonb_build_object('j', ligne->>'j', 'n', public.pb_normaliser(ligne->>'r')); end if;
    end loop;
    for ligne in select * from jsonb_array_elements(valides) loop
      norm := ligne->>'n';
      select count(*) into meme from jsonb_array_elements(valides) v where v->>'n' = norm;
      pts := case when meme > 1 then 1 else 2 end;
      points := jsonb_set(points, array[ligne->>'j'], to_jsonb((points->>(ligne->>'j'))::int + pts));
      details := details || jsonb_build_object('cat', i, 'j', ligne->>'j', 'pts', pts);
    end loop;
    i := i + 1;
  end loop;
  if p.stop_par is not null and stop_ok and points ? p.stop_par::text then
    points := jsonb_set(points, array[p.stop_par::text], to_jsonb((points->>p.stop_par::text)::int + 1));
  end if;
  for j in select * from jsonb_array_elements(p.joueurs) loop
    joueurs := joueurs || jsonb_set(j, '{score}', to_jsonb(coalesce((j->>'score')::int, 0) + coalesce((points->>(j->>'id'))::int, 0)));
  end loop;
  p.joueurs := joueurs;
  p.resultat := jsonb_build_object('points', points, 'refusees', refusees, 'details', details,
    'stop', p.stop_par, 'stop_bonus', p.stop_par is not null and stop_ok);
  p.historique := (p.historique || jsonb_build_object('manche', p.manche, 'lettre', p.lettre, 'categories', to_jsonb(p.categories),
    'revue', p.revue, 'resultat', p.resultat));
  p.statut := 'resultats';
  p.fin_phase := now() + interval '8 seconds';
  p.dernier_evenement := 'Manche ' || p.manche || ' : points comptés.';
  return p;
end $$;

-- Nouvelle manche : une lettre jamais tirée dans la partie, 5 catégories au hasard parmi celles du salon.
create or replace function public.pb_nouvelle_manche(p public.pb_parties) returns public.pb_parties language plpgsql security definer set search_path = '' as $$
declare
  dispo text[]; pool text[];
begin
  select array_agg(l) into dispo from unnest(string_to_array('A B C D E F G H I J L M N O P R S T V', ' ')) l
    where not l = any(p.lettres_jouees);
  if dispo is null then dispo := string_to_array('A B C D E F G H I J L M N O P R S T V', ' '); p.lettres_jouees := '{}'; end if;
  p.lettre := dispo[1 + floor(random() * array_length(dispo, 1))::int];
  p.lettres_jouees := p.lettres_jouees || p.lettre;
  select array_agg(c order by random()) into pool from (
    select distinct c from (
      select jsonb_array_elements_text(p.reglages->'categories') c
      union all select jsonb_array_elements_text(coalesce(p.reglages->'perso', '[]'::jsonb))) t where btrim(c) <> '') u;
  p.categories := pool[1:5];
  p.manche := p.manche + 1;
  p.statut := 'ecriture';
  p.debut := now() + interval '3 seconds';
  p.fin_phase := p.debut + interval '60 seconds';
  p.stop_par := null;
  p.ont_fini := '[]'::jsonb;
  p.revue := null;
  p.contestations := '{}'::jsonb;
  p.resultat := null;
  p.dernier_evenement := 'Manche ' || p.manche || ' : lettre ' || p.lettre || ' !';
  return p;
end $$;

create or replace function public.petit_bac(action text, p_code text default null, options jsonb default '{}')
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  moi uuid := auth.uid();
  mon_pseudo text;
  p public.pb_parties;
  code_vise text := upper(btrim(coalesce(p_code, '')));
  essai text; reps jsonb; i int; cle text; liste jsonb; cats jsonb; perso jsonb; meilleur int; n int;
begin
  select pseudo into mon_pseudo from public.joueurs where id = moi;
  if moi is null or mon_pseudo is null then raise exception 'Choisis d''abord ton pseudo.'; end if;

  if action = 'creer' then
    loop
      essai := '';
      for k in 1..4 loop essai := essai || substr('ABCDEFGHJKLMNPQRSTUVWXYZ', 1 + floor(random() * 24)::int, 1); end loop;
      begin
        insert into public.pb_parties (code, hote, joueurs, dernier_evenement)
          values (essai, moi, jsonb_build_array(jsonb_build_object('id', moi, 'pseudo', mon_pseudo, 'score', 0)), mon_pseudo || ' a créé la partie.')
          returning * into p;
        exit;
      exception when unique_violation then null;
      end;
    end loop;
    return to_jsonb(p);
  end if;

  select * into p from public.pb_parties where code = code_vise order by (statut = 'salon') desc, maj_le desc limit 1 for update;
  if not found then raise exception 'Aucune partie avec ce code.'; end if;

  if action = 'rejoindre' then
    if not p.joueurs @> jsonb_build_array(jsonb_build_object('id', moi::text)) then
      if p.statut <> 'salon' then raise exception 'La partie a déjà commencé.'; end if;
      if jsonb_array_length(p.joueurs) >= 10 then raise exception 'La partie est pleine (10 joueurs).'; end if;
      p.joueurs := p.joueurs || jsonb_build_object('id', moi, 'pseudo', mon_pseudo, 'score', 0);
      p.dernier_evenement := mon_pseudo || ' a rejoint.';
    else
      return to_jsonb(p);
    end if;

  elsif not p.joueurs @> jsonb_build_array(jsonb_build_object('id', moi::text)) then
    raise exception 'Tu ne joues pas dans cette partie.';

  elsif action = 'quitter' then
    if p.statut not in ('salon', 'finie') then raise exception 'On ne quitte pas une partie en cours.'; end if;
    select coalesce(jsonb_agg(j), '[]'::jsonb) into liste from jsonb_array_elements(p.joueurs) j where j->>'id' <> moi::text;
    if jsonb_array_length(liste) = 0 then delete from public.pb_parties where id = p.id; return '{}'::jsonb; end if;
    p.joueurs := liste;
    if p.hote = moi then p.hote := (liste->0->>'id')::uuid; end if;
    p.dernier_evenement := mon_pseudo || ' est parti.';

  elsif action = 'configurer' then
    if p.hote <> moi or p.statut <> 'salon' then raise exception 'Seul l''hôte règle la partie.'; end if;
    select coalesce(jsonb_agg(distinct left(btrim(c), 30)), '[]'::jsonb) into cats
      from jsonb_array_elements_text(coalesce(options->'categories', p.reglages->'categories')) c where btrim(c) <> '';
    select coalesce(jsonb_agg(left(btrim(c), 30)), '[]'::jsonb) into perso
      from (select c from jsonb_array_elements_text(coalesce(options->'perso', p.reglages->'perso')) c where length(btrim(c)) >= 2 limit 3) t;
    if jsonb_array_length(cats) + jsonb_array_length(perso) < 5 then raise exception 'Il faut au moins 5 catégories.'; end if;
    p.reglages := jsonb_build_object('manches', case when (options->>'manches')::int in (5, 8, 10) then (options->>'manches')::int else coalesce((p.reglages->>'manches')::int, 5) end,
      'categories', cats, 'perso', perso);

  elsif action in ('lancer', 'rejouer') then
    if p.hote <> moi then raise exception 'Seul l''hôte peut lancer.'; end if;
    if action = 'lancer' and p.statut <> 'salon' then raise exception 'La partie est déjà lancée.'; end if;
    if action = 'rejouer' then
      if p.statut <> 'finie' then raise exception 'La partie n''est pas finie.'; end if;
      select jsonb_agg(jsonb_build_object('id', j->>'id', 'pseudo', j->>'pseudo', 'score', 0)) into p.joueurs from jsonb_array_elements(p.joueurs) j;
      p.statut := 'salon'; p.manche := 0; p.lettre := null; p.lettres_jouees := '{}'; p.historique := '[]'::jsonb;
      p.revue := null; p.resultat := null; p.fin_phase := null; p.debut := null;
      p.dernier_evenement := 'Nouvelle partie : en attente de l''hôte.';
    else
      select jsonb_agg(jsonb_build_object('id', j->>'id', 'pseudo', j->>'pseudo', 'score', 0)) into p.joueurs from jsonb_array_elements(p.joueurs) j;
      p.historique := '[]'::jsonb; p.lettres_jouees := '{}'; p.manche := 0;
      p.numero := p.numero + 1;
      p := public.pb_nouvelle_manche(p);
    end if;

  elsif action in ('ecrire', 'stop') then
    if p.statut <> 'ecriture' or now() > p.fin_phase + interval '1500 milliseconds' then
      if action = 'stop' then raise exception 'Trop tard !'; end if;
      return to_jsonb(p);
    end if;
    select coalesce(jsonb_agg(left(btrim(coalesce(x, '')), 40) order by o), '[]'::jsonb) into reps
      from jsonb_array_elements_text(coalesce(options->'reponses', '[]'::jsonb)) with ordinality as t(x, o) where o <= 5;
    insert into public.pb_reponses (partie_id, manche, joueur, reponses) values (p.id, p.manche, moi, reps)
      on conflict (partie_id, manche, joueur) do update set reponses = excluded.reponses;
    -- Toutes les cases remplies : on le signale (sans montrer les réponses).
    select count(*) into n from jsonb_array_elements_text(reps) x where btrim(x) <> '';
    if n >= array_length(p.categories, 1) and not p.ont_fini @> jsonb_build_array(moi::text) then
      p.ont_fini := p.ont_fini || to_jsonb(moi::text);
    elsif n < array_length(p.categories, 1) and p.ont_fini @> jsonb_build_array(moi::text) then
      select coalesce(jsonb_agg(x), '[]'::jsonb) into p.ont_fini from jsonb_array_elements(p.ont_fini) x where x <> to_jsonb(moi::text);
    end if;
    if action = 'stop' then
      if p.stop_par is not null then raise exception 'Quelqu''un a déjà dit STOP.'; end if;
      if now() < p.debut then raise exception 'Attends la lettre !'; end if;
      if n < array_length(p.categories, 1) then raise exception 'Remplis toutes les cases avant de dire STOP.'; end if;
      p.stop_par := moi;
      p.fin_phase := least(p.fin_phase, now() + interval '5 seconds');
      p.dernier_evenement := mon_pseudo || ' a dit STOP !';
    elsif p.ont_fini = (select ont_fini from public.pb_parties where id = p.id) then
      return to_jsonb(p);   -- simple sauvegarde : rien de visible n'a changé
    end if;

  elsif action = 'contester' then
    if p.statut <> 'vote' then return to_jsonb(p); end if;
    i := (options->>'cat')::int;
    if i is null or i < 0 or i >= jsonb_array_length(p.revue) or (options->>'joueur') = moi::text then raise exception 'Vote impossible.'; end if;
    cle := i || ':' || (options->>'joueur');
    liste := coalesce(p.contestations->cle, '[]'::jsonb);
    if liste @> jsonb_build_array(moi::text) then
      select coalesce(jsonb_agg(x), '[]'::jsonb) into liste from jsonb_array_elements(liste) x where x <> to_jsonb(moi::text);
    else
      liste := liste || to_jsonb(moi::text);
    end if;
    p.contestations := jsonb_set(p.contestations, array[cle], liste);

  elsif action = 'pret' then
    if p.statut <> 'vote' then return to_jsonb(p); end if;
    if not p.ont_fini @> jsonb_build_array(moi::text) then p.ont_fini := p.ont_fini || to_jsonb(moi::text); end if;
    if jsonb_array_length(p.ont_fini) >= jsonb_array_length(p.joueurs) then p := public.pb_compter(p); end if;

  elsif action = 'temps' then
    if p.fin_phase is null or now() < p.fin_phase + interval '1500 milliseconds' then return to_jsonb(p); end if;
    if p.statut = 'ecriture' then
      p.revue := public.pb_revue(p);
      p.statut := 'vote'; p.ont_fini := '[]'::jsonb; p.contestations := '{}'::jsonb;
      p.fin_phase := now() + interval '45 seconds';
      p.dernier_evenement := 'Vérifiez les réponses !';
    elsif p.statut = 'vote' then
      p := public.pb_compter(p);
    elsif p.statut = 'resultats' then
      if p.manche >= coalesce((p.reglages->>'manches')::int, 5) then
        select max((j->>'score')::int) into meilleur from jsonb_array_elements(p.joueurs) j;
        select jsonb_agg(jsonb_set(j, '{gagne}', to_jsonb(jsonb_array_length(p.joueurs) > 1 and (j->>'score')::int = meilleur))) into p.joueurs
          from jsonb_array_elements(p.joueurs) j;
        p.statut := 'finie'; p.fin_phase := null;
        p.dernier_evenement := 'Partie terminée !';
      else
        p := public.pb_nouvelle_manche(p);
      end if;
    else
      return to_jsonb(p);
    end if;

  else
    raise exception 'Action inconnue.';
  end if;

  update public.pb_parties set
    hote = p.hote, statut = p.statut, reglages = p.reglages, joueurs = p.joueurs, manche = p.manche, lettre = p.lettre,
    lettres_jouees = p.lettres_jouees, categories = p.categories, debut = p.debut, fin_phase = p.fin_phase, stop_par = p.stop_par,
    ont_fini = p.ont_fini, revue = p.revue, contestations = p.contestations, resultat = p.resultat, historique = p.historique,
    dernier_evenement = p.dernier_evenement, numero = p.numero, version = p.version + 1, maj_le = now()
  where id = p.id returning * into p;
  return to_jsonb(p);
end $$;

revoke all on function public.petit_bac(text, text, jsonb) from public, anon;
grant execute on function public.petit_bac(text, text, jsonb) to authenticated;
revoke all on function public.pb_revue(public.pb_parties), public.pb_compter(public.pb_parties), public.pb_nouvelle_manche(public.pb_parties) from public, anon, authenticated;

-- Classement : à partir de 2 joueurs, le meilleur score gagne.
create or replace function public.noter_resultat_petit_bac() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if new.statut = 'finie' and old.statut is distinct from 'finie' and jsonb_array_length(new.joueurs) >= 2 then
    insert into public.resultats (jeu, partie_id, joueur_id, gagne)
    select 'petit-bac', new.id, (j->>'id')::uuid, coalesce((j->>'gagne')::boolean, false)
    from jsonb_array_elements(new.joueurs) j where exists (select 1 from public.joueurs p where p.id = (j->>'id')::uuid);
  end if;
  return new;
end $$;
create trigger pb_parties_resultat after update on public.pb_parties for each row execute function public.noter_resultat_petit_bac();
revoke execute on function public.noter_resultat_petit_bac() from public, anon, authenticated;

alter table public.resultats drop constraint if exists resultats_jeu_check;
alter table public.resultats add constraint resultats_jeu_check
  check (jeu in ('roland-gamos', 'casting', 'undercover', 'blind-test', 'plus-ou-moins', 'gribouille', 'petit-bac'));

-- Invitations : on garde la liste actuelle et on ajoute « petit-bac ».
do $$
declare regle text;
begin
  select pg_get_expr(conbin, conrelid) into strict regle from pg_constraint
    where conrelid = 'public.invitations'::regclass and conname = 'invitations_jeu_check';
  alter table public.invitations drop constraint invitations_jeu_check;
  execute format('alter table public.invitations add constraint invitations_jeu_check check ((%s) or jeu = %L)', regle, 'petit-bac');
end $$;

-- Présence dans les salons (absents, retrait après 20 s, bandeau « Revenir »).
create or replace function public.salon_table(p_page text) returns text language sql immutable set search_path = public as $$
  select case p_page when 'roland-gamos' then 'rg_parties' when 'casting' then 'rg_parties' when 'undercover' then 'uc_parties'
    when 'blind-test' then 'bt_parties' when 'plus-ou-moins' then 'pm_parties' when 'gribouille' then 'gb_parties'
    when 'petit-bac' then 'pb_parties' end
$$;

-- Changement de pseudo : aussi propagé aux parties de Petit Bac en cours.
do $$
declare def text;
begin
  def := pg_get_functiondef('public.changer_pseudo(text)'::regprocedure);
  if position('''pb_parties''' in def) = 0 then
    def := replace(def, '''gb_parties''] loop', '''gb_parties'', ''pb_parties''] loop');
    execute def;
  end if;
end $$;
