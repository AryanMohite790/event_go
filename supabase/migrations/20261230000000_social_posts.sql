-- Event.Go social posts: private media storage and owner-controlled post access.
create table if not exists public.posts (
  id uuid primary key default gen_random_uuid(),
  user_id text not null references public.profiles(user_id) on delete cascade,
  caption text not null default '',
  media_path text not null,
  visibility text not null default 'public' check (visibility in ('public','followers')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists posts_created_at_idx on public.posts(created_at desc);
create index if not exists posts_user_id_idx on public.posts(user_id, created_at desc);

create table if not exists public.post_likes (
  post_id uuid not null references public.posts(id) on delete cascade,
  user_id text not null references public.profiles(user_id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (post_id, user_id)
);

alter table public.posts enable row level security;
alter table public.post_likes enable row level security;

drop policy if exists posts_read on public.posts;
create policy posts_read on public.posts for select to authenticated
using (
  user_id = public.app_user_id()
  or (
    visibility = 'public'
    and (
      coalesce((select p.is_private from public.profiles p where p.user_id = posts.user_id), false) = false
      or exists (select 1 from public.follows f where f.follower_id = public.app_user_id() and f.following_id = posts.user_id)
    )
  )
  or (
    visibility = 'followers'
    and exists (select 1 from public.follows f where f.follower_id = public.app_user_id() and f.following_id = posts.user_id)
  )
);

drop policy if exists posts_insert on public.posts;
create policy posts_insert on public.posts for insert to authenticated
with check (user_id = public.app_user_id());

drop policy if exists posts_update on public.posts;
create policy posts_update on public.posts for update to authenticated
using (user_id = public.app_user_id()) with check (user_id = public.app_user_id());

drop policy if exists posts_delete on public.posts;
create policy posts_delete on public.posts for delete to authenticated
using (user_id = public.app_user_id());

drop policy if exists post_likes_read on public.post_likes;
create policy post_likes_read on public.post_likes for select to authenticated
using (exists (select 1 from public.posts p where p.id = post_likes.post_id));

drop policy if exists post_likes_insert on public.post_likes;
create policy post_likes_insert on public.post_likes for insert to authenticated
with check (user_id = public.app_user_id() and exists (select 1 from public.posts p where p.id = post_likes.post_id));

drop policy if exists post_likes_delete on public.post_likes;
create policy post_likes_delete on public.post_likes for delete to authenticated
using (user_id = public.app_user_id());

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('post-media', 'post-media', false, 52428800, array['image/jpeg','image/png','image/webp','image/gif','video/mp4','video/quicktime'])
on conflict (id) do nothing;

drop policy if exists post_media_read on storage.objects;
create policy post_media_read on storage.objects for select to authenticated
using (bucket_id = 'post-media' and (
  (storage.foldername(name))[1] = public.app_user_id()
  or exists (
    select 1 from public.posts p
    where p.media_path = name and (
      (p.visibility = 'public' and coalesce((select pr.is_private from public.profiles pr where pr.user_id = p.user_id), false) = false) or exists (
        select 1 from public.follows f
        where f.follower_id = public.app_user_id() and f.following_id = p.user_id
      )
    )
  )
));

drop policy if exists post_media_insert on storage.objects;
create policy post_media_insert on storage.objects for insert to authenticated
with check (bucket_id = 'post-media' and (storage.foldername(name))[1] = public.app_user_id());

drop policy if exists post_media_update on storage.objects;
create policy post_media_update on storage.objects for update to authenticated
using (bucket_id = 'post-media' and (storage.foldername(name))[1] = public.app_user_id())
with check (bucket_id = 'post-media' and (storage.foldername(name))[1] = public.app_user_id());

drop policy if exists post_media_delete on storage.objects;
create policy post_media_delete on storage.objects for delete to authenticated
using (bucket_id = 'post-media' and (storage.foldername(name))[1] = public.app_user_id());

alter publication supabase_realtime add table public.posts;
