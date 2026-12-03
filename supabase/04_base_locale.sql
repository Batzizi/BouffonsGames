-- Notre propre base : chaque acteur / artiste trouvé une fois sur Wikidata ou Deezer est gardé ici,
-- pour que la recherche et la validation soient instantanées la fois suivante.
create table public.chaine_elements (
  jeu text not null,
  id text not null,             -- id Wikidata (Q…) ou Deezer
  nom text not null,
  nom_norm text not null,       -- nom sans accents ni majuscules, pour chercher
  image text not null default '',
  detail text not null default '',
  utilise int not null default 0,   -- nombre de fois joué (les plus joués remontent en premier)
  maj_le timestamptz not null default now(),
  primary key (jeu, id)
);
create index chaine_elements_recherche on public.chaine_elements (jeu, nom_norm text_pattern_ops);
alter table public.chaine_elements enable row level security;

-- Toutes les œuvres communes (films, séries, morceaux) d'un lien validé.
alter table public.chaine_liens add column oeuvres jsonb;
update public.chaine_liens set oeuvres = jsonb_build_array(exemple) where exemple is not null;

create or replace function public.chercher_elements(p_jeu text, p_q text, p_limite int default 6)
returns setof public.chaine_elements language sql stable set search_path = ''
as $$
  select * from public.chaine_elements
  where jeu = p_jeu
    and (nom_norm like p_q || '%' or nom_norm like '% ' || p_q || '%')
  order by (nom_norm like p_q || '%') desc, utilise desc, length(nom)
  limit p_limite
$$;
revoke execute on function public.chercher_elements(text, text, int) from public, anon, authenticated;

create or replace function public.compter_utilisation(p_jeu text, p_id text)
returns void language sql set search_path = ''
as $$ update public.chaine_elements set utilise = utilise + 1 where jeu = p_jeu and id = p_id $$;
revoke execute on function public.compter_utilisation(text, text) from public, anon, authenticated;
