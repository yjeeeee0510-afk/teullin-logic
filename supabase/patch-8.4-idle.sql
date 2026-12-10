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
