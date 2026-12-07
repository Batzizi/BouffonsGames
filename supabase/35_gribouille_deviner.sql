-- Gribouille : les propositions (le tchat pendant le dessin) passent par une fonction SQL au lieu de la fonction Edge.
-- Avant : chaque mot tapé partait vers la fonction Edge (démarrage à froid, vérification du compte, 4 allers-retours
-- avec la base) et pouvait mettre plusieurs secondes à arriver. Ici, tout se fait en un seul appel, dans la base.
-- La logique est la même que dans supabase/functions/gribouille/index.ts (comparer, pointsTrouve, finDuTour).

-- Pour comparer : sans accents, sans majuscules, sans espaces ni tirets.
create or replace function public.gb_simple(t text)
returns text language sql immutable set search_path to '' as $$
  select regexp_replace(translate(replace(replace(lower(coalesce(t, '')), 'œ', 'oe'), 'æ', 'ae'),
    'àâäáãåçéèêëíìîïñóòôöõúùûüýÿ', 'aaaaaaceeeeiiiinooooouuuuyy'), '[^a-z0-9]', '', 'g')
$$;

-- Distance d'édition (avec inversion de deux lettres voisines), comme distance() côté Edge.
create or replace function public.gb_distance(a text, b text)
returns int language plpgsql immutable set search_path to '' as $$
declare la int := length(a); lb int := length(b); d int[]; i int; j int; c int; w int := lb + 1;
begin
  if abs(la - lb) > 2 then return 3; end if;
  d := array_fill(0, array[(la + 1) * w]);
  for i in 0..la loop d[i * w + 1] := i; end loop;
  for j in 0..lb loop d[j + 1] := j; end loop;
  for i in 1..la loop
    for j in 1..lb loop
      c := case when substr(a, i, 1) = substr(b, j, 1) then 0 else 1 end;
      d[i * w + j + 1] := least(d[(i - 1) * w + j + 1] + 1, d[i * w + j] + 1, d[(i - 1) * w + j] + c);
      if i > 1 and j > 1 and substr(a, i, 1) = substr(b, j - 1, 1) and substr(a, i - 1, 1) = substr(b, j, 1) then
        d[i * w + j + 1] := least(d[i * w + j + 1], d[(i - 2) * w + j - 1] + 1);
      end if;
    end loop;
  end loop;
  return d[la * w + lb + 1];
end $$;

create or replace function public.gb_deviner(p_partie uuid, p_texte text)
returns jsonb language plpgsql security definer set search_path to '' as $$
declare
  moi uuid := auth.uid();
  v_pseudo text;
  texte text := left(btrim(regexp_replace(coalesce(p_texte, ''), '\s+', ' ', 'g')), 100);
  x public.gb_parties;
  mot text; p text; m text; resultat text; contient bool; tolere int;
  solo bool; deja bool; points int; v_trouves jsonb; nb_devineurs int; tous bool;
  gains jsonb; total int; pour_dessinateur int; nb int; evenement text;
