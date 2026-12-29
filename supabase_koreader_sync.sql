-- ============================================================
-- 五谷丰登 · Kindle KOReader 无线同步（令牌表 + 安全写入 RPC）
-- 请在 Supabase 控制台 -> SQL Editor 中执行以下脚本
-- ============================================================

-- 1. 每个用户的 Kindle 同步令牌表（避免在 Kindle 上保存账号密码）
create table if not exists public.koreader_sync_tokens (
  user_id uuid primary key references auth.users(id) on delete cascade,
  token text not null unique,
  created_at timestamptz not null default now(),
  last_synced_at timestamptz
);

alter table public.koreader_sync_tokens enable row level security;

drop policy if exists "koreader_sync_tokens_select_own" on public.koreader_sync_tokens;
create policy "koreader_sync_tokens_select_own"
  on public.koreader_sync_tokens for select
  using (auth.uid() = user_id);

drop policy if exists "koreader_sync_tokens_insert_own" on public.koreader_sync_tokens;
create policy "koreader_sync_tokens_insert_own"
  on public.koreader_sync_tokens for insert
  with check (auth.uid() = user_id);

drop policy if exists "koreader_sync_tokens_update_own" on public.koreader_sync_tokens;
create policy "koreader_sync_tokens_update_own"
  on public.koreader_sync_tokens for update
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

drop policy if exists "koreader_sync_tokens_delete_own" on public.koreader_sync_tokens;
create policy "koreader_sync_tokens_delete_own"
  on public.koreader_sync_tokens for delete
  using (auth.uid() = user_id);

-- 2. Kindle 端调用的安全同步 RPC（按 external_key 幂等去重，重复同步只更新最新时长）
create or replace function public.sync_koreader_sessions(
  p_token text,
  p_sessions jsonb
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_user_id uuid;
  v_item jsonb;
  v_date date;
  v_book text;
  v_mins integer;
  v_pages integer;
  v_ext_key text;
  v_synced integer := 0;
  v_now timestamptz := now();
begin
  if p_token is null or length(btrim(p_token)) < 16 then
    raise exception 'INVALID_SYNC_TOKEN' using errcode = '28000';
  end if;

  select user_id into v_user_id
  from public.koreader_sync_tokens
  where token = btrim(p_token)
  limit 1;

  if v_user_id is null then
    raise exception 'INVALID_SYNC_TOKEN' using errcode = '28000';
  end if;

  if p_sessions is null or jsonb_typeof(p_sessions) <> 'array' then
    raise exception 'INVALID_PAYLOAD' using errcode = '22023';
  end if;

  if jsonb_array_length(p_sessions) > 500 then
    raise exception 'BATCH_TOO_LARGE' using errcode = '22023';
  end if;

  for v_item in select * from jsonb_array_elements(p_sessions)
  loop
    begin
      v_date := (v_item->>'session_date')::date;
    exception when others then
      v_date := null;
    end;

    v_book := left(btrim(coalesce(v_item->>'book_name', '')), 200);
    v_ext_key := left(btrim(coalesce(v_item->>'external_key', '')), 200);

    begin
      v_mins := greatest(0, least(1440, coalesce((v_item->>'duration_minutes')::integer, 0)));
    exception when others then
      v_mins := 0;
    end;

    begin
      v_pages := greatest(0, least(50000, coalesce((v_item->>'pages_read')::integer, 0)));
    exception when others then
      v_pages := 0;
    end;

    if v_date is null or v_ext_key = '' or (v_mins = 0 and v_pages = 0) then
      continue;
    end if;

    insert into public.reading_sessions (
      user_id,
      session_date,
      book_name,
      duration_minutes,
      pages_read,
      source,
      note,
      external_key,
      updated_at
    ) values (
      v_user_id,
      v_date,
      v_book,
      v_mins,
      v_pages,
      'koreader',
      '',
      v_ext_key,
      v_now
    )
    on conflict (user_id, external_key) where external_key is not null
    do update set
      session_date = excluded.session_date,
      book_name = excluded.book_name,
      duration_minutes = excluded.duration_minutes,
      pages_read = excluded.pages_read,
      updated_at = v_now;

    v_synced := v_synced + 1;
  end loop;

  update public.koreader_sync_tokens
  set last_synced_at = v_now
  where user_id = v_user_id;

  return jsonb_build_object(
    'ok', true,
    'synced', v_synced,
    'synced_at', v_now
  );
end;
$$;

revoke all on function public.sync_koreader_sessions(text, jsonb) from public;
grant execute on function public.sync_koreader_sessions(text, jsonb) to anon, authenticated;
