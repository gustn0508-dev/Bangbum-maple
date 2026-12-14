-- PvP 점수·칭호(투신) — Supabase SQL Editor에서 한 번 실행하세요.

alter table public.maple_ranks add column if not exists pvp_score  int not null default 0;
alter table public.maple_ranks add column if not exists pvp_period timestamptz not null default now();
alter table public.maple_ranks add column if not exists pvp_title  text not null default '';

-- 승리 시 점수 (2일 지난 기록은 자동 초기화)
create or replace function public.v2_pvp_result(p_winner text, p_loser text)
returns jsonb language plpgsql security definer set search_path = public as $$
begin
  update public.maple_ranks
     set pvp_lose = coalesce(pvp_lose, 0) + 1,
         pvp_score = case when now() - pvp_period >= interval '2 days' then 0 else coalesce(pvp_score, 0) end,
         pvp_period = case when now() - pvp_period >= interval '2 days' then now() else pvp_period end
   where nick = p_loser;

  update public.maple_ranks
     set pvp_win = coalesce(pvp_win, 0) + 1,
         pvp_score = (case when now() - pvp_period >= interval '2 days' then 0 else coalesce(pvp_score, 0) end) + 10,
         pvp_period = case when now() - pvp_period >= interval '2 days' then now() else pvp_period end
   where nick = p_winner;

  return jsonb_build_object('ok', true);
end $$;

-- 2일 마감: 1위에게 '투신' 칭호, 점수 초기화
create or replace function public.v2_pvp_rollover()
returns jsonb language plpgsql security definer set search_path = public as $$
declare top_nick text;
begin
  select nick into top_nick
    from public.maple_ranks
   where coalesce(pvp_score, 0) > 0
   order by pvp_score desc
   limit 1;

  if top_nick is not null then
    update public.maple_ranks set pvp_title = '' where pvp_title = '투신';
    update public.maple_ranks set pvp_title = '투신' where nick = top_nick;
  end if;

  update public.maple_ranks
     set pvp_score = 0, pvp_period = now();

  return jsonb_build_object('ok', true, 'champion', top_nick);
end $$;

grant execute on function public.v2_pvp_result(text, text) to anon, authenticated;
grant execute on function public.v2_pvp_rollover() to anon, authenticated;
