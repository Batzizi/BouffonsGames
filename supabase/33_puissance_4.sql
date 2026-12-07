-- Puissance 4 : duel à 2 sur une grille 7 x 6, en une seule manche ; celui qui commence est tiré au sort.
-- Les autres joueurs du salon regardent et prennent la place du perdant à la partie suivante.
-- 30 s par coup, sinon le jeton tombe dans une colonne au hasard. Grille pleine : on rejoue.
-- Tout passe par public.puissance_4(action, code, options).
-- Grille : texte de 42 caractères, case = ligne * 7 + colonne (ligne 0 en haut). '.' vide, 'R' rouge, 'J' jaune.

begin;

create table public.p4_parties (
  id uuid primary key default gen_random_uuid(),
  code text not null unique,
  hote uuid not null references public.joueurs(id) on delete cascade,
  statut text not null default 'salon' check (statut in ('salon', 'jeu', 'finie')),
  reglages jsonb not null default '{"manches": 1}'::jsonb,
  joueurs jsonb not null default '[]'::jsonb,       -- [{id, pseudo, couleur: R|J|null, manches, gagne}] ; les 2 premiers jouent
  grille text not null default repeat('.', 42),
  tour text,                                         -- R|J
  premier text,                                      -- couleur qui a commencé la manche
  manche int not null default 0,
  phase text,                                        -- coup|fin_manche
  dernier jsonb,                                     -- dernier jeton posé {i, k, hasard}
  gagnantes int[] not null default '{}',             -- cases alignées de la manche
  vainqueur text,                                    -- de la manche : R|J|nul
  gagnant uuid,                                      -- de la partie
  raison text,
  coups int not null default 0,
  fin_phase timestamptz,
  dernier_evenement text,
  numero int not null default 0,
  version int not null default 0,
  cree_le timestamptz not null default now(),
  maj_le timestamptz not null default now()
);
alter table public.p4_parties enable row level security;
create policy "Les joueurs connectés lisent les parties" on public.p4_parties for select to authenticated using (true);
alter table public.p4_parties replica identity full;
alter publication supabase_realtime add table public.p4_parties;

-- Cases alignées avec le jeton posé en idx (4 ou plus), sinon tableau vide.
create or replace function public.p4_alignement(g text, idx int) returns int[] language plpgsql immutable set search_path = '' as $$
declare
  c text := substr(g, idx + 1, 1);
  l0 int := idx / 7; c0 int := idx % 7;
  d int[]; cases int[]; s int; l int; k int;
begin
  foreach d slice 1 in array array[[0, 1], [1, 0], [1, 1], [1, -1]] loop
    cases := array[idx];
    foreach s in array array[1, -1] loop
      l := l0 + d[1] * s; k := c0 + d[2] * s;
      while l between 0 and 5 and k between 0 and 6 and substr(g, l * 7 + k + 1, 1) = c loop
        cases := cases || (l * 7 + k);
        l := l + d[1] * s; k := k + d[2] * s;
      end loop;
    end loop;
    if array_length(cases, 1) >= 4 then return cases; end if;
  end loop;
  return '{}';
end $$;

create or replace function public.p4_id(p public.p4_parties, couleur text) returns text language sql immutable set search_path = '' as $$
  select j->>'id' from jsonb_array_elements(p.joueurs) j where j->>'couleur' = couleur limit 1
$$;

create or replace function public.p4_pseudo(p public.p4_parties, couleur text) returns text language sql immutable set search_path = '' as $$
  select j->>'pseudo' from jsonb_array_elements(p.joueurs) j where j->>'couleur' = couleur limit 1
$$;

