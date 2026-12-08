-- À appliquer après les migrations 35 à 38 d’Île-de-Fortune.
begin;

create function ile_fortune.trajet(e jsonb, fin integer, sens integer, t timestamptz,
  attente integer, suite text, prime boolean)
returns jsonb language sql immutable set search_path='' as $$
  with origine as (select ile_fortune.n(e->'joueurs'->(e->>'actif'),'position') n),
  cible as (select case when prime then 0 else fin end n),
  etapes as (select case when sens=0 then 0 else ((cible.n-origine.n)*sens+40)%40 end n from origine,cible)
  select e||jsonb_build_object('phase','deplacement','limite',t+make_interval(secs=>(attente+etapes.n*145)/1000.0),
    'trajet',jsonb_build_object('origine',origine.n,'cible',cible.n,'fin',fin,'sens',sens,'pas',etapes.n,
      'debut',t,'attente',attente,'suite',suite,'prime',prime))
  from etapes,origine,cible
$$;

create function ile_fortune.encherisseur(e jsonb, inscrits jsonb, apres text, meneur text)
returns text language sql immutable set search_path='' as $$
  select q.id from jsonb_array_elements_text(e->'ordre') with ordinality q(id,ord)
  where inscrits ? q.id and q.id is distinct from meneur
  order by q.ord<=coalesce((select p.ord from jsonb_array_elements_text(e->'ordre')
    with ordinality p(id,ord) where p.id=apres),0),q.ord
  limit 1
$$;

