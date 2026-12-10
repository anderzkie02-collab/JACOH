alter table public.orders add column if not exists tracking_number varchar(120) not null default '';
alter table public.orders add column if not exists courier_name varchar(100) not null default '';
