-- 랭킹 4종(스공·스테이지·무릉·아레나) — Supabase SQL Editor에서 한 번 실행하세요.

alter table public.maple_ranks add column if not exists stage int not null default 0;
alter table public.maple_ranks add column if not exists dojo  int not null default 0;
alter table public.maple_ranks add column if not exists arena int not null default 0;
