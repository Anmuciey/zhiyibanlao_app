-- 智忆伴老：每日用药提醒与家属协助
-- 在现有家属同步 SQL 已部署的 Supabase 项目中执行一次。

create table if not exists public.shared_medications (
  id text primary key,
  elder_id uuid not null references public.elder_accounts(id) on delete cascade,
  display_name text not null check (length(trim(display_name)) between 1 and 80),
  time_minutes integer not null check (time_minutes between 0 and 1439),
  is_enabled boolean not null default true,
  updated_at timestamptz not null default now()
);

create index if not exists shared_medications_elder_id_idx
  on public.shared_medications(elder_id);

alter table public.shared_medications enable row level security;
revoke all on table public.shared_medications from public, anon, authenticated;

create or replace function public.sync_medication(
  p_pairing_code text,
  p_id text,
  p_display_name text,
  p_time_minutes integer,
  p_is_enabled boolean,
  p_updated_at timestamptz
)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare target_id uuid;
begin
  select id into target_id from public.elder_accounts
  where pairing_code = upper(trim(p_pairing_code))
    and revoked_at is null and pairing_expires_at > now();
  if target_id is null then raise exception 'invalid_or_expired_pairing_code'; end if;
  if nullif(trim(p_display_name), '') is null then raise exception 'empty_medication_name'; end if;
  if p_time_minutes not between 0 and 1439 then raise exception 'invalid_medication_time'; end if;

  insert into public.shared_medications(
    id, elder_id, display_name, time_minutes, is_enabled, updated_at
  ) values (
    p_id, target_id, trim(p_display_name), p_time_minutes, p_is_enabled, p_updated_at
  )
  on conflict (id) do update set
    display_name = excluded.display_name,
    time_minutes = excluded.time_minutes,
    is_enabled = excluded.is_enabled,
    updated_at = excluded.updated_at
  where public.shared_medications.elder_id = excluded.elder_id
    and excluded.updated_at >= public.shared_medications.updated_at;
  return jsonb_build_object('id', p_id);
end;
$$;

create or replace function public.family_save_medication(
  p_pairing_code text,
  p_id text,
  p_display_name text,
  p_time_minutes integer,
  p_is_enabled boolean
)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare target_id uuid;
begin
  select id into target_id from public.elder_accounts
  where pairing_code = upper(trim(p_pairing_code))
    and revoked_at is null and pairing_expires_at > now();
  if target_id is null then raise exception 'invalid_or_expired_pairing_code'; end if;
  if nullif(trim(p_display_name), '') is null then raise exception 'empty_medication_name'; end if;
  if p_time_minutes not between 0 and 1439 then raise exception 'invalid_medication_time'; end if;

  insert into public.shared_medications(
    id, elder_id, display_name, time_minutes, is_enabled, updated_at
  ) values (
    p_id, target_id, trim(p_display_name), p_time_minutes, p_is_enabled, now()
  )
  on conflict (id) do update set
    display_name = excluded.display_name,
    time_minutes = excluded.time_minutes,
    is_enabled = excluded.is_enabled,
    updated_at = now()
  where public.shared_medications.elder_id = target_id;
  return jsonb_build_object('id', p_id);
end;
$$;

create or replace function public.family_snapshot(p_pairing_code text)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare target public.elder_accounts;
begin
  select * into target from public.elder_accounts
  where pairing_code = upper(trim(p_pairing_code))
    and revoked_at is null and pairing_expires_at > now();
  if target.id is null then raise exception 'invalid_or_expired_pairing_code'; end if;
  return jsonb_build_object(
    'elder', jsonb_build_object('id', target.id, 'display_name', target.display_name),
    'reminders', coalesce((select jsonb_agg(to_jsonb(r) order by r.scheduled_at)
      from public.shared_reminders r where r.elder_id = target.id), '[]'::jsonb),
    'memories', coalesce((select jsonb_agg(to_jsonb(m) order by m.updated_at desc)
      from public.shared_memories m where m.elder_id = target.id and m.is_shared), '[]'::jsonb),
    'medications', coalesce((select jsonb_agg(to_jsonb(x) order by x.time_minutes)
      from public.shared_medications x where x.elder_id = target.id), '[]'::jsonb)
  );
end;
$$;

grant execute on function public.sync_medication(text, text, text, integer, boolean, timestamptz) to anon, authenticated;
grant execute on function public.family_save_medication(text, text, text, integer, boolean) to anon, authenticated;
grant execute on function public.family_snapshot(text) to anon, authenticated;
