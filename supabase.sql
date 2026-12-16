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


-- =====================================================================
-- Statistik (ab Version 1.14) – einmal zusätzlich ausführen:
-- In Supabase: SQL Editor -> New query -> nur diesen Abschnitt einfügen -> Run
-- Gespeichert wird pro Ereignis nur Art und Zeitpunkt, keine IP, keine Kennung.
-- =====================================================================

create table if not exists public.visits (
  id bigint generated always as identity primary key,
  kind text not null check (kind in ('aufruf','start','gewonnen','verloren')),
  created_at timestamptz not null default now()
);

alter table public.visits enable row level security;

-- Das Spiel darf Ereignisse nur eintragen, nicht lesen.
grant insert on public.visits to anon;
drop policy if exists "Ereignis eintragen" on public.visits;
create policy "Ereignis eintragen" on public.visits
  for insert to anon
  with check (kind in ('aufruf','start','gewonnen','verloren'));

-- Die Stats-Seite bekommt nur zusammengezählte Zahlen, nie einzelne Einträge.
create or replace function public.visit_stats()
returns json
language sql
stable
security definer
set search_path = public
as $$
  with v as (
    select kind, (created_at at time zone 'Europe/Berlin')::date as tag from public.visits
  ), heute as (
    select (now() at time zone 'Europe/Berlin')::date as d
  )
  select json_build_object(
    'aufrufe',  (select count(*) from v where kind = 'aufruf'),
    'heute',    (select count(*) from v, heute where kind = 'aufruf' and tag = heute.d),
    'woche',    (select count(*) from v, heute where kind = 'aufruf' and tag > heute.d - 7),
    'starts',   (select count(*) from v where kind = 'start'),
    'gewonnen', (select count(*) from v where kind = 'gewonnen'),
    'verloren', (select count(*) from v where kind = 'verloren'),
    'seit',     (select min(created_at) from public.visits),
    'tage', (
      select coalesce(json_agg(json_build_object(
               'tag', g.d,
               'aufrufe', (select count(*) from v where kind = 'aufruf' and tag = g.d),
               'starts',  (select count(*) from v where kind = 'start'  and tag = g.d)
             ) order by g.d), '[]'::json)
      from heute, generate_series(heute.d - 13, heute.d, interval '1 day') as g0(x),
           lateral (select g0.x::date as d) g
    )
  );
$$;

revoke all on function public.visit_stats() from public;
grant execute on function public.visit_stats() to anon;
