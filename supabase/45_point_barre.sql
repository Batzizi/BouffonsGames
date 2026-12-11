-- Point Barre : personnages secrets, arbitrage humain ou IA, 48 trios.
create schema if not exists triple_jeu_prive;
revoke all on schema triple_jeu_prive from public,anon,authenticated;
create table if not exists triple_jeu_prive.trios(
 id text primary key, famille text not null, donnees jsonb not null
);
create table if not exists public.tj_parties(
 id uuid primary key default gen_random_uuid(), code text unique not null,
 hote uuid not null references public.joueurs(id), arbitre uuid references public.joueurs(id),
 statut text not null default 'salon' check(statut in ('salon','presentation','tour','arbitrage','verdict','deviner','revelation','incident','finie')),
 reglages jsonb not null default '{"mode":"humain","manches":3,"tours":3,"secondes":45,"familles":[]}',
 joueurs jsonb not null default '[]', plateau jsonb not null default '[]',
 manche int not null default 0, compteur int not null default 0, tour int not null default 0,
 theme jsonb, proposition jsonb, dernier_verdict jsonb, historique jsonb not null default '[]',
 archives jsonb not null default '[]', candidats jsonb not null default '[]', revelation jsonb,
 trios_utilises text[] not null default '{}', utilises text[] not null default '{}',
 devines jsonb not null default '[]', prets jsonb not null default '[]',
 numero int not null default 1, version bigint not null default 1, fin_phase timestamptz,
 dernier_evenement text, cree_le timestamptz not null default clock_timestamp(), maj_le timestamptz not null default clock_timestamp()
);
create table if not exists triple_jeu_prive.secrets(
 partie_id uuid primary key references public.tj_parties(id) on delete cascade,
 trio jsonb, identites jsonb not null default '{}', suppositions jsonb not null default '{}',
 verrou uuid, verrou_le timestamptz, essais int not null default 0,
 explications jsonb not null default '[]'
);
create table if not exists triple_jeu_prive.quotas(
 jour date not null, joueur text not null, appels int not null default 0, primary key(jour,joueur)
);
alter table public.tj_parties enable row level security;
alter table triple_jeu_prive.trios enable row level security;
alter table triple_jeu_prive.secrets enable row level security;
alter table triple_jeu_prive.quotas enable row level security;
revoke all on public.tj_parties from public,anon,authenticated;
grant select on public.tj_parties to authenticated;
create policy "Participants seulement" on public.tj_parties for select to authenticated
 using (joueurs @> jsonb_build_array(jsonb_build_object('id',(select auth.uid())::text)));
create index if not exists tj_parties_hote_idx on public.tj_parties(hote);
create index if not exists tj_parties_arbitre_idx on public.tj_parties(arbitre);
create index if not exists tj_parties_joueurs_idx on public.tj_parties using gin(joueurs jsonb_path_ops);

create or replace function triple_jeu_prive.synchroniser(p public.tj_parties) returns public.tj_parties
language plpgsql set search_path='' as $f$
begin
 select coalesce(jsonb_agg(j || jsonb_build_object('score',
  coalesce((select (x->>'score')::int from jsonb_array_elements(p.plateau) x where x->>'id'=j->>'id'),0))
  order by o),'[]'::jsonb) into p.joueurs from jsonb_array_elements(p.joueurs) with ordinality as q(j,o);
 return p;
end $f$;

create or replace function triple_jeu_prive.manche(p public.tj_parties) returns public.tj_parties
language plpgsql set search_path='' as $f$
declare s triple_jeu_prive.secrets; choisi jsonb; k text; c jsonb; ids jsonb:='{}'; liste jsonb; v_fam text[];
begin
 select array_agg(value) into v_fam from jsonb_array_elements_text(p.reglages->'familles');
 select donnees into choisi from triple_jeu_prive.trios where not(id=any(p.trios_utilises))
 and (coalesce(cardinality(v_fam),0)=0 or famille=any(v_fam)) order by random() limit 1;
 if choisi is null then
  p.trios_utilises:='{}';
  select donnees into choisi from triple_jeu_prive.trios where coalesce(cardinality(v_fam),0)=0 or famille=any(v_fam) order by random() limit 1;
 end if;
 if choisi is null then raise exception 'Aucun trio disponible dans ces univers.';end if;
 select jsonb_agg(v order by random()) into liste from jsonb_array_elements(choisi->'personnages') v;
 for c in select * from jsonb_array_elements(p.plateau) loop
  ids:=ids||jsonb_build_object(c->>'id',liste->(select count(*)::int from jsonb_object_keys(ids)));
 end loop;
 insert into triple_jeu_prive.secrets(partie_id,trio,identites) values(p.id,choisi,ids)
 on conflict(partie_id) do update set trio=excluded.trio,identites=excluded.identites,suppositions='{}',
 verrou=null,verrou_le=null,essais=0,explications='[]';
 p.manche:=p.manche+1; p.compteur:=1;p.tour:=(p.manche-1)%3;
 p.theme:=jsonb_build_object('titre',choisi->>'titre','famille',choisi->>'famille');
 p.trios_utilises:=array_append(p.trios_utilises,choisi->>'id');
 p.proposition:=null;p.dernier_verdict:=null;p.revelation:=null;p.candidats:='[]';p.historique:='[]';p.utilises:='{}';p.devines:='[]';p.prets:='[]';
 select jsonb_agg(x||jsonb_build_object('points_manche',0) order by o) into p.plateau from jsonb_array_elements(p.plateau) with ordinality as q(x,o);
 p.statut:='presentation';p.fin_phase:=clock_timestamp()+interval '5 seconds';
 p.dernier_evenement:='Un nouveau trio entre en scène. Les identités restent secrètes.';
 return p;
end $f$;


create or replace function triple_jeu_prive.tour(p public.tj_parties) returns public.tj_parties
language plpgsql set search_path='' as $f$
begin
 p.statut:='tour';p.proposition:=null;p.prets:='[]';
 p.fin_phase:=clock_timestamp()+make_interval(secs=>case when (p.plateau->p.tour->>'bot')::boolean then 3 else (p.reglages->>'secondes')::int end);
 p.dernier_evenement:='À '||(p.plateau->p.tour->>'pseudo')||' de proposer une affirmation.';
 update triple_jeu_prive.secrets set verrou=null,verrou_le=null,essais=0 where partie_id=p.id;
 return p;
end $f$;

create or replace function triple_jeu_prive.proposer(p public.tj_parties,texte text) returns public.tj_parties
language plpgsql set search_path='' as $f$
declare cle text;
begin
 texte:=btrim(regexp_replace(texte,'[[:space:]]+',' ','g'));
 if char_length(texte)<4 or char_length(texte)>180 then raise exception 'Écris une affirmation de 4 à 180 caractères.';end if;
 cle:=lower(regexp_replace(texte,'[^[:alnum:]]','','g'));
 if cle=any(p.utilises) then raise exception 'Cette affirmation a déjà été jouée pendant cette manche.';end if;
 p.utilises:=array_append(p.utilises,cle);
 p.proposition:=jsonb_build_object('auteur',p.plateau->p.tour->>'id','texte',texte);
 p.statut:='arbitrage';p.fin_phase:=clock_timestamp()+interval '60 seconds';
 p.dernier_evenement:='L’arbitre compare les trois personnages.';
 return p;
end $f$;

create or replace function triple_jeu_prive.attribuer(p public.tj_parties,gagnants text[],motif text,origine text) returns public.tj_parties
language plpgsql set search_path='' as $f$
declare x jsonb; propre text[]; v jsonb;
begin
 select coalesce(array_agg(distinct id),'{}') into propre from unnest(coalesce(gagnants,'{}')) id
 where exists(select 1 from jsonb_array_elements(p.plateau) j where j->>'id'=id);
 if cardinality(propre)<>coalesce(cardinality(gagnants),0) then raise exception 'Sélection de points invalide.';end if;
 select jsonb_agg(j||jsonb_build_object('score',(j->>'score')::int+case when j->>'id'=any(propre) then 1 else 0 end,
 'points_manche',(j->>'points_manche')::int+case when j->>'id'=any(propre) then 1 else 0 end) order by o) into p.plateau
 from jsonb_array_elements(p.plateau) with ordinality as q(j,o);
 v:=jsonb_build_object('numero',p.compteur,'auteur',coalesce(p.proposition->>'auteur',p.plateau->p.tour->>'id'),
 'texte',coalesce(p.proposition->>'texte','Temps écoulé'),'gagnants',to_jsonb(propre),'source',origine);
 p.dernier_verdict:=v;p.historique:=p.historique||jsonb_build_array(v);
 update triple_jeu_prive.secrets set explications=explications||jsonb_build_array(jsonb_build_object('numero',p.compteur,'motif',left(coalesce(nullif(btrim(motif),''),'Aucun personnage ne se détache sur ce critère.'),600))),verrou=null,verrou_le=null where partie_id=p.id;
 p:=triple_jeu_prive.synchroniser(p);
 p.statut:='verdict';p.fin_phase:=clock_timestamp()+interval '8 seconds';p.prets:='[]';
 p.dernier_evenement:=case when cardinality(propre)=0 then 'Pas de point sur cette proposition.' when cardinality(propre)>1 then 'Égalité : un point pour chaque personnage retenu.' else 'Un point vient d’être attribué.' end;
 return p;
end $f$;

create or replace function triple_jeu_prive.deviner(p public.tj_parties) returns public.tj_parties
language plpgsql set search_path='' as $f$
declare s triple_jeu_prive.secrets;j jsonb;choix jsonb;sup jsonb:='{}';
begin
 select * into s from triple_jeu_prive.secrets where partie_id=p.id;
 select jsonb_agg(x order by random()) into p.candidats from jsonb_array_elements(s.trio->'personnages') x;
 for j in select * from jsonb_array_elements(p.plateau) where (value->>'bot')::boolean loop
  choix:=p.candidats->floor(random()*3)::int;sup:=sup||jsonb_build_object(j->>'id',choix->>'id');
 end loop;
 update triple_jeu_prive.secrets set suppositions=sup where partie_id=p.id;
 p.devines:='[]';p.prets:='[]';p.statut:='deviner';p.fin_phase:=clock_timestamp()+interval '45 seconds';
 p.dernier_evenement:='Qui se cache derrière tes points ? Trouve ton personnage pour gagner 2 points bonus.';
 return p;
end $f$;

create or replace function triple_jeu_prive.reveler(p public.tj_parties) returns public.tj_parties
language plpgsql set search_path='' as $f$
declare s triple_jeu_prive.secrets;j jsonb;carte jsonb;bonus int;roster jsonb:='[]';reel jsonb:='[]';x jsonb;exp jsonb;questions jsonb:='[]';
begin
 select * into s from triple_jeu_prive.secrets where partie_id=p.id;
 for j in select * from jsonb_array_elements(p.plateau) loop
  carte:=s.identites->(j->>'id');
  bonus:=case when s.suppositions->>(j->>'id')=carte->>'id' then 2 else 0 end;
  roster:=roster||jsonb_build_array(j||jsonb_build_object('score',(j->>'score')::int+bonus,'points_manche',(j->>'points_manche')::int+bonus));
  reel:=reel||jsonb_build_array(jsonb_build_object('id',j->>'id','pseudo',j->>'pseudo','personnage',carte,'bonus',bonus));
 end loop;
 for x in select * from jsonb_array_elements(p.historique) loop
  select e into exp from jsonb_array_elements(s.explications) e where e->>'numero'=x->>'numero' limit 1;
  questions:=questions||jsonb_build_array(x||jsonb_build_object('motif',coalesce(exp->>'motif','')));
 end loop;
 p.plateau:=roster;p:=triple_jeu_prive.synchroniser(p);
 p.revelation:=jsonb_build_object('manche',p.manche,'theme',p.theme,'identites',reel,'questions',questions);
 p.archives:=p.archives||jsonb_build_array(p.revelation);
 p.statut:='revelation';p.fin_phase:=clock_timestamp()+interval '20 seconds';p.prets:='[]';
 p.dernier_evenement:='Les masques tombent. Les bonus et le total des points sont à jour.';
 return p;
end $f$;

