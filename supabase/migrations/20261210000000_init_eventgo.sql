-- =====================================================================
-- Event.Go  -  Supabase schema
-- Auth is Firebase (Supabase "Third-party Auth"). Every request carries the
-- Firebase ID token, so auth.jwt() ->> 'sub' is the Firebase UID.
--
-- The app's user id ("EVG ID") is derived from the Firebase UID:
--     'EVG-' || upper(firebase_uid)
-- so it can be verified server-side and can never be spoofed by the client.
-- =====================================================================

-- ---------------------------------------------------------------------
-- Identity helper
-- ---------------------------------------------------------------------
create or replace function public.app_user_id()
returns text
language sql
stable
as $$
  select 'EVG-' || upper(auth.jwt() ->> 'sub')
$$;

-- ---------------------------------------------------------------------
-- Tables
-- ---------------------------------------------------------------------
create table public.profiles (
  user_id     text primary key,               -- EVG ID
  name        text not null default '',
  email       text not null default '',
  phone       text not null default '',
  image_path  text not null default '',       -- local device path (see README)
  created_at  timestamptz not null default now()
);

create table public.communities (
  community_id     text primary key,
  creator_user_id  text not null,
  name             text not null check (length(btrim(name)) > 0),
  description      text not null default '',
  category         text not null default '',
  created_at       timestamptz not null default now()
);
create index communities_creator_idx on public.communities (creator_user_id);

create table public.community_members (
  community_id  text not null references public.communities (community_id) on delete cascade,
  user_id       text not null,
  joined_at     timestamptz not null default now(),
  primary key (community_id, user_id)
);
create index community_members_user_idx on public.community_members (user_id);

create table public.events (
  event_id      text primary key,
  community_id  text not null references public.communities (community_id) on delete cascade,
  host_user_id  text not null,
  title         text not null check (length(btrim(title)) > 0),
  description   text not null default '',
  category      text not null default '',
  venue         text not null default '',
  start_date    timestamptz not null,
  end_date      timestamptz not null,
  capacity      integer not null check (capacity > 0),
  status        text not null default 'draft'
                check (status in ('draft', 'published', 'cancelled', 'completed')),
  created_at    timestamptz not null default now(),
  check (start_date <= end_date)
);
create index events_host_idx      on public.events (host_user_id);
create index events_community_idx on public.events (community_id);
create index events_status_idx    on public.events (status);

create table public.registrations (
  registration_id  text primary key,
  event_id         text not null references public.events (event_id) on delete cascade,
  user_id          text not null,
  attendee_name    text not null,
  attendee_email   text not null,
  registered_at    timestamptz not null default now(),
  status           text not null default 'registered'
                   check (status in ('registered', 'cancelled', 'checkedIn'))
);
create index registrations_event_idx on public.registrations (event_id);
create index registrations_user_idx  on public.registrations (user_id);
-- one live registration per user per event
create unique index registrations_one_active_per_user
  on public.registrations (event_id, user_id)
  where status <> 'cancelled';

create table public.tickets (
  ticket_id        text primary key,
  registration_id  text not null references public.registrations (registration_id) on delete cascade,
  event_id         text not null references public.events (event_id) on delete cascade,
  user_id          text not null,
  attendee_name    text not null,
  qr_code_data     text not null,
  issued_at        timestamptz not null default now(),
  is_used          boolean not null default false
);
create index tickets_user_idx  on public.tickets (user_id);
create index tickets_event_idx on public.tickets (event_id);
create index tickets_reg_idx   on public.tickets (registration_id);

create table public.notifications (
  notification_id  text primary key,
  user_id          text not null,
  actor_user_id    text,
  event_id         text,
  title            text not null,
  message          text not null default '',
  type             text not null default 'general'
                   check (type in ('eventPublished', 'registrationConfirmed',
                                   'staffInvitation', 'ticketCheckedIn', 'general')),
  created_at       timestamptz not null default now(),
  is_read          boolean not null default false
);
create index notifications_user_idx on public.notifications (user_id, created_at desc);

