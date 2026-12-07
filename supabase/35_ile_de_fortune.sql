begin;
create schema ile_fortune;
revoke all on schema ile_fortune from public, anon, authenticated;

create table ile_fortune.catalogue (donnees jsonb not null);
insert into ile_fortune.catalogue values ($data${"cases":[{"id":0,"nom":"Départ","type":"depart"},{"id":1,"nom":"Aubervilliers","type":"ville","prix":60,"groupe":"Marron","loyers":[2,10,30,90,160,250],"cout":50,"hypotheque":30},{"id":2,"nom":"Caisse de communauté","type":"communaute"},{"id":3,"nom":"Bobigny","type":"ville","prix":60,"groupe":"Marron","loyers":[4,20,60,180,320,450],"cout":50,"hypotheque":30},{"id":4,"nom":"Impôt","type":"taxe","prix":200},{"id":5,"nom":"Gare Montparnasse","type":"gare","prix":200,"hypotheque":100},{"id":6,"nom":"La Courneuve","type":"ville","prix":100,"groupe":"Bleu clair","loyers":[6,30,90,270,400,550],"cout":50,"hypotheque":50},{"id":7,"nom":"Chance","type":"chance"},{"id":8,"nom":"Drancy","type":"ville","prix":100,"groupe":"Bleu clair","loyers":[6,30,90,270,400,550],"cout":50,"hypotheque":50},{"id":9,"nom":"Bondy","type":"ville","prix":120,"groupe":"Bleu clair","loyers":[8,40,100,300,450,600],"cout":50,"hypotheque":60},{"id":10,"nom":"Prison / simple visite","type":"visite"},{"id":11,"nom":"Sarcelles","type":"ville","prix":140,"groupe":"Rose","loyers":[10,50,150,450,625,750],"cout":100,"hypotheque":70},{"id":12,"nom":"SUWBAY","type":"compagnie","prix":150,"hypotheque":75},{"id":13,"nom":"Argenteuil","type":"ville","prix":140,"groupe":"Rose","loyers":[10,50,150,450,625,750],"cout":100,"hypotheque":70},{"id":14,"nom":"Saint-Denis","type":"ville","prix":160,"groupe":"Rose","loyers":[12,60,180,500,700,900],"cout":100,"hypotheque":80},{"id":15,"nom":"Gare de Lyon","type":"gare","prix":200,"hypotheque":100},{"id":16,"nom":"Créteil","type":"ville","prix":180,"groupe":"Orange","loyers":[14,70,200,550,750,950],"cout":100,"hypotheque":90},{"id":17,"nom":"Caisse de communauté","type":"communaute"},{"id":18,"nom":"Noisy-le-Grand","type":"ville","prix":180,"groupe":"Orange","loyers":[14,70,200,550,750,950],"cout":100,"hypotheque":90},{"id":19,"nom":"Montreuil","type":"ville","prix":200,"groupe":"Orange","loyers":[16,80,220,600,800,1000],"cout":100,"hypotheque":100},{"id":20,"nom":"La Planque","type":"planque"},{"id":21,"nom":"Cergy","type":"ville","prix":220,"groupe":"Rouge","loyers":[18,90,250,700,875,1050],"cout":150,"hypotheque":110},{"id":22,"nom":"Chance","type":"chance"},{"id":23,"nom":"Massy","type":"ville","prix":220,"groupe":"Rouge","loyers":[18,90,250,700,875,1050],"cout":150,"hypotheque":110},{"id":24,"nom":"Vincennes","type":"ville","prix":240,"groupe":"Rouge","loyers":[20,100,300,750,925,1100],"cout":150,"hypotheque":120},{"id":25,"nom":"Gare du Nord","type":"gare","prix":200,"hypotheque":100},{"id":26,"nom":"Meudon-la-Forêt","type":"ville","prix":260,"groupe":"Jaune","loyers":[22,110,330,800,975,1150],"cout":150,"hypotheque":130},{"id":27,"nom":"Châtillon","type":"ville","prix":260,"groupe":"Jaune","loyers":[22,110,330,800,975,1150],"cout":150,"hypotheque":130},{"id":28,"nom":"HEMA","type":"compagnie","prix":150,"hypotheque":75},{"id":29,"nom":"Clamart","type":"ville","prix":280,"groupe":"Jaune","loyers":[24,120,360,850,1025,1200],"cout":150,"hypotheque":140},{"id":30,"nom":"Allez en prison","type":"prison"},{"id":31,"nom":"Saint-Germain-en-Laye","type":"ville","prix":300,"groupe":"Vert","loyers":[26,130,390,900,1100,1275],"cout":200,"hypotheque":150},{"id":32,"nom":"Versailles","type":"ville","prix":300,"groupe":"Vert","loyers":[26,130,390,900,1100,1275],"cout":200,"hypotheque":150},{"id":33,"nom":"Caisse de communauté","type":"communaute"},{"id":34,"nom":"Boulogne-Billancourt","type":"ville","prix":320,"groupe":"Vert","loyers":[28,150,450,1000,1200,1400],"cout":200,"hypotheque":160},{"id":35,"nom":"Gare Saint-Lazare","type":"gare","prix":200,"hypotheque":100},{"id":36,"nom":"Chance","type":"chance"},{"id":37,"nom":"Neuilly-sur-Seine","type":"ville","prix":350,"groupe":"Bleu foncé","loyers":[35,175,500,1100,1300,1500],"cout":200,"hypotheque":175},{"id":38,"nom":"Taxe de luxe","type":"taxe","prix":100},{"id":39,"nom":"Paris","type":"ville","prix":400,"groupe":"Bleu foncé","loyers":[50,200,600,1400,1700,2000],"cout":200,"hypotheque":200}],"cartes":{"CH01":{"id":"CH01","texte":"Ton train arrive enfin à destination.","action":"avance","valeur":0},"CH02":{"id":"CH02","texte":"Tu as trouvé un appartement à Paris.","action":"avance","valeur":39},"CH03":{"id":"CH03","texte":"Tu es invité à une soirée à Vincennes.","action":"avance","valeur":24},"CH04":{"id":"CH04","texte":"Tu dois prendre le prochain train.","action":"prochain","valeur":"gare"},"CH05":{"id":"CH05","texte":"Tu dois régler un problème de distribution.","action":"prochain","valeur":"compagnie"},"CH06":{"id":"CH06","texte":"Tes investissements te rapportent de l'argent.","action":"gain","valeur":50},"CH07":{"id":"CH07","texte":"Ton train est supprimé.","action":"recul","valeur":3},"CH08":{"id":"CH08","texte":"Tu as fraudé dans le métro.","action":"prison","valeur":null},"CH09":{"id":"CH09","texte":"Ton avocat a fait du bon travail.","action":"liberte","valeur":null},"CH10":{"id":"CH10","texte":"Tes logements ont besoin de rénovation.","action":"travaux","valeur":[25,100]},"CH11":{"id":"CH11","texte":"Tu t'es fait flasher sur le périphérique.","action":"amende","valeur":15},"CH12":{"id":"CH12","texte":"Tu as gagné un tournoi sur Bouffons Games.","action":"gain","valeur":100},"CH13":{"id":"CH13","texte":"Tes investissements immobiliers cartonnent.","action":"gain","valeur":150},"CH14":{"id":"CH14","texte":"Tu dois payer tes frais d'inscription à la fac.","action":"frais","valeur":150},"CH15":{"id":"CH15","texte":"Tu vas rendre visite à un pote à Aubervilliers.","action":"avance","valeur":1},"CH16":{"id":"CH16","texte":"Tu pars en vacances dans le Sud.","action":"avance","valeur":15},"CC01":{"id":"CC01","texte":"C'est reparti pour un tour de l'Île-de-France.","action":"avance","valeur":0},"CC02":{"id":"CC02","texte":"La CAF t'a versé trop d'argent. Pour une fois, tu le gardes !","action":"gain","valeur":200},"CC03":{"id":"CC03","texte":"Tu as pris le RER B sans ticket.","action":"amende","valeur":50},"CC04":{"id":"CC04","texte":"Tu as vendu tes anciennes affaires sur Vinted.","action":"gain","valeur":50},"CC05":{"id":"CC05","texte":"Ton avocat te fait sortir gratuitement.","action":"liberte","valeur":null},"CC06":{"id":"CC06","texte":"Tu t'es fait arrêter après une course-poursuite sur le périphérique.","action":"prison","valeur":null},"CC07":{"id":"CC07","texte":"Ton Livret A te rapporte quelques intérêts.","action":"gain","valeur":10},"CC08":{"id":"CC08","texte":"C'est ton anniversaire, tes potes participent.","action":"anniversaire","valeur":10},"CC09":{"id":"CC09","texte":"Ton employeur te verse une petite prime.","action":"gain","valeur":50},"CC10":{"id":"CC10","texte":"Les impôts te remboursent un trop-perçu.","action":"gain","valeur":20},"CC11":{"id":"CC11","texte":"Tu hérites de l'argent de ta grand-mère.","action":"gain","valeur":100},"CC12":{"id":"CC12","texte":"Tu as trouvé un billet par terre à Châtelet.","action":"gain","valeur":10},"CC13":{"id":"CC13","texte":"Ton Navigo est remboursé.","action":"gain","valeur":100},"CC14":{"id":"CC14","texte":"Tu as cassé ton téléphone dans le métro.","action":"frais","valeur":100},"CC15":{"id":"CC15","texte":"Tu as oublié de résilier ton abonnement à la salle.","action":"frais","valeur":50},"CC16":{"id":"CC16","texte":"Tes locataires réclament des travaux.","action":"travaux","valeur":[40,115]}}}$data$);

