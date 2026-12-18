-- ☁️ 클라우드 저장 용량 한도 상향 (50,000 → 2,000,000 bytes = 약 2MB)
-- Supabase 대시보드 > SQL Editor 에서 한 번 실행하세요.
create or replace function public.v2_save(p_nick text, p_pin text, p_data jsonb)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare r public.maple_v2_saves; cur_rev int; new_rev int;
begin
  if p_nick is null or p_pin is null or p_data is null
     or length(p_nick) not between 1 and 20 or p_pin !~ '^[0-9]{4,8}$'
     or octet_length(p_data::text) > 2000000 then
    return jsonb_build_object('status', 'invalid');
  end if;

  insert into maple_v2_saves (nick, pin_hash, data)
  values (p_nick, crypt(p_pin, gen_salt('bf')), p_data)
  on conflict (nick) do nothing;
  if found then return jsonb_build_object('status', 'ok'); end if;

  select * into r from maple_v2_saves where nick = p_nick for update;
  if r.locked_until > now() then return jsonb_build_object('status', 'locked'); end if;
  if r.pin_hash <> crypt(p_pin, r.pin_hash) then
    update maple_v2_saves set
      fail_count = case when fail_count >= 4 then 0 else fail_count + 1 end,
      locked_until = case when fail_count >= 4 then now() + interval '10 minutes' end
    where nick = p_nick;
    return jsonb_build_object('status', 'wrong_pin');
  end if;

  cur_rev := coalesce((r.data->>'cloudRev')::int, 0);
  new_rev := coalesce((p_data->>'cloudRev')::int, 0);
  if new_rev <> cur_rev + 1 then
    return jsonb_build_object('status', 'conflict', 'rev', cur_rev);
  end if;

  update maple_v2_saves set data = p_data, fail_count = 0, locked_until = null, updated_at = now()
  where nick = p_nick;
  return jsonb_build_object('status', 'ok', 'rev', new_rev);
end $$;

grant execute on function public.v2_save(text, text, jsonb) to anon, authenticated;