begin
  if moi is null then raise exception 'Connecte-toi d''abord.'; end if;
  if texte = '' then return jsonb_build_object('ok', true); end if;
  select j.pseudo into v_pseudo from public.joueurs j where j.id = moi;
  select * into x from public.gb_parties where id = p_partie for update;
  if not found then raise exception 'Partie introuvable.'; end if;
  if not exists (select 1 from jsonb_array_elements(x.joueurs) e where (e->>'id')::uuid = moi) then
    raise exception 'Tu ne joues pas dans cette partie.';
  end if;

  -- Hors du dessin (salon, choix, révélation) : simple message.
  if not (x.statut = 'dessin' and now() <= x.fin_phase + interval '800 milliseconds') then
    insert into public.gb_messages (partie_id, tour, joueur, pseudo, texte, genre) values (x.id, x.tour, moi, v_pseudo, texte, 'message');
    return jsonb_build_object('ok', true);
  end if;

  select s.mot into mot from public.gb_secrets s where s.partie_id = x.id;
  p := public.gb_simple(texte); m := public.gb_simple(mot);
  tolere := case when length(m) >= 9 then 2 when length(m) >= 4 then 1 else 0 end;
  resultat := case when p = '' or m = '' then 'non' when p = m then 'bon'
                   when tolere > 0 and public.gb_distance(p, m) <= tolere then 'presque' else 'non' end;
  contient := length(m) >= 4 and position(m in p) > 0;
  solo := jsonb_array_length(x.joueurs) = 1;
  deja := exists (select 1 from jsonb_array_elements(x.trouves) t where (t->>'id')::uuid = moi);

  -- Le dessinateur et ceux qui ont trouvé parlent entre eux, sans pouvoir donner la réponse.
  if (x.dessinateur = moi and not solo) or deja then
    if resultat <> 'non' or contient then raise exception 'Chut, pas de réponse dans le tchat !'; end if;
    insert into public.gb_messages (partie_id, tour, joueur, pseudo, texte, genre) values (x.id, x.tour, moi, v_pseudo, texte, 'equipe');
    return jsonb_build_object('ok', true);
  end if;
  if resultat = 'presque' then
    insert into public.gb_messages (partie_id, tour, joueur, pseudo, texte, genre) values (x.id, x.tour, moi, v_pseudo, texte, 'message');
    return jsonb_build_object('ok', true, 'presque', true);
  end if;
  if resultat = 'non' then
    if contient then raise exception 'Écris juste le mot, sans rien autour.'; end if;
    insert into public.gb_messages (partie_id, tour, joueur, pseudo, texte, genre) values (x.id, x.tour, moi, v_pseudo, texte, 'message');
    return jsonb_build_object('ok', true);
  end if;

  -- Bonne réponse : plus on trouve vite, plus on gagne (50 à 300), +50 au premier, +25 au deuxième.
  points := round(50 + 250 * greatest(0, least(1,
              extract(epoch from (x.fin_phase - now())) / nullif(extract(epoch from (x.fin_phase - x.debut)), 0))))::int
            + case jsonb_array_length(x.trouves) when 0 then 50 when 1 then 25 else 0 end;
  v_trouves := x.trouves || jsonb_build_array(jsonb_build_object('id', moi, 'points', points));
  nb_devineurs := case when solo then 1 else (select count(*) from jsonb_array_elements(x.joueurs) e where (e->>'id')::uuid is distinct from x.dessinateur) end;
  tous := (select count(*) from jsonb_array_elements(x.joueurs) e
           where (solo or (e->>'id')::uuid is distinct from x.dessinateur)
             and not exists (select 1 from jsonb_array_elements(v_trouves) t where t->>'id' = e->>'id')) = 0;

  if not tous then
    update public.gb_parties set trouves = v_trouves, dernier_evenement = v_pseudo || ' a trouvé !',
      version = version + 1, maj_le = now() where id = x.id returning * into x;
  else
    -- Fin du tour (comme finDuTour) : le dessinateur gagne la moyenne des points des devineurs.
    select coalesce(jsonb_object_agg(t->>'id', (t->>'points')::int), '{}'::jsonb), coalesce(sum((t->>'points')::int), 0), count(*)
      into gains, total, nb from jsonb_array_elements(v_trouves) t;
    pour_dessinateur := case when nb_devineurs > 0 then round(total::numeric / nb_devineurs)::int else 0 end;
    if not solo and pour_dessinateur > 0 and x.dessinateur is not null then
      gains := gains || jsonb_build_object(x.dessinateur::text, pour_dessinateur);
    end if;
    evenement := case when solo then 'Trouvé : « ' || mot || ' » !' else 'Tout le monde a trouvé « ' || mot || ' » !' end;
    update public.gb_parties set
      trouves = v_trouves,
      joueurs = (select jsonb_agg(e || jsonb_build_object('score', (e->>'score')::int + coalesce((gains->>(e->>'id'))::int, 0)) order by o)
                 from jsonb_array_elements(x.joueurs) with ordinality a(e, o)),
      statut = 'revelation', indice = mot, prochain_indice = null, fin_phase = now() + interval '6 seconds',
      revelation = jsonb_build_object('mot', mot, 'gains', gains, 'raison', null, 'dessinateur', x.dessinateur),
      dernier_evenement = evenement, version = version + 1, maj_le = now()
    where id = x.id returning * into x;
  end if;

  insert into public.gb_messages (partie_id, tour, joueur, pseudo, texte, genre)
    values (x.id, x.tour, moi, v_pseudo, v_pseudo || ' a trouvé le mot ! (+' || points || ')', 'trouve');
  if tous then
    insert into public.gb_messages (partie_id, tour, joueur, pseudo, texte, genre)
      values (x.id, x.tour, null, null, 'Le mot était « ' || mot || ' ».', 'systeme');
  end if;
  return jsonb_build_object('ok', true, 'trouve', true, 'mot', mot, 'points', points, 'partie', to_jsonb(x));
end $$;
revoke all on function public.gb_deviner(uuid, text) from public, anon;
grant execute on function public.gb_deviner(uuid, text) to authenticated;
