-- Optimisation : index sur les clés étrangères les plus consultées (profil, classement, amis, présence, invitations)
-- et politique RLS de mo_grilles évaluée une seule fois par requête.
create index if not exists resultats_joueur_id_idx on public.resultats (joueur_id);
create index if not exists salon_presences_joueur_idx on public.salon_presences (joueur);
create index if not exists amities_destinataire_idx on public.amities (destinataire);
create index if not exists invitations_de_idx on public.invitations (de);
create index if not exists groupe_invitations_de_idx on public.groupe_invitations (de);
create index if not exists groupes_chef_idx on public.groupes (chef);

alter policy "Mon équipe lit sa grille" on public.mo_grilles using ((select auth.uid()) = any (joueurs));
