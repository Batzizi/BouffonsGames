-- Motus : le même mot pour tout le monde, la 1re lettre est donnée, 6 essais.
-- Mode « solo » : chacun sa grille (1v1, 1v1v1…). Mode « duo » : 2 équipes de 2, une grille par équipe, on joue chacun son tour.
-- La 1re équipe qui trouve gagne la manche ; la partie se joue en 2, 3 ou 5 manches gagnantes.

create table public.mo_solutions (mot text primary key, longueur int generated always as (length(mot)) stored);
alter table public.mo_solutions enable row level security;

create table public.mo_parties (
  id uuid primary key default gen_random_uuid(),
  code text not null unique,
  hote uuid not null references public.joueurs(id) on delete cascade,
  statut text not null default 'salon' check (statut in ('salon', 'jeu', 'fin_manche', 'finie')),
  reglages jsonb not null default '{"mode": "solo", "longueur": 0, "objectif": 3}'::jsonb,
  joueurs jsonb not null default '[]'::jsonb,        -- [{id, pseudo, equipe, gagne}]
  equipes jsonb not null default '[]'::jsonb,        -- manche en cours : [{joueurs, couleurs[], essayeurs[], tour, trouve, fini}]
  scores int[] not null default '{}',
  manche int not null default 0,
  lettre text,
  longueur int,
  gagnant int,                                        -- équipe qui a gagné la manche (null : personne)
  mot_revele text,
  debut timestamptz,
  fin_phase timestamptz,
  historique jsonb not null default '[]'::jsonb,
  dernier_evenement text,
  numero int not null default 0,
  version int not null default 0,
  cree_le timestamptz not null default now(),
  maj_le timestamptz not null default now()
);
alter table public.mo_parties enable row level security;
create policy "Les joueurs connectés lisent les parties" on public.mo_parties for select to authenticated using (true);
alter table public.mo_parties replica identity full;
alter publication supabase_realtime add table public.mo_parties;

-- Le mot à trouver et les mots déjà joués : jamais lisibles directement.
create table public.mo_secrets (partie_id uuid primary key references public.mo_parties(id) on delete cascade, mot text, deja text[] not null default '{}');
alter table public.mo_secrets enable row level security;

-- Les lettres tapées : seule l'équipe qui joue sur la grille peut les lire (les adversaires ne voient que les couleurs).
create table public.mo_grilles (
  partie_id uuid references public.mo_parties(id) on delete cascade,
  manche int not null,
  equipe int not null,
  joueurs uuid[] not null,
  essais text[] not null default '{}',
  primary key (partie_id, manche, equipe)
);
alter table public.mo_grilles enable row level security;
create policy "Mon équipe lit sa grille" on public.mo_grilles for select to authenticated using (auth.uid() = any(joueurs));

-- Couleurs Motus : R = bien placée, J = présente ailleurs, . = absente (les doublons sont comptés comme au vrai Motus).
create or replace function public.mo_couleurs(essai text, mot text) returns text language plpgsql immutable set search_path = '' as $$
declare
  res text[] := array_fill('.'::text, array[length(mot)]);
  reste text[] := '{}';
  i int; k int;
begin
  for i in 1..length(mot) loop
    if substr(essai, i, 1) = substr(mot, i, 1) then res[i] := 'R'; else reste := reste || substr(mot, i, 1); end if;
  end loop;
  for i in 1..length(mot) loop
    if res[i] <> 'R' then
      k := array_position(reste, substr(essai, i, 1));
      if k is not null then res[i] := 'J'; reste := reste[1:k-1] || reste[k+1:]; end if;
    end if;
  end loop;
  return array_to_string(res, '');
end $$;

create or replace function public.mo_nouvelle_manche(p public.mo_parties) returns public.mo_parties language plpgsql security definer set search_path = '' as $$
declare
  s public.mo_secrets; lg int; m text; eq jsonb := '[]'::jsonb; e jsonb; i int := 0;