create or replace function triple_jeu_prive.avancer(p public.tj_parties) returns public.tj_parties
language plpgsql set search_path='' as $f$
declare s triple_jeu_prive.secrets;texte text;meilleur int;
begin
 case p.statut
 when 'presentation' then return triple_jeu_prive.tour(p);
 when 'tour' then
  if (p.plateau->p.tour->>'bot')::boolean then
   select * into s from triple_jeu_prive.secrets where partie_id=p.id;
   select value into texte from jsonb_array_elements_text(s.trio->'pistes') where not(lower(regexp_replace(value,'[^[:alnum:]]','','g'))=any(p.utilises)) order by random() limit 1;
   if texte is not null then return triple_jeu_prive.proposer(p,texte);end if;
  end if;
  return triple_jeu_prive.attribuer(p,'{}','La proposition n’a pas été envoyée à temps.','passe');
 when 'arbitrage' then
  if p.reglages->>'mode'='humain' then return triple_jeu_prive.attribuer(p,'{}','L’arbitre n’a pas répondu à temps.','passe');end if;
  p.statut:='incident';p.fin_phase:=null;p.dernier_evenement:='L’arbitre IA n’a pas répondu. L’hôte peut réessayer ou passer cette proposition.';
  update triple_jeu_prive.secrets set verrou=null,verrou_le=null where partie_id=p.id;
 when 'verdict' then
  if p.compteur>=3*(p.reglages->>'tours')::int then return triple_jeu_prive.deviner(p);end if;
  p.compteur:=p.compteur+1;p.tour:=(p.tour+1)%3;return triple_jeu_prive.tour(p);
 when 'deviner' then return triple_jeu_prive.reveler(p);
 when 'revelation' then
  if p.manche<(p.reglages->>'manches')::int then return triple_jeu_prive.manche(p);end if;
  select max((j->>'score')::int) into meilleur from jsonb_array_elements(p.plateau) j;
  select jsonb_agg(j||jsonb_build_object('gagne',(j->>'score')::int=meilleur) order by o) into p.plateau from jsonb_array_elements(p.plateau) with ordinality as q(j,o);
  p:=triple_jeu_prive.synchroniser(p);
  select jsonb_agg(j||jsonb_build_object('gagne',coalesce((select (x->>'gagne')::boolean from jsonb_array_elements(p.plateau) x where x->>'id'=j->>'id'),false)) order by o) into p.joueurs from jsonb_array_elements(p.joueurs) with ordinality as q(j,o);
  p.statut:='finie';p.fin_phase:=null;p.dernier_evenement:='La partie est terminée. Le total de toutes les manches est affiché.';
 else return p;
 end case;
 return p;
end $f$;


create or replace function public.triple_jeu(action text,p_code text default null,options jsonb default '{}')
returns jsonb language plpgsql security definer set search_path='' as $f$
declare moi uuid:=auth.uid();p public.tj_parties;profil public.joueurs;c text;lettres constant text:='ABCDEFGHJKLMNPQRSTUVWXYZ';
 j jsonb;r jsonb;reg jsonb;plateau jsonb;mode text;n int;i int;ar uuid;ids text[];cible text;cle text;texte text;min_h int;marque bool:=true;
begin
 if moi is null then raise exception 'Connecte-toi pour jouer.';end if;
 select * into profil from public.joueurs where id=moi;
 if profil.id is null then raise exception 'Choisis d’abord un pseudo.';end if;
 if action='creer' then
  if (select count(*) from public.tj_parties where hote=moi and cree_le>clock_timestamp()-interval '1 hour')>=12 then raise exception 'Tu as créé beaucoup de salons. Réutilise un salon existant.';end if;
  for i in 1..8 loop
   select string_agg(substr(lettres,1+floor(random()*length(lettres))::int,1),'') into c from generate_series(1,4);
   begin
    insert into public.tj_parties(code,hote,arbitre,joueurs,dernier_evenement) values(c,moi,moi,jsonb_build_array(jsonb_build_object('id',moi,'pseudo',profil.pseudo,'score',0,'gagne',false)),'Le plateau attend la bande.') returning * into p;
    return to_jsonb(p);
   exception when unique_violation then null;end;
  end loop;raise exception 'Impossible de créer un code. Réessaie.';
 end if;
 select * into p from public.tj_parties where code=upper(btrim(p_code)) for update;
 if p.id is null then raise exception 'Aucun salon avec ce code.';end if;
 if action='rejoindre' then
  if p.joueurs @> jsonb_build_array(jsonb_build_object('id',moi::text)) then return to_jsonb(p);end if;
  if p.statut<>'salon' then raise exception 'La partie a déjà commencé.';end if;
  if jsonb_array_length(p.joueurs)>=4 then raise exception 'Le salon est complet.';end if;
  p.joueurs:=p.joueurs||jsonb_build_array(jsonb_build_object('id',moi,'pseudo',profil.pseudo,'score',0,'gagne',false));
  p.dernier_evenement:=profil.pseudo||' rejoint le plateau.';
 else
  if not(p.joueurs @> jsonb_build_array(jsonb_build_object('id',moi::text))) then raise exception 'Ce salon est réservé à ses participants.';end if;
  if action in ('proposer','juger','deviner','pret','avancer','reessayer','passer') then
   if not(options ?& array['numero','manche','compteur','statut']) then raise exception 'Recharge le plateau avant de jouer.';end if;
   if (options->>'numero')::int<>p.numero or (options->>'manche')::int<>p.manche or (options->>'compteur')::int<>p.compteur or options->>'statut'<>p.statut then return to_jsonb(p);end if;
  end if;
  case action
  when 'quitter' then
   if p.statut<>'salon' then raise exception 'La partie est lancée. Tu peux reprendre avec le même lien.';end if;
   select coalesce(jsonb_agg(x order by o),'[]'::jsonb) into p.joueurs from jsonb_array_elements(p.joueurs) with ordinality as q(x,o) where x->>'id'<>moi::text;
   if jsonb_array_length(p.joueurs)=0 then delete from public.tj_parties where id=p.id;return '{}'::jsonb;end if;
   if p.hote=moi then p.hote:=(p.joueurs->0->>'id')::uuid;end if;
   if p.arbitre=moi then p.arbitre:=p.hote;end if;
  when 'configurer' then
   if p.hote<>moi or p.statut<>'salon' then raise exception 'Seul l’hôte règle le salon avant le départ.';end if;
   reg:=p.reglages||options;
   mode:=reg->>'mode';if mode not in ('humain','ia') then raise exception 'Choisis un mode d’arbitrage.';end if;
   if (reg->>'manches')::int not in (1,3,5) or (reg->>'tours')::int not in (2,3,4) or (reg->>'secondes')::int not in (30,45,60) then raise exception 'Réglages invalides.';end if;
   if jsonb_typeof(reg->'familles')<>'array' then raise exception 'Choisis des univers valides.';end if;
   if exists(select 1 from jsonb_array_elements_text(reg->'familles') f where f not in ('anime','heros','gaming','cinema','animation','crossovers')) then raise exception 'Univers inconnu.';end if;
   ar:=case when mode='humain' then coalesce(nullif(options->>'arbitre','')::uuid,p.arbitre,p.hote) else null end;
   if ar is not null and not(p.joueurs @> jsonb_build_array(jsonb_build_object('id',ar::text))) then raise exception 'L’arbitre doit rejoindre le salon.';end if;
   p.arbitre:=ar;
   p.reglages:=jsonb_build_object('mode',mode,'manches',(reg->>'manches')::int,'tours',(reg->>'tours')::int,'secondes',(reg->>'secondes')::int,'familles',reg->'familles');
  when 'lancer' then
   if p.hote<>moi or p.statut<>'salon' then raise exception 'Seul l’hôte lance la partie.';end if;
   n:=jsonb_array_length(p.joueurs);
   if p.reglages->>'mode'='humain' and n<>4 then raise exception 'Il faut trois joueurs et un arbitre : quatre amis dans le salon.';end if;
   if p.reglages->>'mode'='ia' and n>3 then raise exception 'L’IA arbitre jusqu’à trois joueurs. À quatre, choisis un arbitre humain.';end if;
   plateau:='[]';
   for j in select * from jsonb_array_elements(p.joueurs) loop
    if p.arbitre is null or j->>'id'<>p.arbitre::text then
     plateau:=plateau||jsonb_build_array(jsonb_build_object('id',j->>'id','pseudo',j->>'pseudo','bot',false,'score',0,'points_manche',0,'gagne',false));
    end if;
   end loop;
   while jsonb_array_length(plateau)<3 loop
    n:=jsonb_array_length(plateau);plateau:=plateau||jsonb_build_array(jsonb_build_object('id','bot-'||n,'pseudo',case n when 1 then 'Nova' else 'Pixel' end,'bot',true,'score',0,'points_manche',0,'gagne',false));
   end loop;
   p.plateau:=plateau;p.archives:='[]';p.manche:=0;p.trios_utilises:='{}';p:=triple_jeu_prive.manche(p);
  when 'proposer' then
   if p.statut<>'tour' or p.plateau->p.tour->>'id'<>moi::text then raise exception 'Attends ton tour pour proposer.';end if;
   if clock_timestamp()>p.fin_phase+interval '1 second' then raise exception 'La proposition arrive trop tard.';end if;
   p:=triple_jeu_prive.proposer(p,coalesce(options->>'texte',''));
  when 'juger' then
   if p.statut<>'arbitrage' or p.reglages->>'mode'<>'humain' or p.arbitre is distinct from moi then raise exception 'Cette décision appartient à l’arbitre.';end if;
   if clock_timestamp()>p.fin_phase+interval '1 second' then raise exception 'Le temps d’arbitrage est écoulé.';end if;
   if jsonb_typeof(options->'gagnants')<>'array' then raise exception 'Choisis à qui va le point, ou aucun.';end if;
   select coalesce(array_agg(value),'{}') into ids from jsonb_array_elements_text(options->'gagnants');
   p:=triple_jeu_prive.attribuer(p,ids,options->>'motif','humain');
  when 'deviner' then
   if p.statut<>'deviner' or p.arbitre=moi then raise exception 'Ce n’est pas le moment de deviner.';end if;
   cible:=options->>'personnage';
   if not exists(select 1 from jsonb_array_elements(p.candidats) x where x->>'id'=cible) then raise exception 'Choisis l’un des trois personnages.';end if;
   update triple_jeu_prive.secrets set suppositions=suppositions||jsonb_build_object(moi::text,cible) where partie_id=p.id;
   if not(p.devines ? moi::text) then p.devines:=p.devines||to_jsonb(moi::text);end if;
   select count(*) into n from jsonb_array_elements(p.plateau) x where not (x->>'bot')::boolean;
   if jsonb_array_length(p.devines)>=n then p:=triple_jeu_prive.reveler(p);end if;
  when 'pret' then
   if p.statut not in ('verdict','revelation','presentation') then return to_jsonb(p);end if;
   if not(p.prets ? moi::text) then p.prets:=p.prets||to_jsonb(moi::text);end if;
   if jsonb_array_length(p.prets)>=jsonb_array_length(p.joueurs) then p:=triple_jeu_prive.avancer(p);end if;
  when 'avancer' then
   if p.hote<>moi or p.statut not in ('verdict','revelation','presentation') then raise exception 'L’hôte peut avancer après le verdict.';end if;
   p:=triple_jeu_prive.avancer(p);
  when 'reessayer' then
   if p.hote<>moi or p.statut<>'incident' then raise exception 'Seul l’hôte peut relancer l’arbitre.';end if;
   select essais into n from triple_jeu_prive.secrets where partie_id=p.id;
   if n>=3 then raise exception 'Trois essais ont échoué. Passe cette proposition.';end if;
   p.statut:='arbitrage';p.fin_phase:=clock_timestamp()+interval '60 seconds';p.dernier_evenement:='Nouvelle tentative d’arbitrage IA.';
  when 'passer' then
   if p.statut='tour' and p.plateau->p.tour->>'id'=moi::text then p:=triple_jeu_prive.attribuer(p,'{}','Le joueur a passé son tour.','passe');
   elsif p.statut='incident' and p.hote=moi then p:=triple_jeu_prive.attribuer(p,'{}','L’IA était indisponible : la proposition a été annulée.','passe');
   else raise exception 'Impossible de passer cette proposition maintenant.';end if;
  when 'temps' then
   if p.fin_phase is null or clock_timestamp()<p.fin_phase+interval '1 second' then return to_jsonb(p);end if;
   p:=triple_jeu_prive.avancer(p);
  when 'rejouer' then
   if p.hote<>moi or p.statut<>'finie' then raise exception 'L’hôte peut relancer après le podium.';end if;
   p.statut:='salon';p.numero:=p.numero+1;p.manche:=0;p.compteur:=0;p.tour:=0;p.fin_phase:=null;
   p.plateau:='[]';p.proposition:=null;p.dernier_verdict:=null;p.revelation:=null;p.archives:='[]';p.historique:='[]';p.candidats:='[]';p.devines:='[]';p.prets:='[]';p.utilises:='{}';p.trios_utilises:='{}';
   select jsonb_agg(x||jsonb_build_object('score',0,'gagne',false) order by o) into p.joueurs from jsonb_array_elements(p.joueurs) with ordinality as q(x,o);
   delete from triple_jeu_prive.secrets where partie_id=p.id;
   p.dernier_evenement:='Nouvelle partie, même bande.';
  else raise exception 'Action inconnue.';
  end case;
 end if;
 p.version:=p.version+1;p.maj_le:=clock_timestamp();
 update public.tj_parties set hote=p.hote,arbitre=p.arbitre,statut=p.statut,reglages=p.reglages,joueurs=p.joueurs,plateau=p.plateau,
 manche=p.manche,compteur=p.compteur,tour=p.tour,theme=p.theme,proposition=p.proposition,dernier_verdict=p.dernier_verdict,
 historique=p.historique,archives=p.archives,candidats=p.candidats,revelation=p.revelation,trios_utilises=p.trios_utilises,
 utilises=p.utilises,devines=p.devines,prets=p.prets,numero=p.numero,version=p.version,fin_phase=p.fin_phase,dernier_evenement=p.dernier_evenement,maj_le=p.maj_le
 where id=p.id;
 return to_jsonb(p);
end $f$;

