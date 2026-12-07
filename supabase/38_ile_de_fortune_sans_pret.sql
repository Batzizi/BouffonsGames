-- Île-de-Fortune : plus besoin de se mettre « Prêt ». L'hôte lance dès qu'il y a au moins deux joueurs connectés
-- dans le salon (vus dans les 45 dernières secondes), comme dans les autres jeux de Bouffons Games.
do $migration$
declare def text; avant text; apres text;
begin
  def := pg_get_functiondef('public.fortune_partie(text,text,jsonb,bigint)'::regprocedure);
  avant := $a$if d<2 or exists(select from jsonb_each(j) q(cle,val) where not ile_fortune.b(val,'pret')
              or (val->>'vu')::timestamptz<t-interval '45 seconds') then
            raise exception 'Il faut au moins deux joueurs connectés et prêts.';$a$;
  apres := $a$if d<2 or exists(select from jsonb_each(j) q(cle,val) where (val->>'vu')::timestamptz<t-interval '45 seconds') then
            raise exception 'Il faut au moins deux joueurs connectés.';$a$;
  if position(avant in def) = 0 then raise exception 'Passage attendu introuvable dans fortune_partie.'; end if;
  execute replace(def, avant, apres);
end
$migration$;
