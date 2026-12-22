-- LA FÁBRICA 2.0 · 02 Funciones y triggers
begin;
create or replace function public.lf_is_admin() returns boolean language sql stable security definer set search_path='' as
$$ select exists(select 1 from public.profiles where user_id=auth.uid() and role='admin') $$;
create or replace function public.lf_is_member() returns boolean language sql stable security definer set search_path='' as
$$ select exists(select 1 from public.profiles where user_id=auth.uid() and role in('admin','familia')) $$;

create sequence if not exists public.lf_order_number_seq;
select setval('public.lf_order_number_seq', greatest(coalesce((select max(order_number) from public.orders),0),(select last_value from public.lf_order_number_seq),1),
  exists(select 1 from public.orders where order_number is not null) or (select is_called from public.lf_order_number_seq));
create or replace function public.lf_set_order_number() returns trigger language plpgsql security definer set search_path='' as
$$ begin new.order_number:=nextval('public.lf_order_number_seq'); return new; end $$;
drop trigger if exists lf_order_number on public.orders;
create trigger lf_order_number before insert on public.orders for each row execute function public.lf_set_order_number();

create or replace function public.lf_save_order(p_id uuid,p_request_id uuid,p_customer_id uuid,p_items jsonb,p_notes text default null,p_delivery_date date default null)
returns uuid language plpgsql security definer set search_path='' as $$
declare v_id uuid:=p_id; v_name text; v_status text; it jsonb; pr record; q numeric; pu numeric; v_total numeric:=0;
begin
  if not public.lf_is_member() then raise exception 'Sin permiso'; end if;
  if jsonb_typeof(p_items) is distinct from 'array' or jsonb_array_length(p_items)=0 then raise exception 'El pedido no tiene productos'; end if;
  select name into v_name from public.customers where id=p_customer_id;
  if not found then raise exception 'Cliente inexistente'; end if;
  if v_id is null then
    if p_request_id is null then raise exception 'Falta request_id'; end if;
    insert into public.orders(request_id,customer_id,customer_name,status,notes,delivery_date,total,created_by)
    values(p_request_id,p_customer_id,v_name,'pendiente',p_notes,p_delivery_date,0,auth.uid())
    on conflict(request_id) do nothing returning id into v_id;
    if v_id is null then select id into v_id from public.orders where request_id=p_request_id; return v_id; end if;
  else
    select status into v_status from public.orders where id=v_id for update;
    if not found then raise exception 'Pedido inexistente'; end if;
    if v_status in('entregado','cancelado') and not public.lf_is_admin() then raise exception 'Solo el administrador puede editar este pedido'; end if;
    update public.orders set customer_id=p_customer_id,customer_name=v_name,notes=p_notes,delivery_date=p_delivery_date,updated_at=now() where id=v_id;
    delete from public.order_items where order_id=v_id;
  end if;
  for it in select * from jsonb_array_elements(p_items) loop
    select p.id,p.name,p.price,p.has_flavors,c.name as category into pr
      from public.products p join public.categories c on c.id=p.category_id where p.id=(it->>'product_id')::uuid;
    if not found then raise exception 'Producto inexistente'; end if;
    q:=(it->>'quantity')::numeric; pu:=coalesce((it->>'unit_price')::numeric,pr.price);
    if q is null or q<=0 then raise exception 'Cantidad inválida en %',pr.name; end if;
    if pu is null or pu<0 then raise exception 'Falta el precio de %',pr.name; end if;
    insert into public.order_items(order_id,product_id,product_name,category,flavor,quantity,unit_price,subtotal)
    values(v_id,pr.id,pr.name,pr.category,case when pr.has_flavors then nullif(it->>'flavor','') end,q,pu,round(q*pu,2));
    v_total:=v_total+round(q*pu,2);
  end loop;
  update public.orders set total=v_total where id=v_id;
  return v_id;
end $$;

create or replace function public.lf_set_order_status(p_id uuid,p_status text) returns void language plpgsql security definer set search_path='' as $$
declare v_old text;
begin
  if not public.lf_is_member() then raise exception 'Sin permiso'; end if;
  if p_status is null or p_status not in('pendiente','confirmado','en_preparacion','listo','entregado','cancelado') then raise exception 'Estado inválido'; end if;
  select status into v_old from public.orders where id=p_id for update;
  if not found then raise exception 'Pedido inexistente'; end if;
  if v_old in('entregado','cancelado') and not public.lf_is_admin() then raise exception 'Solo el administrador puede reabrirlo'; end if;
  update public.orders set status=p_status,updated_at=now() where id=p_id;
end $$;