create or replace function public.triple_jeu_arbitre(p_id uuid) returns jsonb language plpgsql security definer set search_path='' as $f$
declare p public.tj_parties;s triple_jeu_prive.secrets;
begin
 select * into p from public.tj_parties where id=p_id;
 if auth.uid() is null or p.arbitre is distinct from auth.uid() or p.reglages->>'mode'<>'humain' then return null;end if;
 select * into s from triple_jeu_prive.secrets where partie_id=p.id;
 return jsonb_build_object('identites',s.identites,'pistes',s.trio->'pistes','manche',p.manche,'numero',p.numero);
end $f$;

revoke all on function public.triple_jeu(text,text,jsonb) from public,anon;
revoke all on function public.triple_jeu_arbitre(uuid) from public,anon;
grant execute on function public.triple_jeu(text,text,jsonb),public.triple_jeu_arbitre(uuid) to authenticated;


create or replace function public.triple_jeu_ia_reserver(p_id uuid,p_joueur uuid,p_numero int,p_manche int,p_compteur int)
returns jsonb language plpgsql security definer set search_path='' as $f$
declare p public.tj_parties;s triple_jeu_prive.secrets;v uuid;j jsonb;persos jsonb:='[]';n int;
begin
 if auth.role() is distinct from 'service_role' then raise exception 'Accès serveur uniquement.';end if;
 select * into p from public.tj_parties where id=p_id for update;
 if p.id is null or not(p.joueurs @> jsonb_build_array(jsonb_build_object('id',p_joueur::text))) then raise exception 'Participant introuvable.';end if;
 if p.reglages->>'mode'<>'ia' or p.statut<>'arbitrage' or p.numero<>p_numero or p.manche<>p_manche or p.compteur<>p_compteur then return null;end if;
 select * into s from triple_jeu_prive.secrets where partie_id=p.id for update;
 if s.verrou is not null and s.verrou_le>clock_timestamp()-interval '35 seconds' then return jsonb_build_object('occupe',true);end if;
 if s.essais>=3 then return jsonb_build_object('erreur','essais');end if;
 insert into triple_jeu_prive.quotas(jour,joueur) values(current_date,'global') on conflict do nothing;
 select appels into n from triple_jeu_prive.quotas where jour=current_date and joueur='global' for update;
 if n>=500 then
  p.statut:='incident';p.fin_phase:=null;p.version:=p.version+1;p.maj_le:=clock_timestamp();p.dernier_evenement:='Le quota gratuit de l’arbitre est atteint pour aujourd’hui. La proposition peut être passée.';
  update public.tj_parties set statut=p.statut,fin_phase=null,version=p.version,maj_le=p.maj_le,dernier_evenement=p.dernier_evenement where id=p.id;
  return jsonb_build_object('erreur','quota','partie',to_jsonb(p));end if;
 insert into triple_jeu_prive.quotas(jour,joueur) values(current_date,p.hote::text) on conflict do nothing;
 select appels into n from triple_jeu_prive.quotas where jour=current_date and joueur=p.hote::text for update;
 if n>=120 then
  p.statut:='incident';p.fin_phase:=null;p.version:=p.version+1;p.maj_le:=clock_timestamp();p.dernier_evenement:='Le quota gratuit de l’arbitre est atteint pour cet hôte aujourd’hui. La proposition peut être passée.';
  update public.tj_parties set statut=p.statut,fin_phase=null,version=p.version,maj_le=p.maj_le,dernier_evenement=p.dernier_evenement where id=p.id;
  return jsonb_build_object('erreur','quota','partie',to_jsonb(p));end if;
 update triple_jeu_prive.quotas set appels=appels+1 where jour=current_date and joueur in ('global',p.hote::text);
 v:=gen_random_uuid();
 update triple_jeu_prive.secrets set verrou=v,verrou_le=clock_timestamp(),essais=essais+1 where partie_id=p.id;
 for j in select * from jsonb_array_elements(p.plateau) loop persos:=persos||jsonb_build_array(s.identites->(j->>'id'));end loop;
 return jsonb_build_object('verrou',v,'personnages',persos,'affirmation',p.proposition->>'texte');
end $f$;

create or replace function public.triple_jeu_ia_rendre(p_id uuid,p_verrou uuid,p_gagnants int[],p_motif text,p_echec boolean default false)
returns jsonb language plpgsql security definer set search_path='' as $f$
declare p public.tj_parties;s triple_jeu_prive.secrets;ids text[];n int;
begin
 if auth.role() is distinct from 'service_role' then raise exception 'Accès serveur uniquement.';end if;
 select * into p from public.tj_parties where id=p_id for update;
 select * into s from triple_jeu_prive.secrets where partie_id=p_id for update;
 if p.id is null or p.statut<>'arbitrage' or p.reglages->>'mode'<>'ia' or p_verrou is null or s.verrou is distinct from p_verrou then return null;end if;
 if p_echec then
  p.statut:='incident';p.fin_phase:=null;p.dernier_evenement:=case when p_motif='quota' then 'Le quota gratuit du service IA est momentanément atteint. Réessaie plus tard ou passe la proposition.' else 'L’arbitre IA est momentanément indisponible. Réessaie ou passe la proposition.' end;
  update triple_jeu_prive.secrets set verrou=null,verrou_le=null where partie_id=p.id;
 else
  if cardinality(coalesce(p_gagnants,'{}'))>3 or exists(select 1 from unnest(p_gagnants) x where x is null or x<0 or x>2) then raise exception 'Verdict IA invalide.';end if;
  select coalesce(array_agg(distinct p.plateau->x->>'id'),'{}') into ids from unnest(p_gagnants) x;
  p:=triple_jeu_prive.attribuer(p,ids,left(p_motif,600),'ia');
 end if;
 p.version:=p.version+1;p.maj_le:=clock_timestamp();
 update public.tj_parties set statut=p.statut,plateau=p.plateau,joueurs=p.joueurs,dernier_verdict=p.dernier_verdict,
 historique=p.historique,prets=p.prets,fin_phase=p.fin_phase,dernier_evenement=p.dernier_evenement,version=p.version,maj_le=p.maj_le where id=p.id;
 return to_jsonb(p);
end $f$;
revoke all on function public.triple_jeu_ia_reserver(uuid,uuid,int,int,int),public.triple_jeu_ia_rendre(uuid,uuid,int[],text,boolean) from public,anon,authenticated;
grant execute on function public.triple_jeu_ia_reserver(uuid,uuid,int,int,int),public.triple_jeu_ia_rendre(uuid,uuid,int[],text,boolean) to service_role;
revoke all on all tables in schema triple_jeu_prive from public,anon,authenticated;
revoke all on all functions in schema triple_jeu_prive from public,anon,authenticated;
do $publication$ begin
 if not exists(select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='tj_parties') then alter publication supabase_realtime add table public.tj_parties;end if;
end $publication$;

