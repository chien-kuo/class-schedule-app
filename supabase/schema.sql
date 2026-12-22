-- 課表進度的資料表與權限。可重複執行。
-- 只有 members 裡的帳號能讀寫；其他人即使註冊了也看不到任何資料。
create table if not exists public.members (
  user_id uuid primary key references auth.users (id) on delete cascade
);
create table if not exists public.timetable (
  id text primary key,
  body jsonb not null
);
create table if not exists public.progress (
  week date not null,
  slot text not null check (slot ~ '^[0-4]-[0-9]{1,2}$'),
  codes text not null default '' check (length(codes) <= 300),
  updated_at timestamptz not null default now(),
  primary key (week, slot)
);

alter table public.members enable row level security;
alter table public.timetable enable row level security;
alter table public.progress enable row level security;

revoke all on public.members, public.timetable, public.progress from anon, authenticated;
grant select on public.members, public.timetable to authenticated;
grant select, insert, update on public.progress to authenticated;

drop policy if exists "read own membership" on public.members;
create policy "read own membership" on public.members
  for select to authenticated using (user_id = (select auth.uid()));

drop policy if exists "members read timetable" on public.timetable;
create policy "members read timetable" on public.timetable
  for select to authenticated using (exists (select 1 from public.members m where m.user_id = (select auth.uid())));

drop policy if exists "members read progress" on public.progress;
create policy "members read progress" on public.progress
  for select to authenticated using (exists (select 1 from public.members m where m.user_id = (select auth.uid())));
drop policy if exists "members add progress" on public.progress;
create policy "members add progress" on public.progress
  for insert to authenticated with check (exists (select 1 from public.members m where m.user_id = (select auth.uid())));
drop policy if exists "members change progress" on public.progress;
create policy "members change progress" on public.progress
  for update to authenticated using (exists (select 1 from public.members m where m.user_id = (select auth.uid())))
  with check (exists (select 1 from public.members m where m.user_id = (select auth.uid())));

-- 讓其他裝置即時收到變更
do $$
begin
  if not exists (select 1 from pg_publication_tables
                 where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'progress') then
    alter publication supabase_realtime add table public.progress;
  end if;
end
$$;
