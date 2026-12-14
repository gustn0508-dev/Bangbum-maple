-- 협동보스 실시간 아레나 — Supabase SQL Editor에서 한 번 실행하세요.
-- v2_coop_party.sql 을 먼저 실행한 뒤에 실행해 주세요.

alter table public.v2_coop_rooms
  add column if not exists states jsonb not null default '{}'::jsonb;

create or replace function public.v2_coop_sync(
  p_code text, p_nick text, p_state jsonb, p_dmg bigint, p_phase_hp jsonb
) returns jsonb language plpgsql security definer set search_path = public as $$
declare r public.v2_coop_rooms; newhp bigint;
begin
  select * into r from public.v2_coop_rooms where code = p_code for update;
  if not found then return jsonb_build_object('ok', false, 'error', '방이 없어요'); end if;

  if r.started_at is not null and coalesce(p_dmg, 0) > 0 then
    newhp := r.hp - p_dmg;
    if newhp <= 0 then
      if r.phase < 2 then
        update public.v2_coop_rooms
           set phase = r.phase + 1,
               hp = (p_phase_hp ->> (r.phase + 1))::bigint,
               phase_start = now()
         where code = p_code;
      else
        update public.v2_coop_rooms set hp = 0 where code = p_code;
      end if;
    else
      update public.v2_coop_rooms set hp = newhp where code = p_code;
    end if;
  end if;

  update public.v2_coop_rooms
     set states = coalesce(states, '{}'::jsonb) || jsonb_build_object(p_nick, coalesce(p_state, '{}'::jsonb)),
         updated_at = now()
   where code = p_code;

  return public.v2_coop_state(p_code);
end $$;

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
    'states', coalesce(r.states, '{}'::jsonb),
    'started', r.started_at is not null,
    'elapsed', extract(epoch from (now() - coalesce(r.phase_start, now())))::int
  );
end $$;

grant execute on function public.v2_coop_sync(text, text, jsonb, bigint, jsonb) to anon, authenticated;
grant execute on function public.v2_coop_state(text) to anon, authenticated;
