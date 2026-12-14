-- 협동보스 파티 방 (3인 이상 시작) — Supabase SQL Editor에서 한 번 실행하세요.

create table if not exists public.v2_coop_rooms (
  code        text primary key,
  boss        text not null,
  phase       int  not null default 0,
  hp          bigint not null default 0,
  players     jsonb not null default '[]'::jsonb,
  started_at  timestamptz,
  phase_start timestamptz,
  updated_at  timestamptz not null default now()
);

alter table public.v2_coop_rooms enable row level security;

-- 방 만들기
create or replace function public.v2_coop_create(p_code text, p_boss text, p_nick text, p_hp bigint)
returns jsonb language plpgsql security definer set search_path = public as $$
begin
  delete from public.v2_coop_rooms
   where updated_at < now() - interval '2 hours';

  insert into public.v2_coop_rooms (code, boss, phase, hp, players)
  values (p_code, p_boss, 0, p_hp, jsonb_build_array(p_nick))
  on conflict (code) do update set updated_at = now();

  return public.v2_coop_state(p_code);
end $$;

-- 참가
create or replace function public.v2_coop_join(p_code text, p_nick text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare r public.v2_coop_rooms;
begin
  select * into r from public.v2_coop_rooms where code = p_code;
  if not found then
    return jsonb_build_object('ok', false, 'error', '방이 없어요');
  end if;
  if not (r.players @> to_jsonb(p_nick)) then
    update public.v2_coop_rooms
       set players = players || to_jsonb(p_nick), updated_at = now()
     where code = p_code;
  end if;
  return public.v2_coop_state(p_code);
end $$;

-- 상태 읽기
create or replace function public.v2_coop_state(p_code text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare r public.v2_coop_rooms;
begin
  select * into r from public.v2_coop_rooms where code = p_code;
  if not found then
    return jsonb_build_object('ok', false, 'error', '방이 없어요');
  end if;
  return jsonb_build_object(
    'ok', true, 'code', r.code, 'boss', r.boss, 'phase', r.phase, 'hp', r.hp,
    'players', r.players, 'count', jsonb_array_length(r.players),
    'started', r.started_at is not null,
    'elapsed', extract(epoch from (now() - coalesce(r.phase_start, now())))::int
  );
end $$;

-- 시작 (3인 이상)
create or replace function public.v2_coop_start(p_code text, p_hp bigint)
returns jsonb language plpgsql security definer set search_path = public as $$
declare r public.v2_coop_rooms;
begin
  select * into r from public.v2_coop_rooms where code = p_code;
  if not found then return jsonb_build_object('ok', false, 'error', '방이 없어요'); end if;
  if jsonb_array_length(r.players) < 3 then
    return jsonb_build_object('ok', false, 'error', '3명 이상 모여야 시작할 수 있어요');
  end if;
  update public.v2_coop_rooms
     set started_at = now(), phase_start = now(), phase = 0, hp = p_hp, updated_at = now()
   where code = p_code;
  return public.v2_coop_state(p_code);
end $$;

-- 데미지 누적 (페이즈 전환 포함)
create or replace function public.v2_coop_hit(p_code text, p_dmg bigint, p_phase_hp jsonb)
returns jsonb language plpgsql security definer set search_path = public as $$
declare r public.v2_coop_rooms; newhp bigint; lim int;
begin
  select * into r from public.v2_coop_rooms where code = p_code for update;
  if not found then return jsonb_build_object('ok', false, 'error', '방이 없어요'); end if;
  if r.started_at is null then return public.v2_coop_state(p_code); end if;

  newhp := r.hp - greatest(0, coalesce(p_dmg, 0));

  if newhp <= 0 then
    if r.phase < 2 then
      update public.v2_coop_rooms
         set phase = r.phase + 1,
             hp = (p_phase_hp ->> (r.phase + 1))::bigint,
             phase_start = now(), updated_at = now()
       where code = p_code;
    else
      update public.v2_coop_rooms
         set hp = 0, updated_at = now()
       where code = p_code;
    end if;
  else
    update public.v2_coop_rooms set hp = newhp, updated_at = now() where code = p_code;
  end if;

  return public.v2_coop_state(p_code);
end $$;

grant execute on function public.v2_coop_create(text, text, text, bigint) to anon, authenticated;
grant execute on function public.v2_coop_join(text, text) to anon, authenticated;
grant execute on function public.v2_coop_state(text) to anon, authenticated;
grant execute on function public.v2_coop_start(text, bigint) to anon, authenticated;
grant execute on function public.v2_coop_hit(text, bigint, jsonb) to anon, authenticated;
