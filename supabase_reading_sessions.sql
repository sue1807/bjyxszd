-- ============================================================
-- 五谷丰登 · 云端阅读打卡 & 阅读时长表（兼容后续 Kindle KOReader 导入）
-- 请在 Supabase 控制台 -> SQL Editor 中执行以下脚本
-- ============================================================

create table if not exists public.reading_sessions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  session_date date not null,
  book_name text not null default '',
  duration_minutes integer not null default 0 check (duration_minutes >= 0),
  pages_read integer not null default 0 check (pages_read >= 0),
  progress_pct integer check (progress_pct is null or (progress_pct >= 0 and progress_pct <= 100)),
  source text not null default 'manual', -- 'manual' | 'koreader' | 'timer'
  note text not null default '',
  external_key text, -- 预留：Kindle KOReader 导入时的幂等去重键
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- 常用查询索引（按用户 + 日期倒序）
create index if not exists idx_reading_sessions_user_date
  on public.reading_sessions (user_id, session_date desc);

-- 预留：Kindle 导入去重唯一索引
create unique index if not exists idx_reading_sessions_user_ext
  on public.reading_sessions (user_id, external_key)
  where external_key is not null;

-- 开启行级安全策略（RLS）
alter table public.reading_sessions enable row level security;

-- 仅允许用户读写自己的打卡与阅读时长数据
drop policy if exists "reading_sessions_select_own" on public.reading_sessions;
create policy "reading_sessions_select_own"
  on public.reading_sessions for select
  using (auth.uid() = user_id);

drop policy if exists "reading_sessions_insert_own" on public.reading_sessions;
create policy "reading_sessions_insert_own"
  on public.reading_sessions for insert
  with check (auth.uid() = user_id);

drop policy if exists "reading_sessions_update_own" on public.reading_sessions;
create policy "reading_sessions_update_own"
  on public.reading_sessions for update
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

drop policy if exists "reading_sessions_delete_own" on public.reading_sessions;
create policy "reading_sessions_delete_own"
  on public.reading_sessions for delete
  using (auth.uid() = user_id);