begin
  select * into s from public.mo_secrets where partie_id = p.id;
  lg := coalesce(nullif((p.reglages->>'longueur')::int, 0), 6 + floor(random() * 3)::int);
  select mot into m from public.mo_solutions where longueur = lg and not mot = any(coalesce(s.deja, '{}')) order by random() limit 1;
  if m is null then select mot into m from public.mo_solutions where longueur = lg order by random() limit 1; end if;
  update public.mo_secrets set mot = m, deja = (deja || m)[greatest(1, cardinality(deja) - 60):] where partie_id = p.id;
  -- Équipes : en solo, une par joueur ; en duo, l'équipe 0 et l'équipe 1.
  if p.reglages->>'mode' = 'duo' then
    for i in 0..1 loop
      select jsonb_agg(j->>'id' order by o) into e from jsonb_array_elements(p.joueurs) with ordinality t(j, o) where (j->>'equipe')::int = i;
      eq := eq || jsonb_build_object('joueurs', e, 'couleurs', '[]'::jsonb, 'essayeurs', '[]'::jsonb, 'tour', (p.manche) % 2, 'trouve', false, 'fini', false);
    end loop;
  else
    select jsonb_agg(jsonb_build_object('joueurs', jsonb_build_array(j->>'id'), 'couleurs', '[]'::jsonb, 'essayeurs', '[]'::jsonb, 'tour', 0, 'trouve', false, 'fini', false) order by o)
      into eq from jsonb_array_elements(p.joueurs) with ordinality t(j, o);
  end if;
  p.equipes := eq;
  p.manche := p.manche + 1;
  for i in 0..jsonb_array_length(eq) - 1 loop
    insert into public.mo_grilles (partie_id, manche, equipe, joueurs)
      values (p.id, p.manche, i, array(select jsonb_array_elements_text(eq->i->'joueurs'))::uuid[]);
  end loop;
  p.lettre := left(m, 1); p.longueur := lg; p.gagnant := null; p.mot_revele := null;
  p.statut := 'jeu';
  p.debut := now() + interval '2 seconds';
  p.fin_phase := p.debut + interval '180 seconds';
  p.dernier_evenement := 'Manche ' || p.manche || ' : un mot de ' || lg || ' lettres en ' || p.lettre || '.';
  return p;
end $$;

-- Fin de manche : on montre le mot, on compte la manche gagnée.
create or replace function public.mo_finir_manche(p public.mo_parties, equipe int) returns public.mo_parties language plpgsql security definer set search_path = '' as $$
declare m text;
begin
  select mot into m from public.mo_secrets where partie_id = p.id;
  p.gagnant := equipe; p.mot_revele := m;
  if equipe is not null then p.scores[equipe + 1] := p.scores[equipe + 1] + 1; end if;
  p.historique := p.historique || jsonb_build_object('manche', p.manche, 'mot', m, 'gagnant', equipe,
    'essais', (select coalesce(jsonb_agg(jsonb_array_length(e->'couleurs')), '[]'::jsonb) from jsonb_array_elements(p.equipes) e));
  p.statut := 'fin_manche';
  p.fin_phase := now() + interval '6 seconds';
  return p;
end $$;

create or replace function public.motus(action text, p_code text default null, options jsonb default '{}')
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  moi uuid := auth.uid();
  mon_pseudo text;
  p public.mo_parties;
  code_vise text := upper(btrim(coalesce(p_code, '')));
  essai text; couleurs text; e jsonb; mon_eq int; nb_eq int; i int; liste jsonb; mot text; max_j int;