-- Nouvelle manche : grille vide, celui qui n'a pas commencé la précédente commence.
create or replace function public.p4_nouvelle_manche(p public.p4_parties) returns public.p4_parties language plpgsql set search_path = '' as $$
begin
  p.manche := p.manche + 1;
  p.premier := case when p.premier = 'R' then 'J' when p.premier = 'J' then 'R' else 'R' end;
  p.tour := p.premier;
  p.grille := repeat('.', 42); p.gagnantes := '{}'; p.vainqueur := null; p.dernier := null; p.coups := 0;
  p.phase := 'coup'; p.fin_phase := now() + interval '30 seconds';
  p.dernier_evenement := case when p.manche > 1 then 'Match nul, on rejoue : ' else '' end || public.p4_pseudo(p, p.tour) || ' commence.';
  return p;
end $$;

create or replace function public.p4_finir(p public.p4_parties, gagnant text, raison text) returns public.p4_parties language plpgsql set search_path = '' as $$
begin
  p.gagnant := public.p4_id(p, gagnant)::uuid; p.raison := raison;
  select jsonb_agg(j || jsonb_build_object('gagne', j->>'couleur' = gagnant) order by o)
    into p.joueurs from jsonb_array_elements(p.joueurs) with ordinality as x(j, o);
  p.statut := 'finie'; p.phase := null; p.fin_phase := null; p.tour := null;
  p.dernier_evenement := public.p4_pseudo(p, gagnant) || ' gagne la partie !';
  return p;
end $$;

-- Un jeton tombe dans la colonne col pour la couleur dont c'est le tour.
create or replace function public.p4_poser(p public.p4_parties, col int, hasard boolean) returns public.p4_parties language plpgsql set search_path = '' as $$
declare l int; idx int := null; ligne int[]; objectif int := 1; n int;
begin
  for l in reverse 5..0 loop
    if substr(p.grille, l * 7 + col + 1, 1) = '.' then idx := l * 7 + col; exit; end if;
  end loop;
  if idx is null then raise exception 'Cette colonne est pleine.'; end if;
  p.grille := overlay(p.grille placing p.tour from idx + 1 for 1);
  -- Coups joués au hasard d'affilée (joueur absent) : remis à zéro dès qu'il joue lui-même.
  select jsonb_agg(case when j->>'couleur' = p.tour then j || jsonb_build_object('rates', case when hasard then coalesce((j->>'rates')::int, 0) + 1 else 0 end) else j end order by o)
    into p.joueurs from jsonb_array_elements(p.joueurs) with ordinality as x(j, o);
  p.coups := p.coups + 1;
  p.dernier := jsonb_build_object('i', idx, 'k', p.tour, 'hasard', hasard, 'n', p.coups);
  ligne := public.p4_alignement(p.grille, idx);
  if array_length(ligne, 1) >= 4 then
    p.gagnantes := ligne; p.vainqueur := p.tour;
    select jsonb_agg(case when j->>'couleur' = p.tour then j || jsonb_build_object('manches', coalesce((j->>'manches')::int, 0) + 1) else j end order by o)
      into p.joueurs from jsonb_array_elements(p.joueurs) with ordinality as x(j, o);
    select (j->>'manches')::int into n from jsonb_array_elements(p.joueurs) j where j->>'couleur' = p.tour;
    p.phase := 'fin_manche'; p.fin_phase := now() + interval '4 seconds';
    p.dernier_evenement := public.p4_pseudo(p, p.tour) || case when n >= objectif then ' aligne 4 jetons et gagne !' else ' gagne la manche !' end;
  elsif position('.' in p.grille) = 0 then
    p.vainqueur := 'nul'; p.phase := 'fin_manche'; p.fin_phase := now() + interval '4 seconds';
    p.dernier_evenement := 'Grille pleine : match nul, on rejoue.';
  else
    p.tour := case p.tour when 'R' then 'J' else 'R' end;
    p.fin_phase := now() + interval '30 seconds';
    p.dernier_evenement := case when hasard then 'Temps écoulé : jeton joué au hasard.' else null end;
  end if;
  return p;
end $$;

