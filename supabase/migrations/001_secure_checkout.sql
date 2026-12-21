-- RÉE: secure public checkout
-- Run once in Supabase SQL Editor after reviewing this migration.
-- The browser may submit product IDs and quantities only. Prices and totals
-- are looked up and calculated inside this SECURITY DEFINER function.

begin;

drop policy if exists orders_public_insert on public.orders;
drop policy if exists order_items_public_insert on public.order_items;

revoke insert on table public.orders from anon, authenticated;
revoke insert on table public.order_items from anon, authenticated;

create or replace function public.create_order(
 p_customer_name text,p_phone text,p_address text,p_notes text,p_items jsonb
) returns jsonb
language plpgsql security definer set search_path=public
as $$
declare
 item jsonb; product_row public.products%rowtype; qty integer;
 total_amount numeric(12,2):=0; new_order_id uuid; new_number text; item_count integer:=0;
begin
 if coalesce(trim(p_customer_name),'')='' or length(p_customer_name)>100 then raise exception 'Enter a valid name'; end if;
 if coalesce(trim(p_phone),'')='' or length(p_phone)>30 then raise exception 'Enter a valid phone number'; end if;
 if coalesce(trim(p_address),'')='' or length(p_address)>500 then raise exception 'Enter a valid delivery address'; end if;
 if p_notes is not null and length(p_notes)>500 then raise exception 'Notes are too long'; end if;
 if jsonb_typeof(p_items)<>'array' or jsonb_array_length(p_items)<1 or jsonb_array_length(p_items)>30 then raise exception 'Your cart is empty or invalid'; end if;
 new_number:='REE-'||upper(substr(replace(gen_random_uuid()::text,'-',''),1,8));
 insert into public.orders(order_number,customer_name,phone,address,notes,total,status)
 values(new_number,btrim(p_customer_name),btrim(p_phone),btrim(p_address),nullif(btrim(coalesce(p_notes,'')),''),0,'جديد')
 returning id into new_order_id;
 for item in select value from jsonb_array_elements(p_items) loop
  begin
   select * into product_row from public.products where id=(item->>'product_id')::uuid and active=true;
   qty:=(item->>'quantity')::integer;
  exception when others then raise exception 'Invalid product or quantity'; end;
  if not found then raise exception 'A selected product is unavailable'; end if;
  if qty<1 or qty>20 then raise exception 'Quantity must be between 1 and 20'; end if;
  insert into public.order_items(order_id,product_id,product_name,unit_price,quantity)
  values(new_order_id,product_row.id,product_row.name,product_row.price,qty);
  total_amount:=total_amount+product_row.price*qty; item_count:=item_count+1;
 end loop;
 if item_count=0 then raise exception 'Your cart is empty'; end if;
 update public.orders set total=total_amount where id=new_order_id;
 return jsonb_build_object('order_id',new_order_id,'order_number',new_number,'total',total_amount);
end; $$;
revoke all on function public.create_order(text,text,text,text,jsonb) from public;
grant execute on function public.create_order(text,text,text,text,jsonb) to anon,authenticated;

commit;
