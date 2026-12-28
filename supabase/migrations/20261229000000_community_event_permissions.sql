-- Identity helper: maps the authenticated Firebase UID to the app's EVG ID.
-- Kept here as a prerequisite so this migration reports a clear dependency
-- and can run even if the initial helper was not created in this database.
create or replace function public.app_user_id()
returns text
language sql
stable
as $$
  select 'EVG-' || upper(auth.jwt() ->> 'sub')
$$;

-- Core event-host helper required by the permission functions below.
create or replace function public.is_event_host(p_event_id text)
returns boolean
language sql
stable
security definer
set search_path = public
as $eventgo_host$
  select exists (
    select 1
    from public.events e
    where e.event_id = p_event_id
      and e.host_user_id = public.app_user_id()
  );
$eventgo_host$;

-- Community roles grant scoped access to events owned by that community.
-- Owners/admins/sub-admins can view analytics and manage registrations;
-- moderators can scan tickets only. Event staff permissions remain supported.

create table if not exists public.community_member_roles (
  community_id text not null references public.communities(community_id) on delete cascade,
  user_id text not null references public.profiles(user_id) on delete cascade,
  role text not null default 'member'
    check (role in ('owner', 'admin', 'sub_admin', 'moderator', 'member')),
  assigned_by text references public.profiles(user_id) on delete set null,
  assigned_at timestamptz not null default now(),
  primary key (community_id, user_id),
  constraint community_member_roles_membership_fk
    foreign key (community_id, user_id)
    references public.community_members(community_id, user_id) on delete cascade
);

alter table public.community_member_roles
  add column if not exists assigned_by text;
alter table public.community_member_roles
  add column if not exists assigned_at timestamptz not null default now();

create unique index if not exists community_member_roles_community_user_uidx
  on public.community_member_roles (community_id, user_id);
create index if not exists community_member_roles_user_idx
  on public.community_member_roles (user_id, community_id);

-- Ensure community creators are always represented as owners, including
-- communities created before this migration.
insert into public.community_member_roles
  (community_id, user_id, role, assigned_by)
select c.community_id, c.creator_user_id, 'owner', c.creator_user_id
from public.communities c
on conflict (community_id, user_id) do update
set role = 'owner', assigned_by = excluded.assigned_by;

alter table public.community_member_roles enable row level security;
drop policy if exists community_roles_select_members on public.community_member_roles;
create policy community_roles_select_members on public.community_member_roles
  for select to authenticated
  using (
    exists (
      select 1 from public.community_members m
      where m.community_id = community_member_roles.community_id
        and m.user_id = public.app_user_id()
    )
  );

create or replace function public.community_role_for(
  p_community_id text,
  p_user_id text default public.app_user_id()
)
returns text
language sql stable security definer set search_path = public
as $$
  select case
    when c.creator_user_id = p_user_id then 'owner'
    else coalesce((
      select r.role from public.community_member_roles r
      where r.community_id = c.community_id and r.user_id = p_user_id
    ), 'member')
  end
  from public.communities c
  where c.community_id = p_community_id
$$;

create or replace function public.can_scan_tickets(p_event_id text)
returns boolean
language sql stable security definer set search_path = public
as $$
  select public.is_event_host(p_event_id)
    or exists (
      select 1
      from public.events e
      join public.community_members m on m.community_id = e.community_id
      join public.community_member_roles r
        on r.community_id = m.community_id and r.user_id = m.user_id
      where e.event_id = p_event_id
        and m.user_id = public.app_user_id()
        and r.role in ('owner', 'admin', 'sub_admin', 'moderator')
    )
    or exists (
      select 1
      from public.event_user_roles r
      join public.staff_permissions p
        on p.event_id = r.event_id and p.user_id = r.user_id
      where r.event_id = p_event_id
        and r.user_id = public.app_user_id()
        and r.role = 'staff'
        and p.scan_tickets
    )
$$;

create or replace function public.can_view_event_analytics(p_event_id text)
returns boolean
language sql stable security definer set search_path = public
as $$
  select public.is_event_host(p_event_id)
    or exists (
      select 1
      from public.events e
      join public.community_members m on m.community_id = e.community_id
      join public.community_member_roles r
        on r.community_id = m.community_id and r.user_id = m.user_id
      where e.event_id = p_event_id
        and m.user_id = public.app_user_id()
        and r.role in ('owner', 'admin', 'sub_admin')
    )
    or exists (
      select 1
      from public.event_user_roles r
      join public.staff_permissions p
        on p.event_id = r.event_id and p.user_id = r.user_id
      where r.event_id = p_event_id
        and r.user_id = public.app_user_id()
        and r.role = 'staff'
        and (p.view_analytics or p.manage_registrations)
    )
