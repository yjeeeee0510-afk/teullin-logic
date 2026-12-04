-- 2026-12-04 · 패치 8.2 코인 서버 관리 (D-029, A-053·A-054) — 대표가 SQL Editor에서 직접 실행
-- 실행하기 전에도 게임은 예전처럼 동작한다(코인은 기기 기록에만 남음).
-- 코인은 서버 표 wallet이 기준. 받고 쓸 때마다 coin_log에 한 줄씩 남아 "코인이 없어졌어요" 문의를 확인할 수 있다.
-- 같은 요청(op)은 한 번만, 같은 보상(종류+ref)도 한 번만 처리한다(기기 두 대에서 같은 보상을 두 번 받지 않게).

create table if not exists public.wallet (
  user_id uuid primary key references auth.users(id) on delete cascade,
  coins int not null default 0 check (coins >= 0),
  updated_at timestamptz not null default now()
);
create table if not exists public.coin_log (
  id bigint generated always as identity primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  op_id text not null,
  delta int not null,
  reason text not null,
  ref text not null default '',
  balance int not null,
  created_at timestamptz not null default now(),
  unique (user_id, op_id)
);
create index if not exists coin_log_user_idx on public.coin_log(user_id, created_at desc);
create index if not exists coin_log_ref_idx on public.coin_log(user_id, reason, ref);

-- 표는 서버 함수로만 읽고 쓴다(직접 접근 막음)
alter table public.wallet enable row level security;
alter table public.coin_log enable row level security;
revoke all on public.wallet, public.coin_log from anon, authenticated;

-- 내 코인 잔액. 서버에 아직 없으면 이 기기 코인(p_local, 최대 100,000)으로 처음 한 번 만든다.
create or replace function public.wallet_get(p_local int default 0)
returns json language plpgsql security definer set search_path = public as $$
declare b int; made boolean := false;
begin
  if auth.uid() is null or coalesce((auth.jwt() ->> 'is_anonymous')::boolean, false) then
    return json_build_object('ok', false, 'reason', 'guest');
  end if;
  insert into public.wallet (user_id, coins) values (auth.uid(), greatest(0, least(coalesce(p_local, 0), 100000)))
  on conflict (user_id) do nothing;
  get diagnostics b = row_count; made := b > 0;
  select coins into b from public.wallet where user_id = auth.uid();
  if made then
    insert into public.coin_log (user_id, op_id, delta, reason, ref, balance)
    values (auth.uid(), 'init', b, 'init', '', b) on conflict (user_id, op_id) do nothing;
  end if;
  return json_build_object('ok', true, 'balance', b, 'created', made);
end $$;

-- 코인 받기(+)·쓰기(−). 종류마다 1회 상한, 잔액이 모자라면 거절.
create or replace function public.wallet_add(p_op text, p_delta int, p_reason text, p_ref text default '')
returns json language plpgsql security definer set search_path = public as $$
declare b int; cap int; spend boolean;
begin
  if auth.uid() is null or coalesce((auth.jwt() ->> 'is_anonymous')::boolean, false) then
    return json_build_object('ok', false, 'reason', 'guest');
  end if;
  if p_op is null or char_length(p_op) not between 6 and 64 or p_delta is null or p_delta = 0 then
    return json_build_object('ok', false, 'reason', 'bad');
  end if;
  p_ref := left(coalesce(p_ref, ''), 80);
  -- 같은 요청이 다시 오면(인터넷 끊겼다 재전송) 처리하지 않고 지금 잔액만 돌려줌
  if exists (select 1 from public.coin_log where user_id = auth.uid() and op_id = p_op) then
    select coins into b from public.wallet where user_id = auth.uid();
    return json_build_object('ok', true, 'dup', true, 'balance', coalesce(b, 0));
  end if;
  spend := p_reason in ('shop', 'cos');
  cap := case p_reason
    when 'clear' then 90      -- 별 코인 차액 40 + 도전 보너스 50
    when 'candy' then 40
    when 'cdaily' then 750    -- 오늘의 과자 50 + 7일 200 + 한 달 500
    when 'cdbonus' then 50
    when 'att' then 40
    when 'ach' then 5000
    when 'mail' then 10000
    when 'backpay' then 50000
    else null end;
  if spend then
    if p_delta >= 0 or p_delta < -5000 then return json_build_object('ok', false, 'reason', 'bad'); end if;
  elsif cap is null or p_delta < 0 or p_delta > cap then
    return json_build_object('ok', false, 'reason', 'bad');
  end if;
  -- 같은 보상(종류+ref)은 한 번만 (예: 같은 라운드 같은 별, 같은 날 출석)
  if not spend and p_ref <> '' and exists (select 1 from public.coin_log where user_id = auth.uid() and reason = p_reason and ref = p_ref) then
    select coins into b from public.wallet where user_id = auth.uid();
    return json_build_object('ok', false, 'reason', 'already', 'balance', coalesce(b, 0));
  end if;
  insert into public.wallet (user_id, coins) values (auth.uid(), 0) on conflict (user_id) do nothing;
  update public.wallet set coins = coins + p_delta, updated_at = now()
    where user_id = auth.uid() and coins + p_delta >= 0 returning coins into b;
  if not found then
    select coins into b from public.wallet where user_id = auth.uid();
    return json_build_object('ok', false, 'reason', 'short', 'balance', coalesce(b, 0));
  end if;
  insert into public.coin_log (user_id, op_id, delta, reason, ref, balance) values (auth.uid(), p_op, p_delta, p_reason, p_ref, b);
  return json_build_object('ok', true, 'balance', b);
end $$;

grant execute on function public.wallet_get(int) to authenticated;
grant execute on function public.wallet_add(text, int, text, text) to authenticated;

-- 운영진 확인용(SQL Editor에서 직접): 이메일로 코인 기록 보기
-- select l.created_at, l.delta, l.reason, l.ref, l.balance from public.coin_log l join auth.users u on u.id = l.user_id
--   where u.email = '이메일' order by l.created_at desc limit 100;
