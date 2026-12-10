-- 틀린로직맞추기 랭킹 서버에 실행한 SQL 기록 (Supabase SQL Editor에서 실행)
-- 처음 서버를 만들 때 쓴 표·함수(leaderboard, progress, leaderboard_top/me, delete_my_account,
-- leaderboard_keep_best 트리거)는 그 위에 이 변경들이 차례로 더해진 상태다.

-- 2026-10-28 · 360라운드(난이도 4단계)로 늘리면서 제한 넓힘
alter table public.leaderboard drop constraint if exists leaderboard_best_round_check;
alter table public.leaderboard add constraint leaderboard_best_round_check check (best_round between 0 and 360);
alter table public.leaderboard drop constraint if exists leaderboard_stars_check;
alter table public.leaderboard add constraint leaderboard_stars_check check (stars between 0 and 1080);

-- 2026-10-28 · 프로필 사진(십이지 친구 0~11) 칸과 랭킹 함수
alter table public.leaderboard add column if not exists avatar int;
alter table public.leaderboard drop constraint if exists leaderboard_avatar_check;
alter table public.leaderboard add constraint leaderboard_avatar_check check (avatar is null or avatar between 0 and 11);

drop function if exists public.leaderboard_top(int);
drop function if exists public.leaderboard_me();

create function public.leaderboard_top(n int default 50)
returns table (rank bigint, nickname text, best_round int, stars int, score int, clears int, avg_time int, avatar int, is_me boolean)
language sql stable security definer set search_path = public as $$
  select r.rank, r.nickname, r.best_round, r.stars, r.score, r.clears, r.avg_time, r.avatar, coalesce(r.id = auth.uid(), false) as is_me
  from (select l.*, rank() over (order by l.best_round desc, l.stars desc, l.score desc) as rank from public.leaderboard l) r
  order by r.rank, r.updated_at
  limit greatest(1, least(coalesce(n, 50), 200));
$$;

create function public.leaderboard_me()
returns table (rank bigint, total bigint, nickname text, best_round int, stars int, score int, clears int, avg_time int, avatar int)
language sql stable security definer set search_path = public as $$
  select r.rank, (select count(*) from public.leaderboard), r.nickname, r.best_round, r.stars, r.score, r.clears, r.avg_time, r.avatar
  from (select l.*, rank() over (order by l.best_round desc, l.stars desc, l.score desc) as rank from public.leaderboard l) r
  where r.id = auth.uid();
$$;

grant execute on function public.leaderboard_top(int) to anon, authenticated;
grant execute on function public.leaderboard_me()     to authenticated;

-- 2026-10-28 · 운영진 아이디(yjeeeee0510) 랭킹에서 지우고 앞으로도 막기
delete from public.leaderboard
where id in (select id from auth.users where email = 'yjeeeee0510@teullin.game');

create or replace function public.leaderboard_skip_admin()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if exists (select 1 from auth.users where id = new.id and email = 'yjeeeee0510@teullin.game') then
    return null;
  end if;
  return new;
end $$;

drop trigger if exists leaderboard_skip_admin on public.leaderboard;
create trigger leaderboard_skip_admin
  before insert or update on public.leaderboard
  for each row execute function public.leaderboard_skip_admin();

-- 2026-10-29 · 하늘섬(361~510라운드) 추가로 제한 넓힘 (라운드 510, 별 510×3)
alter table public.leaderboard drop constraint if exists leaderboard_best_round_check;
alter table public.leaderboard add constraint leaderboard_best_round_check check (best_round between 0 and 510);
alter table public.leaderboard drop constraint if exists leaderboard_stars_check;
alter table public.leaderboard add constraint leaderboard_stars_check check (stars between 0 and 1530);