create or replace function public.puissance_4(action text, p_code text default null, options jsonb default '{}')
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  moi uuid := auth.uid();
  mon_pseudo text;
  p public.p4_parties;
  code_vise text := upper(btrim(coalesce(p_code, '')));
  essai text; liste jsonb; moi_j jsonb; col int; n int; objectif int; gagnant_id text; perdant_id text;
begin
  select pseudo into mon_pseudo from public.joueurs where id = moi;
  if moi is null or mon_pseudo is null then raise exception 'Choisis d''abord ton pseudo.'; end if;

  if action = 'creer' then
    loop
      essai := '';
      for k in 1..4 loop essai := essai || substr('ABCDEFGHJKLMNPQRSTUVWXYZ', 1 + floor(random() * 24)::int, 1); end loop;
      begin
        insert into public.p4_parties (code, hote, joueurs, dernier_evenement)
          values (essai, moi, jsonb_build_array(jsonb_build_object('id', moi, 'pseudo', mon_pseudo, 'manches', 0)), mon_pseudo || ' a créé la partie.')
          returning * into p;
        exit;
      exception when unique_violation then null;
      end;
    end loop;
    return to_jsonb(p);
  end if;

  select * into p from public.p4_parties where code = code_vise order by (statut = 'salon') desc, maj_le desc limit 1 for update;
  if not found then raise exception 'Aucune partie avec ce code.'; end if;
  select j into moi_j from jsonb_array_elements(p.joueurs) j where j->>'id' = moi::text;

  if action = 'rejoindre' then
    if moi_j is not null then return to_jsonb(p); end if;
    if jsonb_array_length(p.joueurs) >= 12 then raise exception 'La partie est pleine (12 joueurs).'; end if;
    -- On peut arriver pendant une partie : on la regarde, et on jouera la suivante.
    p.joueurs := p.joueurs || jsonb_build_object('id', moi, 'pseudo', mon_pseudo, 'manches', 0);
    p.dernier_evenement := mon_pseudo || case when p.statut = 'jeu' then ' regarde la partie.' else ' a rejoint.' end;

  elsif moi_j is null then
    raise exception 'Tu ne joues pas dans cette partie.';

  elsif action = 'quitter' then
    if p.statut = 'jeu' and moi_j->>'couleur' is not null then raise exception 'Abandonne d''abord la partie.'; end if;
    select coalesce(jsonb_agg(j order by o), '[]'::jsonb) into liste from jsonb_array_elements(p.joueurs) with ordinality as x(j, o) where j->>'id' <> moi::text;
    if jsonb_array_length(liste) = 0 then delete from public.p4_parties where id = p.id; return '{}'::jsonb; end if;
    p.joueurs := liste;
    if p.hote = moi then p.hote := (liste->0->>'id')::uuid; end if;
    p.dernier_evenement := mon_pseudo || ' est parti.';

  elsif action = 'configurer' then
    if p.hote <> moi or p.statut <> 'salon' then raise exception 'Seul l''hôte règle la partie.'; end if;
    p.reglages := jsonb_build_object('manches', 1);

  elsif action = 'echanger' then
    -- Dans le salon, l'hôte choisit qui joue : le joueur choisi passe en tête de file.
    if p.hote <> moi or p.statut <> 'salon' then raise exception 'Seul l''hôte choisit les joueurs.'; end if;
    select jsonb_agg(j order by (j->>'id' = options->>'id') desc, o) into p.joueurs from jsonb_array_elements(p.joueurs) with ordinality as x(j, o);

  elsif action in ('lancer', 'rejouer') then
    if p.hote <> moi then raise exception 'Seul l''hôte peut lancer.'; end if;
    if action = 'rejouer' then
      if p.statut <> 'finie' then raise exception 'La partie n''est pas finie.'; end if;
      -- Le gagnant reste, le perdant passe en fin de file, le premier qui attendait prend le rouge (il commence).
      -- Ordre : [challenger, gagnant, autres spectateurs…, perdant]. À 2, le perdant devient le challenger.
      gagnant_id := p.gagnant::text;
      select j->>'id' into perdant_id from jsonb_array_elements(p.joueurs) j
        where j->>'couleur' is not null and j->>'id' is distinct from gagnant_id limit 1;
      select j->>'id' into essai from jsonb_array_elements(p.joueurs) with ordinality as x(j, o)
        where j->>'couleur' is null order by o limit 1;
      essai := coalesce(essai, perdant_id);
      select jsonb_agg((j - 'gagne' - 'couleur' - 'rates') || jsonb_build_object('manches', 0) order by
          case when j->>'id' = essai then 0 when j->>'id' = gagnant_id then 1 when j->>'id' = perdant_id then 3 else 2 end, o)
        into p.joueurs from jsonb_array_elements(p.joueurs) with ordinality as x(j, o);
      p.statut := 'salon'; p.grille := repeat('.', 42); p.tour := null; p.premier := null; p.manche := 0; p.phase := null;
      p.dernier := null; p.gagnantes := '{}'; p.vainqueur := null; p.gagnant := null; p.raison := null; p.fin_phase := null; p.coups := 0;
      p.dernier_evenement := 'Nouvelle partie : en attente de l''hôte.';
    else
      if p.statut <> 'salon' then raise exception 'La partie est déjà lancée.'; end if;
      if jsonb_array_length(p.joueurs) < 2 then raise exception 'Il faut 2 joueurs.'; end if;
      select jsonb_agg((j - 'gagne' - 'rates') || jsonb_build_object('manches', 0, 'couleur', case o when 1 then 'R' when 2 then 'J' end) order by o)
        into p.joueurs from jsonb_array_elements(p.joueurs) with ordinality as x(j, o);
      p.statut := 'jeu'; p.numero := p.numero + 1; p.manche := 0; p.gagnant := null; p.raison := null;
      -- Tirage au sort de celui qui commence (p4_nouvelle_manche inverse « premier »).
      p.premier := case when random() < 0.5 then 'R' else 'J' end;
      p := public.p4_nouvelle_manche(p);
      p.dernier_evenement := 'Tirage au sort : ' || public.p4_pseudo(p, p.tour) || ' commence.';
    end if;

  elsif action = 'jouer' then
    if p.statut <> 'jeu' or p.phase <> 'coup' then return to_jsonb(p); end if;
    if moi_j->>'couleur' is distinct from p.tour then raise exception 'Ce n''est pas ton tour.'; end if;
    col := (options->>'colonne')::int;
    if col is null or col < 0 or col > 6 then raise exception 'Colonne invalide.'; end if;
    p := public.p4_poser(p, col, false);

  elsif action = 'abandonner' then
    if p.statut <> 'jeu' or moi_j->>'couleur' is null then raise exception 'Tu ne joues pas cette partie.'; end if;
    p := public.p4_finir(p, case moi_j->>'couleur' when 'R' then 'J' else 'R' end, 'abandon');
    p.dernier_evenement := mon_pseudo || ' abandonne. ' || p.dernier_evenement;

  elsif action = 'temps' then
    if p.statut <> 'jeu' or p.fin_phase is null or now() < p.fin_phase + interval '1500 milliseconds' then return to_jsonb(p); end if;
    if p.phase = 'coup' then
      select c into col from generate_series(0, 6) c where substr(p.grille, c + 1, 1) = '.' order by random() limit 1;
      essai := p.tour;
      p := public.p4_poser(p, col, true);
      -- 3 coups ratés d'affilée : le joueur est considéré absent, l'autre gagne.
      if p.phase = 'coup' and (select coalesce((j->>'rates')::int, 0) from jsonb_array_elements(p.joueurs) j where j->>'couleur' = essai) >= 3 then
        p := public.p4_finir(p, case essai when 'R' then 'J' else 'R' end, 'absent');
        p.dernier_evenement := public.p4_pseudo(p, essai) || ' ne joue plus. ' || p.dernier_evenement;
      end if;
    else
      objectif := 1;
      if p.vainqueur in ('R', 'J') and (select (j->>'manches')::int from jsonb_array_elements(p.joueurs) j where j->>'couleur' = p.vainqueur) >= objectif then
        p := public.p4_finir(p, p.vainqueur, 'manches');
      else
        p := public.p4_nouvelle_manche(p);
      end if;
    end if;

  else
    raise exception 'Action inconnue.';
  end if;

  update public.p4_parties set
    hote = p.hote, statut = p.statut, reglages = p.reglages, joueurs = p.joueurs, grille = p.grille, tour = p.tour, premier = p.premier,
    manche = p.manche, phase = p.phase, dernier = p.dernier, gagnantes = p.gagnantes, vainqueur = p.vainqueur, gagnant = p.gagnant,
    raison = p.raison, coups = p.coups, fin_phase = p.fin_phase, dernier_evenement = p.dernier_evenement, numero = p.numero,
    version = p.version + 1, maj_le = now()
  where id = p.id returning * into p;
  return to_jsonb(p);