create table public.staff_invitations (
  invitation_id    text primary key,
  event_id         text not null references public.events (event_id) on delete cascade,
  host_user_id     text not null,
  invited_user_id  text not null,
  status           text not null default 'pending'
                   check (status in ('pending', 'accepted', 'rejected', 'cancelled')),
  created_at       timestamptz not null default now()
);
create index staff_invitations_event_idx   on public.staff_invitations (event_id);
create index staff_invitations_invited_idx on public.staff_invitations (invited_user_id);
create unique index staff_invitations_one_pending
  on public.staff_invitations (event_id, invited_user_id)
  where status = 'pending';

create table public.event_user_roles (
  event_id  text not null references public.events (event_id) on delete cascade,
  user_id   text not null,
  role      text not null check (role in ('host', 'staff', 'attendee')),
  primary key (event_id, user_id)
);
create index event_user_roles_user_idx on public.event_user_roles (user_id);

create table public.staff_permissions (
  event_id             text not null references public.events (event_id) on delete cascade,
  user_id              text not null,
  manage_registrations boolean not null default false,
  scan_tickets         boolean not null default false,
  send_notifications   boolean not null default false,
  edit_event_details   boolean not null default false,
  view_analytics       boolean not null default false,
  manage_other_staff   boolean not null default false,
  primary key (event_id, user_id)
);

-- ---------------------------------------------------------------------
-- Access helpers (SECURITY DEFINER so policies never recurse into RLS)
-- ---------------------------------------------------------------------
create or replace function public.is_event_host(p_event_id text)
returns boolean
language sql stable security definer set search_path = public
as $$
  select exists (
    select 1 from public.events e
    where e.event_id = p_event_id and e.host_user_id = public.app_user_id()
  )
$$;

create or replace function public.is_event_staff(p_event_id text)
returns boolean
language sql stable security definer set search_path = public
as $$
  select exists (
    select 1 from public.event_user_roles r
    where r.event_id = p_event_id
      and r.user_id = public.app_user_id()
      and r.role = 'staff'
  )
$$;

create or replace function public.can_scan_tickets(p_event_id text)
returns boolean
language sql stable security definer set search_path = public
as $$
  select public.is_event_host(p_event_id)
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

create or replace function public.has_registration(p_event_id text)
returns boolean
language sql stable security definer set search_path = public
as $$
  select exists (
    select 1 from public.registrations g
    where g.event_id = p_event_id and g.user_id = public.app_user_id()
  )
$$;

create or replace function public.is_community_creator(p_community_id text)
returns boolean
language sql stable security definer set search_path = public
as $$
  select exists (
    select 1 from public.communities c
    where c.community_id = p_community_id
      and c.creator_user_id = public.app_user_id()
  )
$$;

-- ---------------------------------------------------------------------
-- Triggers
-- ---------------------------------------------------------------------
-- The creator is always the first member of their community.
create or replace function public.add_creator_as_member()
returns trigger
language plpgsql security definer set search_path = public
as $$
begin
  insert into public.community_members (community_id, user_id)
  values (new.community_id, new.creator_user_id)
  on conflict do nothing;
  return new;
end
$$;

create trigger communities_add_creator
  after insert on public.communities
  for each row execute function public.add_creator_as_member();

-- Notify community members when an event goes from draft -> published.
create or replace function public.notify_event_published()
returns trigger
language plpgsql security definer set search_path = public
as $$
begin
  if old.status = 'draft' and new.status = 'published' then
    insert into public.notifications
      (notification_id, user_id, actor_user_id, event_id, title, message, type)
    select
      'NOT-' || (extract(epoch from clock_timestamp()) * 1000000)::bigint
             || '-' || substr(md5(random()::text || m.user_id), 1, 6),
      m.user_id,
      new.host_user_id,
      new.event_id,
      'New Event Published',
      new.title || ' has been published in your community.',
      'eventPublished'
    from public.community_members m
    where m.community_id = new.community_id
      and m.user_id <> new.host_user_id;
  end if;
  return new;
