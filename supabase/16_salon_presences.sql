-- Présence dans les salons : qui a vraiment la page du salon ouverte.
-- Chaque page de salon « bat » toutes les 3 s. Un joueur absent depuis 20 s est retiré du salon (avant le lancement).
create table if not exists salon_presences (
  tbl text not null,
  code text not null,
  joueur uuid not null references joueurs(id) on delete cascade,
  page text not null,
  vu_le timestamptz not null default now(),
  parti boolean not null default false,
  primary key (tbl, code, joueur)
);
alter table salon_presences enable row level security;   -- pas de politique : accès seulement par les fonctions ci-dessous

create or replace function salon_table(p_page text) returns text language sql immutable set search_path = public as $$
  select case p_page when 'roland-gamos' then 'rg_parties' when 'casting' then 'rg_parties' when 'undercover' then 'uc_parties'
    when 'blind-test' then 'bt_parties' when 'plus-ou-moins' then 'pm_parties' when 'gribouille' then 'gb_parties' end
$$;

-- Battement de la page du salon : je suis là. Retire les absents depuis plus de 20 s (seulement en salon, et
-- seulement si je fais moi-même partie du salon), puis renvoie qui est présent.
create or replace function salon_battement(p_page text, p_code text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  moi uuid := auth.uid();
  t text := salon_table(p_page);
  v_id uuid; v_statut text; v_hote uuid; v_joueurs jsonb;
  restants jsonb; noms text;
begin
  if moi is null or t is null or p_code is null then return null; end if;
  insert into salon_presences (tbl, code, joueur, page, vu_le, parti) values (t, p_code, moi, p_page, now(), false)
    on conflict (tbl, code, joueur) do update set vu_le = now(), parti = false, page = excluded.page;

  execute format('select id, statut, hote, joueurs from %I where code = $1 order by (statut = ''salon'') desc, maj_le desc limit 1', t) into v_id, v_statut, v_hote, v_joueurs using p_code;
  if v_id is null then return null; end if;

  if v_statut = 'salon' and exists (select 1 from jsonb_array_elements(v_joueurs) j where j->>'id' = moi::text) then
    select coalesce(jsonb_agg(j order by o), '[]'::jsonb) into restants
      from jsonb_array_elements(v_joueurs) with ordinality as x(j, o)
      where not exists (select 1 from salon_presences s where s.tbl = t and s.code = p_code
                        and s.joueur::text = j->>'id' and s.vu_le < now() - interval '20 seconds');
    if jsonb_array_length(restants) < jsonb_array_length(v_joueurs) then
      select string_agg(j->>'pseudo', ', ') into noms from jsonb_array_elements(v_joueurs) j
        where not exists (select 1 from jsonb_array_elements(restants) r where r->>'id' = j->>'id');
      if not exists (select 1 from jsonb_array_elements(restants) r where r->>'id' = v_hote::text) then
        v_hote := (restants->0->>'id')::uuid;
      end if;
      execute format('update %I set joueurs = $1, hote = $2, version = version + 1, maj_le = now(), dernier_evenement = $3 where id = $4', t)
        using restants, v_hote, noms || ' a quitté le salon.', v_id;
      delete from salon_presences s where s.tbl = t and s.code = p_code and s.vu_le < now() - interval '20 seconds';
      v_joueurs := restants;
    end if;
  end if;

  -- Présent : page ouverte il y a moins de 8 s. Sans aucun battement encore (il vient d'arriver), on le compte présent.
  return (select coalesce(jsonb_agg(jsonb_build_object('id', j->>'id',
      'present', coalesce((select not s.parti and s.vu_le > now() - interval '8 seconds' from salon_presences s
                           where s.tbl = t and s.code = p_code and s.joueur::text = j->>'id'), true))), '[]'::jsonb)
    from jsonb_array_elements(v_joueurs) j);
end $$;

-- La page du salon est fermée ou cachée : absent tout de suite (retiré 20 s plus tard s'il ne revient pas).
create or replace function salon_quitte(p_page text, p_code text) returns void
language sql security definer set search_path = public as $$
  update salon_presences set parti = true, vu_le = now()
  where tbl = salon_table(p_page) and code = p_code and joueur = auth.uid();
$$;

-- Les salons que je viens de quitter (moins de 20 s) et où je suis encore : pour le bandeau « Revenir ».
create or replace function mes_salons() returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  moi uuid := auth.uid();
  r record; ok boolean; res jsonb := '[]'::jsonb;
begin
  if moi is null then return res; end if;
  for r in select * from salon_presences where joueur = moi and vu_le > now() - interval '20 seconds' order by vu_le desc loop
    execute format('select exists (select 1 from %I p where p.code = $1 and p.statut = ''salon'' and p.joueurs @> $2)', r.tbl)
      into ok using r.code, jsonb_build_array(jsonb_build_object('id', moi::text));
    if ok then
      res := res || jsonb_build_object('page', r.page, 'code', r.code,
        'reste', greatest(0, 20 - extract(epoch from now() - r.vu_le))::int);
    end if;
  end loop;
  return res;
end $$;

revoke all on function salon_battement(text, text), salon_quitte(text, text), mes_salons() from public, anon;
grant execute on function salon_battement(text, text), salon_quitte(text, text), mes_salons() to authenticated;

-- Ménage : les présences de plus d'une heure ne servent plus.
create or replace function salon_presences_nettoyer() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if random() < 0.05 then delete from salon_presences where vu_le < now() - interval '1 hour'; end if;
  return null;
end $$;
drop trigger if exists salon_presences_menage on salon_presences;
create trigger salon_presences_menage after insert on salon_presences for each statement execute function salon_presences_nettoyer();