$$;

create or replace function public.can_manage_event_registrations(p_event_id text)
returns boolean
language sql stable security definer set search_path = public
as $$
  select public.is_event_host(p_event_id)
    or exists (
      select 1
      from public.events e
      join public.community_members m on m.community_id = e.community_id
      join public.community_member_roles r
        on r.community_id = m.community_id and r.user_id = m.user_id
      where e.event_id = p_event_id
        and m.user_id = public.app_user_id()
        and r.role in ('owner', 'admin', 'sub_admin')
    )
    or exists (
      select 1
      from public.event_user_roles r
      join public.staff_permissions p
        on p.event_id = r.event_id and p.user_id = r.user_id
      where r.event_id = p_event_id
        and r.user_id = public.app_user_id()
        and r.role = 'staff'
        and p.manage_registrations
    )
$$;

-- Check authorization before looking up the ticket, preventing ticket-ID probing.
create or replace function public.check_in_ticket(
  p_ticket_id text,
  p_event_id text
)
returns boolean
language plpgsql security definer set search_path = public
as $$
declare
  me text := public._require_user();
  tk public.tickets%rowtype;
  ev public.events%rowtype;
begin
  if btrim(coalesce(p_ticket_id, '')) = ''
     or btrim(coalesce(p_event_id, '')) = '' then
    return false;
  end if;

  if not public.can_scan_tickets(p_event_id) then
    raise exception 'You are not allowed to scan tickets for this event.';
  end if;

  select * into tk
  from public.tickets
  where ticket_id = p_ticket_id and event_id = p_event_id
  for update;

  if not found or tk.is_used then
    return false;
  end if;

  update public.registrations
     set status = 'checkedIn'
   where registration_id = tk.registration_id
     and event_id = p_event_id
     and user_id = tk.user_id
     and status = 'registered';

  if not found then
    return false;
  end if;

  update public.tickets
     set is_used = true
   where ticket_id = p_ticket_id and event_id = p_event_id;

  select * into ev from public.events where event_id = p_event_id;
  if found then
    insert into public.notifications
      (notification_id, user_id, actor_user_id, event_id, title, message, type)
    values
      (public._new_id('NOT'), ev.host_user_id, me, p_event_id,
       'Ticket Checked In',
       'An attendee has checked in for ' || ev.title || '.',
       'ticketCheckedIn');
  end if;

  return true;
end
$$;

-- Independent events are supported by the Flutter event creator.
alter table public.events alter column community_id drop not null;

drop policy if exists events_insert on public.events;
create policy events_insert on public.events
  for insert to authenticated
  with check (
    host_user_id = public.app_user_id()
    and status = 'draft'
    and (community_id is null or public.is_community_creator(community_id))
  );

drop policy if exists events_update on public.events;
create policy events_update on public.events
  for update to authenticated
  using (host_user_id = public.app_user_id())
  with check (
    host_user_id = public.app_user_id()
    and (community_id is null or public.is_community_creator(community_id))
  );

-- Cancelled registrations no longer grant access to private event details.
create or replace function public.has_registration(p_event_id text)
returns boolean
language sql stable security definer set search_path = public
as $$
  select exists (
    select 1 from public.registrations g
    where g.event_id = p_event_id
      and g.user_id = public.app_user_id()
      and g.status <> 'cancelled'
  )
$$;

-- Keep public capacity counts available, but hide check-in analytics from
-- users who do not have analytics/registration permissions.
create or replace function public.event_attendance_counts(p_event_id text)
returns table (registered integer, checked_in integer)
language sql stable security definer set search_path = public
as $$
  select
    count(*) filter (where r.status <> 'cancelled')::integer,
    case when public.can_view_event_analytics(p_event_id)
      then count(*) filter (where r.status = 'checkedIn')::integer
      else 0
    end
  from public.registrations r
  where r.event_id = p_event_id
$$;

-- Respect event visibility in the database, not only in discovery UI.
-- Public events are discoverable by signed-in users; community events are
-- visible only to members; private events remain host/staff/registered-only.
alter table public.events
  add column if not exists visibility text not null default 'public';

drop policy if exists events_select on public.events;
create policy events_select on public.events
  for select to authenticated
  using (
    host_user_id = public.app_user_id()
    or public.is_event_staff(event_id)
    or public.has_registration(event_id)
    or public.can_scan_tickets(event_id)
    or public.can_view_event_analytics(event_id)
    or (
      status = 'published'
      and (
        visibility = 'public'
        or (
          visibility = 'community'
          and community_id is not null
          and exists (
            select 1 from public.community_members m
            where m.community_id = events.community_id
              and m.user_id = public.app_user_id()
          )
        )
      )
    )
  );

