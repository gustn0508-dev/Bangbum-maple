-- 닉네임 변형(리세마라) 차단 — Supabase SQL Editor에서 한 번 실행하세요.
-- 야동 / 야동1 / 야동2 처럼 숫자만 붙인 닉네임은 같은 사람으로 보고 새로 만들지 못하게 합니다.

-- 1) 기본 닉네임(끝 숫자 제거) 키를 저장하는 컬럼
alter table public.maple_v2_saves
  add column if not exists nick_key text;

update public.maple_v2_saves
   set nick_key = lower(regexp_replace(nick, '[0-9]+$', ''))
 where nick_key is null;

create index if not exists maple_v2_saves_nick_key_idx
  on public.maple_v2_saves (nick_key);

-- 2) 이 닉네임(또는 그 변형)이 이미 있는지 확인
create or replace function public.v2_nick_taken(p_nick text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare k text; hit text;
begin
  if p_nick is null or length(trim(p_nick)) = 0 then
    return jsonb_build_object('ok', false, 'error', 'nick');
  end if;
  k := lower(regexp_replace(trim(p_nick), '[0-9]+$', ''));
  select nick into hit
    from public.maple_v2_saves
   where nick_key = k
   limit 1;
  return jsonb_build_object('ok', true, 'taken', hit is not null, 'owner', hit);
end $$;

-- 3) 저장할 때도 변형 키를 함께 기록
create or replace function public.v2_touch_nick_key()
returns trigger language plpgsql as $$
begin
  new.nick_key := lower(regexp_replace(new.nick, '[0-9]+$', ''));
  return new;
end $$;

drop trigger if exists trg_maple_v2_nick_key on public.maple_v2_saves;
create trigger trg_maple_v2_nick_key
  before insert or update on public.maple_v2_saves
  for each row execute function public.v2_touch_nick_key();

grant execute on function public.v2_nick_taken(text) to anon, authenticated;
