-- RÉE: align the live products table with the storefront and admin panel.
-- Safe to run more than once in Supabase SQL Editor.

begin;

alter table public.products
  add column if not exists description text,
  add column if not exists category text not null default 'unisex',
  add column if not exists image_url text,
  add column if not exists active boolean not null default true;

update public.products
set category = 'unisex'
where category is null or btrim(category) = '';

update public.products
set active = true
where active is null;

alter table public.products
  alter column category set default 'unisex',
  alter column category set not null,
  alter column active set default true,
  alter column active set not null;

-- Public storefront reads only active products. Admin access remains governed
-- by the existing authenticated/admin policies; this does not grant write access.
commit;