begin
  select pseudo into mon_pseudo from public.joueurs where id = moi;
  if moi is null or mon_pseudo is null then raise exception 'Choisis d''abord ton pseudo.'; end if;

  if action = 'creer' then
    loop
      essai := '';
      for k in 1..4 loop essai := essai || substr('ABCDEFGHJKLMNPQRSTUVWXYZ', 1 + floor(random() * 24)::int, 1); end loop;
      begin
        insert into public.mo_parties (code, hote, joueurs, dernier_evenement)
          values (essai, moi, jsonb_build_array(jsonb_build_object('id', moi, 'pseudo', mon_pseudo, 'equipe', 0)), mon_pseudo || ' a créé la partie.')
          returning * into p;
        insert into public.mo_secrets (partie_id) values (p.id);
        exit;
      exception when unique_violation then null;
      end;
    end loop;
    return to_jsonb(p);
  end if;

  select * into p from public.mo_parties where code = code_vise order by (statut = 'salon') desc, maj_le desc limit 1 for update;
  if not found then raise exception 'Aucune partie avec ce code.'; end if;
  max_j := case when p.reglages->>'mode' = 'duo' then 4 else 6 end;

  if action = 'rejoindre' then
    if p.joueurs @> jsonb_build_array(jsonb_build_object('id', moi::text)) then return to_jsonb(p); end if;
    if p.statut <> 'salon' then raise exception 'La partie a déjà commencé.'; end if;
    if jsonb_array_length(p.joueurs) >= max_j then raise exception 'La partie est pleine.'; end if;
    p.joueurs := p.joueurs || jsonb_build_object('id', moi, 'pseudo', mon_pseudo, 'equipe', jsonb_array_length(p.joueurs) % 2);
    p.dernier_evenement := mon_pseudo || ' a rejoint.';

  elsif not p.joueurs @> jsonb_build_array(jsonb_build_object('id', moi::text)) then
    raise exception 'Tu ne joues pas dans cette partie.';

  elsif action = 'quitter' then
    if p.statut not in ('salon', 'finie') then raise exception 'On ne quitte pas une partie en cours.'; end if;
    select coalesce(jsonb_agg(j), '[]'::jsonb) into liste from jsonb_array_elements(p.joueurs) j where j->>'id' <> moi::text;
    if jsonb_array_length(liste) = 0 then delete from public.mo_parties where id = p.id; return '{}'::jsonb; end if;
    p.joueurs := liste;
    if p.hote = moi then p.hote := (liste->0->>'id')::uuid; end if;
    p.dernier_evenement := mon_pseudo || ' est parti.';

  elsif action = 'configurer' then
    if p.hote <> moi or p.statut <> 'salon' then raise exception 'Seul l''hôte règle la partie.'; end if;
    if options->>'mode' = 'duo' and jsonb_array_length(p.joueurs) > 4 then raise exception 'Le 2 contre 2 se joue à 4 joueurs maximum.'; end if;
    p.reglages := jsonb_build_object(
      'mode', case when options->>'mode' in ('solo', 'duo') then options->>'mode' else p.reglages->>'mode' end,
      'longueur', case when (options->>'longueur')::int in (0, 6, 7, 8) then (options->>'longueur')::int else (p.reglages->>'longueur')::int end,
      'objectif', case when (options->>'objectif')::int in (2, 3, 5) then (options->>'objectif')::int else (p.reglages->>'objectif')::int end);

  elsif action = 'melanger' then
    if p.hote <> moi or p.statut <> 'salon' then raise exception 'Seul l''hôte fait les équipes.'; end if;
    select jsonb_agg(jsonb_set(j, '{equipe}', to_jsonb(((rn - 1) % 2)::int))) into p.joueurs
      from (select j, row_number() over (order by random()) rn from jsonb_array_elements(p.joueurs) j) t;
    p.dernier_evenement := 'Équipes mélangées !';

  elsif action = 'changer_equipe' then
    if p.statut <> 'salon' or p.reglages->>'mode' <> 'duo' then raise exception 'Pas d''équipes à changer.'; end if;
    select jsonb_agg(case when j->>'id' = moi::text then jsonb_set(j, '{equipe}', to_jsonb(1 - (j->>'equipe')::int)) else j end) into p.joueurs
      from jsonb_array_elements(p.joueurs) j;

  elsif action in ('lancer', 'rejouer') then
    if p.hote <> moi then raise exception 'Seul l''hôte peut lancer.'; end if;
    if action = 'rejouer' then
      if p.statut <> 'finie' then raise exception 'La partie n''est pas finie.'; end if;
      select jsonb_agg(j - 'gagne') into p.joueurs from jsonb_array_elements(p.joueurs) j;
      p.statut := 'salon'; p.manche := 0; p.equipes := '[]'::jsonb; p.historique := '[]'::jsonb; p.scores := '{}';
      p.lettre := null; p.longueur := null; p.mot_revele := null; p.fin_phase := null;
      p.dernier_evenement := 'Nouvelle partie : en attente de l''hôte.';
    else
      if p.statut <> 'salon' then raise exception 'La partie est déjà lancée.'; end if;
      if p.reglages->>'mode' = 'duo' then
        if jsonb_array_length(p.joueurs) <> 4 then raise exception 'Le 2 contre 2 se joue à 4 joueurs exactement.'; end if;
        if (select count(*) from jsonb_array_elements(p.joueurs) j where (j->>'equipe')::int = 0) <> 2 then
          raise exception 'Il faut 2 joueurs dans chaque équipe.';
        end if;
        p.scores := array[0, 0];
      else
        p.scores := array_fill(0, array[jsonb_array_length(p.joueurs)]);
      end if;
      select jsonb_agg(j - 'gagne') into p.joueurs from jsonb_array_elements(p.joueurs) j;
      p.manche := 0; p.historique := '[]'::jsonb; p.numero := p.numero + 1;
      p := public.mo_nouvelle_manche(p);
    end if;

  elsif action = 'proposer' then
    if p.statut <> 'jeu' then raise exception 'Pas de manche en cours.'; end if;
    if now() < p.debut - interval '300 milliseconds' then raise exception 'Attends le top départ !'; end if;
    if now() > p.fin_phase + interval '1 second' then raise exception 'Temps écoulé !'; end if;
    select o - 1 into mon_eq from jsonb_array_elements(p.equipes) with ordinality t(eqx, o) where eqx->'joueurs' @> to_jsonb(moi::text);
    e := p.equipes->mon_eq;
    if (e->>'trouve')::boolean or (e->>'fini')::boolean then raise exception 'Ta grille est terminée.'; end if;
    if e->'joueurs'->>((e->>'tour')::int % jsonb_array_length(e->'joueurs')) <> moi::text then raise exception 'C''est au tour de ton coéquipier.'; end if;
    essai := upper(translate(btrim(coalesce(options->>'mot', '')), 'àáâäãåçéèêëíìîïñóòôöõúùûüýÿ', 'aaaaaaceeeeiiiinooooouuuuyy'));
    if essai !~ '^[A-Z]+$' or length(essai) <> p.longueur then raise exception 'Le mot doit faire % lettres.', p.longueur; end if;
    if left(essai, 1) <> p.lettre then raise exception 'Le mot doit commencer par %.', p.lettre; end if;
    if exists (select 1 from public.mo_grilles g where g.partie_id = p.id and g.manche = p.manche and g.equipe = mon_eq and essai = any(g.essais)) then
      raise exception 'Mot déjà proposé.';
    end if;
    select s.mot into mot from public.mo_secrets s where s.partie_id = p.id;
    couleurs := public.mo_couleurs(essai, mot);
    update public.mo_grilles set essais = essais || essai where partie_id = p.id and manche = p.manche and equipe = mon_eq;
    e := jsonb_set(e, '{couleurs}', (e->'couleurs') || to_jsonb(couleurs));
    e := jsonb_set(e, '{essayeurs}', (e->'essayeurs') || to_jsonb(moi::text));
    e := jsonb_set(e, '{tour}', to_jsonb((e->>'tour')::int + 1));
    if essai = mot then
      e := jsonb_set(e, '{trouve}', 'true');
      p.equipes := jsonb_set(p.equipes, array[mon_eq::text], e);
      p := public.mo_finir_manche(p, mon_eq);
      p.dernier_evenement := mon_pseudo || ' a trouvé le mot !';
    else
      if jsonb_array_length(e->'couleurs') >= 6 then e := jsonb_set(e, '{fini}', 'true'); end if;
      p.equipes := jsonb_set(p.equipes, array[mon_eq::text], e);
      if not exists (select 1 from jsonb_array_elements(p.equipes) x where not (x->>'fini')::boolean) then
        p := public.mo_finir_manche(p, null);
        p.dernier_evenement := 'Personne n''a trouvé.';
      else
        p.dernier_evenement := null;
      end if;
    end if;

  elsif action = 'temps' then
    if p.fin_phase is null or now() < p.fin_phase + interval '1 second' then return to_jsonb(p); end if;
    if p.statut = 'jeu' then
      p := public.mo_finir_manche(p, null);
      p.dernier_evenement := 'Temps écoulé !';
    elsif p.statut = 'fin_manche' then
      if (select max(x) from unnest(p.scores) x) >= coalesce((p.reglages->>'objectif')::int, 3) or p.manche >= 15 then
        select max(x) into i from unnest(p.scores) x;
        nb_eq := jsonb_array_length(p.equipes);
        select jsonb_agg(jsonb_set(j, '{gagne}', to_jsonb(jsonb_array_length(p.joueurs) > 1 and
          p.scores[1 + (select o - 1 from jsonb_array_elements(p.equipes) with ordinality t(x, o) where x->'joueurs' @> to_jsonb(j->>'id'))] = i)))
          into p.joueurs from jsonb_array_elements(p.joueurs) j;
        p.statut := 'finie'; p.fin_phase := null;
        p.dernier_evenement := 'Partie terminée !';
      else
        p := public.mo_nouvelle_manche(p);
      end if;
    else
      return to_jsonb(p);
    end if;

  else
    raise exception 'Action inconnue.';
  end if;

  update public.mo_parties set
    hote = p.hote, statut = p.statut, reglages = p.reglages, joueurs = p.joueurs, equipes = p.equipes, scores = p.scores, manche = p.manche,
    lettre = p.lettre, longueur = p.longueur, gagnant = p.gagnant, mot_revele = p.mot_revele, debut = p.debut, fin_phase = p.fin_phase,
    historique = p.historique, dernier_evenement = p.dernier_evenement, numero = p.numero, version = p.version + 1, maj_le = now()
  where id = p.id returning * into p;
  return to_jsonb(p);
