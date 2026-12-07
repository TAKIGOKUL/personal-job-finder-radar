-- Cloud sync for Applied / Deleted marks and private referrals.
-- Run once in the Supabase SQL editor (or as a migration).
-- Each signed-in Google account can read and write only its own rows.

create table if not exists public.radar_items (
  user_id    uuid        not null default auth.uid() references auth.users (id) on delete cascade,
  kind       text        not null check (kind in ('mark', 'referral')),
  id         text        not null,
  data       jsonb       not null,
  updated_at timestamptz not null default now(),
  primary key (user_id, kind, id)
);

alter table public.radar_items enable row level security;

drop policy if exists "own rows" on public.radar_items;
create policy "own rows" on public.radar_items
  for all to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

revoke all on public.radar_items from anon;
grant select, insert, update, delete on public.radar_items to authenticated;