-- 2026-10-29 · 지도에 다른 플레이어 표시용: 아이디로 로그인한 계정(게스트 제외)만 돌려주는 함수
create or replace function public.leaderboard_players(n int default 300)
returns table (rank bigint, nickname text, best_round int, stars int, avatar int, is_me boolean)
language sql stable security definer set search_path = public as $$
  select r.rank, r.nickname, r.best_round, r.stars, r.avatar, coalesce(r.id = auth.uid(), false) as is_me
  from (select l.*, rank() over (order by l.best_round desc, l.stars desc, l.score desc) as rank from public.leaderboard l) r
  join auth.users u on u.id = r.id
  where coalesce(u.is_anonymous, false) = false and u.email like '%@teullin.game'
  order by r.rank, r.updated_at
  limit greatest(1, least(coalesce(n, 300), 500));
$$;

grant execute on function public.leaderboard_players(int) to anon, authenticated;

-- 2026-10-29 · 칭호 칸 추가, 랭킹·지도 함수가 칭호도 돌려주게
alter table public.leaderboard add column if not exists title text;
alter table public.leaderboard drop constraint if exists leaderboard_title_check;
alter table public.leaderboard add constraint leaderboard_title_check check (title is null or char_length(title) <= 20);

drop function if exists public.leaderboard_top(int);
create function public.leaderboard_top(n int default 50)
returns table (rank bigint, nickname text, best_round int, stars int, score int, clears int, avg_time int, avatar int, is_me boolean, title text)
language sql stable security definer set search_path = public as $$
  select r.rank, r.nickname, r.best_round, r.stars, r.score, r.clears, r.avg_time, r.avatar, coalesce(r.id = auth.uid(), false) as is_me, r.title
  from (select l.*, rank() over (order by l.best_round desc, l.stars desc, l.score desc) as rank from public.leaderboard l) r
  order by r.rank, r.updated_at
  limit greatest(1, least(coalesce(n, 50), 200));
$$;

drop function if exists public.leaderboard_players(int);
create function public.leaderboard_players(n int default 300)
returns table (rank bigint, nickname text, best_round int, stars int, avatar int, is_me boolean, title text)
language sql stable security definer set search_path = public as $$
  select r.rank, r.nickname, r.best_round, r.stars, r.avatar, coalesce(r.id = auth.uid(), false) as is_me, r.title
  from (select l.*, rank() over (order by l.best_round desc, l.stars desc, l.score desc) as rank from public.leaderboard l) r
  join auth.users u on u.id = r.id
  where coalesce(u.is_anonymous, false) = false and u.email like '%@teullin.game'
  order by r.rank, r.updated_at
  limit greatest(1, least(coalesce(n, 300), 500));
$$;

grant execute on function public.leaderboard_top(int) to anon, authenticated;
grant execute on function public.leaderboard_players(int) to anon, authenticated;

-- 2026-10-29 · dhsb1234도 운영진: 랭킹에서 지우고 앞으로도 막기
delete from public.leaderboard
where id in (select id from auth.users where email in ('yjeeeee0510@teullin.game','dhsb1234@teullin.game'));

create or replace function public.leaderboard_skip_admin()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if exists (select 1 from auth.users where id = new.id and email in ('yjeeeee0510@teullin.game','dhsb1234@teullin.game')) then
    return null;
  end if;
  return new;
end $$;

-- 2026-10-29 · 운영진 접속 중인 사람 보기
-- 접속 중인 사람 보기 (운영진 전용)
create table if not exists public.presence (
  id uuid primary key references auth.users(id) on delete cascade,
  nickname text,
  avatar int,
  online boolean not null default true,
  since timestamptz not null default now(),
  last_seen timestamptz not null default now()
);
alter table public.presence enable row level security;
drop policy if exists presence_insert_own on public.presence;
create policy presence_insert_own on public.presence for insert to authenticated with check (auth.uid() = id);
drop policy if exists presence_update_own on public.presence;
create policy presence_update_own on public.presence for update to authenticated using (auth.uid() = id) with check (auth.uid() = id);
drop policy if exists presence_select_own on public.presence;
create policy presence_select_own on public.presence for select to authenticated using (auth.uid() = id);

-- 시간은 서버가 정한다. 2분 넘게 끊겼다가 다시 오면 접속 시작 시간을 새로
create or replace function public.presence_touch() returns trigger language plpgsql as $$
begin
  if tg_op = 'INSERT' or old.last_seen < now() - interval '2 minutes' or not old.online then new.since := now();
  else new.since := old.since; end if;
  new.last_seen := now();
  new.nickname := left(coalesce(new.nickname, ''), 30);
  return new;