insert into triple_jeu_prive.trios(id,famille,donnees) values('trio-01','crossovers',$trio${"id":"trio-01","famille":"crossovers","titre":"Plus vite que l’éclair","personnages":[{"id":"sonic-jeux-principaux-forme-normale-sans-chaos-emeralds","nom":"Sonic","univers":"Sonic","version":"Jeux principaux, forme normale, sans Chaos Emeralds","teinte":"#b5a0ff"},{"id":"flash-barry-allen-comics-dc-principaux","nom":"Flash","univers":"DC","version":"Barry Allen, comics DC principaux","teinte":"#bde587"},{"id":"minato-namikaze-minato-vivant-manga-original","nom":"Minato Namikaze","univers":"Naruto","version":"Minato vivant, manga original","teinte":"#ffad78"}],"pistes":["Je suis le plus rapide.","Je suis le plus discret.","Je suis le moins habillé.","Je me déplace sans courir.","J’ai la famille la plus nombreuse.","J’ai le costume le plus voyant.","Je suis le plus grand.","Je suis le plus jeune.","Je suis le plus âgé.","Je suis le plus maladroit.","Je suis le meilleur pour me faire des amis.","Je suis le plus bavard.","Je suis le plus célèbre auprès des enfants."]}$trio$::jsonb) on conflict(id) do update set famille=excluded.famille,donnees=excluded.donnees;
insert into triple_jeu_prive.trios(id,famille,donnees) values('trio-02','crossovers',$trio${"id":"trio-02","famille":"crossovers","titre":"Les cerveaux en surchauffe","personnages":[{"id":"l-death-note","nom":"L","univers":"Death Note","version":"Œuvre originale, continuité principale","teinte":"#b5a0ff"},{"id":"sherlock-holmes-romans-d-arthur-conan-doyle","nom":"Sherlock Holmes","univers":"Sherlock Holmes","version":"Romans d’Arthur Conan Doyle","teinte":"#bde587"},{"id":"batman-bruce-wayne-comics-principaux","nom":"Batman","univers":"DC","version":"Bruce Wayne, comics principaux","teinte":"#ffad78"}],"pistes":["Je suis le meilleur détective.","Je dors le moins.","Je suis le plus riche.","Je suis le plus gourmand.","Je suis le plus sportif.","Je suis le plus sociable.","Je suis le plus grand.","Je suis le plus jeune.","Je suis le plus âgé.","Je suis le plus maladroit.","Je suis le meilleur pour me faire des amis.","Je suis le plus bavard.","Je suis le plus discret.","Je suis le plus célèbre auprès des enfants."]}$trio$::jsonb) on conflict(id) do update set famille=excluded.famille,donnees=excluded.donnees;
insert into triple_jeu_prive.trios(id,famille,donnees) values('trio-03','crossovers',$trio${"id":"trio-03","famille":"crossovers","titre":"Les sabres au clair","personnages":[{"id":"zoro-manga-sans-theorie-de-fan","nom":"Zoro","univers":"One Piece","version":"Manga, sans théorie de fan","teinte":"#b5a0ff"},{"id":"darth-vader-films-de-la-saga-principale","nom":"Darth Vader","univers":"Star Wars","version":"Films de la saga principale","teinte":"#bde587"},{"id":"geralt-de-riv-jeux-the-witcher","nom":"Geralt de Riv","univers":"The Witcher","version":"Jeux The Witcher","teinte":"#ffad78"}],"pistes":["J’utilise le plus de lames à la fois.","Je suis le plus âgé.","Je suis le meilleur pilote.","Je suis le plus perdu.","J’ai le plus de pouvoirs magiques.","Je porte le plus d’armure.","Je suis le plus grand.","Je suis le plus jeune.","Je suis le plus maladroit.","Je suis le meilleur pour me faire des amis.","Je suis le plus bavard.","Je suis le plus discret.","Je suis le plus célèbre auprès des enfants."]}$trio$::jsonb) on conflict(id) do update set famille=excluded.famille,donnees=excluded.donnees;
insert into triple_jeu_prive.trios(id,famille,donnees) values('trio-04','crossovers',$trio${"id":"trio-04","famille":"crossovers","titre":"Les gros appétits","personnages":[{"id":"luffy-one-piece","nom":"Luffy","univers":"One Piece","version":"Œuvre originale, continuité principale","teinte":"#b5a0ff"},{"id":"goku-mangas-dragon-ball-et-dragon-ball-super","nom":"Goku","univers":"Dragon Ball","version":"Mangas Dragon Ball et Dragon Ball Super","teinte":"#bde587"},{"id":"shrek-films-dreamworks","nom":"Shrek","univers":"Shrek","version":"Films DreamWorks","teinte":"#ffad78"}],"pistes":["Je mange le plus.","Je suis le plus vert.","Je suis le meilleur combattant.","Je suis le plus solitaire.","J’ai la plus grande famille.","Je suis le plus élastique.","Je suis le plus grand.","Je suis le plus jeune.","Je suis le plus âgé.","Je suis le plus maladroit.","Je suis le meilleur pour me faire des amis.","Je suis le plus bavard.","Je suis le plus discret.","Je suis le plus célèbre auprès des enfants."]}$trio$::jsonb) on conflict(id) do update set famille=excluded.famille,donnees=excluded.donnees;
insert into triple_jeu_prive.trios(id,famille,donnees) values('trio-05','crossovers',$trio${"id":"trio-05","famille":"crossovers","titre":"Les spécialistes du feu","personnages":[{"id":"natsu-manga-principal","nom":"Natsu","univers":"Fairy Tail","version":"Manga principal","teinte":"#b5a0ff"},{"id":"zuko-serie-animee-originale","nom":"Zuko","univers":"Avatar, le dernier maître de l’air","version":"Série animée originale","teinte":"#bde587"},{"id":"human-torch-johnny-storm-comics-principaux","nom":"Human Torch","univers":"Marvel","version":"Johnny Storm, comics principaux","teinte":"#ffad78"}],"pistes":["Je supporte le mieux les flammes.","Je peux voler le plus facilement.","Je suis le plus impulsif.","Je suis le plus jeune.","J’ai le passé familial le plus compliqué.","Je suis le plus célèbre dans mon monde.","Je suis le plus grand.","Je suis le plus âgé.","Je suis le plus maladroit.","Je suis le meilleur pour me faire des amis.","Je suis le plus bavard.","Je suis le plus discret.","Je suis le plus célèbre auprès des enfants."]}$trio$::jsonb) on conflict(id) do update set famille=excluded.famille,donnees=excluded.donnees;
insert into triple_jeu_prive.trios(id,famille,donnees) values('trio-06','crossovers',$trio${"id":"trio-06","famille":"crossovers","titre":"Les rois de l’océan","personnages":[{"id":"aquaman-arthur-curry-comics-principaux","nom":"Aquaman","univers":"DC","version":"Arthur Curry, comics principaux","teinte":"#b5a0ff"},{"id":"ariel-film-d-animation-disney-de-1989","nom":"Ariel","univers":"La Petite Sirène","version":"Film d’animation Disney de 1989","teinte":"#bde587"},{"id":"jinbe-manga-principal","nom":"Jinbe","univers":"One Piece","version":"Manga principal","teinte":"#ffad78"}],"pistes":["Je nage le mieux.","Je commande le plus de monde.","Je suis le plus grand.","Je suis le plus jeune.","Je chante le mieux.","Je suis le plus fort physiquement.","Je suis le plus âgé.","Je suis le plus maladroit.","Je suis le meilleur pour me faire des amis.","Je suis le plus bavard.","Je suis le plus discret.","Je suis le plus célèbre auprès des enfants."]}$trio$::jsonb) on conflict(id) do update set famille=excluded.famille,donnees=excluded.donnees;
insert into triple_jeu_prive.trios(id,famille,donnees) values('trio-07','crossovers',$trio${"id":"trio-07","famille":"crossovers","titre":"Impossible à arrêter","personnages":[{"id":"hulk-bruce-banner-comics-principaux","nom":"Hulk","univers":"Marvel","version":"Bruce Banner, comics principaux","teinte":"#b5a0ff"},{"id":"godzilla-films-monsterverse","nom":"Godzilla","univers":"Godzilla","version":"Films MonsterVerse","teinte":"#bde587"},{"id":"king-kong-films-monsterverse","nom":"King Kong","univers":"King Kong","version":"Films MonsterVerse","teinte":"#ffad78"}],"pistes":["Je suis le plus grand.","Je suis le plus intelligent sous ma forme habituelle.","Je vis le plus longtemps.","Je détruis le plus facilement un immeuble.","Je suis le plus vert.","Je grimpe le mieux.","Je suis le plus jeune.","Je suis le plus âgé.","Je suis le plus maladroit.","Je suis le meilleur pour me faire des amis.","Je suis le plus bavard.","Je suis le plus discret.","Je suis le plus célèbre auprès des enfants."]}$trio$::jsonb) on conflict(id) do update set famille=excluded.famille,donnees=excluded.donnees;
insert into triple_jeu_prive.trios(id,famille,donnees) values('trio-08','crossovers',$trio${"id":"trio-08","famille":"crossovers","titre":"Les poches sans fond","personnages":[{"id":"iron-man-tony-stark-comics-principaux","nom":"Iron Man","univers":"Marvel","version":"Tony Stark, comics principaux","teinte":"#b5a0ff"},{"id":"picsou-bandes-dessinees-de-carl-barks-et-don-rosa","nom":"Picsou","univers":"Disney","version":"Bandes dessinées de Carl Barks et Don Rosa","teinte":"#bde587"},{"id":"batman-bruce-wayne-comics-principaux","nom":"Batman","univers":"DC","version":"Bruce Wayne, comics principaux","teinte":"#ffad78"}],"pistes":["Je suis le plus riche.","Je suis le meilleur inventeur.","Je suis le plus âgé.","Je suis le plus avare.","Je possède le véhicule le plus impressionnant.","Je suis le meilleur enquêteur.","Je suis le plus grand.","Je suis le plus jeune.","Je suis le plus maladroit.","Je suis le meilleur pour me faire des amis.","Je suis le plus bavard.","Je suis le plus discret.","Je suis le plus célèbre auprès des enfants."]}$trio$::jsonb) on conflict(id) do update set famille=excluded.famille,donnees=excluded.donnees;
insert into triple_jeu_prive.trios(id,famille,donnees) values('trio-09','anime',$trio${"id":"trio-09","famille":"anime","titre":"Les rivaux électriques","personnages":[{"id":"vegeta-mangas-dragon-ball-et-super","nom":"Vegeta","univers":"Dragon Ball","version":"Mangas Dragon Ball et Super","teinte":"#b5a0ff"},{"id":"sasuke-manga-naruto-fin-de-la-serie-originale","nom":"Sasuke","univers":"Naruto","version":"Manga Naruto, fin de la série originale","teinte":"#bde587"},{"id":"bakugo-manga-principal","nom":"Bakugo","univers":"My Hero Academia","version":"Manga principal","teinte":"#ffad78"}],"pistes":["Je suis le plus fier.","Je voyage le plus loin.","Je suis le plus explosif.","Je suis le plus silencieux.","Je possède le pouvoir destructeur le plus grand.","Je suis le plus riche.","Je suis le plus grand.","Je suis le plus jeune.","Je suis le plus âgé.","Je suis le plus maladroit.","Je suis le meilleur pour me faire des amis.","Je suis le plus bavard.","Je suis le plus discret.","Je suis le plus célèbre auprès des enfants."]}$trio$::jsonb) on conflict(id) do update set famille=excluded.famille,donnees=excluded.donnees;
insert into triple_jeu_prive.trios(id,famille,donnees) values('trio-10','anime',$trio${"id":"trio-10","famille":"anime","titre":"Les profs qui imposent le respect","personnages":[{"id":"kakashi-manga-naruto-sans-double-mangekyo-temporaire","nom":"Kakashi","univers":"Naruto","version":"Manga Naruto, sans double Mangekyô temporaire","teinte":"#b5a0ff"},{"id":"gojo-manga-principal","nom":"Gojo","univers":"Jujutsu Kaisen","version":"Manga principal","teinte":"#bde587"},{"id":"yami-manga-principal","nom":"Yami","univers":"Black Clover","version":"Manga principal","teinte":"#ffad78"}],"pistes":["Je suis le professeur le plus détendu.","Je cache le plus mon visage.","Je suis le plus grand.","Je suis le moins poli.","Je porte le plus souvent les yeux couverts.","Je suis le meilleur stratège.","Je suis le plus jeune.","Je suis le plus âgé.","Je suis le plus maladroit.","Je suis le meilleur pour me faire des amis.","Je suis le plus bavard.","Je suis le plus discret.","Je suis le plus célèbre auprès des enfants."]}$trio$::jsonb) on conflict(id) do update set famille=excluded.famille,donnees=excluded.donnees;
insert into triple_jeu_prive.trios(id,famille,donnees) values('trio-11','anime',$trio${"id":"trio-11","famille":"anime","titre":"Pas besoin d’être né favori","personnages":[{"id":"asta-manga-principal","nom":"Asta","univers":"Black Clover","version":"Manga principal","teinte":"#b5a0ff"},{"id":"deku-izuku-midoriya-manga-principal","nom":"Deku","univers":"My Hero Academia","version":"Izuku Midoriya, manga principal","teinte":"#bde587"},{"id":"rock-lee-manga-naruto-original","nom":"Rock Lee","univers":"Naruto","version":"Manga Naruto original","teinte":"#ffad78"}],"pistes":["Je suis le plus musclé.","Je me sers le moins de magie ou de pouvoirs surnaturels.","Je suis le plus bruyant.","Je suis le plus émotif.","Je m’entraîne le plus.","Je suis le meilleur au corps à corps sans pouvoir.","Je suis le plus grand.","Je suis le plus jeune.","Je suis le plus âgé.","Je suis le plus maladroit.","Je suis le meilleur pour me faire des amis.","Je suis le plus bavard.","Je suis le plus discret.","Je suis le plus célèbre auprès des enfants."]}$trio$::jsonb) on conflict(id) do update set famille=excluded.famille,donnees=excluded.donnees;
insert into triple_jeu_prive.trios(id,famille,donnees) values('trio-12','anime',$trio${"id":"trio-12","famille":"anime","titre":"Le trio du grimoire","personnages":[{"id":"asta-manga-principal","nom":"Asta","univers":"Black Clover","version":"Manga principal","teinte":"#b5a0ff"},{"id":"yuno-manga-principal","nom":"Yuno","univers":"Black Clover","version":"Manga principal","teinte":"#bde587"},{"id":"noelle-manga-principal","nom":"Noelle","univers":"Black Clover","version":"Manga principal","teinte":"#ffad78"}],"pistes":["Je suis le plus riche de naissance.","Je suis le plus discret.","Je suis le plus musclé.","Je vole le plus facilement.","Je suis le plus à l’aise dans l’eau.","Je me sers le moins de magie.","Je suis le plus grand.","Je suis le plus jeune.","Je suis le plus âgé.","Je suis le plus maladroit.","Je suis le meilleur pour me faire des amis.","Je suis le plus bavard.","Je suis le plus célèbre auprès des enfants."]}$trio$::jsonb) on conflict(id) do update set famille=excluded.famille,donnees=excluded.donnees;
insert into triple_jeu_prive.trios(id,famille,donnees) values('trio-13','anime',$trio${"id":"trio-13","famille":"anime","titre":"Les détecteurs de problèmes","personnages":[{"id":"tanjiro-manga-principal","nom":"Tanjiro","univers":"Demon Slayer","version":"Manga principal","teinte":"#b5a0ff"},{"id":"denji-manga-premiere-partie","nom":"Denji","univers":"Chainsaw Man","version":"Manga, première partie","teinte":"#bde587"},{"id":"ichigo-manga-principal","nom":"Ichigo","univers":"Bleach","version":"Manga principal","teinte":"#ffad78"}],"pistes":["Je possède le meilleur odorat.","Je suis le plus grand.","Je suis le plus poli.","J’ai le moins d’argent.","Je peux le mieux voir les esprits.","Je suis le plus impulsif.","Je suis le plus jeune.","Je suis le plus âgé.","Je suis le plus maladroit.","Je suis le meilleur pour me faire des amis.","Je suis le plus bavard.","Je suis le plus discret.","Je suis le plus célèbre auprès des enfants."]}$trio$::jsonb) on conflict(id) do update set famille=excluded.famille,donnees=excluded.donnees;
insert into triple_jeu_prive.trios(id,famille,donnees) values('trio-14','anime',$trio${"id":"trio-14","famille":"anime","titre":"Les trois chasseurs","personnages":[{"id":"gon-manga-sans-transformation-temporaire","nom":"Gon","univers":"Hunter × Hunter","version":"Manga, sans transformation temporaire","teinte":"#b5a0ff"},{"id":"killua-manga-principal","nom":"Killua","univers":"Hunter × Hunter","version":"Manga principal","teinte":"#bde587"},{"id":"kurapika-manga-principal","nom":"Kurapika","univers":"Hunter × Hunter","version":"Manga principal","teinte":"#ffad78"}],"pistes":["Je suis le meilleur assassin.","Je suis le plus calme.","Je suis le plus électrique.","Je suis le plus naïf.","Je suis le plus obsédé par la vengeance.","Je suis le meilleur pour me faire des amis.","Je suis le plus grand.","Je suis le plus jeune.","Je suis le plus âgé.","Je suis le plus maladroit.","Je suis le plus bavard.","Je suis le plus discret.","Je suis le plus célèbre auprès des enfants."]}$trio$::jsonb) on conflict(id) do update set famille=excluded.famille,donnees=excluded.donnees;
insert into triple_jeu_prive.trios(id,famille,donnees) values('trio-15','anime',$trio${"id":"trio-15","famille":"anime","titre":"Les capitaines au long cours","personnages":[{"id":"luffy-manga-principal","nom":"Luffy","univers":"One Piece","version":"Manga principal","teinte":"#b5a0ff"},{"id":"law-trafalgar-law-manga-principal","nom":"Law","univers":"One Piece","version":"Trafalgar Law, manga principal","teinte":"#bde587"},{"id":"kid-eustass-kid-manga-principal","nom":"Kid","univers":"One Piece","version":"Eustass Kid, manga principal","teinte":"#ffad78"}],"pistes":["Je suis le meilleur médecin.","Je suis le plus élastique.","Je suis le plus grand.","J’attire le plus facilement le métal.","Je suis le plus gourmand.","Je suis le plus tactique.","Je suis le plus jeune.","Je suis le plus âgé.","Je suis le plus maladroit.","Je suis le meilleur pour me faire des amis.","Je suis le plus bavard.","Je suis le plus discret.","Je suis le plus célèbre auprès des enfants."]}$trio$::jsonb) on conflict(id) do update set famille=excluded.famille,donnees=excluded.donnees;
insert into triple_jeu_prive.trios(id,famille,donnees) values('trio-16','anime',$trio${"id":"trio-16","famille":"anime","titre":"Les grandes ambitions","personnages":[{"id":"naruto-manga-original-fin-de-serie","nom":"Naruto","univers":"Naruto","version":"Manga original, fin de série","teinte":"#b5a0ff"},{"id":"luffy-manga-principal","nom":"Luffy","univers":"One Piece","version":"Manga principal","teinte":"#bde587"},{"id":"eren-manga-principal","nom":"Eren","univers":"L’Attaque des Titans","version":"Manga principal","teinte":"#ffad78"}],"pistes":["Je suis le plus optimiste.","Je suis le plus grand sous ma transformation maximale.","Je suis le meilleur pour créer des copies de moi.","Je porte le plus souvent un chapeau.","Je suis le plus affamé.","J’ai le caractère le plus sombre.","Je suis le plus grand.","Je suis le plus jeune.","Je suis le plus âgé.","Je suis le plus maladroit.","Je suis le meilleur pour me faire des amis.","Je suis le plus bavard.","Je suis le plus discret.","Je suis le plus célèbre auprès des enfants."]}$trio$::jsonb) on conflict(id) do update set famille=excluded.famille,donnees=excluded.donnees;
insert into triple_jeu_prive.trios(id,famille,donnees) values('trio-17','heros',$trio${"id":"trio-17","famille":"heros","titre":"Milliardaires sous l’armure","personnages":[{"id":"batman-bruce-wayne-comics-principaux","nom":"Batman","univers":"DC","version":"Bruce Wayne, comics principaux","teinte":"#b5a0ff"},{"id":"iron-man-tony-stark-comics-principaux","nom":"Iron Man","univers":"Marvel","version":"Tony Stark, comics principaux","teinte":"#bde587"},{"id":"black-panther-t-challa-comics-principaux","nom":"Black Panther","univers":"Marvel","version":"T’Challa, comics principaux","teinte":"#ffad78"}],"pistes":["Je suis le meilleur inventeur.","Je commande un pays.","Je suis le plus discret.","Je suis le meilleur détective.","Mon armure est la plus technologique.","Je suis le plus sociable.","Je suis le plus grand.","Je suis le plus jeune.","Je suis le plus âgé.","Je suis le plus maladroit.","Je suis le meilleur pour me faire des amis.","Je suis le plus bavard.","Je suis le plus célèbre auprès des enfants."]}$trio$::jsonb) on conflict(id) do update set famille=excluded.famille,donnees=excluded.donnees;
insert into triple_jeu_prive.trios(id,famille,donnees) values('trio-18','heros',$trio${"id":"trio-18","famille":"heros","titre":"Des dieux dans le salon","personnages":[{"id":"thor-thor-odinson-comics-principaux","nom":"Thor","univers":"Marvel","version":"Thor Odinson, comics principaux","teinte":"#b5a0ff"},{"id":"superman-clark-kent-comics-principaux","nom":"Superman","univers":"DC","version":"Clark Kent, comics principaux","teinte":"#bde587"},{"id":"shazam-billy-batson-comics-principaux","nom":"Shazam","univers":"DC","version":"Billy Batson, comics principaux","teinte":"#ffad78"}],"pistes":["Je suis le plus jeune sous mon identité civile.","Je suis le plus âgé.","Je contrôle le mieux la foudre.","Je travaille le plus dans un bureau.","Je suis le plus dépendant d’un mot magique.","Je résiste le mieux à la chaleur.","Je suis le plus grand.","Je suis le plus jeune.","Je suis le plus maladroit.","Je suis le meilleur pour me faire des amis.","Je suis le plus bavard.","Je suis le plus discret.","Je suis le plus célèbre auprès des enfants."]}$trio$::jsonb) on conflict(id) do update set famille=excluded.famille,donnees=excluded.donnees;
insert into triple_jeu_prive.trios(id,famille,donnees) values('trio-19','heros',$trio${"id":"trio-19","famille":"heros","titre":"Le club des araignées","personnages":[{"id":"peter-parker-comics-marvel-principaux-adulte","nom":"Peter Parker","univers":"Spider-Man","version":"Comics Marvel principaux, adulte","teinte":"#b5a0ff"},{"id":"miles-morales-comics-marvel-principaux","nom":"Miles Morales","univers":"Spider-Man","version":"Comics Marvel principaux","teinte":"#bde587"},{"id":"gwen-stacy-ghost-spider-comics-principaux","nom":"Gwen Stacy","univers":"Spider-Gwen","version":"Ghost-Spider, comics principaux","teinte":"#ffad78"}],"pistes":["Je suis le plus expérimenté.","Je peux le mieux devenir invisible.","Je suis le plus jeune.","Je suis le meilleur scientifique.","Je suis le plus souvent associé à la musique.","Je suis le plus discret.","Je suis le plus grand.","Je suis le plus âgé.","Je suis le plus maladroit.","Je suis le meilleur pour me faire des amis.","Je suis le plus bavard.","Je suis le plus célèbre auprès des enfants."]}$trio$::jsonb) on conflict(id) do update set famille=excluded.famille,donnees=excluded.donnees;
insert into triple_jeu_prive.trios(id,famille,donnees) values('trio-20','heros',$trio${"id":"trio-20","famille":"heros","titre":"Ça va repousser","personnages":[{"id":"wolverine-logan-comics-principaux","nom":"Wolverine","univers":"Marvel","version":"Logan, comics principaux","teinte":"#b5a0ff"},{"id":"deadpool-wade-wilson-comics-principaux","nom":"Deadpool","univers":"Marvel","version":"Wade Wilson, comics principaux","teinte":"#bde587"},{"id":"hulk-bruce-banner-comics-principaux","nom":"Hulk","univers":"Marvel","version":"Bruce Banner, comics principaux","teinte":"#ffad78"}],"pistes":["Je parle le plus.","Je suis le plus âgé.","Je suis le plus fort physiquement.","Je suis le plus vert.","Je suis le plus difficile à blesser avec une lame ordinaire.","Je brise le plus souvent le quatrième mur.","Je suis le plus grand.","Je suis le plus jeune.","Je suis le plus maladroit.","Je suis le meilleur pour me faire des amis.","Je suis le plus bavard.","Je suis le plus discret.","Je suis le plus célèbre auprès des enfants."]}$trio$::jsonb) on conflict(id) do update set famille=excluded.famille,donnees=excluded.donnees;
insert into triple_jeu_prive.trios(id,famille,donnees) values('trio-21','heros',$trio${"id":"trio-21","famille":"heros","titre":"Gotham de mauvaise humeur","personnages":[{"id":"joker-comics-principaux","nom":"Joker","univers":"DC","version":"Comics principaux","teinte":"#b5a0ff"},{"id":"harley-quinn-comics-principaux","nom":"Harley Quinn","univers":"DC","version":"Comics principaux","teinte":"#bde587"},{"id":"penguin-oswald-cobblepot-comics-principaux","nom":"Penguin","univers":"DC","version":"Oswald Cobblepot, comics principaux","teinte":"#ffad78"}],"pistes":["Je suis le plus chaotique.","Je suis le plus riche.","J’ai le plus étudié la psychologie.","Je suis le plus élégant.","Je suis le plus petit.","J’utilise le plus souvent un parapluie.","Je suis le plus grand.","Je suis le plus jeune.","Je suis le plus âgé.","Je suis le plus maladroit.","Je suis le meilleur pour me faire des amis.","Je suis le plus bavard.","Je suis le plus discret.","Je suis le plus célèbre auprès des enfants."]}$trio$::jsonb) on conflict(id) do update set famille=excluded.famille,donnees=excluded.donnees;
insert into triple_jeu_prive.trios(id,famille,donnees) values('trio-22','heros',$trio${"id":"trio-22","famille":"heros","titre":"Des héroïnes dans l’arène","personnages":[{"id":"wonder-woman-diana-comics-principaux","nom":"Wonder Woman","univers":"DC","version":"Diana, comics principaux","teinte":"#b5a0ff"},{"id":"captain-marvel-carol-danvers-comics-principaux","nom":"Captain Marvel","univers":"Marvel","version":"Carol Danvers, comics principaux","teinte":"#bde587"},{"id":"black-widow-natasha-romanoff-comics-principaux","nom":"Black Widow","univers":"Marvel","version":"Natasha Romanoff, comics principaux","teinte":"#ffad78"}],"pistes":["Je suis la meilleure espionne.","Je suis la plus âgée.","Je voyage le plus facilement dans l’espace.","Je suis la plus discrète.","Je suis la plus liée à la mythologie.","Je suis la meilleure pilote.","Je suis le plus grand.","Je suis le plus jeune.","Je suis le plus âgé.","Je suis le plus maladroit.","Je suis le meilleur pour me faire des amis.","Je suis le plus bavard.","Je suis le plus discret.","Je suis le plus célèbre auprès des enfants."]}$trio$::jsonb) on conflict(id) do update set famille=excluded.famille,donnees=excluded.donnees;
insert into triple_jeu_prive.trios(id,famille,donnees) values('trio-23','heros',$trio${"id":"trio-23","famille":"heros","titre":"De très mauvaises intentions","personnages":[{"id":"thanos-comics-principaux-sans-gant-de-l-infini","nom":"Thanos","univers":"Marvel","version":"Comics principaux, sans Gant de l’Infini","teinte":"#b5a0ff"},{"id":"loki-comics-principaux","nom":"Loki","univers":"Marvel","version":"Comics principaux","teinte":"#bde587"},{"id":"lex-luthor-comics-principaux","nom":"Lex Luthor","univers":"DC","version":"Comics principaux","teinte":"#ffad78"}],"pistes":["Je suis le meilleur manipulateur.","Je suis le plus riche.","Je change le plus facilement d’apparence.","Je suis le plus fort physiquement.","Je suis le meilleur scientifique.","Je suis le plus lié à la magie.","Je suis le plus grand.","Je suis le plus jeune.","Je suis le plus âgé.","Je suis le plus maladroit.","Je suis le meilleur pour me faire des amis.","Je suis le plus bavard.","Je suis le plus discret.","Je suis le plus célèbre auprès des enfants."]}$trio$::jsonb) on conflict(id) do update set famille=excluded.famille,donnees=excluded.donnees;
insert into triple_jeu_prive.trios(id,famille,donnees) values('trio-24','heros',$trio${"id":"trio-24","famille":"heros","titre":"Le sens du spectacle","personnages":[{"id":"doctor-strange-stephen-strange-comics-principaux","nom":"Doctor Strange","univers":"Marvel","version":"Stephen Strange, comics principaux","teinte":"#b5a0ff"},{"id":"scarlet-witch-wanda-maximoff-comics-principaux","nom":"Scarlet Witch","univers":"Marvel","version":"Wanda Maximoff, comics principaux","teinte":"#bde587"},{"id":"doctor-fate-kent-nelson-comics-principaux","nom":"Doctor Fate","univers":"DC","version":"Kent Nelson, comics principaux","teinte":"#ffad78"}],"pistes":["Je suis le meilleur chirurgien.","Je porte le plus souvent un casque.","Je suis le plus lié au chaos.","Je suis le plus âgé.","Je vis dans la maison la plus mystérieuse.","Je modifie le plus facilement la réalité.","Je suis le plus grand.","Je suis le plus jeune.","Je suis le plus maladroit.","Je suis le meilleur pour me faire des amis.","Je suis le plus bavard.","Je suis le plus discret.","Je suis le plus célèbre auprès des enfants."]}$trio$::jsonb) on conflict(id) do update set famille=excluded.famille,donnees=excluded.donnees;
insert into triple_jeu_prive.trios(id,famille,donnees) values('trio-25','gaming',$trio${"id":"trio-25","famille":"gaming","titre":"Les mascottes ont du répondant","personnages":[{"id":"mario-jeux-principaux-sans-bonus-temporaire","nom":"Mario","univers":"Super Mario","version":"Jeux principaux, sans bonus temporaire","teinte":"#b5a0ff"},{"id":"sonic-jeux-principaux-forme-normale","nom":"Sonic","univers":"Sonic","version":"Jeux principaux, forme normale","teinte":"#bde587"},{"id":"crash-bandicoot-jeux-principaux","nom":"Crash Bandicoot","univers":"Crash Bandicoot","version":"Jeux principaux","teinte":"#ffad78"}],"pistes":["Je suis le plus rapide.","Je suis le meilleur plombier.","Je porte le moins de vêtements.","Je parle le moins.","Je saute le mieux.","Je suis le plus maladroit.","Je suis le plus grand.","Je suis le plus jeune.","Je suis le plus âgé.","Je suis le meilleur pour me faire des amis.","Je suis le plus bavard.","Je suis le plus discret.","Je suis le plus célèbre auprès des enfants."]}$trio$::jsonb) on conflict(id) do update set famille=excluded.famille,donnees=excluded.donnees;
insert into triple_jeu_prive.trios(id,famille,donnees) values('trio-26','gaming',$trio${"id":"trio-26","famille":"gaming","titre":"Le grand voyage","personnages":[{"id":"link-breath-of-the-wild","nom":"Link","univers":"The Legend of Zelda","version":"Breath of the Wild","teinte":"#b5a0ff"},{"id":"geralt-de-riv-the-witcher-3","nom":"Geralt de Riv","univers":"The Witcher","version":"The Witcher 3","teinte":"#bde587"},{"id":"kratos-god-of-war-ragnarok","nom":"Kratos","univers":"God of War","version":"God of War Ragnarök","teinte":"#ffad78"}],"pistes":["Je suis le plus âgé.","Je suis le plus bavard.","Je suis le plus fort physiquement.","Je cuisine le mieux.","Je suis le meilleur chasseur de monstres.","J’ai le plus grand sens de l’humour.","Je suis le plus grand.","Je suis le plus jeune.","Je suis le plus maladroit.","Je suis le meilleur pour me faire des amis.","Je suis le plus discret.","Je suis le plus célèbre auprès des enfants."]}$trio$::jsonb) on conflict(id) do update set famille=excluded.famille,donnees=excluded.donnees;
insert into triple_jeu_prive.trios(id,famille,donnees) values('trio-27','gaming',$trio${"id":"trio-27","famille":"gaming","titre":"Les aventurières font le mur","personnages":[{"id":"lara-croft-trilogie-survivor","nom":"Lara Croft","univers":"Tomb Raider","version":"Trilogie Survivor","teinte":"#b5a0ff"},{"id":"samus-aran-jeux-principaux","nom":"Samus Aran","univers":"Metroid","version":"Jeux principaux","teinte":"#bde587"},{"id":"aloy-horizon-forbidden-west","nom":"Aloy","univers":"Horizon","version":"Horizon Forbidden West","teinte":"#ffad78"}],"pistes":["Je possède l’armure la plus avancée.","Je suis la meilleure archéologue.","Je suis la meilleure avec un arc.","Je voyage le plus loin.","Je suis la plus discrète.","Je suis la plus riche.","Je suis le plus grand.","Je suis le plus jeune.","Je suis le plus âgé.","Je suis le plus maladroit.","Je suis le meilleur pour me faire des amis.","Je suis le plus bavard.","Je suis le plus discret.","Je suis le plus célèbre auprès des enfants."]}$trio$::jsonb) on conflict(id) do update set famille=excluded.famille,donnees=excluded.donnees;
insert into triple_jeu_prive.trios(id,famille,donnees) values('trio-28','gaming',$trio${"id":"trio-28","famille":"gaming","titre":"Pas une simple salle d’arcade","personnages":[{"id":"ryu-jeux-principaux","nom":"Ryu","univers":"Street Fighter","version":"Jeux principaux","teinte":"#b5a0ff"},{"id":"scorpion-hanzo-hasashi-chronologie-classique","nom":"Scorpion","univers":"Mortal Kombat","version":"Hanzo Hasashi, chronologie classique","teinte":"#bde587"},{"id":"jin-kazama-jeux-principaux","nom":"Jin Kazama","univers":"Tekken","version":"Jeux principaux","teinte":"#ffad78"}],"pistes":["Je suis le plus lié aux enfers.","Je suis le plus calme.","Je me transforme le plus facilement en démon.","Je suis le plus riche.","Je suis le plus attaché à l’entraînement.","Je contrôle le mieux le feu.","Je suis le plus grand.","Je suis le plus jeune.","Je suis le plus âgé.","Je suis le plus maladroit.","Je suis le meilleur pour me faire des amis.","Je suis le plus bavard.","Je suis le plus discret.","Je suis le plus célèbre auprès des enfants."]}$trio$::jsonb) on conflict(id) do update set famille=excluded.famille,donnees=excluded.donnees;
insert into triple_jeu_prive.trios(id,famille,donnees) values('trio-29','gaming',$trio${"id":"trio-29","famille":"gaming","titre":"Une autre journée au travail","personnages":[{"id":"agent-47-trilogie-world-of-assassination","nom":"Agent 47","univers":"Hitman","version":"Trilogie World of Assassination","teinte":"#b5a0ff"},{"id":"solid-snake-jeux-principaux","nom":"Solid Snake","univers":"Metal Gear","version":"Jeux principaux","teinte":"#bde587"},{"id":"ezio-auditore-trilogie-ezio","nom":"Ezio Auditore","univers":"Assassin’s Creed","version":"Trilogie Ezio","teinte":"#ffad78"}],"pistes":["Je me déguise le mieux.","Je suis le plus discret.","Je vis à l’époque la plus ancienne.","Je suis le meilleur grimpeur.","Je suis le plus bavard.","Je porte le plus souvent une cravate.","Je suis le plus grand.","Je suis le plus jeune.","Je suis le plus âgé.","Je suis le plus maladroit.","Je suis le meilleur pour me faire des amis.","Je suis le plus célèbre auprès des enfants."]}$trio$::jsonb) on conflict(id) do update set famille=excluded.famille,donnees=excluded.donnees;
insert into triple_jeu_prive.trios(id,famille,donnees) values('trio-30','gaming',$trio${"id":"trio-30","famille":"gaming","titre":"Des créatures de poche","personnages":[{"id":"pikachu-pikachu-de-sacha-anime","nom":"Pikachu","univers":"Pokémon","version":"Pikachu de Sacha, anime","teinte":"#b5a0ff"},{"id":"dracaufeu-espece-standard-sans-mega-evolution","nom":"Dracaufeu","univers":"Pokémon","version":"Espèce standard, sans Méga-Évolution","teinte":"#bde587"},{"id":"ronflex-espece-standard","nom":"Ronflex","univers":"Pokémon","version":"Espèce standard","teinte":"#ffad78"}],"pistes":["Je dors le plus.","Je suis le plus lourd.","Je contrôle le mieux l’électricité.","Je vole le mieux.","Je suis le plus grand.","Je mange le plus.","Je suis le plus jeune.","Je suis le plus âgé.","Je suis le plus maladroit.","Je suis le meilleur pour me faire des amis.","Je suis le plus bavard.","Je suis le plus discret.","Je suis le plus célèbre auprès des enfants."]}$trio$::jsonb) on conflict(id) do update set famille=excluded.famille,donnees=excluded.donnees;
insert into triple_jeu_prive.trios(id,famille,donnees) values('trio-31','gaming',$trio${"id":"trio-31","famille":"gaming","titre":"La nuit va être longue","personnages":[{"id":"leon-kennedy-resident-evil-4","nom":"Leon Kennedy","univers":"Resident Evil","version":"Resident Evil 4","teinte":"#b5a0ff"},{"id":"jill-valentine-resident-evil-3","nom":"Jill Valentine","univers":"Resident Evil","version":"Resident Evil 3","teinte":"#bde587"},{"id":"joel-miller-premier-jeu","nom":"Joel Miller","univers":"The Last of Us","version":"Premier jeu","teinte":"#ffad78"}],"pistes":["Je suis le plus âgé.","Je suis le meilleur au crochetage.","Je suis le plus bavard.","Je suis le plus marqué par la paternité.","Je suis le meilleur agent gouvernemental.","Je suis le plus débrouillard.","Je suis le plus grand.","Je suis le plus jeune.","Je suis le plus maladroit.","Je suis le meilleur pour me faire des amis.","Je suis le plus discret.","Je suis le plus célèbre auprès des enfants."]}$trio$::jsonb) on conflict(id) do update set famille=excluded.famille,donnees=excluded.donnees;
insert into triple_jeu_prive.trios(id,famille,donnees) values('trio-32','gaming',$trio${"id":"trio-32","famille":"gaming","titre":"Trois vies dans Los Santos","personnages":[{"id":"michael-de-santa-mode-histoire","nom":"Michael De Santa","univers":"GTA V","version":"Mode histoire","teinte":"#b5a0ff"},{"id":"franklin-clinton-mode-histoire","nom":"Franklin Clinton","univers":"GTA V","version":"Mode histoire","teinte":"#bde587"},{"id":"trevor-philips-mode-histoire","nom":"Trevor Philips","univers":"GTA V","version":"Mode histoire","teinte":"#ffad78"}],"pistes":["Je suis le plus imprévisible.","Je suis le plus jeune.","Je vis dans la plus belle maison au début du jeu.","Je suis le meilleur pilote.","Je suis le plus calme.","Je suis le plus cinéphile.","Je suis le plus grand.","Je suis le plus âgé.","Je suis le plus maladroit.","Je suis le meilleur pour me faire des amis.","Je suis le plus bavard.","Je suis le plus discret.","Je suis le plus célèbre auprès des enfants."]}$trio$::jsonb) on conflict(id) do update set famille=excluded.famille,donnees=excluded.donnees;
insert into triple_jeu_prive.trios(id,famille,donnees) values('trio-33','cinema',$trio${"id":"trio-33","famille":"cinema","titre":"L’espace n’attend pas","personnages":[{"id":"darth-vader-films-principaux","nom":"Darth Vader","univers":"Star Wars","version":"Films principaux","teinte":"#b5a0ff"},{"id":"spock-chronologie-classique","nom":"Spock","univers":"Star Trek","version":"Chronologie classique","teinte":"#bde587"},{"id":"star-lord-films-du-mcu","nom":"Star-Lord","univers":"Marvel","version":"Films du MCU","teinte":"#ffad78"}],"pistes":["Je suis le plus logique.","Je suis le meilleur danseur.","Je suis le plus lié à un ordre mystique.","Je suis le plus bavard.","Je porte le plus souvent un casque.","Je suis le plus émotif.","Je suis le plus grand.","Je suis le plus jeune.","Je suis le plus âgé.","Je suis le plus maladroit.","Je suis le meilleur pour me faire des amis.","Je suis le plus discret.","Je suis le plus célèbre auprès des enfants."]}$trio$::jsonb) on conflict(id) do update set famille=excluded.famille,donnees=excluded.donnees;
insert into triple_jeu_prive.trios(id,famille,donnees) values('trio-34','cinema',$trio${"id":"trio-34","famille":"cinema","titre":"Les chapeaux ne mentent pas","personnages":[{"id":"indiana-jones-films-principaux","nom":"Indiana Jones","univers":"Indiana Jones","version":"Films principaux","teinte":"#b5a0ff"},{"id":"jack-sparrow-films-disney","nom":"Jack Sparrow","univers":"Pirates des Caraïbes","version":"Films Disney","teinte":"#bde587"},{"id":"willy-wonka-film-de-tim-burton-de-2005","nom":"Willy Wonka","univers":"Charlie et la Chocolaterie","version":"Film de Tim Burton de 2005","teinte":"#ffad78"}],"pistes":["Je suis le meilleur archéologue.","Je suis le plus gourmand.","Je suis le meilleur navigateur.","Je suis le plus riche.","Je suis le plus excentrique.","Je suis le plus malchanceux.","Je suis le plus grand.","Je suis le plus jeune.","Je suis le plus âgé.","Je suis le plus maladroit.","Je suis le meilleur pour me faire des amis.","Je suis le plus bavard.","Je suis le plus discret.","Je suis le plus célèbre auprès des enfants."]}$trio$::jsonb) on conflict(id) do update set famille=excluded.famille,donnees=excluded.donnees;
insert into triple_jeu_prive.trios(id,famille,donnees) values('trio-35','cinema',$trio${"id":"trio-35","famille":"cinema","titre":"Trois baguettes, zéro excuses","personnages":[{"id":"harry-potter-livres-fin-de-la-saga","nom":"Harry Potter","univers":"Harry Potter","version":"Livres, fin de la saga","teinte":"#b5a0ff"},{"id":"hermione-granger-livres-fin-de-la-saga","nom":"Hermione Granger","univers":"Harry Potter","version":"Livres, fin de la saga","teinte":"#bde587"},{"id":"ron-weasley-livres-fin-de-la-saga","nom":"Ron Weasley","univers":"Harry Potter","version":"Livres, fin de la saga","teinte":"#ffad78"}],"pistes":["Je suis le meilleur élève.","Je viens de la famille la plus nombreuse.","Je suis le plus célèbre.","Je suis le meilleur aux échecs.","Je suis le meilleur en Quidditch.","Je suis le plus organisé.","Je suis le plus grand.","Je suis le plus jeune.","Je suis le plus âgé.","Je suis le plus maladroit.","Je suis le meilleur pour me faire des amis.","Je suis le plus bavard.","Je suis le plus discret.","Je suis le plus célèbre auprès des enfants."]}$trio$::jsonb) on conflict(id) do update set famille=excluded.famille,donnees=excluded.donnees;
insert into triple_jeu_prive.trios(id,famille,donnees) values('trio-36','cinema',$trio${"id":"trio-36","famille":"cinema","titre":"La quête et ses détours","personnages":[{"id":"gandalf-livres-de-tolkien","nom":"Gandalf","univers":"Le Seigneur des anneaux","version":"Livres de Tolkien","teinte":"#b5a0ff"},{"id":"legolas-livres-de-tolkien","nom":"Legolas","univers":"Le Seigneur des anneaux","version":"Livres de Tolkien","teinte":"#bde587"},{"id":"gimli-livres-de-tolkien","nom":"Gimli","univers":"Le Seigneur des anneaux","version":"Livres de Tolkien","teinte":"#ffad78"}],"pistes":["Je suis le plus âgé.","Je suis le meilleur archer.","Je suis le plus petit.","Je porte le plus d’armure.","Je maîtrise le mieux la magie.","Je suis le plus lié aux mines.","Je suis le plus grand.","Je suis le plus jeune.","Je suis le plus maladroit.","Je suis le meilleur pour me faire des amis.","Je suis le plus bavard.","Je suis le plus discret.","Je suis le plus célèbre auprès des enfants."]}$trio$::jsonb) on conflict(id) do update set famille=excluded.famille,donnees=excluded.donnees;
insert into triple_jeu_prive.trios(id,famille,donnees) values('trio-37','cinema',$trio${"id":"trio-37","famille":"cinema","titre":"Permis d’improviser","personnages":[{"id":"james-bond-films-avec-daniel-craig","nom":"James Bond","univers":"James Bond","version":"Films avec Daniel Craig","teinte":"#b5a0ff"},{"id":"ethan-hunt-films-principaux","nom":"Ethan Hunt","univers":"Mission: Impossible","version":"Films principaux","teinte":"#bde587"},{"id":"john-wick-films-principaux","nom":"John Wick","univers":"John Wick","version":"Films principaux","teinte":"#ffad78"}],"pistes":["Je suis le plus élégant.","Je suis le meilleur espion.","Je suis le plus attaché à mon chien.","Je suis le meilleur pour me suspendre dans le vide.","Je suis le plus connu sous un numéro.","Je suis le plus silencieux.","Je suis le plus grand.","Je suis le plus jeune.","Je suis le plus âgé.","Je suis le plus maladroit.","Je suis le meilleur pour me faire des amis.","Je suis le plus bavard.","Je suis le plus discret.","Je suis le plus célèbre auprès des enfants."]}$trio$::jsonb) on conflict(id) do update set famille=excluded.famille,donnees=excluded.donnees;
insert into triple_jeu_prive.trios(id,famille,donnees) values('trio-38','cinema',$trio${"id":"trio-38","famille":"cinema","titre":"Les mauvaises rencontres","personnages":[{"id":"terminator-t-800-des-deux-premiers-films","nom":"Terminator","univers":"Terminator","version":"T-800 des deux premiers films","teinte":"#b5a0ff"},{"id":"predator-yautja-du-film-de-1987","nom":"Predator","univers":"Predator","version":"Yautja du film de 1987","teinte":"#bde587"},{"id":"alien-xenomorphe-adulte-du-premier-film","nom":"Alien","univers":"Alien","version":"Xénomorphe adulte du premier film","teinte":"#ffad78"}],"pistes":["Je suis le plus technologique.","Je parle le mieux une langue humaine.","Je suis le plus discret.","Je possède le sang le plus dangereux.","Je suis le meilleur chasseur.","Je suis le plus difficile à raisonner.","Je suis le plus grand.","Je suis le plus jeune.","Je suis le plus âgé.","Je suis le plus maladroit.","Je suis le meilleur pour me faire des amis.","Je suis le plus bavard.","Je suis le plus célèbre auprès des enfants."]}$trio$::jsonb) on conflict(id) do update set famille=excluded.famille,donnees=excluded.donnees;
insert into triple_jeu_prive.trios(id,famille,donnees) values('trio-39','cinema',$trio${"id":"trio-39","famille":"cinema","titre":"Le casse du siècle","personnages":[{"id":"danny-ocean-trilogie-de-steven-soderbergh","nom":"Danny Ocean","univers":"Ocean’s Eleven","version":"Trilogie de Steven Soderbergh","teinte":"#b5a0ff"},{"id":"arsene-lupin-romans-de-maurice-leblanc","nom":"Arsène Lupin","univers":"Arsène Lupin","version":"Romans de Maurice Leblanc","teinte":"#bde587"},{"id":"le-professeur-serie-originale","nom":"Le Professeur","univers":"La Casa de Papel","version":"Série originale","teinte":"#ffad78"}],"pistes":["Je suis le meilleur organisateur.","Je suis le plus élégant.","Je suis le plus vieux en date de création.","Je me déguise le mieux.","Je suis le plus à l’aise dans un casino.","Je suis le plus méthodique.","Je suis le plus grand.","Je suis le plus jeune.","Je suis le plus âgé.","Je suis le plus maladroit.","Je suis le meilleur pour me faire des amis.","Je suis le plus bavard.","Je suis le plus discret.","Je suis le plus célèbre auprès des enfants."]}$trio$::jsonb) on conflict(id) do update set famille=excluded.famille,donnees=excluded.donnees;
insert into triple_jeu_prive.trios(id,famille,donnees) values('trio-40','cinema',$trio${"id":"trio-40","famille":"cinema","titre":"Les affaires impossibles","personnages":[{"id":"sherlock-holmes-romans-de-conan-doyle","nom":"Sherlock Holmes","univers":"Sherlock Holmes","version":"Romans de Conan Doyle","teinte":"#b5a0ff"},{"id":"hercule-poirot-romans-d-agatha-christie","nom":"Hercule Poirot","univers":"Hercule Poirot","version":"Romans d’Agatha Christie","teinte":"#bde587"},{"id":"benoit-blanc-films-de-rian-johnson","nom":"Benoit Blanc","univers":"À couteaux tirés","version":"Films de Rian Johnson","teinte":"#ffad78"}],"pistes":["Je suis le plus maniaque.","Je joue le mieux du violon.","Je possède la moustache la plus reconnaissable.","Je vis à l’époque la plus récente.","Je suis le plus théâtral.","Je suis le plus sportif.","Je suis le plus grand.","Je suis le plus jeune.","Je suis le plus âgé.","Je suis le plus maladroit.","Je suis le meilleur pour me faire des amis.","Je suis le plus bavard.","Je suis le plus discret.","Je suis le plus célèbre auprès des enfants."]}$trio$::jsonb) on conflict(id) do update set famille=excluded.famille,donnees=excluded.donnees;
insert into triple_jeu_prive.trios(id,famille,donnees) values('trio-41','animation',$trio${"id":"trio-41","famille":"animation","titre":"Les héros de la cuisine","personnages":[{"id":"remy-film-pixar","nom":"Rémy","univers":"Ratatouille","version":"Film Pixar","teinte":"#b5a0ff"},{"id":"po-films-dreamworks","nom":"Po","univers":"Kung Fu Panda","version":"Films DreamWorks","teinte":"#bde587"},{"id":"bob-l-eponge-serie-animee","nom":"Bob l’éponge","univers":"Bob l’éponge","version":"Série animée","teinte":"#ffad78"}],"pistes":["Je suis le meilleur chef gastronomique.","Je suis le plus fort au combat.","Je travaille le plus dans un fast-food.","Je suis le plus petit.","Je suis le plus gourmand.","Je vis le plus facilement sous l’eau.","Je suis le plus grand.","Je suis le plus jeune.","Je suis le plus âgé.","Je suis le plus maladroit.","Je suis le meilleur pour me faire des amis.","Je suis le plus bavard.","Je suis le plus discret.","Je suis le plus célèbre auprès des enfants."]}$trio$::jsonb) on conflict(id) do update set famille=excluded.famille,donnees=excluded.donnees;
insert into triple_jeu_prive.trios(id,famille,donnees) values('trio-42','animation',$trio${"id":"trio-42","famille":"animation","titre":"Les colocs impossibles","personnages":[{"id":"shrek-films-dreamworks","nom":"Shrek","univers":"Shrek","version":"Films DreamWorks","teinte":"#b5a0ff"},{"id":"sulli-films-pixar","nom":"Sulli","univers":"Monstres et Cie","version":"Films Pixar","teinte":"#bde587"},{"id":"stitch-film-d-animation-de-2002","nom":"Stitch","univers":"Lilo et Stitch","version":"Film d’animation de 2002","teinte":"#ffad78"}],"pistes":["Je possède le plus de bras.","Je suis le plus grand.","Je suis le plus bleu.","Je suis le plus attaché à mon marais.","Je suis le meilleur pour faire peur aux enfants.","Je suis le plus turbulent.","Je suis le plus jeune.","Je suis le plus âgé.","Je suis le plus maladroit.","Je suis le meilleur pour me faire des amis.","Je suis le plus bavard.","Je suis le plus discret.","Je suis le plus célèbre auprès des enfants."]}$trio$::jsonb) on conflict(id) do update set famille=excluded.famille,donnees=excluded.donnees;
insert into triple_jeu_prive.trios(id,famille,donnees) values('trio-43','animation',$trio${"id":"trio-43","famille":"animation","titre":"Les cerveaux du mal","personnages":[{"id":"gru-films-illumination","nom":"Gru","univers":"Moi, moche et méchant","version":"Films Illumination","teinte":"#b5a0ff"},{"id":"megamind-film-dreamworks-de-2010","nom":"Megamind","univers":"Megamind","version":"Film DreamWorks de 2010","teinte":"#bde587"},{"id":"doofenshmirtz-serie-animee","nom":"Doofenshmirtz","univers":"Phinéas et Ferb","version":"Série animée","teinte":"#ffad78"}],"pistes":["Je possède le plus d’assistants.","Je suis le plus bleu.","Je suis le meilleur inventeur.","Je parle le plus.","Je suis le plus chauve.","J’ai le plan le plus démesuré.","Je suis le plus grand.","Je suis le plus jeune.","Je suis le plus âgé.","Je suis le plus maladroit.","Je suis le meilleur pour me faire des amis.","Je suis le plus bavard.","Je suis le plus discret.","Je suis le plus célèbre auprès des enfants."]}$trio$::jsonb) on conflict(id) do update set famille=excluded.famille,donnees=excluded.donnees;
insert into triple_jeu_prive.trios(id,famille,donnees) values('trio-44','animation',$trio${"id":"trio-44","famille":"animation","titre":"Ce n’est pas qu’une question de poils","personnages":[{"id":"simba-film-d-animation-de-1994","nom":"Simba","univers":"Le Roi lion","version":"Film d’animation de 1994","teinte":"#b5a0ff"},{"id":"alex-films-dreamworks","nom":"Alex","univers":"Madagascar","version":"Films DreamWorks","teinte":"#bde587"},{"id":"mufasa-film-d-animation-de-1994","nom":"Mufasa","univers":"Le Roi lion","version":"Film d’animation de 1994","teinte":"#ffad78"}],"pistes":["Je suis le meilleur danseur.","Je suis le plus âgé.","Je suis le plus habitué à la ville.","Je suis le plus expérimenté comme roi.","Je suis le plus gourmand.","Je suis le plus théâtral.","Je suis le plus grand.","Je suis le plus jeune.","Je suis le plus maladroit.","Je suis le meilleur pour me faire des amis.","Je suis le plus bavard.","Je suis le plus discret.","Je suis le plus célèbre auprès des enfants."]}$trio$::jsonb) on conflict(id) do update set famille=excluded.famille,donnees=excluded.donnees;
insert into triple_jeu_prive.trios(id,famille,donnees) values('trio-45','animation',$trio${"id":"trio-45","famille":"animation","titre":"Les émotions prennent le pouvoir","personnages":[{"id":"joie-films-pixar","nom":"Joie","univers":"Vice-Versa","version":"Films Pixar","teinte":"#b5a0ff"},{"id":"tristesse-films-pixar","nom":"Tristesse","univers":"Vice-Versa","version":"Films Pixar","teinte":"#bde587"},{"id":"colere-films-pixar","nom":"Colère","univers":"Vice-Versa","version":"Films Pixar","teinte":"#ffad78"}],"pistes":["Je suis le plus optimiste.","Je suis le plus explosif.","Je suis le plus calme.","Je suis le plus lié à l’empathie.","Je suis le plus petit.","Je suis le plus énergique.","Je suis le plus grand.","Je suis le plus jeune.","Je suis le plus âgé.","Je suis le plus maladroit.","Je suis le meilleur pour me faire des amis.","Je suis le plus bavard.","Je suis le plus discret.","Je suis le plus célèbre auprès des enfants."]}$trio$::jsonb) on conflict(id) do update set famille=excluded.famille,donnees=excluded.donnees;
insert into triple_jeu_prive.trios(id,famille,donnees) values('trio-46','animation',$trio${"id":"trio-46","famille":"animation","titre":"Les princesses partent à l’aventure","personnages":[{"id":"mulan-film-d-animation-disney-de-1998","nom":"Mulan","univers":"Mulan","version":"Film d’animation Disney de 1998","teinte":"#b5a0ff"},{"id":"elsa-films-d-animation-disney","nom":"Elsa","univers":"La Reine des neiges","version":"Films d’animation Disney","teinte":"#bde587"},{"id":"vaiana-films-d-animation-disney","nom":"Vaiana","univers":"Vaiana","version":"Films d’animation Disney","teinte":"#ffad78"}],"pistes":["Je suis la meilleure navigatrice.","Je contrôle le mieux la glace.","Je suis la meilleure guerrière sans magie.","Je suis la plus isolée.","Je suis la plus liée à l’océan.","Je suis la meilleure pour me déguiser.","Je suis le plus grand.","Je suis le plus jeune.","Je suis le plus âgé.","Je suis le plus maladroit.","Je suis le meilleur pour me faire des amis.","Je suis le plus bavard.","Je suis le plus discret.","Je suis le plus célèbre auprès des enfants."]}$trio$::jsonb) on conflict(id) do update set famille=excluded.famille,donnees=excluded.donnees;
insert into triple_jeu_prive.trios(id,famille,donnees) values('trio-47','animation',$trio${"id":"trio-47","famille":"animation","titre":"Des compagnons très utiles","personnages":[{"id":"olaf-films-disney","nom":"Olaf","univers":"La Reine des neiges","version":"Films Disney","teinte":"#b5a0ff"},{"id":"donkey-l-ane-films-dreamworks","nom":"Donkey","univers":"Shrek","version":"L’Âne, films DreamWorks","teinte":"#bde587"},{"id":"mushu-film-d-animation-disney-de-1998","nom":"Mushu","univers":"Mulan","version":"Film d’animation Disney de 1998","teinte":"#ffad78"}],"pistes":["Je parle le plus.","Je suis le plus petit.","Je supporte le moins la chaleur.","Je crache le mieux du feu.","Je suis le meilleur chanteur.","Je suis le plus maladroit.","Je suis le plus grand.","Je suis le plus jeune.","Je suis le plus âgé.","Je suis le meilleur pour me faire des amis.","Je suis le plus bavard.","Je suis le plus discret.","Je suis le plus célèbre auprès des enfants."]}$trio$::jsonb) on conflict(id) do update set famille=excluded.famille,donnees=excluded.donnees;
insert into triple_jeu_prive.trios(id,famille,donnees) values('trio-48','animation',$trio${"id":"trio-48","famille":"animation","titre":"Les inventeurs du dimanche","personnages":[{"id":"jimmy-neutron-serie-animee","nom":"Jimmy Neutron","univers":"Jimmy Neutron","version":"Série animée","teinte":"#b5a0ff"},{"id":"dexter-serie-animee","nom":"Dexter","univers":"Le Laboratoire de Dexter","version":"Série animée","teinte":"#bde587"},{"id":"phineas-flynn-serie-animee","nom":"Phinéas Flynn","univers":"Phinéas et Ferb","version":"Série animée","teinte":"#ffad78"}],"pistes":["Je possède le laboratoire le plus secret.","Je construis le plus de choses en plein air.","Je suis le meilleur en sciences.","Je suis le plus sociable.","Je suis le plus colérique.","Je suis le plus débrouillard.","Je suis le plus grand.","Je suis le plus jeune.","Je suis le plus âgé.","Je suis le plus maladroit.","Je suis le meilleur pour me faire des amis.","Je suis le plus bavard.","Je suis le plus discret.","Je suis le plus célèbre auprès des enfants."]}$trio$::jsonb) on conflict(id) do update set famille=excluded.famille,donnees=excluded.donnees;
-- Raccords au catalogue, aux invitations et aux sessions existantes.
do $contraintes$
declare t text;nom text;expr text;
begin
 for t,nom in values ('invitations','invitations_jeu_check'),('resultats','resultats_jeu_check') loop
  select pg_get_expr(c.conbin,c.conrelid) into expr from pg_constraint c where c.conrelid=('public.'||t)::regclass and c.conname=nom;
  if expr is not null and position('point-barre' in expr)=0 then
   execute format('alter table public.%I drop constraint %I',t,nom);
   execute format('alter table public.%I add constraint %I check ((%s) or jeu = %L)',t,nom,expr,'point-barre');
  end if;
 end loop;
