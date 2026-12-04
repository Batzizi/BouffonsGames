-- Cache des photos du jeu Plus ou moins (Wikipédia / Wikimedia Commons). Lu et écrit seulement par la fonction serveur.
create table if not exists public.pm_images (
  cle text primary key,          -- ex. "wiki:Burj Khalifa"
  url text,                      -- null = rien trouvé (on réessaie après quelques jours)
  maj_le timestamptz not null default now()
);
alter table public.pm_images enable row level security;
