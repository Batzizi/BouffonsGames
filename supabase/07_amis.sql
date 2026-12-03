-- Amis, invitations et présence en ligne.
alter table public.joueurs add column vu_le timestamptz;
create or replace function public.je_suis_la()
returns void language sql security definer set search_path = ''
as $$ update public.joueurs set vu_le = now() where id = (select auth.uid()) $$;
revoke execute on function public.je_suis_la() from public, anon;
grant execute on function public.je_suis_la() to authenticated;

create table public.amities (
  demandeur uuid not null references public.joueurs(id) on delete cascade,
  destinataire uuid not null references public.joueurs(id) on delete cascade,
  statut text not null default 'attente' check (statut in ('attente', 'acceptee')),
  cree_le timestamptz not null default now(),
  primary key (demandeur, destinataire),
  check (demandeur <> destinataire)
);
create unique index amities_paire_unique on public.amities (least(demandeur, destinataire), greatest(demandeur, destinataire));
alter table public.amities enable row level security;
create policy "Je vois mes amitiés" on public.amities for select to authenticated using ((select auth.uid()) in (demandeur, destinataire));
create policy "J'envoie une demande" on public.amities for insert to authenticated with check (demandeur = (select auth.uid()) and statut = 'attente');
create policy "J'accepte une demande reçue" on public.amities for update to authenticated
  using (destinataire = (select auth.uid())) with check (destinataire = (select auth.uid()) and statut = 'acceptee');
create policy "Je retire / refuse / annule" on public.amities for delete to authenticated using ((select auth.uid()) in (demandeur, destinataire));
revoke update on public.amities from anon, authenticated;
grant update (statut) on public.amities to authenticated;

create or replace function public.sont_amis(a uuid, b uuid)
returns boolean language sql stable security definer set search_path = ''
as $$ select exists (select 1 from public.amities where statut = 'acceptee'
  and ((demandeur = a and destinataire = b) or (demandeur = b and destinataire = a))) $$;
revoke execute on function public.sont_amis(uuid, uuid) from public, anon;
grant execute on function public.sont_amis(uuid, uuid) to authenticated;

create table public.invitations (
  id uuid primary key default gen_random_uuid(),
  de uuid not null references public.joueurs(id) on delete cascade,
  a uuid not null references public.joueurs(id) on delete cascade,
  jeu text not null check (jeu in ('roland-gamos', 'casting', 'undercover')),
  code text not null check (code ~ '^[A-Z]{4}$'),
  vue boolean not null default false,
  cree_le timestamptz not null default now()
);
create index invitations_a on public.invitations (a, cree_le desc);
alter table public.invitations enable row level security;
create policy "Je vois mes invitations" on public.invitations for select to authenticated using ((select auth.uid()) in (de, a));
create policy "J'invite un ami" on public.invitations for insert to authenticated with check (de = (select auth.uid()) and public.sont_amis(de, a));
create policy "Je marque une invitation comme vue" on public.invitations for update to authenticated
  using (a = (select auth.uid())) with check (a = (select auth.uid()));
create policy "Je supprime une invitation" on public.invitations for delete to authenticated using ((select auth.uid()) in (de, a));
revoke update on public.invitations from anon, authenticated;
grant update (vue) on public.invitations to authenticated;

alter table public.amities replica identity full;
alter table public.invitations replica identity full;
alter publication supabase_realtime add table public.amities, public.invitations;