create table ile_fortune.salons (
  code text primary key,
  hote uuid not null,
  joueurs jsonb not null,
  etat jsonb not null default '{"phase":"salon","duree":60}',
  revision bigint not null default 0,
  touche timestamptz not null default clock_timestamp()
);
alter table ile_fortune.salons enable row level security;
alter table ile_fortune.catalogue enable row level security;

create table public.fortune_signaux (
  code text primary key references ile_fortune.salons on delete cascade,
  revision bigint not null
);
alter table public.fortune_signaux enable row level security;
revoke all on public.fortune_signaux from public, anon, authenticated;
grant select on public.fortune_signaux to authenticated;
create function ile_fortune.membre(salon text) returns boolean language sql stable
security definer set search_path = '' as $$
  select exists(select from ile_fortune.salons where code=salon and joueurs ? auth.uid()::text)
$$;
revoke all on function ile_fortune.membre(text) from public;
grant execute on function ile_fortune.membre(text) to authenticated;
create policy fortune_membre on public.fortune_signaux for select to authenticated using (ile_fortune.membre(code));
alter publication supabase_realtime add table public.fortune_signaux;

create function public.fortune_catalogue() returns jsonb language sql stable
security definer set search_path = '' as $$
  select donnees from ile_fortune.catalogue
$$;
revoke all on function public.fortune_catalogue() from public;
grant execute on function public.fortune_catalogue() to anon, authenticated;

create function ile_fortune.n(j jsonb, cle text) returns integer language sql immutable set search_path='' as $$
  select coalesce((j->>cle)::integer,0)
$$;
create function ile_fortune.b(j jsonb, cle text) returns boolean language sql immutable set search_path='' as $$
  select coalesce((j->>cle)::boolean,false)
$$;
create function ile_fortune.entier(j jsonb, chemin text[], n integer) returns jsonb language sql immutable set search_path='' as $$
  select jsonb_set(j,chemin,to_jsonb(n))
$$;
create function ile_fortune.des() returns integer[] language sql volatile set search_path='' as $$
  select array[1+floor(random()*6)::integer,1+floor(random()*6)::integer]
$$;

-- Le moteur renvoie un état complet. L'appelant détient le verrou du salon.
create function ile_fortune.moteur(e jsonb, a text, acteur text, p jsonb, t timestamptz)
returns jsonb language plpgsql set search_path='' as $$
declare
  catalogue jsonb := public.fortune_catalogue();
  c jsonb;
  bien jsonb;
  autre_bien jsonb;
  carte jsonb;
  ench jsonb;
  offre jsonb;
  dette jsonb;
  suite jsonb;
  items jsonb;
  phase text := e->>'phase';
  actif text := e->>'actif';
  cible text;
  crediteur text;
  cle text;
  paquet text;
  id_carte text;
  destination integer;
  ancienne integer;
  montant integer;
  solde integer;
  niveaux integer;
  maisons integer;
  hotels integer;
  i integer;
  k integer;
  d integer[];
  debut boolean;
  vers text;
  de text;
  rang jsonb;
  automatique boolean := a='tic';
  pas integer := 0;
  file_encheres jsonb;
  action_suivante text := a;
  decision text;
