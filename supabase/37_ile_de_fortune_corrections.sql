-- Île-de-Fortune : corrections de jouabilité (à appliquer après 35 et 36).
-- 1. Les enchères ont un minuteur : 15 s à l'ouverture, au moins 10 s après chaque mise.
--    À la fin du temps, le meilleur enchérisseur l'emporte ; sans mise, le titre reste à la banque.
-- 2. Dette non réglée à temps : le jeu vend les constructions puis hypothèque à la place du joueur,
--    et ne déclare la faillite que si ça ne suffit pas. Action « liquider » disponible aussi en bouton.
-- 3. Échanges possibles pendant tout son tour (avant ou après le lancer) et pendant une dette.
-- 4. Exclusion pour inactivité : 3 tours sans action (2 seulement si le joueur est déconnecté).
-- 5. Cartes « prochaine gare / compagnie » : loyer double en gare, 10 fois un nouveau lancer en compagnie.
-- 6. Fin de partie enregistrée dans les résultats (classement et profils).
-- Le moteur est modifié par remplacements exacts : la migration échoue si un passage attendu manque.

begin;

do $migration$
declare
  def text;
  remplacements text[][] := array[
    -- 1a. Le tic d'enchère agit aussi quand le minuteur est écoulé
    [$r$    if phase='enchere' then
      if not exists ($r$,
     $r$    if phase='enchere' then
      if t < coalesce((e->>'limite')::timestamptz,'infinity') and not exists ($r$],
    -- 1b. Minuteur à l'ouverture
    [$r$e := e||jsonb_build_object('phase','enchere','limite',null,$r$,
     $r$e := e||jsonb_build_object('phase','enchere','limite',t+interval '15 seconds',$r$],
    -- 1c. Fin du temps : le meneur l'emporte
    [$r$      elsif automatique and a='tic' then
        for cle in select jsonb_array_elements_text(ench->'joueurs') loop$r$,
     $r$      elsif automatique and a='tic' and t >= coalesce((e->>'limite')::timestamptz,'infinity') then
        -- Temps écoulé : le meilleur enchérisseur l'emporte, sinon le titre reste à la banque.
        ench := jsonb_set(ench,'{joueurs}',case when cible is null then '[]'::jsonb else jsonb_build_array(cible) end);
      elsif automatique and a='tic' then
        for cle in select jsonb_array_elements_text(ench->'joueurs') loop$r$],
    -- 1d. Chaque mise relance le minuteur (au moins 10 s)
    [$r$      e := jsonb_set(e,'{enchere}',ench);
      k := jsonb_array_length(ench->'joueurs');$r$,
     $r$      e := jsonb_set(e,'{enchere}',ench);
      if decision='encherir' then
        e := e||jsonb_build_object('limite',greatest(coalesce((e->>'limite')::timestamptz,t),t+interval '10 seconds'));
      end if;
      k := jsonb_array_length(ench->'joueurs');$r$],
    -- 2a. Dette à la fin du temps : vente automatique au lieu de la faillite directe
    [$r$when 'dette' then 'faillite'$r$, $r$when 'dette' then 'liquider'$r$],
    -- 2b. Action « liquider »
    [$r$    when 'acheter','refuser' then$r$,
     $r$    when 'liquider' then
      -- Vend les constructions (groupe par groupe, des moins chers aux plus chers),
      -- puis hypothèque les titres libres jusqu'à pouvoir payer. Faillite seulement si ça ne suffit pas.
      if phase<>'dette' then raise exception 'Aucune dette.'; end if;
      dette := e->'dette';
      cible := dette->>'joueur';
      montant := ile_fortune.n(dette,'montant');
      solde := ile_fortune.n(e->'joueurs'->cible,'solde');
      for paquet in select x->>'groupe' from jsonb_array_elements(catalogue->'cases') q(x)
          where x->>'type'='ville' and e->'biens'->(x->>'id')->>'proprio'=cible
            and ile_fortune.n(e->'biens'->(x->>'id'),'niveau')>0
          group by x->>'groupe' order by min((x->>'prix')::int) loop
        exit when solde>=montant;
        for c in select x from jsonb_array_elements(catalogue->'cases') q(x) where x->>'groupe'=paquet loop
          k := ile_fortune.n(e->'biens'->(c->>'id'),'niveau');
          if k>0 then
            if k=5 then e := ile_fortune.entier(e,array['hotels'],ile_fortune.n(e,'hotels')+1);
            else e := ile_fortune.entier(e,array['maisons'],ile_fortune.n(e,'maisons')+k); end if;
            solde := solde+(k*ile_fortune.n(c,'cout'))/2;
            e := ile_fortune.entier(e,array['biens',c->>'id','niveau'],0);
          end if;
        end loop;
      end loop;
      for c in select x from jsonb_array_elements(catalogue->'cases') q(x)
          where e->'biens'->(x->>'id')->>'proprio'=cible and not ile_fortune.b(e->'biens'->(x->>'id'),'hypotheque')
          order by (x->>'hypotheque')::int, (x->>'id')::int loop
        exit when solde>=montant;
        e := jsonb_set(e,array['biens',c->>'id','hypotheque'],'true');
        solde := solde+ile_fortune.n(c,'hypotheque');
      end loop;
      e := ile_fortune.entier(e,array['joueurs',cible,'solde'],solde);
      if not automatique then e := jsonb_set(e,array['joueurs',cible,'manuel'],'true'); end if;
      e := e||jsonb_build_object('signal','vendre');
      action_suivante := case when solde>=montant then 'payer' else 'faillite' end;
    when 'acheter','refuser' then$r$],
    -- 3a. Échanges pendant tout son tour et pendant une dette
    [$r$if phase<>'avant' or not ile_fortune.b(e,'premier') then raise exception 'Échange uniquement avant le premier lancer.'; end if;$r$,
     $r$if phase not in ('avant','gestion','dette') then raise exception 'Échange possible seulement pendant ton tour.'; end if;$r$],
    -- 3b. On retient la phase à laquelle revenir après l'offre
    [$r$      e := e||jsonb_build_object('phase','offre','limite',t+interval '20 seconds',$r$,
     $r$      e := e||jsonb_build_object('phase','offre','limite',t+interval '20 seconds',
        'retourOffre',case when debut then phase else coalesce(e->>'retourOffre','avant') end,$r$],
    -- 3c. Retour à cette phase (et nouvelle tentative de paiement si on était endetté)
    [$r$        e := e||jsonb_build_object('offre',null,'phase','avant','limite',t+make_interval(secs=>ile_fortune.n(e,'resteAvant')));$r$,
     $r$        e := e||jsonb_build_object('offre',null,'phase',coalesce(e->>'retourOffre','avant'),
          'limite',t+make_interval(secs=>greatest(10,ile_fortune.n(e,'resteAvant'))));
        if e->>'phase'='dette' then action_suivante := 'payer'; end if;$r$],
    -- 3d. Offre annulée par un abandon
    [$r$        e := e||jsonb_build_object('offre',null,'phase','avant','limite',t+make_interval(secs=>greatest(1,ile_fortune.n(e,'resteAvant'))));$r$,
     $r$        e := e||jsonb_build_object('offre',null,
          'phase',case when coalesce(e->>'retourOffre','avant')='dette' and e->'dette' is null then 'gestion' else coalesce(e->>'retourOffre','avant') end,
          'limite',t+make_interval(secs=>greatest(10,ile_fortune.n(e,'resteAvant'))));$r$],
    -- 4. Exclusion pour inactivité moins sévère quand le joueur est encore là
    [$r$      if i>=2 then
        e := e||jsonb_build_object('exclu',actif);$r$,
     $r$      if i>=3 or (i>=2 and coalesce((p->actif->>'vu')::timestamptz,'-infinity') < t-interval '45 seconds') then
        e := e||jsonb_build_object('exclu',actif);$r$],
    -- 5a. Carte « prochaine gare / compagnie »
    [$r$            where x->>'type'=carte->>'valeur' order by ((x->>'id')::int+40-ancienne)%40 limit 1;$r$,
     $r$            where x->>'type'=carte->>'valeur' order by ((x->>'id')::int+40-ancienne)%40 limit 1;
          e := e||jsonb_build_object('loyerCarte',true);$r$],
    [$r$            montant := case when c->>'type'='gare' then (array[25,50,100,200])[k]
              else ile_fortune.n(e,'total') * case when k=2 then 10 else 4 end end;$r$,
     $r$            if ile_fortune.b(e,'loyerCarte') then
              d := ile_fortune.des();
              montant := case when c->>'type'='gare' then 2*(array[25,50,100,200])[k] else (d[1]+d[2])*10 end;
            else
              montant := case when c->>'type'='gare' then (array[25,50,100,200])[k]
                else ile_fortune.n(e,'total') * case when k=2 then 10 else 4 end end;
            end if;$r$],
    [$r$'total',d[1]+d[2],'sautDirect',false,'bonus',false,'premier',false,'carte',null);$r$,
     $r$'total',d[1]+d[2],'sautDirect',false,'bonus',false,'premier',false,'carte',null,'loyerCarte',false);$r$]
  ];
  i int;
begin
  -- La fonction installée a des fins de ligne Windows : on les normalise avant de chercher les passages.
  def := replace(pg_get_functiondef('ile_fortune.moteur(jsonb,text,text,jsonb,timestamptz)'::regprocedure), E'\r\n', E'\n');
  for i in 1..array_length(remplacements,1) loop
    if (length(def) - length(replace(def, remplacements[i][1], ''))) / length(remplacements[i][1]) <> 1 then
      raise exception 'Île-de-Fortune : passage % introuvable ou en double dans le moteur', i;
    end if;
    def := replace(def, remplacements[i][1], remplacements[i][2]);
  end loop;
  execute def;

  def := replace(pg_get_functiondef('public.fortune_partie(text,text,jsonb,bigint)'::regprocedure), E'\r\n', E'\n');
  if position($r$'terminer','faillite','revanche'$r$ in def) = 0 then raise exception 'Île-de-Fortune : liste des actions introuvable'; end if;
  execute replace(def, $r$'terminer','faillite','revanche'$r$, $r$'terminer','faillite','liquider','revanche'$r$);
end
$migration$;

-- 6. Résultats : chaque partie terminée compte dans le classement (1re place = victoire).
create or replace function ile_fortune.noter_resultats() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if new.etat->>'phase' = 'fin' and old.etat->>'phase' is distinct from 'fin' and new.etat->>'id' is not null then
    insert into public.resultats (jeu, partie_id, joueur_id, gagne)
    select 'ile-de-fortune', (new.etat->>'id')::uuid, (x->>'id')::uuid,
      (x->>'place')::int = 1 and not coalesce((x->>'elimine')::boolean, false)
    from jsonb_array_elements(new.etat->'classement') x
    where exists (select 1 from public.joueurs j where j.id = (x->>'id')::uuid);
  end if;
  return new;
end $$;
revoke execute on function ile_fortune.noter_resultats() from public, anon, authenticated;
create trigger salons_resultats after update on ile_fortune.salons for each row execute function ile_fortune.noter_resultats();

do $$
declare regle text;
begin
  select pg_get_expr(conbin, conrelid) into strict regle from pg_constraint where conrelid = 'public.resultats'::regclass and conname = 'resultats_jeu_check';
  if position('ile-de-fortune' in regle) = 0 then
    alter table public.resultats drop constraint resultats_jeu_check;
    execute format('alter table public.resultats add constraint resultats_jeu_check check ((%s) or jeu = %L)', regle, 'ile-de-fortune');
  end if;
end $$;

commit;
