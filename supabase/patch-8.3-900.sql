-- 2026-12-10 · 패치 8.3 천국 900라운드 연장(A-062) — 랭킹 제한 넓힘(라운드 900, 별 900×3)
-- 실행 전에도 게임은 정상(721라운드 이상은 720·별 2160으로 맞춰 보냄)
alter table public.leaderboard drop constraint if exists leaderboard_best_round_check;
alter table public.leaderboard add constraint leaderboard_best_round_check check (best_round between 0 and 900);
alter table public.leaderboard drop constraint if exists leaderboard_stars_check;
alter table public.leaderboard add constraint leaderboard_stars_check check (stars between 0 and 2700);
