-- Gribouille : 60 s pour dessiner par défaut (au lieu de 80).
alter table gb_parties alter column reglages set default '{"manches": 3, "secondes": 60}'::jsonb;
update gb_parties set reglages = reglages || '{"secondes":60}', version = version + 1, maj_le = now()
  where statut = 'salon' and (reglages->>'secondes')::int = 80;