begin
  if phase='fin' then return e; end if;
  if phase not in ('ordre','salon') and t >= (e->>'fin')::timestamptz then
    action_suivante := 'clore';
  elsif a='tic' then
    if phase='enchere' then
      if not exists (
        select from jsonb_array_elements_text(e->'enchere'->'joueurs') j(id)
        where coalesce((p->j.id->>'vu')::timestamptz,'-infinity') < t-interval '45 seconds'
      ) then return e; end if;
      action_suivante := 'enchere';
    elsif t < coalesce((e->>'limite')::timestamptz,'infinity') then
      return e;
    else
      action_suivante := case phase
        when 'ordre' then 'ordre'
        when 'avant' then 'lancer'
        when 'achat' then 'refuser'
        when 'gestion' then 'terminer'
        when 'offre' then 'refuser-offre'
        when 'dette' then 'faillite'
        else null end;
      acteur := case when phase='offre' then e->'offre'->>'vers' when phase='dette' then e->'dette'->>'joueur' else actif end;
    end if;
  end if;

  if not automatique and a not in ('ordre','encherir','passer-enchere','accepter-offre','refuser-offre',
    'contre-offre','abandonner') and acteur is distinct from
    (case when phase='dette' then e->'dette'->>'joueur' else actif end) then
    raise exception 'Ce n’est pas ton tour.';
  end if;
  if not automatique and a <> 'clore' and (not (e->'joueurs' ? acteur) or
    ile_fortune.b(e->'joueurs'->acteur,'elimine')) then
    raise exception 'Action réservée aux joueurs actifs.';
  end if;

  while action_suivante is not null loop
    pas := pas+1;
    if pas>100 then raise exception 'Trop de résolutions consécutives.'; end if;
    decision := action_suivante;
    action_suivante := null;
    phase := e->>'phase';
    actif := e->>'actif';

    case decision
    when 'ordre' then
      if phase <> 'ordre' then raise exception 'Le tirage est terminé.'; end if;
      for cle in select jsonb_array_elements_text(e->'tirage') loop
        if not (e->'jets' ? cle) and (automatique or cle=acteur) then
          d := ile_fortune.des();
          e := jsonb_set(e,array['jets',cle],to_jsonb(d));
          if not automatique then
            e := e||jsonb_build_object('des',to_jsonb(d),'lanceur',cle);
          end if;
        end if;
      end loop;
      if exists (select from jsonb_array_elements_text(e->'tirage') x(id) where not e->'jets' ? x.id) then return e; end if;
      e := jsonb_set(e,'{scoresOrdre}', e->'scoresOrdre' ||
        (select jsonb_object_agg(id, (jet->>0)::int+(jet->>1)::int)
         from jsonb_each(e->'jets') t(id,jet) where e->'tirage' ? id));
      -- Les ex æquo restent dans leur groupe de rang et ne peuvent pas dépasser un groupe déjà départagé.
      e := jsonb_set(e,'{rangs}', e->'rangs' ||
        (select jsonb_object_agg(id,coalesce(e->'rangs'->>id,'') || lpad(score,2,'0'))
         from jsonb_each_text(e->'scoresOrdre') s(id,score) where e->'tirage' ? id));
      select coalesce(jsonb_agg(id),'[]') into rang from jsonb_each_text(e->'rangs') r(id,score)
        where exists (select from jsonb_each_text(e->'rangs') q(autre,score2) where q.score2=r.score and q.autre<>r.id);
      if jsonb_array_length(rang)>0 then
        e := e||jsonb_build_object('tirage',rang,'jets','{}'::jsonb,'limite',t+interval '30 seconds');
      else
        select jsonb_agg(id order by score desc) into rang from jsonb_each_text(e->'rangs') r(id,score);
        e := e||jsonb_build_object('ordre',rang,'actif',rang->>0,'phase','avant','limite',t+interval '30 seconds',
          'fin',t+make_interval(mins=>ile_fortune.n(e,'duree')));
      end if;
    when 'lancer' then
      if phase <> 'avant' then raise exception 'Le lancer est indisponible.'; end if;
      if not automatique then e := jsonb_set(e,array['joueurs',actif,'manuel'],'true'); end if;
      d := ile_fortune.des();
      e := e||jsonb_build_object('des',d,'lanceur',actif,'animation',t,'departDe',ile_fortune.n(e->'joueurs'->actif,'position'),
        'total',d[1]+d[2],'sautDirect',false,'bonus',false,'premier',false,'carte',null);
      if ile_fortune.b(e->'joueurs'->actif,'prison') then
        if d[1]=d[2] then
          e := jsonb_set(e,array['joueurs',actif,'prison'],'false');
          e := ile_fortune.entier(e,array['joueurs',actif,'essais'],0);
        else
          i := ile_fortune.n(e->'joueurs'->actif,'essais')+1;
          e := ile_fortune.entier(e,array['joueurs',actif,'essais'],i);
          if i<3 then
            action_suivante := 'gestion';
            continue;
          end if;
          e := e||jsonb_build_object('dette',jsonb_build_object('joueur',actif,'montant',50,'crediteur','planque','suite','sortie-forcee'));
          action_suivante := 'payer';
          continue;
        end if;
      elsif d[1]=d[2] then
        i := ile_fortune.n(e,'doubles')+1;
        if i>=3 then
          e := e||jsonb_build_object('sautDirect',true);
          action_suivante := 'prison'; continue;
        end if;
        e := e||jsonb_build_object('bonus',true,'doubles',i);
      end if;
      ancienne := ile_fortune.n(e->'joueurs'->actif,'position');
      destination := (ancienne+ile_fortune.n(e,'total'))%40;
      if destination<ancienne then e := ile_fortune.entier(e,array['joueurs',actif,'solde'],
        ile_fortune.n(e->'joueurs'->actif,'solde')+200); end if;
      e := ile_fortune.entier(e,array['joueurs',actif,'position'],destination);
      action_suivante := 'case';
    when 'sortie-forcee' then
      e := jsonb_set(e,array['joueurs',actif,'prison'],'false');
      e := ile_fortune.entier(e,array['joueurs',actif,'essais'],0);
      e := ile_fortune.entier(e,array['joueurs',actif,'position'],10+ile_fortune.n(e,'total'));
      action_suivante := 'case';
    when 'liberer','carte-liberte' then
      if phase <> 'avant' or not ile_fortune.b(e->'joueurs'->actif,'prison') then raise exception 'Aucune sortie à régler.'; end if;
      e := jsonb_set(e,array['joueurs',actif,'manuel'],'true');
      if decision='liberer' then
        e := e||jsonb_build_object('dette',jsonb_build_object('joueur',actif,'montant',50,'crediteur','planque','suite','sortie-avant'));
        action_suivante := 'payer';
      else
        id_carte := e->'joueurs'->actif->'liberte'->>0;
        if id_carte is null then raise exception 'Tu n’as pas de carte de sortie.'; end if;
        paquet := left(id_carte,2);
        e := jsonb_set(e,array['paquets',paquet],e->'paquets'->paquet||to_jsonb(id_carte));
        e := jsonb_set(e,array['joueurs',actif,'liberte'],(e->'joueurs'->actif->'liberte')-0);
        action_suivante := 'sortie-avant';
      end if;
    when 'sortie-avant' then
      e := jsonb_set(e,array['joueurs',actif,'prison'],'false');
      e := ile_fortune.entier(e,array['joueurs',actif,'essais'],0);
      e := e||jsonb_build_object('phase','avant','limite',t+interval '30 seconds');
    when 'prison' then
      e := jsonb_set(e,array['joueurs',actif,'prison'],'true');
      e := ile_fortune.entier(e,array['joueurs',actif,'position'],10);
      e := ile_fortune.entier(e,array['joueurs',actif,'essais'],0);
      e := e||jsonb_build_object('bonus',false,'signal','prison');
      action_suivante := 'terminer-interne';
    when 'case' then
      i := ile_fortune.n(e->'joueurs'->actif,'position');
      c := catalogue->'cases'->i;
      bien := e->'biens'->i::text;
      cible := bien->>'proprio';
      if c->>'type' in ('ville','gare','compagnie') then
        if cible is null then
          e := e||jsonb_build_object('phase','achat','case',i,'limite',t+interval '30 seconds');
        elsif cible=actif or ile_fortune.b(bien,'hypotheque') then action_suivante := 'gestion';
        else
          k := ile_fortune.n(bien,'niveau');
          if c->>'type'='ville' then
            montant := (c->'loyers'->>k)::int;
            if k=0 and not exists(select from jsonb_array_elements(catalogue->'cases') q(x)
              where x->>'groupe'=c->>'groupe' and (e->'biens'->(x->>'id')->>'proprio') is distinct from cible) then
              montant := montant*2;
            end if;
          else
            select count(*) into k from jsonb_array_elements(catalogue->'cases') q(x)
              where x->>'type'=c->>'type' and e->'biens'->(x->>'id')->>'proprio'=cible;
            montant := case when c->>'type'='gare' then (array[25,50,100,200])[k]
              else ile_fortune.n(e,'total') * case when k=2 then 10 else 4 end end;
          end if;
          e := e||jsonb_build_object('dette',jsonb_build_object('joueur',actif,'montant',montant,'crediteur',cible,'suite','gestion'));
          action_suivante := 'payer';
        end if;
      elsif c->>'type'='prison' then action_suivante := 'prison';
      elsif c->>'type'='taxe' then
        e := e||jsonb_build_object('dette',jsonb_build_object('joueur',actif,'montant',ile_fortune.n(c,'prix'),'crediteur','planque','suite','gestion'));
        action_suivante := 'payer';
      elsif c->>'type'='planque' then
        e := ile_fortune.entier(e,array['joueurs',actif,'solde'],ile_fortune.n(e->'joueurs'->actif,'solde')+ile_fortune.n(e,'planque'));
        e := e||jsonb_build_object('planque',0,'signal','jackpot');
        action_suivante := 'gestion';
      elsif c->>'type' in ('chance','communaute') then
        paquet := case when c->>'type'='chance' then 'CH' else 'CC' end;
        id_carte := e->'paquets'->paquet->>0;
        if id_carte is null then action_suivante := 'gestion'; continue; end if;
        carte := catalogue->'cartes'->id_carte;
        items := (e->'paquets'->paquet)-0;
        if carte->>'action'<>'liberte' then items := items||to_jsonb(id_carte); end if;
        e := jsonb_set(e,array['paquets',paquet],items);
        e := e||jsonb_build_object('carte',id_carte,'signal','carte');
        action_suivante := 'carte';
      else action_suivante := 'gestion';
      end if;
    when 'carte' then
      carte := catalogue->'cartes'->(e->>'carte');
      decision := carte->>'action';
      ancienne := ile_fortune.n(e->'joueurs'->actif,'position');
      action_suivante := 'gestion';
      if decision='gain' then
        e := ile_fortune.entier(e,array['joueurs',actif,'solde'],ile_fortune.n(e->'joueurs'->actif,'solde')+ile_fortune.n(carte,'valeur'));
      elsif decision='prison' then action_suivante := 'prison';
      elsif decision='liberte' then
        e := jsonb_set(e,array['joueurs',actif,'liberte'],e->'joueurs'->actif->'liberte'||to_jsonb(e->>'carte'));
      elsif decision in ('avance','prochain','recul') then
        if decision='avance' then destination := ile_fortune.n(carte,'valeur');
        elsif decision='recul' then destination := (ancienne+40-ile_fortune.n(carte,'valeur'))%40;
        else
          select (x->>'id')::int into destination from jsonb_array_elements(catalogue->'cases') q(x)
            where x->>'type'=carte->>'valeur' order by ((x->>'id')::int+40-ancienne)%40 limit 1;
        end if;
        if decision<>'recul' and destination<ancienne then
          e := ile_fortune.entier(e,array['joueurs',actif,'solde'],ile_fortune.n(e->'joueurs'->actif,'solde')+200);
        end if;
        e := ile_fortune.entier(e,array['joueurs',actif,'position'],destination);
        action_suivante := 'case';
      elsif decision='anniversaire' then
        select coalesce(jsonb_agg(id),'[]') into rang from jsonb_each(e->'joueurs') j(id,val)
          where id<>actif and not ile_fortune.b(val,'elimine');
        e := e||jsonb_build_object('anniversaire',rang);
        action_suivante := 'anniversaire';
      else
        if decision='travaux' then
          select coalesce(sum(case when ile_fortune.n(val,'niveau')=5 then (carte->'valeur'->>1)::int
              else ile_fortune.n(val,'niveau')*(carte->'valeur'->>0)::int end),0)
            into montant from jsonb_each(e->'biens') v(id,val) where val->>'proprio'=actif;
        else montant := ile_fortune.n(carte,'valeur');
        end if;
        e := e||jsonb_build_object('dette',jsonb_build_object('joueur',actif,'montant',montant,
          'crediteur',case when decision='amende' then 'planque' else 'banque' end,'suite','gestion'));
        action_suivante := 'payer';
      end if;
    when 'anniversaire' then
      cible := e->'anniversaire'->>0;
      if cible is null then action_suivante := 'gestion';
      else
        e := jsonb_set(e,'{anniversaire}',(e->'anniversaire')-0);
        e := e||jsonb_build_object('dette',jsonb_build_object('joueur',cible,'montant',10,'crediteur',actif,'suite','anniversaire'));
        action_suivante := 'payer';
      end if;
    when 'payer' then
      dette := e->'dette';
      cible := dette->>'joueur';
      crediteur := dette->>'crediteur';
      montant := ile_fortune.n(dette,'montant');
      solde := ile_fortune.n(e->'joueurs'->cible,'solde');
      if solde<montant then
        if phase <> 'dette' then e := e||jsonb_build_object('phase','dette','limite',t+interval '90 seconds'); end if;
      else
        e := ile_fortune.entier(e,array['joueurs',cible,'solde'],solde-montant);
        if crediteur='planque' then e := ile_fortune.entier(e,array['planque'],ile_fortune.n(e,'planque')+montant);
        elsif crediteur<>'banque' then e := ile_fortune.entier(e,array['joueurs',crediteur,'solde'],
          ile_fortune.n(e->'joueurs'->crediteur,'solde')+montant); end if;
        action_suivante := dette->>'suite';
        e := jsonb_set(e,'{phase}','"resolution"');
        e := e||jsonb_build_object('dette',null,'signal',case when crediteur not in ('planque','banque') then 'loyer' else 'paiement' end);
      end if;
    when 'acheter','refuser' then
      if phase<>'achat' then raise exception 'Aucun titre à acheter.'; end if;
      if not automatique then e := jsonb_set(e,array['joueurs',actif,'manuel'],'true'); end if;
      i := ile_fortune.n(e,'case');
      c := catalogue->'cases'->i;
      if decision='acheter' and ile_fortune.n(e->'joueurs'->actif,'solde')>=ile_fortune.n(c,'prix') then
        e := ile_fortune.entier(e,array['joueurs',actif,'solde'],ile_fortune.n(e->'joueurs'->actif,'solde')-ile_fortune.n(c,'prix'));
        e := jsonb_set(e,array['biens',i::text],jsonb_build_object('proprio',actif,'niveau',0,'hypotheque',false));
        e := e||jsonb_build_object('signal','achat');
        action_suivante := 'gestion';
      else
        e := e||jsonb_build_object('fileEncheres',jsonb_build_array(i),'apresEnchere','gestion');
        action_suivante := 'ouvrir-enchere';
      end if;
    when 'ouvrir-enchere' then
      i := (e->'fileEncheres'->>0)::int;
      if i is null then action_suivante := e->>'apresEnchere'; continue; end if;
      select coalesce(jsonb_agg(id),'[]') into rang from jsonb_each(e->'joueurs') j(id,val)
        where not ile_fortune.b(val,'elimine') and ile_fortune.n(val,'solde')>=10;
      e := e||jsonb_build_object('phase','enchere','limite',null,'fileEncheres',(e->'fileEncheres')-0,
        'enchere',jsonb_build_object('case',i,'joueurs',rang,'mise',0,'meneur',null));
      action_suivante := 'enchere';
    when 'encherir','passer-enchere','enchere' then
      if phase<>'enchere' then raise exception 'Aucune enchère en cours.'; end if;
      ench := e->'enchere';
      cible := ench->>'meneur';
      if decision<>'enchere' then
        if not (ench->'joueurs' ? acteur) or cible=acteur then raise exception 'Cette action est indisponible.'; end if;
        if decision='passer-enchere' then ench := jsonb_set(ench,'{joueurs}',(ench->'joueurs')-acteur);
        else
          i := ile_fortune.n(p,'increment');
          if i not in (10,50,100) or (cible is null and i<>10) then raise exception 'Mise invalide.'; end if;
          montant := ile_fortune.n(ench,'mise')+i;
          if montant>ile_fortune.n(e->'joueurs'->acteur,'solde') then raise exception 'Fonds insuffisants.'; end if;
          ench := ench||jsonb_build_object('meneur',acteur,'mise',montant);
          cible := acteur;
        end if;
        if acteur=actif then e := jsonb_set(e,array['joueurs',acteur,'manuel'],'true'); end if;
      elsif automatique and a='tic' then
        for cle in select jsonb_array_elements_text(ench->'joueurs') loop
          if coalesce((p->cle->>'vu')::timestamptz,'-infinity') < t-interval '45 seconds' then
            ench := jsonb_set(ench,'{joueurs}',(ench->'joueurs')-cle);
            if cle=cible then ench := ench||jsonb_build_object('meneur',null,'mise',0); cible := null; end if;
          end if;
        end loop;
      end if;
      e := jsonb_set(e,'{enchere}',ench);
      k := jsonb_array_length(ench->'joueurs');
      if k=0 or (k=1 and cible is not null) then
        if cible is not null then
          e := ile_fortune.entier(e,array['joueurs',cible,'solde'],
            ile_fortune.n(e->'joueurs'->cible,'solde')-ile_fortune.n(ench,'mise'));
          e := jsonb_set(e,array['biens',ench->>'case'],jsonb_build_object('proprio',cible,'niveau',0,'hypotheque',false));
          e := e||jsonb_build_object('signal','achat');
        end if;
        e := e||jsonb_build_object('enchere',null);
        action_suivante := 'ouvrir-enchere';
      end if;
    when 'construire','vendre','hypothequer','lever' then
      if phase not in ('avant','gestion','dette') or (phase='dette' and decision in ('construire','lever')) then
        raise exception 'Cette action est indisponible.';
      end if;
      cible := case when phase='dette' then e->'dette'->>'joueur' else actif end;
      i := ile_fortune.n(p,'case');
      if i not between 1 and 39 then raise exception 'Titre invalide.'; end if;
      c := catalogue->'cases'->i;
      bien := e->'biens'->i::text;
      if bien->>'proprio' is distinct from cible then raise exception 'Ce titre ne t’appartient pas.'; end if;
      k := ile_fortune.n(bien,'niveau');
      maisons := ile_fortune.n(e,'maisons');
      hotels := ile_fortune.n(e,'hotels');
      if decision in ('construire','vendre') then
        if c->>'type'<>'ville' or (decision='construire' and k>=5) or (decision='vendre' and k=0) then
          raise exception 'Construction indisponible.';
        end if;
        niveaux := k+case when decision='construire' then 1 else -1 end;
        for autre_bien in select x from jsonb_array_elements(catalogue->'cases') q(x)
          where x->>'groupe'=c->>'groupe' and (x->>'id')::int<>i loop
          suite := e->'biens'->(autre_bien->>'id');
          if (decision='construire' and (suite->>'proprio' is distinct from cible or ile_fortune.b(suite,'hypotheque')))
            or abs(niveaux-ile_fortune.n(suite,'niveau'))>1 then
            raise exception 'Le groupe doit rester équilibré et disponible.';
          end if;
        end loop;
        if decision='construire' then
          if ile_fortune.b(bien,'hypotheque') then raise exception 'Ce titre est hypothéqué.'; end if;
          montant := -ile_fortune.n(c,'cout');
          if niveaux=5 then hotels:=hotels-1; maisons:=maisons+4;
          else maisons:=maisons-1; end if;
        else
          montant := ile_fortune.n(c,'cout')/2;
          if k=5 then hotels:=hotels+1; maisons:=maisons-4;
          else maisons:=maisons+1; end if;
        end if;
        if maisons<0 or hotels<0 then raise exception 'Stock de bâtiments insuffisant.'; end if;
        e := ile_fortune.entier(e,array['biens',i::text,'niveau'],niveaux);
        e := e||jsonb_build_object('maisons',maisons,'hotels',hotels,'signal',decision,'chantier',i);
      elsif decision='hypothequer' then
        if ile_fortune.b(bien,'hypotheque') or k>0 or exists(
          select from jsonb_array_elements(catalogue->'cases') q(x) where x->>'groupe'=c->>'groupe'
            and ile_fortune.n(e->'biens'->(x->>'id'),'niveau')>0) then
          raise exception 'Vends d’abord les constructions du groupe.';
        end if;
        e := jsonb_set(e,array['biens',i::text,'hypotheque'],'true');
        montant := ile_fortune.n(c,'hypotheque');
      else
        if not ile_fortune.b(bien,'hypotheque') then raise exception 'Ce titre est déjà libre.'; end if;
        e := jsonb_set(e,array['biens',i::text,'hypotheque'],'false');
        montant := -ceil(ile_fortune.n(c,'hypotheque')*1.1)::integer;
      end if;
      solde := ile_fortune.n(e->'joueurs'->cible,'solde')+montant;
      if solde<0 then raise exception 'Fonds insuffisants.'; end if;
      e := ile_fortune.entier(e,array['joueurs',cible,'solde'],solde);
      e := jsonb_set(e,array['joueurs',cible,'manuel'],'true');
      if phase='dette' then action_suivante := 'payer'; end if;
    when 'offrir','contre-offre' then
      if decision='offrir' then
        if phase<>'avant' or not ile_fortune.b(e,'premier') then raise exception 'Échange uniquement avant le premier lancer.'; end if;
        vers := p->>'vers';
        debut := true;
      else
        offre := e->'offre';
        if phase<>'offre' or (offre->>'vers') is distinct from acteur then raise exception 'Aucune offre à modifier.'; end if;
        vers := offre->>'de';
        debut := false;
      end if;
      if vers is null or vers=acteur or not (e->'joueurs' ? vers) or ile_fortune.b(e->'joueurs'->vers,'elimine') then
        raise exception 'Destinataire invalide.';
      end if;
      e := e||jsonb_build_object('phase','offre','limite',t+interval '20 seconds',
        'resteAvant',case when debut then greatest(1,ceil(extract(epoch from ((e->>'limite')::timestamptz-t)))::int)
        else ile_fortune.n(e,'resteAvant') end,
        'offre',jsonb_build_object('de',acteur,'vers',vers,'donne',p->'donne','recoit',p->'recoit'));
      action_suivante := 'verifier-offre';
    when 'accepter-offre','refuser-offre','verifier-offre' then
      offre := e->'offre';
      if phase<>'offre' or (decision<>'verifier-offre' and (offre->>'vers') is distinct from acteur) then
        raise exception 'Offre indisponible.';
      end if;
      if decision<>'refuser-offre' then
        for de,vers,items in select * from (values
          (offre->>'de',offre->>'vers',offre->'donne'),(offre->>'vers',offre->>'de',offre->'recoit')) q(d,v,b) loop
          montant := ile_fortune.n(items,'argent');
          if montant<0 or montant>ile_fortune.n(e->'joueurs'->de,'solde') then raise exception 'Montant indisponible.'; end if;
          if jsonb_typeof(items->'biens') is distinct from 'array' or jsonb_typeof(items->'cartes') is distinct from 'array' then
            raise exception 'Offre invalide.';
          end if;
          if jsonb_array_length(items->'biens')<>(select count(distinct nom) from jsonb_array_elements_text(items->'biens') a(nom))
            or jsonb_array_length(items->'cartes')<>(select count(distinct nom) from jsonb_array_elements_text(items->'cartes') a(nom)) then
            raise exception 'Titre ou carte en double.';
          end if;
          for cle in select jsonb_array_elements_text(items->'biens') loop
            if cle is null or cle !~ '^([1-9]|[1-3][0-9])$' then raise exception 'Titre invalide.'; end if;
            c := catalogue->'cases'->cle::int;
            if e->'biens'->cle->>'proprio' is distinct from de or exists (
              select from jsonb_array_elements(catalogue->'cases') n(x) where x->>'groupe'=c->>'groupe'
                and ile_fortune.n(e->'biens'->(x->>'id'),'niveau')>0) then raise exception 'Titre indisponible.'; end if;
          end loop;
          if not ((e->'joueurs'->de->'liberte') @> (items->'cartes')) then raise exception 'Carte de sortie indisponible.'; end if;
        end loop;
      end if;
      if decision='accepter-offre' then
        for de,vers,items in select * from (values
          (offre->>'de',offre->>'vers',offre->'donne'),(offre->>'vers',offre->>'de',offre->'recoit')) q(d,v,b) loop
          montant := ile_fortune.n(items,'argent');
          e := ile_fortune.entier(e,array['joueurs',de,'solde'],ile_fortune.n(e->'joueurs'->de,'solde')-montant);
          e := ile_fortune.entier(e,array['joueurs',vers,'solde'],ile_fortune.n(e->'joueurs'->vers,'solde')+montant);
          for cle in select jsonb_array_elements_text(items->'biens') loop
            e := jsonb_set(e,array['biens',cle,'proprio'],to_jsonb(vers));
          end loop;
          for cle in select jsonb_array_elements_text(items->'cartes') loop
            e := jsonb_set(e,array['joueurs',de,'liberte'],(e->'joueurs'->de->'liberte')-cle);
            e := jsonb_set(e,array['joueurs',vers,'liberte'],e->'joueurs'->vers->'liberte'||to_jsonb(cle));
          end loop;
        end loop;
      end if;
      if decision<>'verifier-offre' then
        e := e||jsonb_build_object('offre',null,'phase','avant','limite',t+make_interval(secs=>ile_fortune.n(e,'resteAvant')));
      end if;
      if not automatique then e := jsonb_set(e,array['joueurs',actif,'manuel'],'true'); end if;
    when 'gestion' then
      if jsonb_array_length(coalesce(e->'ventesReservees','[]'::jsonb))>0 then
        e := e||jsonb_build_object('fileEncheres',e->'ventesReservees','ventesReservees','[]'::jsonb,'apresEnchere','gestion');
        action_suivante := 'ouvrir-enchere';
        continue;
      end if;
      if ile_fortune.b(e,'bonus') then
        e := e||jsonb_build_object('phase','avant','limite',t+interval '30 seconds');
      else
        e := e||jsonb_build_object('phase','gestion','limite',t+interval '60 seconds');
      end if;
    when 'terminer','terminer-interne' then
      if decision='terminer' and phase<>'gestion' then raise exception 'Termine d’abord l’action en cours.'; end if;
      if decision='terminer' and not automatique then e := jsonb_set(e,array['joueurs',actif,'manuel'],'true'); end if;
      i := case when ile_fortune.b(e->'joueurs'->actif,'manuel') then 0
        else ile_fortune.n(e->'joueurs'->actif,'afk')+1 end;
      e := ile_fortune.entier(e,array['joueurs',actif,'afk'],i);
      if i>=2 then
        e := e||jsonb_build_object('exclu',actif);
        action_suivante := 'exclure';
      else action_suivante := 'suivant';
      end if;
    when 'suivant' then
      if jsonb_array_length(coalesce(e->'ventesReservees','[]'::jsonb))>0 then
        e := e||jsonb_build_object('fileEncheres',e->'ventesReservees','ventesReservees','[]'::jsonb,'apresEnchere','suivant');
        action_suivante := 'ouvrir-enchere';
        continue;
      end if;
      select ord into i from jsonb_array_elements_text(e->'ordre') with ordinality x(id,ord) where id=actif;
      select id into cible from jsonb_array_elements_text(e->'ordre') with ordinality x(id,ord)
        where not ile_fortune.b(e->'joueurs'->id,'elimine') order by (ord<=coalesce(i,0)), ord limit 1;
      e := e||jsonb_build_object('actif',cible,'phase','avant','limite',t+interval '30 seconds',
        'premier',true,'bonus',false,'doubles',0,'offre',null,'carte',null);
      if cible is not null then e := jsonb_set(e,array['joueurs',cible,'manuel'],'false'); end if;
    when 'faillite','abandonner','exclure' then
      dette := e->'dette';
      if decision='faillite' and phase<>'dette' then raise exception 'Aucune dette.'; end if;
      cible := case decision when 'abandonner' then acteur when 'exclure' then e->>'exclu' else dette->>'joueur' end;
      if cible is null then raise exception 'Joueur introuvable.'; end if;
      crediteur := case when decision='faillite' then dette->>'crediteur' else 'banque' end;
      -- Un abandon hors tour attend la prochaine transition
      -- pour les enchères, afin de préserver l’action en cours.
      file_encheres := '[]';
      solde := ile_fortune.n(e->'joueurs'->cible,'solde');
      for cle,bien in select * from jsonb_each(e->'biens') where value->>'proprio'=cible loop
        c := catalogue->'cases'->cle::int;
        i := ile_fortune.n(bien,'niveau');
        if i=5 then e := ile_fortune.entier(e,array['hotels'],ile_fortune.n(e,'hotels')+1);
        else e := ile_fortune.entier(e,array['maisons'],ile_fortune.n(e,'maisons')+i); end if;
        solde := solde+(i*ile_fortune.n(c,'cout'))/2;
        if crediteur in ('banque','planque') then
          e := jsonb_set(e,'{biens}',(e->'biens')-cle);
          if decision<>'exclure' then file_encheres := file_encheres||to_jsonb(cle::int); end if;
        else
          e := jsonb_set(e,array['biens',cle],bien||jsonb_build_object('proprio',crediteur,'niveau',0));
        end if;
      end loop;
      if crediteur='planque' then
        e := ile_fortune.entier(e,array['planque'],ile_fortune.n(e,'planque')+least(solde,ile_fortune.n(dette,'montant')));
      elsif crediteur<>'banque' then
        e := ile_fortune.entier(e,array['joueurs',crediteur,'solde'],ile_fortune.n(e->'joueurs'->crediteur,'solde')+solde);
      end if;
      for cle in select jsonb_array_elements_text(e->'joueurs'->cible->'liberte') loop
        paquet := left(cle,2);
        e := jsonb_set(e,array['paquets',paquet],e->'paquets'->paquet||to_jsonb(cle));
      end loop;
      e := jsonb_set(e,array['joueurs',cible],(e->'joueurs'->cible)||jsonb_build_object('elimine',true,'solde',0,'liberte','[]'::jsonb));
      if phase='enchere' then
        ench := e->'enchere';
        ench := jsonb_set(ench,'{joueurs}',(ench->'joueurs')-cible);
        if ench->>'meneur'=cible then ench := ench||jsonb_build_object('meneur',null,'mise',0); end if;
        e := jsonb_set(e,'{enchere}',ench);
      end if;
      if cible=actif then vers := 'suivant';
      elsif decision='faillite' then vers := dette->>'suite';
      else vers := null; end if;
      if dette->>'joueur'=cible then
        e := e||jsonb_build_object('dette',null);
        vers := coalesce(vers,dette->>'suite');
      end if;
      if phase='offre' and cible in (e->'offre'->>'de',e->'offre'->>'vers') then
        e := e||jsonb_build_object('offre',null,'phase','avant','limite',t+make_interval(secs=>greatest(1,ile_fortune.n(e,'resteAvant'))));
      end if;
      if decision='abandonner' and cible<>actif and vers is null and jsonb_array_length(file_encheres)>0 then
        e := e||jsonb_build_object('ventesReservees',coalesce(e->'ventesReservees','[]'::jsonb)||file_encheres);
        file_encheres := '[]'::jsonb;
      end if;
      if phase='enchere' and cible=actif then
        e := e||jsonb_build_object('fileEncheres',e->'fileEncheres'||file_encheres,'apresEnchere','suivant');
        action_suivante := 'enchere';
      elsif phase='enchere' then action_suivante := 'enchere';
      elsif jsonb_array_length(file_encheres)>0 then
        e := e||jsonb_build_object('fileEncheres',file_encheres,'apresEnchere',vers);
        action_suivante := 'ouvrir-enchere';
      else action_suivante := vers;
      end if;
      if phase='ordre' then
        e := jsonb_set(e,'{tirage}',(e->'tirage')-cible);
        e := jsonb_set(e,'{rangs}',(e->'rangs')-cible);
        e := jsonb_set(e,'{jets}',(e->'jets')-cible);
        e := jsonb_set(e,'{scoresOrdre}',(e->'scoresOrdre')-cible);
      end if;
    when 'clore' then
      with bilan as (
        select j.id, ile_fortune.b(j.val,'elimine') elimine, ile_fortune.n(j.val,'solde') solde,
          count(v.cle)::int titres,
          coalesce(sum(case when ile_fortune.n(v.bien,'niveau')=5 then 0 else ile_fortune.n(v.bien,'niveau') end),0) maisons,
          count(*) filter(where ile_fortune.n(v.bien,'niveau')=5) hotels,
          ile_fortune.n(j.val,'solde') + coalesce(sum(
            ile_fortune.n(v.c,'prix') + ile_fortune.n(v.c,'cout')*ile_fortune.n(v.bien,'niveau')
            - case when ile_fortune.b(v.bien,'hypotheque') then ceil(ile_fortune.n(v.c,'hypotheque')*1.1)::int else 0 end),0)
            - case when j.id=e->'dette'->>'joueur' then ile_fortune.n(e->'dette','montant') else 0 end patrimoine
        from jsonb_each(e->'joueurs') j(id,val)
        left join lateral (select q.cle,q.bien,catalogue->'cases'->q.cle::int c from jsonb_each(e->'biens') q(cle,bien)
          where q.bien->>'proprio'=j.id) v on true group by j.id,j.val
      ), trie as (
        select *,dense_rank() over(order by bilan.elimine, bilan.patrimoine desc, bilan.solde desc, bilan.titres desc) place from bilan
      )
      select jsonb_agg(to_jsonb(trie) order by place,id) into rang from trie;
      e := e||jsonb_build_object('phase','fin','limite',null,'offre',null,'enchere',null,'classement',rang,'signal','fin');
    else raise exception 'Action inconnue.';
    end case;
    if e->>'phase' not in ('salon','fin') and (select count(*) from jsonb_each(e->'joueurs') j(id,val)
      where not ile_fortune.b(val,'elimine'))<=1 then action_suivante := 'clore'; end if;
  end loop;
  return e;