end
$$;

create trigger events_notify_published
  after update of status on public.events
  for each row execute function public.notify_event_published();

-- ---------------------------------------------------------------------
-- Row level security
-- ---------------------------------------------------------------------
alter table public.profiles          enable row level security;
alter table public.communities       enable row level security;
alter table public.community_members enable row level security;
alter table public.events            enable row level security;
alter table public.registrations     enable row level security;
alter table public.tickets           enable row level security;
alter table public.notifications     enable row level security;
alter table public.staff_invitations enable row level security;
alter table public.event_user_roles  enable row level security;
alter table public.staff_permissions enable row level security;

-- profiles: private to the owner (other users' names come from get_public_profiles)
create policy profiles_select_own on public.profiles
  for select to authenticated using (user_id = public.app_user_id());
create policy profiles_insert_own on public.profiles
  for insert to authenticated with check (user_id = public.app_user_id());
create policy profiles_update_own on public.profiles
  for update to authenticated
  using (user_id = public.app_user_id())
  with check (user_id = public.app_user_id());

-- communities: browsable by every signed-in user, managed by the creator
create policy communities_select on public.communities
  for select to authenticated using (true);
create policy communities_insert on public.communities
  for insert to authenticated with check (creator_user_id = public.app_user_id());
create policy communities_update on public.communities
  for update to authenticated
  using (creator_user_id = public.app_user_id())
  with check (creator_user_id = public.app_user_id());
create policy communities_delete on public.communities
  for delete to authenticated using (creator_user_id = public.app_user_id());

-- community_members: anyone can read; join/leave yourself; creator cannot leave
create policy members_select on public.community_members
  for select to authenticated using (true);
create policy members_join on public.community_members
  for insert to authenticated with check (user_id = public.app_user_id());
create policy members_leave on public.community_members
  for delete to authenticated
  using (user_id = public.app_user_id()
         and not public.is_community_creator(community_id));

-- events
create policy events_select on public.events
  for select to authenticated
  using (
    status = 'published'
    or host_user_id = public.app_user_id()
    or public.is_event_staff(event_id)
    or public.has_registration(event_id)
  );
create policy events_insert on public.events
  for insert to authenticated
  with check (
    host_user_id = public.app_user_id()
    and status = 'draft'
    and public.is_community_creator(community_id)
  );
create policy events_update on public.events
  for update to authenticated
  using (host_user_id = public.app_user_id())
  with check (host_user_id = public.app_user_id()
              and public.is_community_creator(community_id));
create policy events_delete on public.events
  for delete to authenticated using (host_user_id = public.app_user_id());

-- registrations: read-only from the client; writes go through RPCs below
create policy registrations_select on public.registrations
  for select to authenticated
  using (
    user_id = public.app_user_id()
    or public.is_event_host(event_id)
    or public.is_event_staff(event_id)
  );

-- tickets: read-only from the client
create policy tickets_select on public.tickets
  for select to authenticated
  using (
    user_id = public.app_user_id()
    or public.is_event_host(event_id)
    or public.is_event_staff(event_id)
  );

-- notifications: strictly personal
create policy notifications_select on public.notifications
  for select to authenticated using (user_id = public.app_user_id());
create policy notifications_insert_self on public.notifications
  for insert to authenticated
  with check (user_id = public.app_user_id());
create policy notifications_update on public.notifications
  for update to authenticated
  using (user_id = public.app_user_id())
  with check (user_id = public.app_user_id());
create policy notifications_delete on public.notifications
  for delete to authenticated using (user_id = public.app_user_id());

-- staff tables: read-only from the client
create policy invitations_select on public.staff_invitations
  for select to authenticated
  using (invited_user_id = public.app_user_id()
         or public.is_event_host(event_id));
create policy roles_select on public.event_user_roles
  for select to authenticated
  using (user_id = public.app_user_id() or public.is_event_host(event_id));
create policy permissions_select on public.staff_permissions
  for select to authenticated
  using (user_id = public.app_user_id() or public.is_event_host(event_id));

-- ---------------------------------------------------------------------
-- RPC functions (atomic, authorised server-side)
-- ---------------------------------------------------------------------
create or replace function public._new_id(prefix text)
returns text
language sql volatile
as $$
  select prefix || '-' || (extract(epoch from clock_timestamp()) * 1000000)::bigint
         || '-' || substr(md5(random()::text), 1, 6)
$$;

create or replace function public._require_user()
returns text
language plpgsql stable
as $$
declare me text := public.app_user_id();
begin
  if me is null then
    raise exception 'You must be signed in.' using errcode = '28000';
  end if;
  return me;
end
$$;

-- Register the caller for an event. Returns zero rows when the registration is
-- refused (event not published, already registered, event full, bad input).
create or replace function public.register_for_event(
  p_registration_id text,
  p_event_id        text,
  p_attendee_name   text,
  p_attendee_email  text
)
returns setof public.registrations
language plpgsql security definer set search_path = public
as $$
declare
  me     text := public._require_user();
  ev     public.events%rowtype;
  active integer;
  reg    public.registrations%rowtype;
begin
  if btrim(coalesce(p_event_id, '')) = ''
     or btrim(coalesce(p_attendee_name, '')) = ''
     or btrim(coalesce(p_attendee_email, '')) = '' then
    return;
  end if;

  -- lock the event row so concurrent sign-ups cannot oversell capacity
  select * into ev from public.events where event_id = p_event_id for update;
  if not found or ev.status <> 'published' then
    return;
  end if;

  if exists (select 1 from public.registrations
             where event_id = p_event_id and user_id = me and status <> 'cancelled') then
    return;
  end if;

  select count(*) into active from public.registrations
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

create or replace function public.cancel_registration(p_registration_id text)
returns boolean
language plpgsql security definer set search_path = public
as $$
declare me text := public._require_user();
begin
  update public.registrations
     set status = 'cancelled'
   where registration_id = p_registration_id
     and user_id = me
     and status = 'registered';
  return found;
end
$$;

-- Idempotent: returns the existing ticket if one was already issued.
create or replace function public.issue_ticket(p_registration_id text)
returns setof public.tickets
language plpgsql security definer set search_path = public
as $$
declare
  me  text := public._require_user();
  reg public.registrations%rowtype;
  tid text;
begin
  select * into reg from public.registrations where registration_id = p_registration_id;
  if not found or reg.user_id <> me then
    raise exception 'Registration not found.';
  end if;
  if reg.status = 'cancelled' then
    raise exception 'This registration has been cancelled.';
  end if;

  tid := 'TKT-' || reg.registration_id;
  insert into public.tickets
    (ticket_id, registration_id, event_id, user_id, attendee_name, qr_code_data)
  values
    (tid, reg.registration_id, reg.event_id, reg.user_id, reg.attendee_name, tid)
  on conflict (ticket_id) do nothing;

  return query select * from public.tickets where ticket_id = tid;
end
$$;

-- Scan a ticket. Allowed for the host, or staff holding the scan_tickets permission.
create or replace function public.check_in_ticket(p_ticket_id text, p_event_id text)
returns boolean
language plpgsql security definer set search_path = public
as $$
declare
  me   text := public._require_user();
  tk   public.tickets%rowtype;
  ev   public.events%rowtype;
begin
  select * into tk from public.tickets where ticket_id = p_ticket_id for update;
  if not found or tk.event_id <> p_event_id or tk.is_used then
    return false;
  end if;

  if not public.can_scan_tickets(p_event_id) then
    raise exception 'You are not allowed to scan tickets for this event.';
  end if;

  update public.registrations
     set status = 'checkedIn'
   where registration_id = tk.registration_id and status = 'registered';
  if not found then
    return false;
  end if;

  update public.tickets set is_used = true where ticket_id = p_ticket_id;

  select * into ev from public.events where event_id = p_event_id;
  if found then
    insert into public.notifications
      (notification_id, user_id, actor_user_id, event_id, title, message, type)
    values
      (public._new_id('NOT'), ev.host_user_id, me, p_event_id, 'Ticket Checked In',
       'An attendee has checked in for ' || ev.title || '.', 'ticketCheckedIn');
  end if;
  return true;
end
$$;

-- Counts are visible to everyone signed in (needed to show "spots left").
create or replace function public.event_attendance_counts(p_event_id text)
returns table (registered integer, checked_in integer)
language sql stable security definer set search_path = public
as $$
  select count(*) filter (where status <> 'cancelled')::integer,
         count(*) filter (where status = 'checkedIn')::integer
  from public.registrations
  where event_id = p_event_id
$$;

-- Name / avatar lookup for other users (no email or phone is exposed).
create or replace function public.get_public_profiles(p_user_ids text[])
returns table (user_id text, name text, image_path text)
language sql stable security definer set search_path = public
as $$
  select p.user_id, p.name, p.image_path
  from public.profiles p
  where p.user_id = any (p_user_ids)
    and public.app_user_id() is not null
$$;

create or replace function public.send_staff_invitation(
  p_invitation_id   text,
  p_event_id        text,
  p_invited_user_id text
)
returns void
language plpgsql security definer set search_path = public
as $$
declare
  me text := public._require_user();
  ev public.events%rowtype;
begin
  select * into ev from public.events where event_id = p_event_id;
  if not found or ev.host_user_id <> me then
    raise exception 'Only the event host can invite staff.';
  end if;
  if p_invited_user_id = me then
    raise exception 'You cannot invite yourself.';
  end if;
  if not exists (select 1 from public.profiles where user_id = p_invited_user_id) then
    raise exception 'No user found with that EVG ID.';
  end if;
  if exists (select 1 from public.event_user_roles
             where event_id = p_event_id and user_id = p_invited_user_id and role = 'staff') then
    raise exception 'This user is already staff for this event.';
  end if;
  if exists (select 1 from public.staff_invitations
             where event_id = p_event_id and invited_user_id = p_invited_user_id
               and status = 'pending') then
    raise exception 'Invitation already exists.';
  end if;
  if exists (select 1 from public.staff_invitations where invitation_id = p_invitation_id) then
    raise exception 'Invitation ID already exists.';
  end if;

  insert into public.staff_invitations
    (invitation_id, event_id, host_user_id, invited_user_id, status)
  values (p_invitation_id, p_event_id, me, p_invited_user_id, 'pending');

  insert into public.notifications
    (notification_id, user_id, actor_user_id, event_id, title, message, type)
  values
    (public._new_id('NOT'), p_invited_user_id, me, p_event_id, 'New Staff Invitation',
     'You have received a staff invitation for event ' || p_event_id || '.',
     'staffInvitation');
end
$$;

create or replace function public.respond_to_invitation(
  p_invitation_id text,
  p_accepted      boolean
)
returns void
language plpgsql security definer set search_path = public
as $$
declare
  me  text := public._require_user();
  inv public.staff_invitations%rowtype;
begin
  select * into inv from public.staff_invitations
   where invitation_id = p_invitation_id for update;
  if not found then
    raise exception 'Invitation not found.';
  end if;
  if inv.invited_user_id <> me then
    raise exception 'You cannot respond to this invitation.';
  end if;
  if inv.status <> 'pending' then
    raise exception 'Invitation is no longer pending.';
  end if;

  update public.staff_invitations
     set status = case when p_accepted then 'accepted' else 'rejected' end
   where invitation_id = p_invitation_id;

  if p_accepted then
    insert into public.event_user_roles (event_id, user_id, role)
    values (inv.event_id, me, 'staff')
    on conflict (event_id, user_id) do nothing;
  end if;
end
$$;

create or replace function public.assign_staff_permissions(
  p_event_id    text,
  p_user_id     text,
  p_permissions jsonb
)
returns void
language plpgsql security definer set search_path = public
as $$
begin
  perform public._require_user();
  if not public.is_event_host(p_event_id) then
    raise exception 'Only the event host can change staff permissions.';
  end if;
  if not exists (select 1 from public.event_user_roles
                 where event_id = p_event_id and user_id = p_user_id and role = 'staff') then
    raise exception 'User is not staff for this event.';
  end if;

  insert into public.staff_permissions
    (event_id, user_id, manage_registrations, scan_tickets, send_notifications,
     edit_event_details, view_analytics, manage_other_staff)
  values
    (p_event_id, p_user_id,
     coalesce((p_permissions ->> 'manageRegistrations')::boolean, false),
     coalesce((p_permissions ->> 'scanTickets')::boolean, false),
     coalesce((p_permissions ->> 'sendNotifications')::boolean, false),
     coalesce((p_permissions ->> 'editEventDetails')::boolean, false),
     coalesce((p_permissions ->> 'viewAnalytics')::boolean, false),
     coalesce((p_permissions ->> 'manageOtherStaff')::boolean, false))
  on conflict (event_id, user_id) do update set
    manage_registrations = excluded.manage_registrations,
    scan_tickets         = excluded.scan_tickets,
    send_notifications   = excluded.send_notifications,
    edit_event_details   = excluded.edit_event_details,
    view_analytics       = excluded.view_analytics,
    manage_other_staff   = excluded.manage_other_staff;
end
$$;

create or replace function public.remove_staff(p_event_id text, p_user_id text)
returns void
language plpgsql security definer set search_path = public
as $$
begin
  perform public._require_user();
  if not public.is_event_host(p_event_id) then
    raise exception 'Only the event host can remove staff.';
  end if;
  if not exists (select 1 from public.event_user_roles
                 where event_id = p_event_id and user_id = p_user_id and role = 'staff') then
    raise exception 'This user is not staff for this event.';
  end if;

  delete from public.event_user_roles where event_id = p_event_id and user_id = p_user_id;
  delete from public.staff_permissions where event_id = p_event_id and user_id = p_user_id;
  update public.staff_invitations
     set status = 'cancelled'
   where event_id = p_event_id and invited_user_id = p_user_id and status = 'accepted';
end
$$;

-- ---------------------------------------------------------------------
-- Privileges: signed-in users only, writes to sensitive tables via RPC only
-- ---------------------------------------------------------------------
revoke all on all tables    in schema public from anon;
revoke all on all functions in schema public from anon;
revoke all on all functions in schema public from public;

revoke insert, update, delete on
  public.registrations, public.tickets, public.staff_invitations,
  public.event_user_roles, public.staff_permissions
from authenticated;

grant select, insert, update, delete on
  public.profiles, public.communities, public.community_members,
  public.events, public.notifications
to authenticated;
grant select on
  public.registrations, public.tickets, public.staff_invitations,
  public.event_user_roles, public.staff_permissions
to authenticated;

grant execute on function
  public.app_user_id(),
  public.is_event_host(text),
  public.is_event_staff(text),
  public.can_scan_tickets(text),
  public.has_registration(text),
  public.is_community_creator(text),
  public.register_for_event(text, text, text, text),
  public.cancel_registration(text),
  public.issue_ticket(text),
  public.check_in_ticket(text, text),
  public.event_attendance_counts(text),
  public.get_public_profiles(text[]),
  public.send_staff_invitation(text, text, text),
  public.respond_to_invitation(text, boolean),
  public.assign_staff_permissions(text, text, jsonb),
  public.remove_staff(text, text)
to authenticated;