end $$;

revoke all on function public.puissance_4(text, text, jsonb) from public, anon;
grant execute on function public.puissance_4(text, text, jsonb) to authenticated;
revoke all on function public.p4_alignement(text, int), public.p4_id(public.p4_parties, text), public.p4_pseudo(public.p4_parties, text),
  public.p4_nouvelle_manche(public.p4_parties), public.p4_finir(public.p4_parties, text, text), public.p4_poser(public.p4_parties, int, boolean)
  from public, anon, authenticated;

-- ---------------------------------------------------------------- Branchement au reste du site

-- Classement : seuls les 2 joueurs de la partie (pas les spectateurs).
create or replace function public.p4_noter_resultat() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if new.statut = 'finie' and old.statut is distinct from 'finie' then
    insert into public.resultats (jeu, partie_id, joueur_id, gagne)
    select 'puissance-4', new.id, (j->>'id')::uuid, coalesce((j->>'gagne')::boolean, false)
    from jsonb_array_elements(new.joueurs) j
    where j->>'couleur' is not null and exists (select 1 from public.joueurs p where p.id = (j->>'id')::uuid);
  end if;
  return new;
end $$;
revoke execute on function public.p4_noter_resultat() from public, anon, authenticated;
create trigger p4_parties_resultat after update on public.p4_parties for each row execute function public.p4_noter_resultat();

