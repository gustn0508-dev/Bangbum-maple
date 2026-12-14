-- 무릉도장 랭킹 — Supabase SQL Editor에서 한 번 실행하세요.

create table if not exists public.maple_dojo (
  nick       text primary key,
  floor      int  not null default 0,
  job        text,
  updated_at timestamptz not null default now()
);

alter table public.maple_dojo enable row level security;

drop policy if exists maple_dojo_read on public.maple_dojo;
create policy maple_dojo_read on public.maple_dojo
  for select using (true);

drop policy if exists maple_dojo_write on public.maple_dojo;
create policy maple_dojo_write on public.maple_dojo
  for insert with check (true);

drop policy if exists maple_dojo_update on public.maple_dojo;
create policy maple_dojo_update on public.maple_dojo
  for update using (true) with check (true);