create or replace function public.lf_phone_matches(p_phone text,p_exclude uuid default null) returns setof public.customers language sql stable set search_path='' as
$$ select * from public.customers where regexp_replace(coalesce(phone,''),'\D','','g')=nullif(regexp_replace(coalesce(p_phone,''),'\D','','g'),'') and id is distinct from p_exclude $$;

create or replace function public.lf_dashboard() returns json language sql stable set search_path='' as $$
select json_build_object(
 'clientes_activos',(select count(*) from public.customers where active),
 'pendientes',(select count(*) from public.orders where status='pendiente'),
 'en_preparacion',(select count(*) from public.orders where status='en_preparacion'),
 'entregados',(select count(*) from public.orders where status='entregado'),
 'produccion_hoy',(select coalesce(json_agg(t),'[]') from (select i.product_name,i.flavor,i.unit,sum(i.quantity) as cantidad from public.production_items i join public.production_days d on d.id=i.production_day_id
    where d.production_date=(now() at time zone 'America/Argentina/Tucuman')::date group by 1,2,3) t),
 'ultimos_pedidos',(select coalesce(json_agg(t),'[]') from (select id,order_number,customer_name,status,total,created_at from public.orders order by created_at desc limit 8) t)) $$;

create or replace function public.lf_sales_report(p_from date,p_to date,p_customer uuid default null,p_product uuid default null)
returns table(category text,product_name text,flavor text,cantidad numeric,total numeric) language sql stable set search_path='' as $$
select i.category,i.product_name,i.flavor,sum(i.quantity),sum(i.subtotal) from public.order_items i join public.orders o on o.id=i.order_id
where o.status='entregado' and (o.created_at at time zone 'America/Argentina/Tucuman')::date between p_from and p_to
 and (p_customer is null or o.customer_id=p_customer) and (p_product is null or i.product_id=p_product)
group by 1,2,3 order by 1,2,3 $$;

create or replace function public.lf_production_vs_orders(p_date date)
returns table(category text,product_name text,flavor text,pedido numeric,a_producir numeric,diferencia numeric) language sql stable set search_path='' as $$
with p as (select i.category,i.product_name,i.flavor,sum(i.quantity) q from public.order_items i join public.orders o on o.id=i.order_id
   where o.status in('pendiente','confirmado','en_preparacion') and (o.delivery_date is null or o.delivery_date<=p_date) group by 1,2,3),
r as (select i.category,i.product_name,i.flavor,sum(i.quantity) q from public.production_items i join public.production_days d on d.id=i.production_day_id
   where d.production_date=p_date group by 1,2,3),
k as (select category,product_name,flavor from p union select category,product_name,flavor from r)
select k.category,k.product_name,k.flavor,coalesce(p.q,0),coalesce(r.q,0),coalesce(r.q,0)-coalesce(p.q,0) from k
left join p on (p.category,p.product_name,coalesce(p.flavor,''))=(k.category,k.product_name,coalesce(k.flavor,''))
left join r on (r.category,r.product_name,coalesce(r.flavor,''))=(k.category,k.product_name,coalesce(k.flavor,''))
order by 1,2,3 $$;

create or replace function public.lf_list_users() returns table(user_id uuid,email text,role text) language plpgsql stable security definer set search_path='' as $$
begin
  if not public.lf_is_admin() then raise exception 'Solo administrador'; end if;
  return query select u.id,u.email::text,p.role from auth.users u left join public.profiles p on p.user_id=u.id order by u.email;
end $$;

create or replace function public.lf_set_role(p_user uuid,p_role text) returns void language plpgsql security definer set search_path='' as $$
begin
  if not public.lf_is_admin() then raise exception 'Solo administrador'; end if;
  if exists(select 1 from public.profiles where user_id=p_user and role='admin') then raise exception 'No se puede modificar a un administrador'; end if;
  if p_role is null then delete from public.profiles where user_id=p_user; return; end if;
  if p_role not in('admin','familia') then raise exception 'Rol inválido'; end if;
  update public.profiles set role=p_role where user_id=p_user;
  if not found then insert into public.profiles(user_id,role) values(p_user,p_role); end if;
end $$;

create or replace function public.lf_log() returns trigger language plpgsql security definer set search_path='' as $$
declare j jsonb:=to_jsonb(case when tg_op='DELETE' then old else new end);
begin
  insert into public.activity_log(user_id,table_name,action,row_id) values(auth.uid(),tg_table_name,tg_op,coalesce(j->>'id',j->>'user_id',j->>'key'));
  return null;
end $$;
do $$ declare t text; begin
  foreach t in array array['customers','orders','production_days','products','profiles','settings'] loop
    execute format('drop trigger if exists lf_log on public.%I',t);
    execute format('create trigger lf_log after insert or update or delete on public.%I for each row execute function public.lf_log()',t);
  end loop;
end $$;
commit;