end $$;
drop trigger if exists presence_touch on public.presence;
create trigger presence_touch before insert or update on public.presence for each row execute function public.presence_touch();

-- 운영진만: 최근 90초 안에 신호가 온 사람
create or replace function public.presence_online()
returns table (nickname text, avatar int, account text, is_guest boolean, since timestamptz, last_seen timestamptz)
language sql security definer set search_path = public as $$
  select p.nickname, p.avatar,
         case when u.is_anonymous then null else split_part(u.email, '@', 1) end,
         coalesce(u.is_anonymous, true), p.since, p.last_seen
  from public.presence p join auth.users u on u.id = p.id
  where p.online and p.last_seen > now() - interval '90 seconds'
    and (auth.jwt() ->> 'email') in ('yjeeeee0510@teullin.game', 'dhsb1234@teullin.game')
  order by coalesce(u.is_anonymous, true), p.since;
$$;
revoke all on function public.presence_online() from public, anon;
grant execute on function public.presence_online() to authenticated;

-- 2026-10-30 · 과자 나라 순위 (tools/candy/ranking.sql 그대로)
-- 과자 나라 순위: leaderboard 표에 칸 3개 + 순위 함수 2개 (사용자가 SQL Editor에서 실행)
alter table public.leaderboard add column if not exists candy_round int not null default 0;
alter table public.leaderboard add column if not exists candy_stars int not null default 0;
alter table public.leaderboard add column if not exists candy_time int not null default 0;
alter table public.leaderboard drop constraint if exists leaderboard_candy_check;
alter table public.leaderboard add constraint leaderboard_candy_check
  check (candy_round between 0 and 300 and candy_stars between 0 and 900 and candy_time between 0 and 86400);

create or replace function public.leaderboard_candy_top(n int default 50)
returns table (rank bigint, nickname text, candy_round int, candy_stars int, candy_time int, avatar int, is_me boolean, title text)
language sql stable security definer set search_path = public as $$
  select r.rank, r.nickname, r.candy_round, r.candy_stars, r.candy_time, r.avatar, coalesce(r.id = auth.uid(), false) as is_me, r.title
  from (select l.*, rank() over (order by l.candy_round desc, l.candy_stars desc, nullif(l.candy_time, 0) asc nulls last) as rank
        from public.leaderboard l where l.candy_round > 0) r
  order by r.rank, r.updated_at
  limit greatest(1, least(coalesce(n, 50), 200));
$$;

create or replace function public.leaderboard_candy_me()
returns table (rank bigint, total bigint, nickname text, candy_round int, candy_stars int, candy_time int)
language sql stable security definer set search_path = public as $$
  select r.rank, r.total, r.nickname, r.candy_round, r.candy_stars, r.candy_time
  from (select l.*, rank() over (order by l.candy_round desc, l.candy_stars desc, nullif(l.candy_time, 0) asc nulls last) as rank,
               count(*) over () as total
        from public.leaderboard l where l.candy_round > 0) r
  where r.id = auth.uid();
$$;

grant execute on function public.leaderboard_candy_top(int) to anon, authenticated;
grant execute on function public.leaderboard_candy_me() to authenticated;

-- 2026-10-30 · 지도에 모든 플레이어 표시: 아이디 계정 + 게스트 (랭킹에 기록이 있는 사람 모두)
create or replace function public.leaderboard_players(n int default 300)
returns table (rank bigint, nickname text, best_round int, stars int, avatar int, is_me boolean, title text)
language sql stable security definer set search_path = public as $$
  select r.rank, r.nickname, r.best_round, r.stars, r.avatar, coalesce(r.id = auth.uid(), false) as is_me, r.title
  from (select l.*, rank() over (order by l.best_round desc, l.stars desc, l.score desc) as rank from public.leaderboard l) r
  where coalesce(r.nickname, '') <> ''
  order by r.rank, r.updated_at
  limit greatest(1, least(coalesce(n, 300), 500));
