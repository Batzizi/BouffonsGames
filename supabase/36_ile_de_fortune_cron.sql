-- Exécuter avec un rôle d’administration Supabase après 35_ile_de_fortune.sql.
begin;
create extension if not exists pg_cron;
select cron.schedule('ile-de-fortune-echeances', '5 seconds', 'select ile_fortune.echeances()');
commit;
