create table if not exists public.edge_ai_rate_limits (
  device_hash text primary key,
  day_bucket date not null,
  minute_bucket timestamptz not null,
  daily_count integer not null default 0 check (daily_count >= 0),
  minute_count integer not null default 0 check (minute_count >= 0),
  updated_at timestamptz not null default now(),
  constraint edge_ai_device_hash_format
    check (device_hash ~ '^[0-9a-f]{64}$')
);

alter table public.edge_ai_rate_limits enable row level security;
revoke all on table public.edge_ai_rate_limits from public, anon, authenticated;

create or replace function public.consume_edge_ai_quota(
  p_device_hash text,
  p_daily_limit integer default 50,
  p_minute_limit integer default 5
)
returns table (
  allowed boolean,
  daily_remaining integer,
  minute_remaining integer,
  retry_after_seconds integer
)
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_now timestamptz := clock_timestamp();
  v_day date := (clock_timestamp() at time zone 'Asia/Shanghai')::date;
  v_minute timestamptz := date_trunc('minute', clock_timestamp());
  v_row public.edge_ai_rate_limits%rowtype;
begin
  if p_device_hash is null
     or p_device_hash !~ '^[0-9a-f]{64}$'
     or p_daily_limit < 1
     or p_daily_limit > 500
     or p_minute_limit < 1
     or p_minute_limit > 20 then
    raise exception 'invalid_quota_request';
  end if;

  insert into public.edge_ai_rate_limits (
    device_hash,
    day_bucket,
    minute_bucket,
    daily_count,
    minute_count,
    updated_at
  ) values (
    p_device_hash,
    v_day,
    v_minute,
    0,
    0,
    v_now
  )
  on conflict (device_hash) do nothing;

  select *
    into v_row
    from public.edge_ai_rate_limits
   where device_hash = p_device_hash
   for update;

  if v_row.day_bucket <> v_day then
    v_row.day_bucket := v_day;
    v_row.daily_count := 0;
  end if;
  if v_row.minute_bucket <> v_minute then
    v_row.minute_bucket := v_minute;
    v_row.minute_count := 0;
  end if;

  if v_row.daily_count >= p_daily_limit then
    update public.edge_ai_rate_limits
       set day_bucket = v_row.day_bucket,
           minute_bucket = v_row.minute_bucket,
           daily_count = v_row.daily_count,
           minute_count = v_row.minute_count,
           updated_at = v_now
     where device_hash = p_device_hash;
    return query select
      false,
      0,
      greatest(0, p_minute_limit - v_row.minute_count),
      86400;
    return;
  end if;

  if v_row.minute_count >= p_minute_limit then
    update public.edge_ai_rate_limits
       set day_bucket = v_row.day_bucket,
           minute_bucket = v_row.minute_bucket,
           daily_count = v_row.daily_count,
           minute_count = v_row.minute_count,
           updated_at = v_now
     where device_hash = p_device_hash;
    return query select
      false,
      greatest(0, p_daily_limit - v_row.daily_count),
      0,
      60;
    return;
  end if;

  v_row.daily_count := v_row.daily_count + 1;
  v_row.minute_count := v_row.minute_count + 1;
  update public.edge_ai_rate_limits
     set day_bucket = v_row.day_bucket,
         minute_bucket = v_row.minute_bucket,
         daily_count = v_row.daily_count,
         minute_count = v_row.minute_count,
         updated_at = v_now
   where device_hash = p_device_hash;

  return query select
    true,
    greatest(0, p_daily_limit - v_row.daily_count),
    greatest(0, p_minute_limit - v_row.minute_count),
    0;
end;
$$;

revoke all on function public.consume_edge_ai_quota(text, integer, integer)
  from public, anon, authenticated;
grant execute on function public.consume_edge_ai_quota(text, integer, integer)
  to service_role;