end $$;

revoke all on function public.motus(text, text, jsonb) from public, anon;
grant execute on function public.motus(text, text, jsonb) to authenticated;
revoke all on function public.mo_nouvelle_manche(public.mo_parties), public.mo_finir_manche(public.mo_parties, int) from public, anon, authenticated;

create or replace function public.noter_resultat_motus() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if new.statut = 'finie' and old.statut is distinct from 'finie' and jsonb_array_length(new.joueurs) >= 2 then
    insert into public.resultats (jeu, partie_id, joueur_id, gagne)
    select 'motus', new.id, (j->>'id')::uuid, coalesce((j->>'gagne')::boolean, false)
    from jsonb_array_elements(new.joueurs) j where exists (select 1 from public.joueurs p where p.id = (j->>'id')::uuid);
  end if;
  return new;
end $$;
create trigger mo_parties_resultat after update on public.mo_parties for each row execute function public.noter_resultat_motus();
revoke execute on function public.noter_resultat_motus() from public, anon, authenticated;

do $$
declare regle text;
begin
  select pg_get_expr(conbin, conrelid) into strict regle from pg_constraint where conrelid = 'public.resultats'::regclass and conname = 'resultats_jeu_check';
  alter table public.resultats drop constraint resultats_jeu_check;
  execute format('alter table public.resultats add constraint resultats_jeu_check check ((%s) or jeu = %L)', regle, 'motus');
  select pg_get_expr(conbin, conrelid) into strict regle from pg_constraint where conrelid = 'public.invitations'::regclass and conname = 'invitations_jeu_check';
  alter table public.invitations drop constraint invitations_jeu_check;
  execute format('alter table public.invitations add constraint invitations_jeu_check check ((%s) or jeu = %L)', regle, 'motus');