-- Enforce event visibility inside the SECURITY DEFINER registration RPC.
-- RLS alone is insufficient because the RPC intentionally bypasses table RLS.
create or replace function public.register_for_event(
  p_registration_id text,
  p_event_id text,
  p_attendee_name text,
  p_attendee_email text
)
returns setof public.registrations
language plpgsql security definer set search_path = public
as $$
declare
  me text := public._require_user();
  ev public.events%rowtype;
  active integer;
  reg public.registrations%rowtype;
begin
  if btrim(coalesce(p_event_id, '')) = ''
     or btrim(coalesce(p_attendee_name, '')) = ''
     or btrim(coalesce(p_attendee_email, '')) = '' then
    return;
  end if;

  select * into ev from public.events where event_id = p_event_id for update;
  if not found
     or ev.status <> 'published'
     or now() >= ev.registration_deadline then
    return;
  end if;

  if ev.visibility = 'community'
     and not exists (
       select 1 from public.community_members m
       where m.community_id = ev.community_id and m.user_id = me
     ) then
    return;
  end if;

  if ev.visibility = 'private'
     and not public.is_event_host(p_event_id)
     and not public.is_event_staff(p_event_id) then
    return;
  end if;

  if exists (
    select 1 from public.registrations
    where event_id = p_event_id and user_id = me and status <> 'cancelled'
  ) then
    return;
  end if;

  select count(*) into active
  from public.registrations
  where event_id = p_event_id and status <> 'cancelled';

  if active >= ev.capacity then
    return;
  end if;

  insert into public.registrations
    (registration_id, event_id, user_id, attendee_name, attendee_email)
  values
    (p_registration_id, p_event_id, me, btrim(p_attendee_name), btrim(p_attendee_email))
  returning * into reg;

  insert into public.notifications
    (notification_id, user_id, actor_user_id, event_id, title, message, type)
  values
    (public._new_id('NOT'), me, me, p_event_id, 'Registration Confirmed',
     'You have successfully registered for ' || ev.title || '.',
     'registrationConfirmed');

  return next reg;
end
$$;

-- A scanner does not need attendee PII. Only owners and users explicitly
-- allowed to manage registrations or view analytics can read event rosters.
drop policy if exists registrations_select on public.registrations;
create policy registrations_select on public.registrations
  for select to authenticated
  using (
    user_id = public.app_user_id()
    or public.can_manage_event_registrations(event_id)
    or public.can_view_event_analytics(event_id)
  );

drop policy if exists tickets_select on public.tickets;
create policy tickets_select on public.tickets
  for select to authenticated
  using (
    user_id = public.app_user_id()
    or public.is_event_host(event_id)
    or public.can_manage_event_registrations(event_id)
  );

grant execute on function public.community_role_for(text, text) to authenticated;
grant execute on function public.can_scan_tickets(text) to authenticated;
grant execute on function public.can_view_event_analytics(text) to authenticated;
grant execute on function public.can_manage_event_registrations(text) to authenticated;
grant execute on function public.check_in_ticket(text, text) to authenticated;
grant execute on function public.register_for_event(text, text, text, text) to authenticated;

-- Add required tables to Supabase Realtime only when the publication exists
-- and the table is not already part of it.
do $$
begin
  if exists (
    select 1
    from pg_publication
    where pubname = 'supabase_realtime'
  ) then
    if not exists (
      select 1
      from pg_publication_tables
      where pubname = 'supabase_realtime'
        and schemaname = 'public'
        and tablename = 'events'
    ) then
      alter publication supabase_realtime add table public.events;
    end if;

    if not exists (
      select 1
      from pg_publication_tables
      where pubname = 'supabase_realtime'
        and schemaname = 'public'
        and tablename = 'registrations'
    ) then
      alter publication supabase_realtime add table public.registrations;
    end if;

    if not exists (
      select 1
      from pg_publication_tables
      where pubname = 'supabase_realtime'
        and schemaname = 'public'
        and tablename = 'communities'
    ) then
      alter publication supabase_realtime add table public.communities;
    end if;

    if not exists (
      select 1
      from pg_publication_tables
      where pubname = 'supabase_realtime'
        and schemaname = 'public'
        and tablename = 'community_members'
    ) then
      alter publication supabase_realtime add table public.community_members;
    end if;

    if not exists (
      select 1
      from pg_publication_tables
      where pubname = 'supabase_realtime'
        and schemaname = 'public'
        and tablename = 'community_member_roles'
    ) then
      alter publication supabase_realtime add table public.community_member_roles;
    end if;
  end if;
end;
$$;
