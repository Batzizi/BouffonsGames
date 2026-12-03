-- Recherche tolérante aux fautes, classée par précision puis popularité.
create extension if not exists pg_trgm with schema extensions;
alter table public.chaine_elements add column popularite bigint not null default 0;   -- fans Deezer / nb de pages Wikipédia
create index chaine_elements_trigram on public.chaine_elements using gin (nom_norm extensions.gin_trgm_ops);
create policy "Tout le monde lit la base des noms" on public.chaine_elements for select to anon, authenticated using (true);
revoke insert, update, delete on public.chaine_elements from anon, authenticated;

create or replace function public.rechercher_noms(p_jeu text, p_q text, p_limite int default 6)
returns table (id text, nom text, image text, detail text, popularite bigint)
language sql stable
set search_path = public, extensions
as $$
  with candidats as (
    select e.*,
      case when e.nom_norm = p_q then 0 when e.nom_norm like p_q || '%' then 1
           when e.nom_norm like '% ' || p_q || '%' then 2 else 3 end as rang,
      greatest(word_similarity(p_q, e.nom_norm), similarity(p_q, e.nom_norm)) as proximite
    from chaine_elements e
    where e.jeu = p_jeu
      and (e.nom_norm like p_q || '%' or e.nom_norm like '% ' || p_q || '%' or p_q <% e.nom_norm or p_q % e.nom_norm)
  )
  select c.id, c.nom, c.image, c.detail, c.popularite from candidats c
  order by c.rang, case when c.rang = 3 then round(c.proximite::numeric, 1) end desc nulls first,
           c.popularite + c.utilise * 1000 desc, length(c.nom)
  limit p_limite
$$;
grant execute on function public.rechercher_noms(text, text, int) to anon, authenticated;

-- Table privée pour le jeton (expirant) de l'import ponctuel « amorcer ». La valeur n'est pas dans ce dépôt.
create table public.config_privee (cle text primary key, valeur text not null, expire_le timestamptz);
alter table public.config_privee enable row level security;

-- Mise à jour des images en lot (utilisée par l'import « amorcer »).
create or replace function public.maj_images(p_jeu text, p_images jsonb)
returns int language sql set search_path = ''
as $$
  with m as (
    update public.chaine_elements e set image = v.value #>> '{}'
    from jsonb_each(p_images) v
    where e.jeu = p_jeu and e.id = v.key and e.image = ''
    returning 1
  ) select count(*)::int from m
$$;
revoke execute on function public.maj_images(text, jsonb) from public, anon, authenticated;