end
$$;

create function ile_fortune.enregistrer(salon text, etat jsonb, joueurs jsonb, hote uuid)
returns bigint language plpgsql set search_path='' as $$
declare r bigint;
begin
  update ile_fortune.salons set etat=enregistrer.etat,joueurs=enregistrer.joueurs,hote=enregistrer.hote,
    revision=revision+1,touche=clock_timestamp() where code=salon returning revision into r;
  insert into public.fortune_signaux values (salon,r) on conflict (code) do update set revision=excluded.revision;
  return r;
end
$$;

create function public.fortune_partie(action text, salon text default null,
  options jsonb default '{}', version bigint default null)
returns jsonb language plpgsql security definer set search_path='' as $$
declare
  moi text := auth.uid()::text;
  nom text;
  s ile_fortune.salons%rowtype;
  e jsonb;
  j jsonb;
  b jsonb;
  pions text[] := array['voiture','metro','kebab','trottinette','navigo','basket'];
  t timestamptz;
  d integer;
  code_vise text := upper(btrim(salon));
  id text;
  choix text;
  erreur text;
  phase text;
begin
  if action is null or action not in ('creer','rejoindre','etat','reglages','pion','pret','demarrer','quitter','abandonner',
    'ordre','lancer','liberer','carte-liberte','acheter','refuser','encherir','passer-enchere','construire',
    'vendre','hypothequer','lever','offrir','contre-offre','accepter-offre','refuser-offre','terminer','faillite','revanche') then
    raise exception 'Action non autorisée.';
  end if;
  select pseudo into nom from public.joueurs where joueurs.id=auth.uid();
  if nom is null then raise exception 'Connecte-toi pour jouer.'; end if;
  if action='creer' then
    perform pg_advisory_xact_lock(hashtextextended('fortune:'||moi,0));
    if (select count(*) from ile_fortune.salons where hote=auth.uid() and touche>clock_timestamp()-interval '1 day')>=20 then
      raise exception 'Tu as déjà créé trop de salons.';
    end if;
    loop
      select string_agg(chr(65+floor(random()*26)::int),'' order by n) into code_vise from generate_series(1,4) n;
      insert into ile_fortune.salons(code,hote,joueurs) values (code_vise,auth.uid(),
        jsonb_build_object(moi,jsonb_build_object('pseudo',nom,'vu',clock_timestamp(),'pion','voiture','pret',false)))
        on conflict do nothing returning * into s;
      exit when found;
    end loop;
    insert into public.fortune_signaux values (s.code,s.revision);
  else
    select * into s from ile_fortune.salons where code=code_vise for update;
    if not found then raise exception 'Salon introuvable.'; end if;
  end if;
  t := clock_timestamp();
  e := s.etat;
  j := s.joueurs;
  phase := e->>'phase';
  if not (j ? moi) then
    if action<>'rejoindre' then raise exception 'Rejoins d’abord le salon.'; end if;
    if phase<>'salon' then raise exception 'La partie a déjà commencé.'; end if;
    if (select count(*) from jsonb_object_keys(j))>=6 then raise exception 'Salon complet.'; end if;
    select pion into choix from unnest(pions) pion where not exists(
      select from jsonb_each(j) z(id,val) where val->>'pion'=pion) limit 1;
    j := j||jsonb_build_object(moi,jsonb_build_object('pseudo',nom,'pion',choix,'pret',false,'vu',t));
  end if;

  if (j->moi->>'vu')::timestamptz < t-interval '8 seconds' then
    j := jsonb_set(j,array[moi,'vu'],to_jsonb(t));
  end if;
  b := ile_fortune.moteur(e,'tic',null,j,t);
  if action in ('creer','rejoindre','etat') then
    e := b;
  elsif b is distinct from e or version is distinct from s.revision then
    e := b;
    erreur := 'La partie a avancé. Réessaie.';
  elsif action in ('quitter','revanche','pret','pion','reglages','demarrer') then
    if action='quitter' then
      if phase not in ('salon','fin') then raise exception 'Confirme l’abandon pour quitter une partie en cours.'; end if;
      j := j-moi;
      if j='{}' then
        delete from ile_fortune.salons where code=s.code;
        return '{}'::jsonb;
      end if;
      if s.hote=auth.uid() then select key::uuid into s.hote from jsonb_each(j) order by value->>'vu' desc limit 1; end if;
    elsif action='revanche' then
      if phase<>'fin' or s.hote<>auth.uid() then raise exception 'Seul l’hôte peut rouvrir le salon après la partie.'; end if;
      e := jsonb_build_object('phase','salon','duree',e->'duree');
      select jsonb_object_agg(cle,val||jsonb_build_object('pret',false)) into j from jsonb_each(j) u(cle,val);
    else
      if phase<>'salon' then raise exception 'La partie a déjà commencé.'; end if;
      if action='pret' then j := jsonb_set(j,array[moi,'pret'],to_jsonb(not ile_fortune.b(j->moi,'pret')));
      elsif action='pion' then
        choix := options->>'pion';
        if choix is null or not choix=any(pions) or exists(select from jsonb_each(j) q(cle,val) where cle<>moi and val->>'pion'=choix) then
          raise exception 'Pion indisponible.';
        end if;
        j := jsonb_set(j,array[moi,'pion'],to_jsonb(choix));
      else
        if s.hote<>auth.uid() then raise exception 'Seul l’hôte peut modifier les réglages ou lancer.'; end if;
        if action='reglages' then
          d := ile_fortune.n(options,'duree');
          if d not in (30,60,90) then raise exception 'Durée invalide.'; end if;
          e := ile_fortune.entier(e,array['duree'],d);
        else
          select count(*) into d from jsonb_object_keys(j);
          if d<2 or exists(select from jsonb_each(j) q(cle,val) where not ile_fortune.b(val,'pret')
              or (val->>'vu')::timestamptz<t-interval '45 seconds') then
            raise exception 'Il faut au moins deux joueurs connectés et prêts.';
          end if;
          e := e||jsonb_build_object('phase','ordre','id',gen_random_uuid(),'limite',t+interval '30 seconds',
            'joueurs',(select jsonb_object_agg(cle,jsonb_build_object('position',0,'solde',1500,
              'prison',false,'elimine',false,'liberte','[]'::jsonb,'afk',0,'manuel',false)) from jsonb_each(j) q(cle,val)),
            'tirage',(select jsonb_agg(cle) from jsonb_object_keys(j) cle),'jets','{}'::jsonb,'rangs','{}'::jsonb,
            'scoresOrdre','{}'::jsonb,'biens','{}'::jsonb,'planque',0,'maisons',32,'hotels',12,'premier',true,
            'paquets',(select jsonb_object_agg(prefixe,cartes) from (
              select left(cle,2) prefixe,jsonb_agg(cle order by random()) cartes
                from jsonb_object_keys(public.fortune_catalogue()->'cartes') cle group by left(cle,2)
            ) suites));
        end if;
      end if;
    end if;
  else
    if phase in ('fin','salon') then raise exception 'Action indisponible.'; end if;
    if phase='ordre' and action not in ('ordre','abandonner') then raise exception 'Il faut d’abord tirer l’ordre.'; end if;
    e := ile_fortune.moteur(e,action,moi,options,t);
    if action='abandonner' and s.hote=auth.uid() then
      select key::uuid into s.hote from jsonb_each(j) where key<>moi
        and not ile_fortune.b(e->'joueurs'->key,'elimine') order by value->>'vu' desc limit 1;
      s.hote := coalesce(s.hote,auth.uid());
    end if;
  end if;
  if e is distinct from s.etat or (j-moi) is distinct from (s.joueurs-moi)
    or ((j->moi)-'vu') is distinct from ((s.joueurs->moi)-'vu') then
    s.revision := ile_fortune.enregistrer(s.code,e,j,s.hote);
  elsif j is distinct from s.joueurs then
    update ile_fortune.salons set joueurs=j,touche=t where code=s.code;
  end if;
  if action='quitter' and erreur is null then return '{}'::jsonb; end if;

  b := e-'paquets'-'rangs'-'scoresOrdre'-'anniversaire'-'fileEncheres'-'apresEnchere'-'ventesReservees';
  if not (moi in (e->'offre'->>'de',e->'offre'->>'vers')) or e->>'offre' is null then b := b-'offre'; end if;
  return b||jsonb_build_object('code',s.code,'hote',s.hote,'moi',moi,'membres',j,'revision',s.revision,'serveur',t,'erreur',erreur);
