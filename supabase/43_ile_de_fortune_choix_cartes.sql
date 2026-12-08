-- À appliquer après 42_ile_de_fortune_refonte.sql.
begin;

do $migration$
declare
  def text := replace(pg_get_functiondef('ile_fortune.moteur(jsonb,text,text,jsonb,timestamptz)'::regprocedure), E'\r\n', E'\n');
  p text[];
  i integer := 0;
  passages text[][] := array[
    [$r$        when 'revelation' then 'carte'$r$, $r$        when 'choix-carte' then 'choisir-carte'
        when 'revelation' then 'carte'$r$],
    [$r$        id_carte := e->'paquets'->paquet->>0;
        if id_carte is null then action_suivante := 'gestion'; continue; end if;
        carte := catalogue->'cartes'->id_carte;
        items := (e->'paquets'->paquet)-0;
        if carte->>'action'<>'liberte' then items := items||to_jsonb(id_carte); end if;
        e := jsonb_set(e,array['paquets',paquet],items);
        e := e||jsonb_build_object('carte',id_carte,'signal','carte','phase','revelation','limite',t+interval '2400 milliseconds');$r$,
     $r$        select coalesce(jsonb_agg(q.id order by q.tirage),'[]') into items from (
          select id,random() tirage from jsonb_array_elements_text(e->'paquets'->paquet) q(id)
          order by tirage limit 3
        ) q;
        if jsonb_array_length(items)=0 then action_suivante := 'gestion'; continue; end if;
        e := e||jsonb_build_object('pioche',jsonb_build_object('paquet',paquet,'cartes',items,'debut',t),
          'carte',null,'phase','choix-carte','limite',t+interval '30 seconds');$r$],
    [$r$    when 'carte' then
      carte := catalogue->'cartes'->(e->>'carte');$r$,
     $r$    when 'choisir-carte' then
      if phase<>'choix-carte' then raise exception 'Le choix est terminé.'; end if;
      items := e->'pioche'->'cartes';
      if automatique then i := floor(random()*jsonb_array_length(items))::int;
      else
        if coalesce(p->>'index','') !~ '^[0-2]$' then raise exception 'Carte invalide.'; end if;
        i := (p->>'index')::int;
      end if;
      id_carte := items->>i;
      if id_carte is null then raise exception 'Carte invalide.'; end if;
      paquet := e->'pioche'->>'paquet';
      carte := catalogue->'cartes'->id_carte;
      items := (e->'paquets'->paquet)-id_carte;
      if carte->>'action'<>'liberte' then items := items||to_jsonb(id_carte); end if;
      e := jsonb_set(e,array['paquets',paquet],items);
      e := jsonb_set(e,'{pioche,choix}',to_jsonb(i));
      e := e||jsonb_build_object('carte',id_carte,'signal','carte','phase','revelation','limite',t+interval '4200 milliseconds');
    when 'carte' then
      e := e-'pioche';
      carte := catalogue->'cartes'->(e->>'carte');$r$],
    [$r$'gestion','limite',t+interval '60 seconds'$r$,
     $r$'gestion','limite',case when ile_fortune.b(e->'joueurs'->actif,'manuel') then null else t+interval '60 seconds' end$r$],
    [$r$'limite',t+make_interval(secs=>greatest(10,ile_fortune.n(e,'resteAvant')))$r$,
     $r$'limite',case when e->>'retourOffre'='gestion' and ile_fortune.b(e->'joueurs'->actif,'manuel')
            then null else t+make_interval(secs=>greatest(10,ile_fortune.n(e,'resteAvant'))) end$r$],
    [$r$'offre',jsonb_build_object('de',acteur,'vers',vers,'donne',p->'donne','recoit',p->'recoit'));$r$,
     $r$'offre',jsonb_build_object('de',acteur,'vers',vers,'donne',p->'donne','recoit',p->'recoit','id',t));$r$],
    [$r$      if decision='accepter-offre' then
        for de,vers,items$r$,
     $r$      if decision='accepter-offre' then
        if p ? 'offre' and p->>'offre' is distinct from offre->>'id' then raise exception 'L’offre a changé.'; end if;
        for de,vers,items$r$],
    [$r$        'premier',true,'bonus',false,'doubles',0,'offre',null,'carte',null,'trajet',null);$r$,
     $r$        'premier',true,'bonus',false,'doubles',0,'offre',null,'carte',null,'trajet',null,'pioche',null);$r$],
    [$r$'classement',rang,'signal','fin','trajet',null);$r$,
     $r$'classement',rang,'signal','fin','trajet',null,'pioche',null);$r$]
  ];
  attendus integer[] := array[1,1,1,1,2,1,1,1,1];
begin
  foreach p slice 1 in array passages loop
    i := i+1;
    if (length(def)-length(replace(def,p[1],'')))/length(p[1]) <> attendus[i] then
      raise exception 'Île-de-Fortune : passage % introuvable. Appliquer la migration 42 au préalable.',i;
    end if;
    def := replace(def,p[1],p[2]);
  end loop;
  execute def;

  def := replace(pg_get_functiondef('public.fortune_partie(text,text,jsonb,bigint)'::regprocedure), E'\r\n', E'\n');
  if position($r$'ordre','lancer','liberer'$r$ in def)=0 or position($r$  b := e-'paquets'$r$ in def)=0 then
    raise exception 'Île-de-Fortune : définition de fortune_partie inattendue.';
  end if;
  def := replace(def,$r$'ordre','lancer','liberer'$r$,$r$'ordre','lancer','choisir-carte','liberer'$r$);
  execute replace(def,$r$  if not (moi in (e->'offre'->>'de',e->'offre'->>'vers'))$r$,$r$  if e->>'phase'='choix-carte' then
    b := jsonb_set(b,'{pioche}',((e->'pioche')-'cartes')||jsonb_build_object('nombre',jsonb_array_length(e->'pioche'->'cartes')));
  end if;
  if not (moi in (e->'offre'->>'de',e->'offre'->>'vers'))$r$);
end
$migration$;

commit;
