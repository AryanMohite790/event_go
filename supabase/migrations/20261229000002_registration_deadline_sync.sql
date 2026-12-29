-- Repair stale registration cutoffs and keep the default cutoff aligned with event start.
-- The app does not yet expose a separate organizer cutoff, so the event start is
-- the supported default deadline.
update public.events
set registration_deadline = start_date
where registration_deadline is null
   or registration_deadline < start_date;

create or replace function public.set_event_registration_deadline()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  if new.registration_deadline is null then
    new.registration_deadline := new.start_date;
  elsif tg_op = 'UPDATE'
        and new.start_date is distinct from old.start_date
        and new.registration_deadline is not distinct from old.registration_deadline then
    -- When the organizer changes the event date without explicitly changing
    -- the cutoff, move the cutoff with the event date.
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