end $contraintes$;

CREATE OR REPLACE FUNCTION public.changer_pseudo(p text)
 RETURNS text
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  moi uuid := auth.uid();
  ancien text;
  dernier timestamptz;
  t text;
begin
  if moi is null then raise exception 'non_connecte'; end if;
  p := btrim(p);
  if p !~ '^[A-Za-z0-9À-ÿ_\-\.]{2,20}$' then raise exception 'format'; end if;
  select pseudo, pseudo_change_le into ancien, dernier from public.joueurs where id = moi for update;
  if ancien is null then raise exception 'pas_de_profil'; end if;
  if p = ancien then return p; end if;
  if lower(p) <> lower(ancien) and dernier is not null and dernier > now() - interval '24 hours' then
    raise exception 'trop_tot';
  end if;
  if exists (select 1 from public.joueurs where lower(pseudo) = lower(p) and id <> moi) then
    raise exception 'pris';
  end if;
  update public.joueurs set pseudo = p,
    pseudo_change_le = case when lower(p) = lower(ancien) then pseudo_change_le else now() end
  where id = moi;

  foreach t in array array['rg_parties', 'uc_parties', 'bt_parties', 'pm_parties', 'gb_parties', 'pb_parties', 'mo_parties', 'nc_parties', 'lg_parties', 'tl_parties', 'me_parties', 'bb_parties', 'p4_parties', 'mf_parties', 'fn_parties', 'tj_parties'] loop
    execute format(
      'update public.%I set joueurs = (
         select jsonb_agg(case when j->>''id'' = $1 then jsonb_set(j, ''{pseudo}'', to_jsonb($2)) else j end order by o)
         from jsonb_array_elements(joueurs) with ordinality as e(j, o))
       where statut <> ''finie'' and joueurs @> jsonb_build_array(jsonb_build_object(''id'', $1))', t)
    using moi::text, p;
  end loop;
  update public.tj_parties t set plateau=(select jsonb_agg(case when x->>'id'=moi::text then x||jsonb_build_object('pseudo',p) else x end order by o) from jsonb_array_elements(t.plateau) with ordinality as q(x,o)),version=version+1,maj_le=clock_timestamp()
  where t.statut<>'finie' and t.plateau @> jsonb_build_array(jsonb_build_object('id',moi::text));
  return p;
