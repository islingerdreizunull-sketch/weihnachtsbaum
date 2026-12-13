-- Bestenliste für Toms Weihnachtsbaum-Desaster
-- In Supabase: SQL Editor -> New query -> alles einfügen -> Run

create table if not exists public.scores (
  id bigint generated always as identity primary key,
  name text not null check (char_length(btrim(name)) between 1 and 20),
  score integer not null check (score between 0 and 2000),
  won boolean not null default false,
  created_at timestamptz not null default now()
);

alter table public.scores enable row level security;

-- Jeder mit dem Spiel-Link darf die Liste lesen und sich eintragen,
-- aber nichts ändern oder löschen (das geht nur bei dir im Supabase-Dashboard).
grant select, insert on public.scores to anon;

drop policy if exists "Bestenliste lesen" on public.scores;
create policy "Bestenliste lesen" on public.scores
  for select to anon using (true);

drop policy if exists "Eintragen" on public.scores;
create policy "Eintragen" on public.scores
  for insert to anon
  with check (char_length(btrim(name)) between 1 and 20 and score between 0 and 2000);