do $migration$
declare
  def text := replace(pg_get_functiondef('ile_fortune.moteur(jsonb,text,text,jsonb,timestamptz)'::regprocedure), E'\r\n', E'\n');
  p text[];
  i integer := 0;
  passages text[][] := array[
    [$r$        when 'avant' then 'lancer'$r$, $r$        when 'avant' then 'lancer'
        when 'deplacement' then 'atterrir'
        when 'revelation' then 'carte'$r$],
    [$r$            action_suivante := 'gestion';
            continue;$r$, $r$            e := ile_fortune.trajet(e,10,0,t,1400,'gestion',false);
            continue;$r$],
    [$r$          action_suivante := 'payer';
          continue;
        end if;
      elsif d[1]=d[2]$r$, $r$          e := ile_fortune.trajet(e,10,0,t,1400,'payer',false);
          continue;
        end if;
      elsif d[1]=d[2]$r$],
    [$r$          action_suivante := 'prison'; continue;$r$, $r$          e := ile_fortune.trajet(e,10,0,t,1400,'prison',false); continue;$r$],
    [$r$      destination := (ancienne+ile_fortune.n(e,'total'))%40;
      if destination<ancienne then e := ile_fortune.entier(e,array['joueurs',actif,'solde'],
        ile_fortune.n(e->'joueurs'->actif,'solde')+200); end if;
      e := ile_fortune.entier(e,array['joueurs',actif,'position'],destination);
      action_suivante := 'case';
    when 'sortie-forcee' then
      e := jsonb_set(e,array['joueurs',actif,'prison'],'false');
      e := ile_fortune.entier(e,array['joueurs',actif,'essais'],0);
      e := ile_fortune.entier(e,array['joueurs',actif,'position'],10+ile_fortune.n(e,'total'));
      action_suivante := 'case';
$r$, $r$      destination := (ancienne+ile_fortune.n(e,'total'))%40;
      e := ile_fortune.trajet(e,destination,1,t,1400,'case',destination<ancienne);
    when 'atterrir' then
      suite := e->'trajet';
      destination := ile_fortune.n(suite,'cible');
      e := ile_fortune.entier(e,array['joueurs',actif,'position'],destination);
      if ile_fortune.b(suite,'prime') then
        e := ile_fortune.entier(e,array['joueurs',actif,'solde'],
          ile_fortune.n(e->'joueurs'->actif,'solde')+200);
        e := e||jsonb_build_object('signal','depart');
      end if;
      if destination<>ile_fortune.n(suite,'fin') then
        e := ile_fortune.trajet(e,ile_fortune.n(suite,'fin'),1,t,850,suite->>'suite',false);
      else
        e := e-'trajet';
        action_suivante := suite->>'suite';
      end if;
    when 'sortie-forcee' then
      e := jsonb_set(e,array['joueurs',actif,'prison'],'false');
      e := ile_fortune.entier(e,array['joueurs',actif,'essais'],0);
      e := ile_fortune.trajet(e,10+ile_fortune.n(e,'total'),1,t,0,'case',false);
$r$],
    [$r$        e := e||jsonb_build_object('carte',id_carte,'signal','carte');
        action_suivante := 'carte';$r$, $r$        e := e||jsonb_build_object('carte',id_carte,'signal','carte','phase','revelation','limite',t+interval '2400 milliseconds');$r$],
    [$r$        if decision<>'recul' and destination<ancienne then
          e := ile_fortune.entier(e,array['joueurs',actif,'solde'],ile_fortune.n(e->'joueurs'->actif,'solde')+200);
        end if;
        e := ile_fortune.entier(e,array['joueurs',actif,'position'],destination);
        action_suivante := 'case';
$r$, $r$        e := ile_fortune.trajet(e,destination,case when decision='recul' then -1 else 1 end,t,0,'case',
          decision<>'recul' and destination<ancienne);
        action_suivante := null;
$r$],
    [$r$'premier',true,'bonus',false,'doubles',0,'offre',null,'carte',null);$r$, $r$'premier',true,'bonus',false,'doubles',0,'offre',null,'carte',null,'trajet',null);$r$],
    [$r$'classement',rang,'signal','fin');$r$, $r$'classement',rang,'signal','fin','trajet',null);$r$],
    [$r$select coalesce(jsonb_agg(id),'[]') into rang from jsonb_each(e->'joueurs') j(id,val)
        where not ile_fortune.b(val,'elimine') and ile_fortune.n(val,'solde')>=10;$r$, $r$select coalesce(jsonb_agg(id order by ord),'[]') into rang
      from jsonb_array_elements_text(e->'ordre') with ordinality q(id,ord)
      where not ile_fortune.b(e->'joueurs'->id,'elimine') and ile_fortune.n(e->'joueurs'->id,'solde')>=10;$r$],
    [$r$'enchere',jsonb_build_object('case',i,'joueurs',rang,'mise',0,'meneur',null));$r$, $r$'enchere',jsonb_build_object('case',i,'joueurs',rang,'inscrits',rang,'mise',0,'meneur',null,
          'tour',ile_fortune.encherisseur(e,rang,actif,null)));$r$],
    [$r$        if not (ench->'joueurs' ? acteur) or cible=acteur then raise exception 'Cette action est indisponible.'; end if;$r$, $r$        if acteur is distinct from coalesce(ench->>'tour',ile_fortune.encherisseur(e,ench->'joueurs',actif,cible))
            or not (ench->'joueurs' ? acteur) or cible=acteur then raise exception 'Ce n’est pas ton tour d’enchérir.'; end if;$r$],
    [$r$      elsif automatique and a='tic' and t >= coalesce((e->>'limite')::timestamptz,'infinity') then
        -- Temps écoulé : le meilleur enchérisseur l'emporte, sinon le titre reste à la banque.
        ench := jsonb_set(ench,'{joueurs}',case when cible is null then '[]'::jsonb else jsonb_build_array(cible) end);
      elsif automatique and a='tic' then
        for cle in select jsonb_array_elements_text(ench->'joueurs') loop
          if coalesce((p->cle->>'vu')::timestamptz,'-infinity') < t-interval '45 seconds' then
            ench := jsonb_set(ench,'{joueurs}',(ench->'joueurs')-cle);
            if cle=cible then ench := ench||jsonb_build_object('meneur',null,'mise',0); cible := null; end if;
          end if;
        end loop;
      end if;
      e := jsonb_set(e,'{enchere}',ench);
      if decision='encherir' then
        e := e||jsonb_build_object('limite',greatest(coalesce((e->>'limite')::timestamptz,t),t+interval '10 seconds'));
      end if;
$r$, $r$      elsif automatique and a='tic' then
        cle := coalesce(ench->>'tour',ile_fortune.encherisseur(e,ench->'joueurs',actif,cible));
        if cle is not null and t >= coalesce((e->>'limite')::timestamptz,'infinity') then
          ench := jsonb_set(ench,'{joueurs}',(ench->'joueurs')-cle);
        end if;
        for cle in select jsonb_array_elements_text(ench->'joueurs') loop
          if coalesce((p->cle->>'vu')::timestamptz,'-infinity') < t-interval '45 seconds' then
            ench := jsonb_set(ench,'{joueurs}',(ench->'joueurs')-cle);
            if cle=cible then ench := ench||jsonb_build_object('meneur',null,'mise',0); cible := null; end if;
          end if;
        end loop;
      end if;
      vers := ench->>'tour';
      if decision<>'enchere' or vers is null or not (ench->'joueurs' ? vers) then
        vers := ile_fortune.encherisseur(e,ench->'joueurs',coalesce(vers,actif),cible);
        e := e||jsonb_build_object('limite',t+interval '15 seconds');
      end if;
      e := jsonb_set(e,'{enchere}',ench||jsonb_build_object('tour',vers));
$r$]
  ];
begin
  foreach p slice 1 in array passages loop
    i := i+1;
    if (length(def)-length(replace(def,p[1],'')))/length(p[1]) <> 1 then
      raise exception 'Île-de-Fortune : passage % introuvable. Appliquer les migrations 35 et 37 au préalable.',i;
    end if;
    def := replace(def,p[1],p[2]);
  end loop;
  execute def;
end
$migration$;

-- Les parties ouvertes gardent leur ancien pion.
do $migration$
declare
  def text := pg_get_functiondef('public.fortune_partie(text,text,jsonb,bigint)'::regprocedure);
  avant text := $r$'trottinette','navigo','basket'$r$;
begin
  if position(avant in def)=0 then raise exception 'Liste des pions introuvable.'; end if;
  execute replace(def,avant,$r$'trottinette','basket','chaussure'$r$);
end
$migration$;
commit;