end $function$
;

CREATE OR REPLACE FUNCTION public.salon_table(p_page text)
 RETURNS text
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO 'public'
AS $function$
  select case p_page when 'roland-gamos' then 'rg_parties' when 'casting' then 'rg_parties' when 'undercover' then 'uc_parties'
    when 'blind-test' then 'bt_parties' when 'plus-ou-moins' then 'pm_parties' when 'gribouille' then 'gb_parties'
    when 'petit-bac' then 'pb_parties' when 'motus' then 'mo_parties'
    when 'nom-de-code' then 'nc_parties' when 'loup-garou' then 'lg_parties' when 'telephone' then 'tl_parties' when 'memes' then 'me_parties'
    when 'point-barre' then 'tj_parties' when 'fausse-note' then 'fn_parties' when 'bombe-des-mots' then 'bb_parties' when 'puissance-4' then 'p4_parties' when 'morpion-foot' then 'mf_parties' end
$function$
;

CREATE OR REPLACE FUNCTION public.session_jeux()
 RETURNS text[]
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO ''
AS $function$
  select array['roland-gamos', 'casting-acteurs', 'casting-films', 'undercover', 'blind-test', 'plus-ou-moins', 'gribouille', 'petit-bac', 'nom-de-code', 'loup-garou', 'memes', 'bombe-des-mots', 'fausse-note','point-barre']
