-- Point Barre, version simple : les affirmations se font à l'oral (vocal ou en vrai).
-- Chaque joueur ne voit que son perso ; l'arbitre voit tout et donne (ou retire) des points quand il veut.
-- L'arbitre termine la manche : les persos sont révélés, puis manche suivante avec de nouveaux persos.
-- Réglages : thème, nombre de manches, arbitre (un joueur précis ou « hasard »).

create or replace function ptb_prive.nouvelle_manche(p public.ptb_parties) returns public.ptb_parties language plpgsql set search_path = '' as $$
declare s ptb_prive.secrets; n int; th text := coalesce(p.reglages->>'theme', 'mix'); tirage jsonb; att jsonb := '{}'::jsonb; i int;
begin
  select * into s from ptb_prive.secrets where partie_id = p.id for update;
  n := jsonb_array_length(p.ordre);
  select jsonb_agg(jsonb_build_object('id', id, 'nom', nom, 'univers', univers)) into tirage from (
    select id, nom, univers from ptb_prive.persos where (th = 'mix' or theme = th) and not id = any(s.deja) order by random() limit n) t;
  if coalesce(jsonb_array_length(tirage), 0) < n then
    s.deja := '{}';
    select jsonb_agg(jsonb_build_object('id', id, 'nom', nom, 'univers', univers)) into tirage from (
      select id, nom, univers from ptb_prive.persos where (th = 'mix' or theme = th) order by random() limit n) t;
  end if;
  for i in 0..n - 1 loop att := att || jsonb_build_object(p.ordre->>i, tirage->i); end loop;
  update ptb_prive.secrets set attribution = att, devinettes = '{}'::jsonb,
    deja = s.deja || array(select x->>'id' from jsonb_array_elements(tirage) x) where partie_id = p.id;
  p.en_jeu := '[]'::jsonb;
  p.manche := p.manche + 1; p.revelation := null; p.gagnants := null;
  p.phase := 'manche'; p.fin_phase := null;
  p.dernier_evenement := 'Manche ' || p.manche || ' : à vous de parler !';
  return p;
end $$;

create or replace function public.point_barre(action text, p_code text default null, options jsonb default '{}')
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  moi uuid := auth.uid();
  mon_pseudo text;
  p public.ptb_parties;
  code_vise text := upper(btrim(coalesce(p_code, '')));
  essai text; liste jsonb; moi_j jsonb; v int; cible text; d int; s ptb_prive.secrets; choix text;
