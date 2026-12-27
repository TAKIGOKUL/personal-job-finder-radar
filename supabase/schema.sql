-- Cloud sync for Applied / Deleted marks, private referrals and the app's settings.
-- Run once in the Supabase SQL editor (or as a migration).
-- Each signed-in Google account can read and write only its own rows.

create table if not exists public.radar_items (
  user_id    uuid        not null default auth.uid() references auth.users (id) on delete cascade,
  kind       text        not null check (kind in ('mark', 'referral', 'setting')),
  id         text        not null,
  data       jsonb       not null,
  updated_at timestamptz not null default now(),
  primary key (user_id, kind, id)
);

-- Tables made before the app synced settings.
alter table public.radar_items drop constraint if exists radar_items_kind_check;
alter table public.radar_items add constraint radar_items_kind_check check (kind in ('mark', 'referral', 'setting'));

alter table public.radar_items enable row level security;

drop policy if exists "own rows" on public.radar_items;
create policy "own rows" on public.radar_items
  for all to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

revoke all on public.radar_items from anon;
grant select, insert, update, delete on public.radar_items to authenticated;
