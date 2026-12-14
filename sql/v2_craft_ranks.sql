-- 지작(장비 제작) 랭킹 테이블 (한 번만 실행) — Supabase SQL Editor에 붙여넣고 Run.
-- 여러 번 실행해도 안전합니다.

create table if not exists public.maple_v2_craft_ranks (
  nick       text not null,
  cls        text not null,
  sub_key    text not null,
  item_id    text not null,
  item_name  text not null,
  item_img   text not null default '',
  name_color text not null default '#e2e8f0',
  score      int  not null default 0,
  stat_text  text not null default '',
  updated_at timestamptz not null default now(),
  primary key (nick, cls, sub_key)
);

create index if not exists maple_v2_craft_ranks_sort_idx
  on public.maple_v2_craft_ranks (cls, sub_key, score desc);

alter table public.maple_v2_craft_ranks enable row level security;

drop policy if exists maple_v2_craft_ranks_read on public.maple_v2_craft_ranks;
create policy maple_v2_craft_ranks_read on public.maple_v2_craft_ranks for select using (true);
drop policy if exists maple_v2_craft_ranks_write on public.maple_v2_craft_ranks;
create policy maple_v2_craft_ranks_write on public.maple_v2_craft_ranks for insert with check (true);
drop policy if exists maple_v2_craft_ranks_update on public.maple_v2_craft_ranks;
create policy maple_v2_craft_ranks_update on public.maple_v2_craft_ranks for update using (true) with check (true);
drop policy if exists maple_v2_craft_ranks_delete on public.maple_v2_craft_ranks;
create policy maple_v2_craft_ranks_delete on public.maple_v2_craft_ranks for delete using (true);

grant select, insert, update, delete on public.maple_v2_craft_ranks to anon, authenticated;
