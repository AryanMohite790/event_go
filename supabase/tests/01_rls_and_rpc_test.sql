-- Run on plain Postgres after 00_mock_supabase.sql and the migration:
--   psql -v ON_ERROR_STOP=1 -d egtest -f 01_rls_and_rpc_test.sql
-- Every check raises an exception on failure, so a clean run == all passed.

create schema if not exists t;

create or replace function t.login(sub text) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    json_build_object('sub', sub, 'role', 'authenticated')::text, false);
  execute 'set role authenticated';
end $$;

create or replace function t.anon() returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims', '', false);
  execute 'set role anon';
end $$;

create or replace function t.root() returns void language plpgsql as $$
begin
  execute 'reset role';
end $$;

create or replace function t.ok(cond boolean, name text) returns void language plpgsql as $$
begin
  if cond is distinct from true then
    raise exception 'FAILED: %', name;
  end if;
  raise notice 'ok - %', name;
end $$;

-- Runs a statement and returns the error message ('' when it succeeded).
create or replace function t.err(stmt text) returns text language plpgsql as $$
begin
  execute stmt;
  return '';
exception when others then
  return sqlerrm;
end $$;

grant usage on schema t to anon, authenticated;
grant execute on all functions in schema t to anon, authenticated;

-- Users: hostA, bob (attendee), carol (attendee), sam (staff-to-be)
-- App ids are 'EVG-' || upper(uid)
do $$
declare n int; r text; v boolean; c int;
begin
  ---------------------------------------------------------------- profiles
  perform t.login('hostA');
  insert into profiles (user_id, name, email) values ('EVG-HOSTA', 'Host A', 'h@x.com');
  perform t.ok(t.err($q$insert into profiles (user_id, name) values ('EVG-BOB','spoof')$q$) <> '',
               'cannot create a profile for another user');
  perform t.login('bob');
  insert into profiles (user_id, name, email) values ('EVG-BOB', 'Bob', 'b@x.com');
  perform t.login('carol');
  insert into profiles (user_id, name, email) values ('EVG-CAROL', 'Carol', 'c@x.com');
  perform t.login('sam');
  insert into profiles (user_id, name, email) values ('EVG-SAM', 'Sam', 's@x.com');

  perform t.login('bob');
  select count(*) into n from profiles;
  perform t.ok(n = 1, 'profiles: a user sees only their own row');
  select count(*) into n from get_public_profiles(array['EVG-HOSTA','EVG-SAM']);
  perform t.ok(n = 2, 'get_public_profiles returns names of other users');
  perform t.ok(not exists (select 1 from information_schema.columns
                where table_name='get_public_profiles' and column_name='email'),
               'get_public_profiles does not leak email');

  ---------------------------------------------------------------- communities
  perform t.login('hostA');
  insert into communities (community_id, creator_user_id, name)
    values ('COM-1', 'EVG-HOSTA', 'Tech Club');
  select count(*) into n from community_members where community_id = 'COM-1';
  perform t.ok(n = 1, 'creator auto-added as community member (trigger)');
  perform t.ok(t.err($q$insert into communities (community_id, creator_user_id, name)
                 values ('COM-X','EVG-BOB','Fake')$q$) <> '',
               'cannot create a community as someone else');

  perform t.login('bob');
  insert into community_members (community_id, user_id) values ('COM-1', 'EVG-BOB');
  perform t.ok(t.err($q$insert into community_members (community_id, user_id)
                 values ('COM-1','EVG-CAROL')$q$) <> '',
               'cannot add another user to a community');
  perform t.ok(t.err($q$insert into community_members (community_id, user_id)
                 values ('COM-1','EVG-BOB')$q$) <> '',
               'joining twice is rejected');
  delete from community_members where community_id='COM-1' and user_id='EVG-BOB';
  insert into community_members (community_id, user_id) values ('COM-1', 'EVG-BOB');
  perform t.ok(true, 'member can leave and rejoin');
  update communities set name = 'Hacked' where community_id = 'COM-1';
  perform t.root();
  perform t.ok((select name from communities where community_id='COM-1') = 'Tech Club',
               'non-creator cannot rename a community');
  perform t.login('hostA');
  delete from community_members where community_id='COM-1' and user_id='EVG-HOSTA';
  perform t.root();
  perform t.ok(exists (select 1 from community_members
                where community_id='COM-1' and user_id='EVG-HOSTA'),
               'creator cannot leave their own community');

  ---------------------------------------------------------------- events
  perform t.login('bob');
  perform t.ok(t.err($q$insert into events (event_id,community_id,host_user_id,title,start_date,end_date,capacity)
                 values ('EVT-BAD','COM-1','EVG-BOB','Nope',now(),now()+interval '1h',5)$q$) <> '',
               'non-creator cannot host an event in someone else''s community');
  perform t.login('hostA');
  perform t.ok(t.err($q$insert into events (event_id,community_id,host_user_id,title,start_date,end_date,capacity)
                 values ('EVT-BAD2','COM-1','EVG-BOB','Spoof',now(),now()+interval '1h',5)$q$) <> '',
               'cannot create an event with another user as host');
  perform t.ok(t.err($q$insert into events (event_id,community_id,host_user_id,title,start_date,end_date,capacity)
                 values ('EVT-BAD3','COM-1','EVG-HOSTA','Zero',now(),now()+interval '1h',0)$q$) <> '',
               'capacity must be > 0');
  perform t.ok(t.err($q$insert into events (event_id,community_id,host_user_id,title,start_date,end_date,capacity)
                 values ('EVT-BAD4','COM-1','EVG-HOSTA','Backwards',now()+interval '2h',now(),5)$q$) <> '',
               'end date cannot be before start date');
  insert into events (event_id,community_id,host_user_id,title,venue,start_date,end_date,capacity)
    values ('EVT-1','COM-1','EVG-HOSTA','Hack Night','Lab',now()+interval '1 day',now()+interval '2 day',1);
  perform t.ok(t.err($q$insert into events (event_id,community_id,host_user_id,title,start_date,end_date,capacity,status)
                 values ('EVT-BAD5','COM-1','EVG-HOSTA','Pre-published',now(),now()+interval '1h',5,'published')$q$) <> '',
               'new events must start as draft');

  perform t.login('bob');
  select count(*) into n from events;
  perform t.ok(n = 0, 'attendee cannot see a draft event');
  perform t.login('hostA');
  select count(*) into n from events;
  perform t.ok(n = 1, 'host can see their own draft');

  -- bob tries to register for a draft -> refused (no rows)
  perform t.login('bob');
  select count(*) into n from register_for_event('REG-0','EVT-1','Bob','b@x.com');
  perform t.ok(n = 0, 'cannot register for an unpublished event');

  -- publish
  perform t.login('bob');
  update events set status = 'published' where event_id = 'EVT-1';
  perform t.root();
  perform t.ok((select status from events where event_id='EVT-1') = 'draft',
               'non-host cannot publish an event');
  perform t.login('hostA');
  update events set status = 'published' where event_id = 'EVT-1';
  perform t.login('bob');
  select count(*) into n from events;
  perform t.ok(n = 1, 'published event is visible to other users');
  select count(*) into n from notifications where type = 'eventPublished';
  perform t.ok(n = 1, 'community member notified on publish (trigger)');
  perform t.login('hostA');
  select count(*) into n from notifications;
  perform t.ok(n = 0, 'host is not notified about their own publish');
  perform t.login('carol');
  select count(*) into n from notifications;
  perform t.ok(n = 0, 'non-member gets no publish notification');

  ---------------------------------------------------------------- registration
  perform t.login('bob');
  select count(*) into n from register_for_event('REG-1','EVT-1','Bob','b@x.com');
  perform t.ok(n = 1, 'bob registers');
  select count(*) into n from register_for_event('REG-2','EVT-1','Bob','b@x.com');
  perform t.ok(n = 0, 'double registration refused');
  perform t.login('carol');
  select count(*) into n from register_for_event('REG-3','EVT-1','Carol','c@x.com');
  perform t.ok(n = 0, 'registration refused when event is full (capacity 1)');
  select count(*) into n from register_for_event('REG-4','EVT-1','','c@x.com');
  perform t.ok(n = 0, 'blank attendee name refused');
  perform t.ok(t.err($q$insert into registrations (registration_id,event_id,user_id,attendee_name,attendee_email)
                 values ('REG-H','EVT-1','EVG-CAROL','Carol','c@x.com')$q$) <> '',
               'cannot insert into registrations directly');
  select count(*) into n from registrations;
  perform t.ok(n = 0, 'carol cannot see bob''s registration');
  perform t.login('bob');
  select count(*) into n from registrations;
  perform t.ok(n = 1, 'bob sees his own registration');
  select count(*) into n from notifications where type = 'registrationConfirmed';
  perform t.ok(n = 1, 'registration confirmation notification created');
  select registered, checked_in into n, c from event_attendance_counts('EVT-1');
  perform t.ok(n = 1 and c = 0, 'attendance counts: 1 registered, 0 checked in');

  -- cancel frees the seat
  perform t.login('carol');
  perform t.ok(cancel_registration('REG-1') = false, 'cannot cancel someone else''s registration');
  perform t.login('bob');
  perform t.ok(cancel_registration('REG-1') = true, 'bob cancels his registration');
  perform t.login('carol');
  select count(*) into n from register_for_event('REG-3','EVT-1','Carol','c@x.com');
  perform t.ok(n = 1, 'seat freed by cancellation can be taken');
  perform t.login('bob');
  select count(*) into n from register_for_event('REG-5','EVT-1','Bob','b@x.com');
  perform t.ok(n = 0, 'event full again');

  ---------------------------------------------------------------- tickets
  perform t.login('bob');
  perform t.ok(t.err($q$select * from issue_ticket('REG-3')$q$) like '%Registration not found%',
               'cannot issue a ticket for someone else''s registration');
  perform t.ok(t.err($q$select * from issue_ticket('REG-1')$q$) like '%cancelled%',
               'cannot issue a ticket for a cancelled registration');
  perform t.login('carol');
  select count(*) into n from issue_ticket('REG-3');
  perform t.ok(n = 1, 'carol gets a ticket');
  select count(*) into n from issue_ticket('REG-3');
  perform t.ok(n = 1, 'issuing is idempotent');
  select count(*) into n from tickets;
  perform t.ok(n = 1, 'only one ticket row exists');
  perform t.ok(t.err($q$update tickets set is_used = true where ticket_id='TKT-REG-3'$q$) <> '',
               'client cannot mark a ticket used directly');

  ---------------------------------------------------------------- check-in
  perform t.login('bob');
  perform t.ok(t.err($q$select check_in_ticket('TKT-REG-3','EVT-1')$q$) like '%not allowed%',
               'random user cannot scan tickets');
  perform t.login('hostA');
  perform t.ok(check_in_ticket('TKT-REG-3','EVT-OTHER') = false, 'wrong event id is rejected');
  perform t.ok(check_in_ticket('TKT-NOPE','EVT-1') = false, 'unknown ticket is rejected');
  perform t.ok(check_in_ticket('TKT-REG-3','EVT-1') = true, 'host checks the ticket in');
  perform t.ok(check_in_ticket('TKT-REG-3','EVT-1') = false, 'ticket cannot be used twice');
  select count(*) into n from notifications where type = 'ticketCheckedIn';
  perform t.ok(n = 1, 'host notified of the check-in');
  select registered, checked_in into n, c from event_attendance_counts('EVT-1');
  perform t.ok(n = 1 and c = 1, 'attendance counts: 1 registered, 1 checked in');

  ---------------------------------------------------------------- staff
  perform t.login('bob');
  perform t.ok(t.err($q$select send_staff_invitation('INV-0','EVT-1','EVG-SAM')$q$) like '%host%',
               'non-host cannot invite staff');
  perform t.login('hostA');
  perform t.ok(t.err($q$select send_staff_invitation('INV-0','EVT-1','EVG-HOSTA')$q$) like '%yourself%',
               'host cannot invite themselves');
  perform t.ok(t.err($q$select send_staff_invitation('INV-0','EVT-1','EVG-GHOST')$q$) like '%No user found%',
               'cannot invite an EVG ID that does not exist');
  perform send_staff_invitation('INV-1','EVT-1','EVG-SAM');
  perform t.ok(t.err($q$select send_staff_invitation('INV-2','EVT-1','EVG-SAM')$q$) like '%already exists%',
               'duplicate pending invitation refused');

  perform t.login('sam');
  select count(*) into n from notifications where type = 'staffInvitation';
  perform t.ok(n = 1, 'invitee receives a notification');
  select count(*) into n from staff_invitations;
  perform t.ok(n = 1, 'invitee can see their invitation');
  perform t.login('carol');
  perform t.ok(t.err($q$select respond_to_invitation('INV-1', true)$q$) like '%cannot respond%',
               'someone else cannot answer the invitation');
  perform t.login('sam');
  perform respond_to_invitation('INV-1', true);
  perform t.ok(t.err($q$select respond_to_invitation('INV-1', true)$q$) like '%no longer pending%',
               'invitation can only be answered once');

  -- staff without scan permission cannot scan; seat a second ticket first
  perform t.login('hostA');
  perform t.ok(t.err($q$select assign_staff_permissions('EVT-1','EVG-CAROL','{}'::jsonb)$q$) like '%not staff%',
               'permissions only for staff members');
  perform t.login('sam');
  perform t.ok(t.err($q$select assign_staff_permissions('EVT-1','EVG-SAM','{"scanTickets":true}'::jsonb)$q$) like '%host%',
               'staff cannot grant themselves permissions');
  select count(*) into n from events;
  perform t.ok(n = 1, 'staff can see the event');
  select count(*) into n from registrations;
  perform t.ok(n >= 1, 'staff can see event registrations');

  -- make a 2nd registration/ticket to scan: free capacity by raising it
  perform t.login('hostA');
  update events set capacity = 5 where event_id = 'EVT-1';
  perform t.login('bob');
  perform register_for_event('REG-6','EVT-1','Bob','b@x.com');
  perform issue_ticket('REG-6');
  perform t.login('sam');
  perform t.ok(t.err($q$select check_in_ticket('TKT-REG-6','EVT-1')$q$) like '%not allowed%',
               'staff without scan permission cannot scan');
  perform t.login('hostA');
  perform assign_staff_permissions('EVT-1','EVG-SAM','{"scanTickets":true,"viewAnalytics":true}'::jsonb);
  perform t.login('sam');
  perform t.ok(check_in_ticket('TKT-REG-6','EVT-1') = true, 'staff with scan permission can scan');

  -- removal
  perform t.login('hostA');
  perform remove_staff('EVT-1','EVG-SAM');
  perform t.root();
  perform t.ok(not exists (select 1 from event_user_roles where user_id = 'EVG-SAM'), 'staff role removed');
  perform t.ok(not exists (select 1 from staff_permissions where user_id = 'EVG-SAM'), 'staff permissions removed');
  perform t.ok((select status from staff_invitations where invitation_id='INV-1') = 'cancelled',
               'accepted invitation marked cancelled');

  ---------------------------------------------------------------- notifications privacy
  perform t.login('bob');
  perform t.ok(t.err($q$insert into notifications (notification_id,user_id,title) values ('N-SPAM','EVG-CAROL','spam')$q$) <> '',
               'cannot push a notification to another user');
  insert into notifications (notification_id,user_id,title) values ('N-SELF','EVG-BOB','note to self');
  update notifications set is_read = true where notification_id = 'N-SELF';
  perform t.ok((select is_read from notifications where notification_id='N-SELF'), 'user can mark own notification read');
  delete from notifications where notification_id = 'N-SELF';
  perform t.login('carol');
  select count(*) into n from notifications where user_id = 'EVG-BOB';
  perform t.ok(n = 0, 'carol cannot read bob''s notifications');

  ---------------------------------------------------------------- anon + no sub
  perform t.anon();
  perform t.ok(t.err($q$select * from events$q$) like '%permission denied%', 'signed-out client cannot read events');
  perform t.ok(t.err($q$select * from register_for_event('X','EVT-1','a','b')$q$) like '%permission denied%',
               'signed-out client cannot call RPCs');

  ---------------------------------------------------------------- event deletion cascades
  perform t.login('bob');
  delete from events where event_id = 'EVT-1';
  perform t.root();
  perform t.ok(exists (select 1 from events where event_id='EVT-1'), 'non-host cannot delete an event');
  perform t.login('hostA');
  delete from events where event_id = 'EVT-1';
  perform t.root();
  select count(*) into n from registrations where event_id = 'EVT-1';
  perform t.ok(n = 0, 'deleting an event removes its registrations');

  raise notice 'ALL CHECKS PASSED';
end $$;
