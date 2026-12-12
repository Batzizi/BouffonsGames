-- Motus : plus de limite de temps pour trouver le mot (tous les modes),
-- et un chat d'équipe en mode 2 contre 2 (seuls les deux coéquipiers lisent leurs messages).

-- 1) Temps illimité : la manche ne se termine plus au bout de 3 minutes.
do $$
declare d text;
begin
  d := pg_get_functiondef('public.mo_nouvelle_manche'::regproc);
  if position('p.fin_phase := p.debut + interval ''180 seconds'';' in d) = 0 then raise exception 'mo_nouvelle_manche : motif introuvable'; end if;
  execute replace(d, 'p.fin_phase := p.debut + interval ''180 seconds'';', 'p.fin_phase := p.debut + interval ''100 years'';   -- pas de limite de temps');
end $$;
update public.mo_parties set fin_phase = debut + interval '100 years' where statut = 'jeu';

-- 2) Chat d'équipe
create table if not exists public.mo_chat (
  id bigint generated always as identity primary key,
  partie_id uuid not null references public.mo_parties(id) on delete cascade,
  equipe int not null,
  joueur uuid not null,
  pseudo text not null,
  texte text not null check (char_length(texte) between 1 and 200),
  cree_le timestamptz not null default now()
);
create index if not exists mo_chat_partie on public.mo_chat (partie_id, equipe, id);
alter table public.mo_chat enable row level security;
alter table public.mo_chat replica identity full;
alter publication supabase_realtime add table public.mo_chat;

-- On ne lit que les messages de sa propre équipe, dans une partie en 2 contre 2.
create policy "Chat de mon équipe" on public.mo_chat for select to authenticated using (
  exists (select 1 from public.mo_parties p, jsonb_array_elements(p.joueurs) j
          where p.id = mo_chat.partie_id and p.reglages->>'mode' = 'duo'
            and j->>'id' = auth.uid()::text and coalesce((j->>'equipe')::int, 0) = mo_chat.equipe));

create or replace function public.motus_chat(p_code text, p_texte text)
returns void language plpgsql security definer set search_path = '' as $$
declare moi uuid := auth.uid(); p public.mo_parties; j jsonb; t text;
begin
  select * into p from public.mo_parties where code = upper(btrim(coalesce(p_code, ''))) order by maj_le desc limit 1;
  if not found then raise exception 'Partie introuvable.'; end if;
  if p.reglages->>'mode' <> 'duo' then raise exception 'Le chat d''équipe n''existe qu''en 2 contre 2.'; end if;
  select x into j from jsonb_array_elements(p.joueurs) x where x->>'id' = moi::text;
  if j is null then raise exception 'Tu ne joues pas dans cette partie.'; end if;
  t := left(btrim(regexp_replace(coalesce(p_texte, ''), '\s+', ' ', 'g')), 200);
  if t = '' then return; end if;
  -- anti-spam : 5 messages max toutes les 5 secondes
  if (select count(*) from public.mo_chat where partie_id = p.id and joueur = moi and cree_le > now() - interval '5 seconds') >= 5 then
    raise exception 'Doucement !';
  end if;
  insert into public.mo_chat (partie_id, equipe, joueur, pseudo, texte)
    values (p.id, coalesce((j->>'equipe')::int, 0), moi, j->>'pseudo', t);
end $$;
revoke execute on function public.motus_chat(text, text) from public, anon;
grant execute on function public.motus_chat(text, text) to authenticated;
