-- PvP 점수(스공 기반 가감) — Supabase SQL Editor에서 한 번 실행하세요.
-- 비슷한 스공끼리 이기면 +10, 약한 상대를 이기면 5, 강한 상대를 이기면 최대 20.
-- 패배도 같은 기준으로 깎인다: 강한 상대에게 지면 적게, 약한 상대에게 지면 많이.

alter table public.maple_ranks add column if not exists pvp_score  int not null default 0;
alter table public.maple_ranks add column if not exists pvp_period timestamptz not null default now();
alter table public.maple_ranks add column if not exists pvp_title  text not null default '';

create or replace function public.v2_pvp_result(p_winner text, p_loser text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  w_atk bigint; l_atk bigint; r numeric; gain int; loss int; top_now text;
begin
  select coalesce(atk, 0) into w_atk from public.maple_ranks where nick = p_winner;
  select coalesce(atk, 0) into l_atk from public.maple_ranks where nick = p_loser;
  if w_atk is null or l_atk is null or w_atk <= 0 then
    gain := 10; loss := 10;
  else
    r := (l_atk - w_atk)::numeric / w_atk;
    r := greatest(-1, least(1, r));
    gain := greatest(5, least(20, round(10 + r * 10)::int));
    loss := greatest(5, least(20, round(10 + r * 10)::int));
  end if;

  update public.maple_ranks
     set pvp_lose  = coalesce(pvp_lose, 0) + 1,
         pvp_score = greatest(0,
                       (case when now() - pvp_period >= interval '2 days' then 0 else coalesce(pvp_score, 0) end) - loss),
         pvp_period = case when now() - pvp_period >= interval '2 days' then now() else pvp_period end
   where nick = p_loser;

  update public.maple_ranks
     set pvp_win   = coalesce(pvp_win, 0) + 1,
         pvp_score = (case when now() - pvp_period >= interval '2 days' then 0 else coalesce(pvp_score, 0) end) + gain,
         pvp_period = case when now() - pvp_period >= interval '2 days' then now() else pvp_period end
   where nick = p_winner;

  -- 실시간 칭호: 지금 1위가 투신 (뺏기면 넘어간다)
  select nick into top_now
    from public.maple_ranks
   where coalesce(pvp_score, 0) > 0
   order by pvp_score desc
   limit 1;
  if top_now is not null then
    update public.maple_ranks set pvp_title = '' where pvp_title = '투신' and nick <> top_now;
    update public.maple_ranks set pvp_title = '투신' where nick = top_now and pvp_title <> '투신';
  end if;

  return jsonb_build_object('ok', true, 'gain', gain, 'loss', loss, 'champion', top_now);
end $$;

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

  update public.maple_ranks set pvp_score = 0, pvp_period = now();
  return jsonb_build_object('ok', true, 'champion', top_nick);
end $$;

grant execute on function public.v2_pvp_result(text, text) to anon, authenticated;
grant execute on function public.v2_pvp_rollover() to anon, authenticated;