$$;
grant execute on function public.leaderboard_players(int) to anon, authenticated;

-- ============================================================
-- 2026-10-30 test1 계정에 섞인 운영진(yjeeeee0510) 기록 정리 (실행 완료)
-- 원인: 한 기기에서 아이디를 바꿔 로그인할 때 기기 기록이 합쳐짐 → 패치 3.9에서 고침
-- 1) 운영진 기록과 똑같은 라운드(151·212·355·360·361)만 지우고 열린 라운드 91·열린 지역 1(푸른 바다)
with t as (select id from auth.users where email='test1@teullin.game'),
a as (select p.data->'rounds' r from public.progress p join auth.users u on u.id=p.id where u.email='yjeeeee0510@teullin.game')
update public.progress p
set data = jsonb_set(jsonb_set(jsonb_set(p.data,'{rounds}',
      coalesce((select jsonb_object_agg(k,v) from jsonb_each(p.data->'rounds') e(k,v)
                where not (k in ('151','212','355','360','361') and v = (select r->k from a))),'{}'::jsonb)),
    '{unlocked}','91'::jsonb),'{revealed}','1'::jsonb),
    updated_at = now()
where p.id = (select id from t);
-- 2) 랭킹 다시 계산 (leaderboard_keep_best 트리거가 낮추는 걸 막으므로 이번 한 번만 끄고 다시 켬)
begin;
alter table public.leaderboard disable trigger leaderboard_keep_best;
with t as (select id from auth.users where email='test1@teullin.game'),
r as (select (k)::int rk, v from public.progress p, jsonb_each(p.data->'rounds') e(k,v) where p.id=(select id from t))
update public.leaderboard l set
  best_round = coalesce((select max(rk) from r),0),
  stars = coalesce((select sum(coalesce((v->>'stars')::int,1)) from r),0),
  score = coalesce((select sum(coalesce((v->>'best')::int,0)) from r),0),
  clears = coalesce((select sum(coalesce((v->>'plays')::int,1)) from r),0),
  avg_time = coalesce((select round(avg((v->>'time')::numeric)) from r where (v->>'time')::numeric>0),0)
where l.id = (select id from t);
alter table public.leaderboard enable trigger leaderboard_keep_best;
commit;
-- 결과: test1 최고 90라운드·별 270·점수 65861·라운드 90개, 열린 라운드 91·지역 1

-- ============================================================
-- 2026-10-30 랭킹 정리 (실행 완료)
begin;
-- 1) 게스트 '중독군'·'호랑이' 랭킹 기록 삭제 (4줄)
delete from public.leaderboard where id in (
  '1fe9d08f-c6da-492d-84f4-ccbb2f725349','8a262c16-91b9-45c3-8cde-8a52c0057e73',
  '863a0002-3ab5-4588-bc29-b34980d7b7f3','dca67f98-2484-4305-bd72-723bbbda6a8b');
