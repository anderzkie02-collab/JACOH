create table if not exists public.admin_profile_photos (
  user_id bigint primary key references public.users(id) on delete cascade,
  mime varchar(32) not null,
  data bytea not null,
  size integer not null check (size > 0),
  updated_at timestamptz not null default now()
);
alter table public.admin_profile_photos enable row level security;
revoke all on table public.admin_profile_photos from anon, authenticated;
