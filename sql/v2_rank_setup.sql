-- v2 랭킹 테이블 정리 — Supabase SQL Editor에서 한 번 실행하세요.
-- 기존 maple_ranks 는 옛 게임(v1) 테이블이라 v2 랭킹이 저장되지 않고 있었습니다.

create table if not exists public.maple_v2_ranks (
  nick        text primary key,
  job         text,
  atk         bigint not null default 0,
  stage       int    not null default 0,
  dojo        int    not null default 0,
  arena       int    not null default 0,
  pvp_win     int    not null default 0,
  pvp_lose    int    not null default 0,
  pvp_score   int    not null default 0,
  pvp_period  timestamptz not null default now(),
  pvp_title   text   not null default '',
  php         bigint not null default 1000,
  pdps        bigint not null default 100,
  updated_at  timestamptz not null default now()
);

alter table public.maple_v2_ranks enable row level security;

drop policy if exists maple_v2_ranks_read on public.maple_v2_ranks;
create policy maple_v2_ranks_read on public.maple_v2_ranks for select using (true);

drop policy if exists maple_v2_ranks_write on public.maple_v2_ranks;
create policy maple_v2_ranks_write on public.maple_v2_ranks for insert with check (true);

drop policy if exists maple_v2_ranks_update on public.maple_v2_ranks;
create policy maple_v2_ranks_update on public.maple_v2_ranks for update using (true) with check (true);

grant select, insert, update on public.maple_v2_ranks to anon, authenticated;

-- 무릉 랭킹 권한 보강
grant select, insert, update on public.maple_dojo to anon, authenticated;

-- PvP 결과 함수 (새 테이블 기준)
create or replace function public.v2_pvp_result(p_winner text, p_loser text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  w_atk bigint; l_atk bigint; r numeric; gain int; loss int; top_now text;
begin
  insert into public.maple_v2_ranks (nick) values (p_winner) on conflict (nick) do nothing;
  insert into public.maple_v2_ranks (nick) values (p_loser)  on conflict (nick) do nothing;

  select coalesce(atk, 0) into w_atk from public.maple_v2_ranks where nick = p_winner;
  select coalesce(atk, 0) into l_atk from public.maple_v2_ranks where nick = p_loser;

  if w_atk is null or l_atk is null or w_atk <= 0 then
    gain := 10; loss := 10;
  else
    r := greatest(-1, least(1, (l_atk - w_atk)::numeric / w_atk));
    gain := greatest(5, least(20, round(10 + r * 10)::int));
    loss := greatest(5, least(20, round(10 + r * 10)::int));
  end if;

  update public.maple_v2_ranks
     set pvp_lose = coalesce(pvp_lose, 0) + 1,
         pvp_score = greatest(0, (case when now() - pvp_period >= interval '2 days' then 0 else coalesce(pvp_score, 0) end) - loss),
         pvp_period = case when now() - pvp_period >= interval '2 days' then now() else pvp_period end
   where nick = p_loser;

  update public.maple_v2_ranks
     set pvp_win = coalesce(pvp_win, 0) + 1,
         pvp_score = (case when now() - pvp_period >= interval '2 days' then 0 else coalesce(pvp_score, 0) end) + gain,
         pvp_period = case when now() - pvp_period >= interval '2 days' then now() else pvp_period end
   where nick = p_winner;

  select nick into top_now
    from public.maple_v2_ranks
   where coalesce(pvp_score, 0) > 0
   order by pvp_score desc
   limit 1;

  if top_now is not null then
    update public.maple_v2_ranks set pvp_title = '' where pvp_title = '투신' and nick <> top_now;
    update public.maple_v2_ranks set pvp_title = '투신' where nick = top_now;
  end if;

  return jsonb_build_object('ok', true, 'gain', gain, 'loss', loss, 'champion', top_now);
end $$;

create or replace function public.v2_pvp_rollover()
returns jsonb language plpgsql security definer set search_path = public as $$
declare top_nick text;
begin
  select nick into top_nick
    from public.maple_v2_ranks
   where coalesce(pvp_score, 0) > 0
   order by pvp_score desc
   limit 1;

  if top_nick is not null then
    update public.maple_v2_ranks set pvp_title = '' where pvp_title = '투신';
    update public.maple_v2_ranks set pvp_title = '투신' where nick = top_nick;
  end if;

  update public.maple_v2_ranks set pvp_score = 0, pvp_period = now();
  return jsonb_build_object('ok', true, 'champion', top_nick);
end $$;

grant execute on function public.v2_pvp_result(text, text) to anon, authenticated;
grant execute on function public.v2_pvp_rollover() to anon, authenticated;