-- 2) test1 과자 나라·칭호에 섞인 운영진 기록 정리 (운영진과 같은 과자 라운드 20개·오늘의 과자·도장·과자 업적·칭호·테두리)
with t as (select id from auth.users where email='test1@teullin.game'),
a as (select p.data->'candy'->'rounds' r from public.progress p join auth.users u on u.id=p.id where u.email='yjeeeee0510@teullin.game')
update public.progress p set data =
  ((((p.data #- '{ach,got,candyStar}') #- '{ach,got,candyClear}') #- '{ach,got,candyDaily}') - 'frame')
  || jsonb_build_object('candy', (p.data->'candy') || jsonb_build_object(
       'rounds', coalesce((select jsonb_object_agg(k,v) from jsonb_each(p.data->'candy'->'rounds') e(k,v) where v is distinct from (select r->k from a)),'{}'::jsonb),
       'unlocked',4,'daily','{}'::jsonb,'months','{}'::jsonb),
     'title',null,'titleAt',(extract(epoch from now())*1000)::bigint,'frameAt',(extract(epoch from now())*1000)::bigint),
  updated_at = now()
where p.id=(select id from t);
-- 3) test1 랭킹의 과자 나라 기록·칭호 다시 계산
with t as (select id from auth.users where email='test1@teullin.game'),
r as (select k::int rk, v from public.progress p, jsonb_each(p.data->'candy'->'rounds') e(k,v) where p.id=(select id from t))
update public.leaderboard l set
  candy_round = coalesce((select max(rk) from r),0),
  candy_stars = coalesce((select sum(coalesce((v->>'stars')::int,1)) from r),0),
  candy_time  = coalesce((select round(avg((v->>'time')::numeric)) from r where (v->>'time')::numeric>0),0),
  title = null
where l.id=(select id from t);
commit;
-- 결과: 랭킹 9명, test1 과자 나라 3라운드·별 9, 칭호 없음

-- 2026-11-04 · 천국(511~720라운드) 추가로 제한 넓힘 (라운드 720, 별 720×3)
alter table public.leaderboard drop constraint if exists leaderboard_best_round_check;
alter table public.leaderboard add constraint leaderboard_best_round_check check (best_round between 0 and 720);
alter table public.leaderboard drop constraint if exists leaderboard_stars_check;
alter table public.leaderboard add constraint leaderboard_stars_check check (stars between 0 and 2160);

-- 2026-11-05 · 운영진이 아이디 비밀번호를 새로 정하는 함수 (admin_set_password)
-- 비밀번호는 bcrypt 해시로만 저장돼 원래 값을 볼 수 없다. '찾기'는 불가, 재설정만 가능.
-- 운영진(yjeeeee0510·dhsb1234)만 호출 가능. service_role 키를 클라이언트에 두지 않으려고 서버 함수(SECURITY DEFINER)로 처리.
create extension if not exists pgcrypto with schema extensions;

create or replace function public.admin_set_password(target_id text, new_password text)
returns json
language plpgsql security definer set search_path = public, extensions as $$
declare
  target_email text;
  uid uuid;
begin
  if coalesce(auth.jwt() ->> 'email', '') not in ('yjeeeee0510@teullin.game','dhsb1234@teullin.game') then
    raise exception 'not_admin' using errcode = '42501';
  end if;
  if new_password is null or length(new_password) < 6 then
    raise exception 'weak_password' using errcode = 'P0001';
  end if;
  target_email := lower(trim(target_id)) || '@teullin.game';
  select id into uid from auth.users where email = target_email;
  if uid is null then
    return json_build_object('ok', false, 'reason', 'no_user');
  end if;
  update auth.users
     set encrypted_password = extensions.crypt(new_password, extensions.gen_salt('bf')),
         updated_at = now()
   where id = uid;
  return json_build_object('ok', true, 'id', lower(trim(target_id)));
end $$;
revoke all on function public.admin_set_password(text, text) from public, anon;
grant execute on function public.admin_set_password(text, text) to authenticated;

-- 2026-11-12 · 패치 6.6 — 꾸미기 값(deco), 남의 프로필 카드용 목록 함수 확장, 과자 나라 600라운드 제한 (사용자가 SQL Editor에서 실행. 실행 전에도 게임은 동작: 칸이 없으면 빼고 보내고, 카드는 기본 모습으로 보임)
alter table public.leaderboard add column if not exists deco text;
alter table public.leaderboard drop constraint if exists leaderboard_deco_check;
alter table public.leaderboard add constraint leaderboard_deco_check check (deco is null or char_length(deco) <= 200);

alter table public.leaderboard drop constraint if exists leaderboard_candy_check;
alter table public.leaderboard add constraint leaderboard_candy_check
  check (candy_round between 0 and 600 and candy_stars between 0 and 1800 and candy_time between 0 and 86400);

drop function if exists public.leaderboard_top(int);
create function public.leaderboard_top(n int default 50)
returns table (rank bigint, nickname text, best_round int, stars int, score int, clears int, avg_time int, avatar int, is_me boolean, title text, deco text, total bigint, candy_round int, candy_rank bigint)
language sql stable security definer set search_path = public as $$
  with c as (
    select id, rank() over (order by candy_round desc, candy_stars desc, nullif(candy_time, 0) asc nulls last) as candy_rank
    from public.leaderboard where candy_round > 0
  )
  select r.rank, r.nickname, r.best_round, r.stars, r.score, r.clears, r.avg_time, r.avatar,
         coalesce(r.id = auth.uid(), false) as is_me, r.title, r.deco, r.total, r.candy_round, c.candy_rank
  from (select l.*, rank() over (order by l.best_round desc, l.stars desc, l.score desc) as rank, count(*) over () as total
        from public.leaderboard l) r
  left join c on c.id = r.id
  order by r.rank, r.updated_at
  limit greatest(1, least(coalesce(n, 50), 200));
$$;

drop function if exists public.leaderboard_players(int);
create function public.leaderboard_players(n int default 300)
returns table (rank bigint, nickname text, best_round int, stars int, score int, avatar int, is_me boolean, title text, deco text, total bigint, candy_round int, candy_rank bigint)
language sql stable security definer set search_path = public as $$
  with c as (
    select id, rank() over (order by candy_round desc, candy_stars desc, nullif(candy_time, 0) asc nulls last) as candy_rank
    from public.leaderboard where candy_round > 0
  )
  select r.rank, r.nickname, r.best_round, r.stars, r.score, r.avatar,
         coalesce(r.id = auth.uid(), false) as is_me, r.title, r.deco, r.total, r.candy_round, c.candy_rank
  from (select l.*, rank() over (order by l.best_round desc, l.stars desc, l.score desc) as rank, count(*) over () as total
        from public.leaderboard l) r
  left join c on c.id = r.id
  where coalesce(r.nickname, '') <> ''
  order by r.rank, r.updated_at
  limit greatest(1, least(coalesce(n, 300), 500));
$$;

drop function if exists public.leaderboard_candy_top(int);
create function public.leaderboard_candy_top(n int default 50)
returns table (rank bigint, nickname text, candy_round int, candy_stars int, candy_time int, avatar int, is_me boolean, title text, deco text, best_round int, stars int, score int, main_rank bigint, total bigint)
language sql stable security definer set search_path = public as $$
  with m as (
    select id, rank() over (order by best_round desc, stars desc, score desc) as main_rank, count(*) over () as total
    from public.leaderboard
  )
  select r.rank, r.nickname, r.candy_round, r.candy_stars, r.candy_time, r.avatar,
         coalesce(r.id = auth.uid(), false) as is_me, r.title, r.deco, r.best_round, r.stars, r.score, m.main_rank, m.total
  from (select l.*, rank() over (order by l.candy_round desc, l.candy_stars desc, nullif(l.candy_time, 0) asc nulls last) as rank
        from public.leaderboard l where l.candy_round > 0) r
  join m on m.id = r.id
  order by r.rank, r.updated_at
  limit greatest(1, least(coalesce(n, 50), 200));
$$;

grant execute on function public.leaderboard_top(int) to anon, authenticated;
grant execute on function public.leaderboard_players(int) to anon, authenticated;
grant execute on function public.leaderboard_candy_top(int) to anon, authenticated;


-- ===== 2026-12-07 실행 완료(Claude가 Supabase에 직접 적용, A-055) · 패치 8.2 코인 서버 관리(D-029) =====
-- 확인: wallet·coin_log 표(RLS 켜짐), wallet_get·wallet_add 함수(authenticated 실행 권한), 게스트 호출은 guest 거절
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


-- ===== 2026-12-10 실행 완료(Claude가 Supabase에 직접 적용, A-063) · 패치 8.3 천국 900라운드 =====
-- 확인: leaderboard_best_round_check 0~900, leaderboard_stars_check 0~2700
-- 2026-12-10 · 패치 8.3 천국 900라운드 연장(A-062) — 랭킹 제한 넓힘(라운드 900, 별 900×3)
-- 실행 전에도 게임은 정상(721라운드 이상은 720·별 2160으로 맞춰 보냄)
alter table public.leaderboard drop constraint if exists leaderboard_best_round_check;
alter table public.leaderboard add constraint leaderboard_best_round_check check (best_round between 0 and 900);
alter table public.leaderboard drop constraint if exists leaderboard_stars_check;
alter table public.leaderboard add constraint leaderboard_stars_check check (stars between 0 and 2700);


-- ===== 2026-12-10 패치 8.4 (A-068·A-069): 14일 안 한 사람 숨김·운영진 정리 함수 — Claude가 apply_migration으로 실행 =====
-- 패치 8.4 (A-068·A-069): 14일 넘게 안 한 사람 랭킹·지도에서 숨김 + 운영진 '안 하는 사람' 목록·정리
-- 활동 시각 = greatest(leaderboard.updated_at, presence.last_seen). 나 자신은 항상 보임.

create or replace function public._lb_live(p_days int default 14)
returns setof public.leaderboard language sql stable security definer set search_path to 'public' as $$
  select l.* from public.leaderboard l left join public.presence p on p.id = l.id
  where greatest(l.updated_at, p.last_seen) > now() - make_interval(days => p_days) or l.id = auth.uid();
$$;
revoke all on function public._lb_live(int) from public, anon, authenticated;

create or replace function public.leaderboard_top(n integer default 50)
 returns table(rank bigint, nickname text, best_round integer, stars integer, score integer, clears integer, avg_time integer, avatar integer, is_me boolean, title text, deco text, total bigint, candy_round integer, candy_rank bigint)
 language sql stable security definer set search_path to 'public' as $$
  with a as (select * from public._lb_live(14)),
  c as (select id, rank() over (order by candy_round desc, candy_stars desc, nullif(candy_time, 0) asc nulls last) as candy_rank from a where candy_round > 0)
  select r.rank, r.nickname, r.best_round, r.stars, r.score, r.clears, r.avg_time, r.avatar,
         coalesce(r.id = auth.uid(), false), r.title, r.deco, r.total, r.candy_round, c.candy_rank
  from (select a.*, rank() over (order by a.best_round desc, a.stars desc, a.score desc) as rank, count(*) over () as total from a) r
  left join c on c.id = r.id
  order by r.rank, r.updated_at
  limit greatest(1, least(coalesce(n, 50), 200));
$$;

create or replace function public.leaderboard_me()
 returns table(rank bigint, total bigint, nickname text, best_round integer, stars integer, score integer, clears integer, avg_time integer, avatar integer)
 language sql stable security definer set search_path to 'public' as $$
  with a as (select * from public._lb_live(14))
  select r.rank, (select count(*) from a), r.nickname, r.best_round, r.stars, r.score, r.clears, r.avg_time, r.avatar
  from (select a.*, rank() over (order by a.best_round desc, a.stars desc, a.score desc) as rank from a) r
  where r.id = auth.uid();
$$;

create or replace function public.leaderboard_players(n integer default 300)
 returns table(rank bigint, nickname text, best_round integer, stars integer, score integer, avatar integer, is_me boolean, title text, deco text, total bigint, candy_round integer, candy_rank bigint)
 language sql stable security definer set search_path to 'public' as $$
  with a as (select * from public._lb_live(14)),
  c as (select id, rank() over (order by candy_round desc, candy_stars desc, nullif(candy_time, 0) asc nulls last) as candy_rank from a where candy_round > 0)
  select r.rank, r.nickname, r.best_round, r.stars, r.score, r.avatar,
         coalesce(r.id = auth.uid(), false), r.title, r.deco, r.total, r.candy_round, c.candy_rank
  from (select a.*, rank() over (order by a.best_round desc, a.stars desc, a.score desc) as rank, count(*) over () as total from a) r
  left join c on c.id = r.id
  where coalesce(r.nickname, '') <> ''
  order by r.rank, r.updated_at
  limit greatest(1, least(coalesce(n, 300), 500));
$$;

create or replace function public.leaderboard_candy_top(n integer default 50)
 returns table(rank bigint, nickname text, candy_round integer, candy_stars integer, candy_time integer, avatar integer, is_me boolean, title text, deco text, best_round integer, stars integer, score integer, main_rank bigint, total bigint)
 language sql stable security definer set search_path to 'public' as $$
  with a as (select * from public._lb_live(14)),
  m as (select id, rank() over (order by best_round desc, stars desc, score desc) as main_rank, count(*) over () as total from a)
  select r.rank, r.nickname, r.candy_round, r.candy_stars, r.candy_time, r.avatar,
         coalesce(r.id = auth.uid(), false), r.title, r.deco, r.best_round, r.stars, r.score, m.main_rank, m.total
  from (select a.*, rank() over (order by a.candy_round desc, a.candy_stars desc, nullif(a.candy_time, 0) asc nulls last) as rank from a where a.candy_round > 0) r
  join m on m.id = r.id
  order by r.rank, r.updated_at
  limit greatest(1, least(coalesce(n, 50), 200));
$$;

create or replace function public.leaderboard_candy_me()
 returns table(rank bigint, total bigint, nickname text, candy_round integer, candy_stars integer, candy_time integer)
 language sql stable security definer set search_path to 'public' as $$
  select r.rank, r.total, r.nickname, r.candy_round, r.candy_stars, r.candy_time
  from (select a.*, rank() over (order by a.candy_round desc, a.candy_stars desc, nullif(a.candy_time, 0) asc nulls last) as rank,
               count(*) over () as total
        from public._lb_live(14) a where a.candy_round > 0) r
  where r.id = auth.uid();
$$;

-- 운영진: 안 하는 사람 목록 (마지막 활동 = 로그인·랭킹·진행·접속·지갑·가입 중 가장 늦은 것)
create or replace function public._idle_list(p_days int)
returns table(id uuid, nickname text, account text, best_round integer, last_at timestamptz, is_guest boolean)
language sql stable security definer set search_path to 'public' as $$
  select u.id, coalesce(nullif(l.nickname, ''), nullif(p.nickname, ''), ''),
         case when coalesce(u.is_anonymous, false) then '' when u.email like '%@teullin.game' then split_part(u.email, '@', 1) else lower(coalesce(u.email, '')) end,
         coalesce(l.best_round, 0),
         greatest(u.last_sign_in_at, u.created_at, l.updated_at, g.updated_at, p.last_seen, w.updated_at),
         coalesce(u.is_anonymous, false)
  from auth.users u
  left join public.leaderboard l on l.id = u.id
  left join public.progress g on g.id = u.id
  left join public.presence p on p.id = u.id
  left join public.wallet w on w.user_id = u.id
  where lower(coalesce(u.email, '')) not in ('yjeeeee0510@teullin.game', 'dhsb1234@teullin.game', 'yjeeeee0510@gmail.com')
    and greatest(u.last_sign_in_at, u.created_at, l.updated_at, g.updated_at, p.last_seen, w.updated_at) < now() - make_interval(days => greatest(coalesce(p_days, 14), 14));
$$;
revoke all on function public._idle_list(int) from public, anon, authenticated;

create or replace function public.admin_idle_users(p_days int default 14)
returns table(id uuid, nickname text, account text, best_round integer, last_at timestamptz, is_guest boolean)
language plpgsql stable security definer set search_path to 'public' as $$
begin
  if not public._mail_is_admin() then raise exception 'not_admin' using errcode = '42501'; end if;
  return query select * from public._idle_list(p_days) i order by i.last_at asc;
end $$;

-- 운영진: 고른 사람 지우기 (14일 넘게 안 한 사람만, 운영진 제외 — 나머지 표는 auth.users 삭제 시 cascade)
create or replace function public.admin_delete_users(p_ids uuid[])
returns integer language plpgsql security definer set search_path to 'public' as $$
declare n integer;
begin
  if not public._mail_is_admin() then raise exception 'not_admin' using errcode = '42501'; end if;
  delete from auth.users u where u.id = any(p_ids) and u.id in (select i.id from public._idle_list(14) i);
  get diagnostics n = row_count;
  return n;
end $$;
revoke all on function public.admin_idle_users(int) from public, anon;
revoke all on function public.admin_delete_users(uuid[]) from public, anon;
grant execute on function public.admin_idle_users(int) to authenticated;
grant execute on function public.admin_delete_users(uuid[]) to authenticated;
