-- Page profil : photo de profil + statistiques.
-- La photo est un fichier public avatars/<id joueur>.webp (256 x 256, compressé par le navigateur).
-- joueurs.avatar garde son adresse avec ?v=<horodatage> pour que tout le monde voie la nouvelle tout de suite.

alter table public.joueurs add column if not exists avatar text;

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('avatars', 'avatars', true, 200000, array['image/webp', 'image/jpeg', 'image/png'])
on conflict (id) do update set public = true, file_size_limit = 200000,
  allowed_mime_types = array['image/webp', 'image/jpeg', 'image/png'];

-- Chacun ne peut écrire que SON fichier.
drop policy if exists "avatars : je dépose ma photo" on storage.objects;
create policy "avatars : je dépose ma photo" on storage.objects for insert to authenticated
  with check (bucket_id = 'avatars' and name = (select auth.uid())::text || '.webp');
drop policy if exists "avatars : je remplace ma photo" on storage.objects;
create policy "avatars : je remplace ma photo" on storage.objects for update to authenticated
  using (bucket_id = 'avatars' and name = (select auth.uid())::text || '.webp')
  with check (bucket_id = 'avatars' and name = (select auth.uid())::text || '.webp');
drop policy if exists "avatars : je retire ma photo" on storage.objects;
create policy "avatars : je retire ma photo" on storage.objects for delete to authenticated
  using (bucket_id = 'avatars' and name = (select auth.uid())::text || '.webp');
-- (upsert a besoin de pouvoir relire son propre fichier)
drop policy if exists "avatars : je vois ma photo" on storage.objects;
create policy "avatars : je vois ma photo" on storage.objects for select to authenticated
  using (bucket_id = 'avatars' and name = (select auth.uid())::text || '.webp');

-- Enregistre (ou retire avec null) l'adresse de sa photo. Seule son propre fichier est accepté.
create or replace function public.changer_avatar(p text)
returns text language plpgsql security definer set search_path to '' as $$
declare moi uuid := auth.uid(); attendu text;
begin
  if moi is null then raise exception 'non_connecte'; end if;
  attendu := '/storage/v1/object/public/avatars/' || moi::text || '.webp?v=';
  if p is not null and position(attendu in p) = 0 then raise exception 'adresse'; end if;
  update public.joueurs set avatar = p where id = moi;
  return p;
end $$;
revoke all on function public.changer_avatar(text) from public, anon;
grant execute on function public.changer_avatar(text) to authenticated;

-- Tout ce que la page profil affiche, en un appel.
create or replace function public.mon_profil()
returns jsonb language sql stable security definer set search_path to '' as $$
  with moi as (select auth.uid() id),
  par_jeu as (
    select r.jeu, count(*) filter (where r.gagne) v, count(*) n, max(r.fini_le) dernier
    from public.resultats r where r.joueur_id = (select id from moi) group by r.jeu),
  rangs as (
    select t.jeu, t.rg from (
      select r.jeu, r.joueur_id, rank() over (partition by r.jeu order by count(*) filter (where r.gagne) desc) rg
      from public.resultats r group by r.jeu, r.joueur_id) t
    where t.joueur_id = (select id from moi))
  select jsonb_build_object(
    'parties', coalesce((select sum(n) from par_jeu), 0),
    'victoires', coalesce((select sum(v) from par_jeu), 0),
    'amis', (select count(*) from public.amities a where a.statut = 'acceptee'
             and (a.demandeur = (select id from moi) or a.destinataire = (select id from moi))),
    'jeux', coalesce((select jsonb_agg(jsonb_build_object('jeu', p.jeu, 'victoires', p.v, 'parties', p.n,
                       'rang', case when p.v > 0 then rg.rg end, 'dernier', p.dernier) order by p.n desc)
                      from par_jeu p left join rangs rg on rg.jeu = p.jeu), '[]'::jsonb),
    'recentes', coalesce((select jsonb_agg(x order by x->>'le' desc) from (
                   select jsonb_build_object('jeu', r.jeu, 'gagne', r.gagne, 'le', r.fini_le) x
                   from public.resultats r where r.joueur_id = (select id from moi)
                   order by r.fini_le desc limit 8) s), '[]'::jsonb))
$$;
revoke all on function public.mon_profil() from public, anon;
grant execute on function public.mon_profil() to authenticated;

-- Le panneau Groupe affiche aussi les photos.
do $$
declare f text := pg_get_functiondef('public.groupe_etat'::regproc);
begin
  f := replace(f, $a$'pseudo', j.pseudo, 'vu_le', j.vu_le)$a$, $a$'pseudo', j.pseudo, 'vu_le', j.vu_le, 'avatar', j.avatar)$a$);
  f := replace(f, $a$jsonb_build_object('id', j.id, 'pseudo', j.pseudo))$a$, $a$jsonb_build_object('id', j.id, 'pseudo', j.pseudo, 'avatar', j.avatar))$a$);
  f := replace(f, $a$'de', i.de, 'pseudo', j.pseudo,$a$, $a$'de', i.de, 'pseudo', j.pseudo, 'avatar', j.avatar,$a$);
  execute f;
end $$;