do $$
declare regle text; def text;
begin
  select pg_get_expr(conbin, conrelid) into strict regle from pg_constraint where conrelid = 'public.resultats'::regclass and conname = 'resultats_jeu_check';
  alter table public.resultats drop constraint resultats_jeu_check;
  execute format('alter table public.resultats add constraint resultats_jeu_check check ((%s) or jeu = %L)', regle, 'puissance-4');
  select pg_get_expr(conbin, conrelid) into strict regle from pg_constraint where conrelid = 'public.invitations'::regclass and conname = 'invitations_jeu_check';
  alter table public.invitations drop constraint invitations_jeu_check;
  execute format('alter table public.invitations add constraint invitations_jeu_check check ((%s) or jeu = %L)', regle, 'puissance-4');

  def := pg_get_functiondef('public.salon_table(text)'::regprocedure);
  if position('p4_parties' in def) = 0 then
    execute replace(def, 'when ''bombe-des-mots'' then ''bb_parties'' end', 'when ''bombe-des-mots'' then ''bb_parties'' when ''puissance-4'' then ''p4_parties'' end');
  end if;
  def := pg_get_functiondef('public.changer_pseudo(text)'::regprocedure);
  if position('p4_parties' in def) = 0 then
    execute replace(def, '''bb_parties''] loop', '''bb_parties'', ''p4_parties''] loop');
  end if;
end $$;

commit;