$function$
;

CREATE OR REPLACE FUNCTION public.session_lancer_etape(p_id uuid, p_partie uuid, p_code text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare s public.sessions; i int; v_jeu text; ok boolean; courant jsonb;
begin
  select * into s from public.sessions where id = p_id for update;
  if s.id is null then raise exception 'Session introuvable.'; end if;
  if s.hote <> auth.uid() then raise exception 'Seul l''hôte lance les jeux.'; end if;
  if s.statut = 'finie' then raise exception 'La session est terminée.'; end if;
  i := s.etape + 1;
  if i >= jsonb_array_length(s.programme) then raise exception 'Plus de jeu dans le programme : ajoutes-en un.'; end if;
  v_jeu := s.programme->i->>'jeu';
  ok := case
    when v_jeu in ('roland-gamos', 'casting-acteurs', 'casting-films') then exists (select 1 from public.rg_parties r where r.id = p_partie and r.hote = auth.uid()
      and r.jeu = case v_jeu when 'roland-gamos' then 'rap' when 'casting-acteurs' then 'cinema' else 'films' end)
    when v_jeu = 'undercover' then exists (select 1 from public.uc_parties where id = p_partie and hote = auth.uid())
    when v_jeu = 'blind-test' then exists (select 1 from public.bt_parties where id = p_partie and hote = auth.uid())
    when v_jeu = 'plus-ou-moins' then exists (select 1 from public.pm_parties where id = p_partie and hote = auth.uid())
    when v_jeu = 'gribouille' then exists (select 1 from public.gb_parties where id = p_partie and hote = auth.uid())
    when v_jeu = 'petit-bac' then exists (select 1 from public.pb_parties where id = p_partie and hote = auth.uid())
    when v_jeu = 'nom-de-code' then exists (select 1 from public.nc_parties where id = p_partie and hote = auth.uid())
    when v_jeu = 'loup-garou' then exists (select 1 from public.lg_parties where id = p_partie and hote = auth.uid())
    when v_jeu = 'memes' then exists (select 1 from public.me_parties where id = p_partie and hote = auth.uid())
    when v_jeu = 'bombe-des-mots' then exists (select 1 from public.bb_parties where id = p_partie and hote = auth.uid())
    when v_jeu = 'point-barre' then exists(select 1 from public.tj_parties where id=p_partie and hote=auth.uid())
    when v_jeu = 'fausse-note' then exists(select 1 from public.fn_parties where id=p_partie and hote=auth.uid())
    else false end;
  if not ok then raise exception 'Partie introuvable pour ce jeu.'; end if;
  courant := case when s.etape >= 0 then s.programme->s.etape end;
  if courant is not null and courant->>'statut' = 'en_cours' then
    s.programme := jsonb_set(s.programme, array[s.etape::text, 'statut'], '"passee"');
  end if;
  s.programme := jsonb_set(s.programme, array[i::text], (s.programme->i) || jsonb_build_object('statut', 'en_cours', 'partie_id', p_partie, 'code', p_code));
  update public.sessions set programme = s.programme, etape = i, statut = 'en_cours', version = version + 1, maj_le = now()
  where id = p_id returning * into s;
  return to_jsonb(s);
end $function$
;

CREATE OR REPLACE FUNCTION public.session_noter()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare s public.sessions; i int; res jsonb; pts jsonb; r jsonb; meilleur int;
begin
  if not (new.statut = 'finie' and old.statut is distinct from 'finie') then return new; end if;
  for s in select * from public.sessions where programme @> jsonb_build_array(jsonb_build_object('partie_id', new.id)) for update loop
    select (o - 1)::int into i from jsonb_array_elements(s.programme) with ordinality as x(e, o) where e->>'partie_id' = new.id::text limit 1;
    if s.programme->i->>'statut' = 'finie' then continue; end if;

    if tg_table_name='tj_parties' then
      select max((j->>'score')::int) into meilleur from jsonb_array_elements(new.plateau) j;
      select coalesce(jsonb_agg(x order by (x->>'rang')::int,x->>'pseudo'),'[]'::jsonb) into res from (
       select jsonb_build_object('id',j->>'id','pseudo',j->>'pseudo','score',(j->>'score')::int,'rang',rang,
        'points',case when meilleur<=0 then 1 when rang=1 then 10 when rang=2 then 7 when rang=3 then 5 else 1 end) x
       from (select j,1+(select count(*) from jsonb_array_elements(new.plateau) k where (k->>'score')::int>(j->>'score')::int) as rang
        from jsonb_array_elements(new.plateau) j where not (j->>'bot')::boolean) v) w;
    elsif tg_table_name in ('bt_parties', 'pm_parties', 'gb_parties', 'pb_parties', 'nc_parties', 'lg_parties', 'me_parties', 'bb_parties', 'fn_parties') then
      select max(coalesce((j->>'score')::int, 0)) into meilleur from jsonb_array_elements(new.joueurs) j;
      select coalesce(jsonb_agg(x order by (x->>'rang')::int, x->>'pseudo'), '[]'::jsonb) into res from (
        select jsonb_build_object('id', j->>'id', 'pseudo', j->>'pseudo', 'score', coalesce((j->>'score')::int, 0),
          'rang', rang,
          'points', case when meilleur <= 0 then 1 when rang = 1 then 10 when rang = 2 then 7 when rang = 3 then 5 when rang = 4 then 3 else 1 end) x
        from (select j, 1 + (select count(*) from jsonb_array_elements(new.joueurs) k
                             where coalesce((k->>'score')::int, 0) > coalesce((j->>'score')::int, 0)) as rang
              from jsonb_array_elements(new.joueurs) j) t) u;
    elsif tg_table_name = 'rg_parties' then
      select coalesce(jsonb_agg(x order by (x->>'rang')::int, x->>'pseudo'), '[]'::jsonb) into res from (
        select jsonb_build_object('id', j->>'id', 'pseudo', j->>'pseudo',
          'rang', case when (j->>'id') = new.gagnant::text then 1 else 2 end,
          'points', case when (j->>'id') = new.gagnant::text then 10 else 2 end) x
        from jsonb_array_elements(new.joueurs) j) u;
    else
      select coalesce(jsonb_agg(x order by (x->>'rang')::int, x->>'pseudo'), '[]'::jsonb) into res from (
        select jsonb_build_object('id', j->>'id', 'pseudo', j->>'pseudo', 'role', j->>'role',
          'rang', case when g then 1 else 2 end, 'points', case when g then 10 else 2 end) x
        from (select j, case new.vainqueur when 'civils' then j->>'role' = 'civil' when 'imposteurs' then j->>'role' <> 'civil'
                                           when 'mrwhite' then j->>'role' = 'mrwhite' else false end as g
              from jsonb_array_elements(new.joueurs) j) t) u;
    end if;

    pts := s.points;
    for r in select * from jsonb_array_elements(res) loop
      if s.joueurs @> jsonb_build_array(jsonb_build_object('id', r->>'id')) then
        pts := jsonb_set(pts, array[r->>'id'], to_jsonb(coalesce((pts->>(r->>'id'))::int, 0) + (r->>'points')::int));
      end if;
    end loop;
    update public.sessions set
      programme = jsonb_set(programme, array[i::text], (programme->i) || jsonb_build_object('statut', 'finie', 'resultats', res)),
      points = pts, version = version + 1, maj_le = now()
    where id = s.id;
  end loop;
  return new;
end $function$
;

create or replace function public.noter_resultat_triple_jeu() returns trigger
language plpgsql security definer set search_path='' as $f$
begin
 if new.statut='finie' and old.statut is distinct from 'finie' and
  (select count(*) from jsonb_array_elements(new.plateau) x where not (x->>'bot')::boolean)>=2 then
  insert into public.resultats(jeu,partie_id,joueur_id,gagne)
  select 'point-barre',new.id,(x->>'id')::uuid,coalesce((x->>'gagne')::boolean,false)
  from jsonb_array_elements(new.plateau) x where not (x->>'bot')::boolean;
 end if;
 return new;
end $f$;
revoke all on function public.noter_resultat_triple_jeu() from public,anon,authenticated;
create trigger tj_resultats after update on public.tj_parties for each row execute function public.noter_resultat_triple_jeu();
create trigger tj_session after update on public.tj_parties for each row execute function public.session_noter();
