-- Add a server-enforced registration cutoff.
-- Existing events use their start time as the cutoff unless an organizer
-- later sets a different registration_deadline through a future UI update.
alter table public.events
  add column if not exists registration_deadline timestamptz;

update public.events
set registration_deadline = start_date
where registration_deadline is null;

alter table public.events
  alter column registration_deadline set not null;

create or replace function public.set_event_registration_deadline()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  if new.registration_deadline is null then
    new.registration_deadline := new.start_date;
  end if;
  return new;
end
$$;

drop trigger if exists events_set_registration_deadline on public.events;
create trigger events_set_registration_deadline
before insert or update of start_date, registration_deadline
on public.events
for each row
execute function public.set_event_registration_deadline();

-- Recreate the registration RPC with a deadline check performed on the server.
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

  -- Lock event row so concurrent registrations cannot oversell capacity.
  select * into ev from public.events where event_id = p_event_id for update;
  if not found
     or ev.status <> 'published'
     or now() >= ev.registration_deadline then
    return;
  end if;

  if exists (
    select 1 from public.registrations
    where event_id = p_event_id
      and user_id = me
      and status <> 'cancelled'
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
