-- PvP 마감 함수 수정 + 테스트 행 정리 — Supabase SQL Editor에서 한 번 실행하세요.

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

  update public.maple_v2_ranks set pvp_score = 0, pvp_period = now() where nick is not null;
  return jsonb_build_object('ok', true, 'champion', top_nick);
end $$;

grant execute on function public.v2_pvp_rollover() to anon, authenticated;

-- 정리용 삭제 권한
drop policy if exists maple_v2_ranks_delete on public.maple_v2_ranks;
create policy maple_v2_ranks_delete on public.maple_v2_ranks for delete using (true);
grant delete on public.maple_v2_ranks to anon, authenticated;

-- 검증 중 넣은 테스트 행 제거
delete from public.maple_v2_ranks where nick = '__test__';
