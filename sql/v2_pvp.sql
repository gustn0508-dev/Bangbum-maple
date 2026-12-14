-- PvP 아레나 — Supabase SQL Editor에서 한 번 실행하세요.

alter table public.maple_ranks add column if not exists pvp_win  int not null default 0;
alter table public.maple_ranks add column if not exists pvp_lose int not null default 0;
alter table public.maple_ranks add column if not exists php     bigint not null default 1000;
alter table public.maple_ranks add column if not exists pdps    bigint not null default 100;

-- 대결 결과 반영 (승자 +1승, 패자 +1패)
create or replace function public.v2_pvp_result(p_winner text, p_loser text)
returns jsonb language plpgsql security definer set search_path = public as $$
begin
  update public.maple_ranks set pvp_win = coalesce(pvp_win, 0) + 1 where nick = p_winner;
  update public.maple_ranks set pvp_lose = coalesce(pvp_lose, 0) + 1 where nick = p_loser;
  return jsonb_build_object('ok', true);
end $$;

grant execute on function public.v2_pvp_result(text, text) to anon, authenticated;
