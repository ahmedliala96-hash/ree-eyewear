-- RÉE Eyewear Supabase schema. Run once in Supabase SQL Editor.
create extension if not exists pgcrypto;
create table if not exists public.admin_users (user_id uuid primary key references auth.users(id) on delete cascade, created_at timestamptz not null default now());
create table if not exists public.products (id uuid primary key default gen_random_uuid(), name text not null, description text not null default '', price numeric(12,2) not null check(price >= 0), category text not null default 'unisex' check(category in ('unisex','men','women')), image_url text, active boolean not null default true, created_at timestamptz not null default now());
create table if not exists public.orders (id uuid primary key default gen_random_uuid(), order_number text not null unique, customer_name text not null, phone text not null, address text not null, notes text, total numeric(12,2) not null check(total >= 0), status text not null default 'جديد' check(status in ('جديد','قيد التجهيز','تم الشحن','مكتمل','ملغي')), created_at timestamptz not null default now());
create table if not exists public.order_items (id uuid primary key default gen_random_uuid(), order_id uuid not null references public.orders(id) on delete cascade, product_id uuid references public.products(id) on delete set null, product_name text not null, unit_price numeric(12,2) not null check(unit_price >= 0), quantity integer not null check(quantity between 1 and 20));
create index if not exists products_active_created_idx on public.products(active,created_at desc);
create index if not exists orders_created_idx on public.orders(created_at desc);
create index if not exists order_items_order_idx on public.order_items(order_id);

create or replace function public.is_admin() returns boolean language sql stable security definer set search_path=public
as $$ select exists(select 1 from public.admin_users where user_id=auth.uid()); $$;
revoke all on function public.is_admin() from public;
grant execute on function public.is_admin() to anon,authenticated;

alter table public.admin_users enable row level security;
alter table public.products enable row level security;
alter table public.orders enable row level security;
alter table public.order_items enable row level security;
drop policy if exists "Admin users can view admin list" on public.admin_users;
create policy "Admin users can view admin list" on public.admin_users for select to authenticated using (public.is_admin());
drop policy if exists "Anyone can view active products" on public.products;
create policy "Anyone can view active products" on public.products for select to anon,authenticated using (active=true or public.is_admin());
drop policy if exists "Admins manage products" on public.products;
create policy "Admins manage products" on public.products for all to authenticated using (public.is_admin()) with check (public.is_admin());
drop policy if exists "Admins view orders" on public.orders;
create policy "Admins view orders" on public.orders for select to authenticated using (public.is_admin());
drop policy if exists "Admins update orders" on public.orders;
create policy "Admins update orders" on public.orders for update to authenticated using (public.is_admin()) with check (public.is_admin());
drop policy if exists "Admins view order items" on public.order_items;
create policy "Admins view order items" on public.order_items for select to authenticated using (public.is_admin());

create or replace function public.create_order(p_customer_name text,p_phone text,p_address text,p_notes text,p_items jsonb)
returns jsonb language plpgsql security definer set search_path=public
as $$
declare item jsonb; product_row public.products%rowtype; qty integer; total_amount numeric(12,2):=0; new_order_id uuid; new_number text; item_count integer:=0;
begin
 if coalesce(trim(p_customer_name),'')='' or coalesce(trim(p_phone),'')='' or coalesce(trim(p_address),'')='' then raise exception 'أكملي بيانات الطلب'; end if;
 if jsonb_typeof(p_items)<>'array' or jsonb_array_length(p_items)=0 then raise exception 'السلة فارغة'; end if;
 new_number:='REE-'||upper(substr(replace(gen_random_uuid()::text,'-',''),1,8));
 insert into public.orders(order_number,customer_name,phone,address,notes,total,status) values(new_number,left(trim(p_customer_name),100),left(trim(p_phone),30),left(trim(p_address),500),left(coalesce(p_notes,''),500),0,'جديد') returning id into new_order_id;
 for item in select * from jsonb_array_elements(p_items) loop
   begin select * into product_row from public.products where id=(item->>'product_id')::uuid and active=true; exception when invalid_text_representation then continue; end;
   if not found then continue; end if;
   qty:=greatest(1,least(20,coalesce((item->>'quantity')::integer,1)));
   insert into public.order_items(order_id,product_id,product_name,unit_price,quantity) values(new_order_id,product_row.id,product_row.name,product_row.price,qty);
   total_amount:=total_amount+product_row.price*qty; item_count:=item_count+1;
 end loop;
 if item_count=0 then raise exception 'المنتجات غير متاحة'; end if;
 update public.orders set total=total_amount where id=new_order_id;
 return jsonb_build_object('order_number',new_number,'total',total_amount);
end; $$;
revoke all on function public.create_order(text,text,text,text,jsonb) from public;
grant execute on function public.create_order(text,text,text,text,jsonb) to anon,authenticated;

insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values('product-images','product-images',true,8388608,array['image/jpeg','image/png','image/webp','image/avif'])
on conflict(id) do update set public=true,file_size_limit=8388608,allowed_mime_types=excluded.allowed_mime_types;
drop policy if exists "Public can view product images" on storage.objects;
create policy "Public can view product images" on storage.objects for select to anon,authenticated using(bucket_id='product-images');
drop policy if exists "Admins upload product images" on storage.objects;
create policy "Admins upload product images" on storage.objects for insert to authenticated with check(bucket_id='product-images' and public.is_admin());
drop policy if exists "Admins update product images" on storage.objects;
create policy "Admins update product images" on storage.objects for update to authenticated using(bucket_id='product-images' and public.is_admin()) with check(bucket_id='product-images' and public.is_admin());
drop policy if exists "Admins delete product images" on storage.objects;
create policy "Admins delete product images" on storage.objects for delete to authenticated using(bucket_id='product-images' and public.is_admin());

-- Allow the Accessories category for products (run on existing projects too).
alter table public.products drop constraint if exists products_category_check;
alter table public.products add constraint products_category_check check(category in ('unisex','men','women','accessories'));