end $$;

create or replace function public.salon_table(p_page text) returns text language sql immutable set search_path = public as $$
  select case p_page when 'roland-gamos' then 'rg_parties' when 'casting' then 'rg_parties' when 'undercover' then 'uc_parties'
    when 'blind-test' then 'bt_parties' when 'plus-ou-moins' then 'pm_parties' when 'gribouille' then 'gb_parties'
    when 'petit-bac' then 'pb_parties' when 'motus' then 'mo_parties' end
$$;

do $$
declare def text;
begin
  def := pg_get_functiondef('public.changer_pseudo(text)'::regprocedure);
  if position('''mo_parties''' in def) = 0 then
    def := replace(def, '''pb_parties''] loop', '''pb_parties'', ''mo_parties''] loop');
    execute def;
  end if;
end $$;
insert into public.mo_solutions (mot) values ('ABRICOT'),('ACCENT'),('ACCIDENT'),('ACTEUR'),('AEROPORT'),('AFFICHE'),('AGENDA'),('AIGUILLE'),('ALPHABET'),('AMBIANCE'),('AMITIE'),('ANANAS'),('ANIMAL'),('ANNEAU'),('APPAREIL'),('ARBITRE'),('ARGENT'),('ARMOIRE'),('ARROSOIR'),('ARTISTE'),('ASSIETTE'),('ATELIER'),('AVENIR'),('AVENTURE'),('AVOCAT'),('BAGARRE'),('BAGUETTE'),('BALADE'),('BALCON'),('BALEINE'),('BALLON'),('BANANE'),('BANQUE'),('BARBIER'),('BARRIERE'),('BASKET'),('BATEAU'),('BATTERIE'),('BEAUTE'),('BERCEAU'),('BESOIN'),('BIBERON'),('BIJOUX'),('BILLET'),('BISCUIT'),('BLESSURE'),('BLOUSON'),('BOISSON'),('BONBON'),('BONHEUR'),('BONNET'),('BOUCHER'),('BOUGIE'),('BOULETTE'),('BOUQUET'),('BOUTIQUE'),('BOUTON'),('BRACELET'),('BRIQUET'),('BROCHE'),('BUREAU'),('BUTEUR'),('CABANE'),('CADEAU'),('CAHIER'),('CAMION'),('CAMPAGNE'),('CANAPE'),('CANARD'),('CARNAVAL'),('CARNET'),('CAROTTE'),('CARTABLE'),('CASQUE'),('CASSETTE'),('CERISE'),('CERVEAU'),('CHAISE'),('CHAMBRE'),('CHAMPION'),('CHANSON'),('CHAPEAU'),('CHARGEUR'),('CHATEAU'),('CHAUSSON'),('CHEMISE'),('CHEVAL'),('CHEVEUX'),('CHICHA'),('CHIFFRE'),('CHOCOLAT'),('CINEMA'),('CITRON'),('CLASSEUR'),('CLAVIER'),('CLIENT'),('COCHON'),('COLLIER'),('COMBAT'),('COMPTE'),('CONCERT'),('CONSOLE'),('COPAIN'),('COQUILLE'),('CORBEAU'),('CORNER'),('COUPLET'),('COURONNE'),('COUSIN'),('COUTEAU'),('CRAYON'),('CROQUE'),('CUISINE'),('CULTURE'),('DANSEUR'),('DAUPHIN'),('DEFAITE'),('DEFENSE'),('DENTISTE'),('DESSERT'),('DESSIN'),('DIAMANT'),('DIMANCHE'),('DOCTEUR'),('DOMICILE'),('DONJON'),('DRAGON'),('DRAPEAU'),('DRIBBLE'),('ECHARPE'),('ECOUTE'),('EGLISE'),('ELEPHANT'),('EMISSION'),('ENCEINTE'),('ENFANT'),('ENIGME'),('ENTREE'),('EPONGE'),('EQUIPE'),('ESCALIER'),('ESCARGOT'),('ESPOIR'),('ETOILE'),('EXAMEN'),('EXERCICE'),('FAMILLE'),('FANTOME'),('FARINE'),('FAUTEUIL'),('FENETRE'),('FESTIVAL'),('FIDELE'),('FINALE'),('FLEUVE'),('FONTAINE'),('FOOTBALL'),('FORMULE'),('FOURMI'),('FRAISE'),('FRAPPE'),('FRITES'),('FROMAGE'),('GAGNANT'),('GALAXIE'),('GARAGE'),('GARDERIE'),('GARDIEN'),('GATEAU'),('GAUFRE'),('GIRAFE'),('GLACIER'),('GORILLE'),('GRAINE'),('GRENIER'),('GUITARE'),('HAMSTER'),('HISTOIRE'),('HOPITAL'),('HORIZON'),('HORLOGE'),('INSECTE'),('INTERNET'),('JARDIN'),('JONGLEUR'),('JOUEUR'),('JOURNAL'),('JUMEAUX'),('KARAOKE'),('LEGENDE'),('LEOPARD'),('LETTRE'),('LICORNE'),('LIQUIDE'),('LOGEMENT'),('LUMIERE'),('LUNETTES'),('MACHINE'),('MAILLOT'),('MAISON'),('MANETTE'),('MANTEAU'),('MAQUETTE'),('MARATHON'),('MARCHE'),('MARMITE'),('MARMOTTE'),('MATELAS'),('MEDAILLE'),('MEDECINE'),('MELODIE'),('MENSONGE'),('MESSAGE'),('MINUTE'),('MIROIR'),('MISSION'),('MIXTAPE'),('MONSTRE'),('MONTAGNE'),('MONUMENT'),('MOUCHOIR'),('MOUTON'),('MUSIQUE'),('MYSTERE'),('NATURE'),('NIVEAU'),('NOUVELLE'),('OISEAU'),('OLIVIER'),('OMELETTE'),('ORANGE'),('OREILLER'),('PALMIER'),('PANIER'),('PANTALON'),('PAPILLON'),('PARCOURS'),('PARFUM'),('PARTIE'),('PASSION'),('PATATE'),('PATIENCE'),('PATINAGE'),('PAYSAGE'),('PECHEUR'),('PEIGNE'),('PELOUSE'),('PENALTY'),('PERRUQUE'),('PETANQUE'),('PINGOUIN'),('PIRATE'),('PISCINE'),('PISTACHE'),('PLANETE'),('PLATINE'),('PLAYLIST'),('PLONGEON'),('POISSON'),('POLICE'),('POMPIER'),('PORTABLE'),('PORTAIL'),('POUBELLE'),('POULET'),('POUSSIN'),('PRINCE'),('PRISON'),('PROMESSE'),('PSEUDO'),('PUZZLE'),('PYRAMIDE'),('QUARTIER'),('QUESTION'),('RACINE'),('RAPPEUR'),('RAQUETTE'),('RECETTE'),('REFRAIN'),('REPORTER'),('REQUIN'),('REVEIL'),('RIDEAU'),('RIVIERE'),('ROBINET'),('ROCHER'),('ROULETTE'),('RUISSEAU'),('SABLIER'),('SALADE'),('SAMOURAI'),('SANDALE'),('SANDWICH'),('SANGLIER'),('SARDINE'),('SAUCISSE'),('SCORPION'),('SECRET'),('SERPENT'),('SERVEUR'),('SIFFLET'),('SILENCE'),('SOIREE'),('SOLDAT'),('SOLEIL'),('SORCIER'),('SOUCOUPE'),('SOURIRE'),('SOUVENIR'),('SPECTRE'),('STRATEGE'),('STREAMER'),('STUDIO'),('SUCETTE'),('SURPRISE'),('TABLEAU'),('TABOURET'),('TAMBOUR'),('TARTINE'),('TEMPETE'),('TEMPLIER'),('TENNIS'),('TERRAIN'),('TERRASSE'),('TIROIR'),('TOBOGGAN'),('TOMATE'),('TONNEAU'),('TONNERRE'),('TORTUE'),('TOUPIE'),('TOURNEE'),('TOURNOI'),('TRACTEUR'),('TRESOR'),('TRIBUNE'),('TRIOMPHE'),('TROPHEE'),('TRUITE'),('TUNNEL'),('UNIFORME'),('VACANCES'),('VAISSEAU'),('VALISE'),('VAMPIRE'),('VENDREDI'),('VICTOIRE'),('VILAIN'),('VILLAGE'),('VIOLON'),('VISAGE'),('VOISIN'),('VOITURE'),('VOLCAN'),('VOYAGE'),('ZOMBIE');