begin
  select pseudo into mon_pseudo from public.joueurs where id = moi;
  if moi is null or mon_pseudo is null then raise exception 'Choisis d''abord ton pseudo.'; end if;

  if action = 'creer' then
    loop
      essai := '';
      for i in 1..4 loop essai := essai || substr('ABCDEFGHJKLMNPQRSTUVWXYZ', 1 + floor(random() * 24)::int, 1); end loop;
      begin
        insert into public.ptb_parties (code, hote, arbitre, reglages, joueurs, dernier_evenement)
          values (essai, moi, null, '{"theme": "mix", "manches": 2, "arbitre": "hasard"}'::jsonb,
                  jsonb_build_array(jsonb_build_object('id', moi, 'pseudo', mon_pseudo, 'score', 0)), mon_pseudo || ' a créé la partie.')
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
    if p.statut = 'salon' and p.reglages->>'arbitre' = moi::text then
      p.reglages := p.reglages || '{"arbitre": "hasard"}'::jsonb;
    elsif p.statut = 'jeu' and (p.arbitre = moi or p.ordre ? moi::text) then
      p.ordre := p.ordre - moi::text;
      if p.arbitre = moi or jsonb_array_length(p.ordre) < 2 then
        p := ptb_prive.finir(p);
        p.dernier_evenement := mon_pseudo || ' est parti. ' || p.dernier_evenement;
      end if;
    end if;

  elsif action = 'configurer' then
    if p.hote <> moi or p.statut <> 'salon' then raise exception 'Seul l''hôte règle la partie.'; end if;
    choix := coalesce(options->>'arbitre', p.reglages->>'arbitre', 'hasard');
    if choix <> 'hasard' and not exists (select 1 from jsonb_array_elements(p.joueurs) j where j->>'id' = choix) then choix := 'hasard'; end if;
    p.reglages := jsonb_build_object(
      'theme', case when options->>'theme' in ('mix', 'anime', 'heros', 'jeux', 'animation', 'films') then options->>'theme' else coalesce(p.reglages->>'theme', 'mix') end,
      'manches', case when (options->>'manches')::int in (1, 2, 3) then (options->>'manches')::int else coalesce((p.reglages->>'manches')::int, 2) end,
      'arbitre', choix);

  elsif action in ('lancer', 'rejouer') then
    if p.hote <> moi then raise exception 'Seul l''hôte peut lancer.'; end if;
    if action = 'rejouer' then
      if p.statut <> 'finie' then raise exception 'La partie n''est pas finie.'; end if;
      select jsonb_agg((j - 'gagne') || jsonb_build_object('score', 0) order by o) into p.joueurs from jsonb_array_elements(p.joueurs) with ordinality x(j, o);
      if p.reglages->>'arbitre' <> 'hasard' and not exists (select 1 from jsonb_array_elements(p.joueurs) j where j->>'id' = p.reglages->>'arbitre') then
        p.reglages := p.reglages || '{"arbitre": "hasard"}'::jsonb;
      end if;
      p.statut := 'salon'; p.phase := null; p.manche := 0; p.arbitre := null; p.gagnants := null;
      p.historique := '[]'::jsonb; p.revelation := null; p.gagnant := null; p.fin_phase := null; p.ordre := '[]'::jsonb;
      update ptb_prive.secrets set attribution = '{}'::jsonb, devinettes = '{}'::jsonb, deja = '{}' where partie_id = p.id;
      p.dernier_evenement := 'Nouvelle partie : en attente de l''hôte.';
    else
      if p.statut <> 'salon' then raise exception 'La partie est déjà lancée.'; end if;
      v := jsonb_array_length(p.joueurs) - 1;
      if v < 2 then raise exception 'Il faut au moins 2 joueurs en plus de l''arbitre.'; end if;
      if v > 5 then raise exception 'Maximum 5 joueurs en plus de l''arbitre.'; end if;
      choix := coalesce(p.reglages->>'arbitre', 'hasard');
      if choix = 'hasard' or not exists (select 1 from jsonb_array_elements(p.joueurs) j where j->>'id' = choix) then
        select j->>'id' into choix from jsonb_array_elements(p.joueurs) j order by random() limit 1;
      end if;
      p.arbitre := choix::uuid;
      select jsonb_agg(j->'id' order by random()) into p.ordre from jsonb_array_elements(p.joueurs) j where j->>'id' <> choix;
      select jsonb_agg((j - 'gagne') || jsonb_build_object('score', 0) order by o) into p.joueurs from jsonb_array_elements(p.joueurs) with ordinality x(j, o);
      p.statut := 'jeu'; p.numero := p.numero + 1; p.manche := 0; p.historique := '[]'::jsonb; p.gagnant := null;
      update ptb_prive.secrets set deja = '{}' where partie_id = p.id;
      p := ptb_prive.nouvelle_manche(p);
    end if;

  elsif action = 'point' then
    -- l'arbitre donne (+1) ou retire (-1) un point, quand il veut pendant la manche
    if p.statut <> 'jeu' or p.phase <> 'manche' then return to_jsonb(p); end if;
    if p.arbitre <> moi then raise exception 'Seul l''arbitre donne les points.'; end if;
    cible := options->>'id';
    d := case when (options->>'delta')::int = -1 then -1 else 1 end;
    if cible is null or not p.ordre ? cible then raise exception 'Joueur introuvable.'; end if;
    if d = -1 and (select coalesce((j->>'score')::int, 0) from jsonb_array_elements(p.joueurs) j where j->>'id' = cible) <= 0 then return to_jsonb(p); end if;
    select jsonb_agg(case when j->>'id' = cible then j || jsonb_build_object('score', greatest(0, coalesce((j->>'score')::int, 0) + d)) else j end order by o)
      into p.joueurs from jsonb_array_elements(p.joueurs) with ordinality x(j, o);
    p.historique := p.historique || jsonb_build_object('manche', p.manche, 'joueur', cible, 'delta', d, 'n', jsonb_array_length(p.historique) + 1);
    p.dernier_evenement := case when d > 0 then 'Point pour ' else 'Point retiré à ' end || ptb_prive.pseudo(p, cible::uuid) || case when d > 0 then ' !' else '.' end;

  elsif action = 'terminer' then
    -- fin de manche décidée par l'arbitre : on révèle les persos
    if p.statut <> 'jeu' or p.phase <> 'manche' then return to_jsonb(p); end if;
    if p.arbitre <> moi then raise exception 'Seul l''arbitre termine la manche.'; end if;
    select * into s from ptb_prive.secrets where partie_id = p.id;
    select coalesce(jsonb_agg(jsonb_build_object('joueur', x #>> '{}', 'perso', s.attribution->(x #>> '{}')) order by o), '[]'::jsonb)
      into p.revelation from jsonb_array_elements(p.ordre) with ordinality t(x, o);
    p.phase := 'revelation';
    p.dernier_evenement := 'Révélation des persos !';

  elsif action = 'suivante' then
    if p.statut <> 'jeu' or p.phase <> 'revelation' then return to_jsonb(p); end if;
    if p.arbitre <> moi and p.hote <> moi then raise exception 'L''arbitre lance la suite.'; end if;
    if p.manche >= coalesce((p.reglages->>'manches')::int, 2) then p := ptb_prive.finir(p);
    else p := ptb_prive.nouvelle_manche(p);
    end if;

  elsif action = 'temps' then
    return to_jsonb(p);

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

-- Les salons déjà ouverts passent au nouveau format de réglages.
update public.ptb_parties set reglages = jsonb_build_object('theme', coalesce(reglages->>'theme', 'mix'), 'manches', coalesce((reglages->>'manches')::int, 2), 'arbitre', 'hasard')
  where statut = 'salon';