end
$$;
revoke all on function public.fortune_partie(text,text,jsonb,bigint) from public, anon, authenticated;
grant execute on function public.fortune_partie(text,text,jsonb,bigint) to authenticated;

create function ile_fortune.echeances() returns void language plpgsql set search_path='' as $$
declare s ile_fortune.salons%rowtype; e jsonb; t timestamptz;
begin
  for s in select * from ile_fortune.salons where etat->>'phase' not in ('salon','fin') and
    (coalesce((etat->>'fin')::timestamptz,'infinity')<=clock_timestamp()
     or coalesce((etat->>'limite')::timestamptz,'infinity')<=clock_timestamp()
     or etat->>'phase'='enchere')
    order by touche limit 100 for update skip locked loop
    begin
      t := clock_timestamp();
      e := ile_fortune.moteur(s.etat,'tic',null,s.joueurs,t);
      if e is distinct from s.etat then perform ile_fortune.enregistrer(s.code,e,s.joueurs,s.hote); end if;
    exception when others then
      raise warning 'Échéance Île-de-Fortune non traitée pour le salon % : %',s.code,sqlstate;
    end;
  end loop;
end
$$;

do $$
declare regle text;
begin
  select pg_get_expr(conbin,conrelid) into strict regle from pg_constraint
    where conrelid='public.invitations'::regclass and conname='invitations_jeu_check';
  alter table public.invitations drop constraint invitations_jeu_check;
  execute format('alter table public.invitations add constraint invitations_jeu_check check ((%s) or jeu = %L)',regle,'ile-de-fortune');
end
$$;
commit;
