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
  p_customer_name text,
  p_phone text,
  p_address text,
  p_notes text,
  p_items jsonb
)
returns table(order_id uuid, order_number bigint, total numeric)
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_order_id uuid := pg_catalog.gen_random_uuid();
  v_order_number bigint;
  v_total numeric(12,2) := 0;
  v_item jsonb;
  v_product_id uuid;
  v_quantity integer;
  v_product_name text;
  v_unit_price numeric;
  v_lines jsonb := '[]'::jsonb;
begin
  if nullif(btrim(p_customer_name), '') is null or length(p_customer_name) > 100 then
    raise exception 'Invalid customer name';
  end if;
  if nullif(btrim(p_phone), '') is null or length(p_phone) > 30 then
    raise exception 'Invalid phone';
  end if;
  if nullif(btrim(p_address), '') is null or length(p_address) > 500 then
    raise exception 'Invalid address';
  end if;
  if p_notes is not null and length(p_notes) > 500 then
    raise exception 'Notes are too long';
  end if;
  if jsonb_typeof(p_items) <> 'array'
     or jsonb_array_length(p_items) < 1
     or jsonb_array_length(p_items) > 30 then
    raise exception 'Invalid order items';
  end if;

  for v_item in select value from pg_catalog.jsonb_array_elements(p_items)
  loop
    begin
      v_product_id := (v_item ->> 'product_id')::uuid;
      v_quantity := (v_item ->> 'quantity')::integer;
    exception when others then
      raise exception 'Invalid product or quantity';
    end;

    if v_quantity < 1 or v_quantity > 20 then
      raise exception 'Quantity must be between 1 and 20';
    end if;

    select p.name, p.price
      into v_product_name, v_unit_price
      from public.products p
     where p.id = v_product_id and p.active = true;

    if not found then
      raise exception 'A selected product is unavailable';
    end if;
    if v_unit_price < 0 then
      raise exception 'Invalid product price';
    end if;

    v_total := v_total + (v_unit_price * v_quantity);
    v_lines := v_lines || pg_catalog.jsonb_build_array(
      pg_catalog.jsonb_build_object(
        'product_id', v_product_id,
        'product_name', v_product_name,
        'unit_price', v_unit_price,
        'quantity', v_quantity
      )
    );
  end loop;

  insert into public.orders
    (id, customer_name, phone, address, notes, total, status)
  values
    (v_order_id, btrim(p_customer_name), btrim(p_phone), btrim(p_address),
     nullif(btrim(coalesce(p_notes, '')), ''), v_total, 'جديد')
  returning orders.order_number into v_order_number;

  for v_item in select value from pg_catalog.jsonb_array_elements(v_lines)
  loop
    insert into public.order_items
      (id, order_id, product_id, product_name, unit_price, quantity)
    values
      (pg_catalog.gen_random_uuid(),
       v_order_id,
       (v_item ->> 'product_id')::uuid,
       v_item ->> 'product_name',
       (v_item ->> 'unit_price')::numeric,
       (v_item ->> 'quantity')::integer);
  end loop;

  return query select v_order_id, v_order_number, v_total;
end;
$function$;

revoke all on function public.create_order(text, text, text, text, jsonb) from public;
grant execute on function public.create_order(text, text, text, text, jsonb) to anon, authenticated;

commit;
