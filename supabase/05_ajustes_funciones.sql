-- LA FÁBRICA 2.0 · 05 Ajustes de permisos y precios
-- Ejecutar después del archivo 02 Funciones y triggers.
begin;

create or replace function public.lf_set_role(p_user uuid,p_role text)
returns void language plpgsql security definer set search_path='' as $$
begin
  if not public.lf_is_admin() then raise exception 'Solo administrador'; end if;
  if p_role='admin' then raise exception 'No se permite crear otro administrador desde el panel'; end if;
  if exists(select 1 from public.profiles where user_id=p_user and role='admin') then
    raise exception 'No se puede modificar a un administrador';
  end if;
  if p_role is null then
    delete from public.profiles where user_id=p_user;
    return;
  end if;
  if p_role<>'familia' then raise exception 'Rol inválido'; end if;
  update public.profiles set role='familia' where user_id=p_user;
  if not found then insert into public.profiles(user_id,role) values(p_user,'familia'); end if;
end $$;

create or replace function public.lf_save_order(
  p_id uuid,
  p_request_id uuid,
  p_customer_id uuid,
  p_items jsonb,
  p_notes text default null,
  p_delivery_date date default null
) returns uuid language plpgsql security definer set search_path='' as $$
declare
  v_id uuid:=p_id;
  v_name text;
  v_status text;
  it jsonb;
  pr record;
  q numeric;
  pu numeric;
  v_flavor text;
  v_total numeric:=0;
begin
  if not public.lf_is_member() then raise exception 'Sin permiso'; end if;
  if jsonb_typeof(p_items) is distinct from 'array' or jsonb_array_length(p_items)=0 then
    raise exception 'El pedido no tiene productos';
  end if;

  select name into v_name from public.customers where id=p_customer_id and active=true;
  if not found then raise exception 'Cliente inexistente o inactivo'; end if;

  if v_id is null then
    if p_request_id is null then raise exception 'Falta request_id'; end if;
    insert into public.orders(request_id,customer_id,customer_name,status,notes,delivery_date,total,created_by)
    values(p_request_id,p_customer_id,v_name,'pendiente',p_notes,p_delivery_date,0,auth.uid())
    on conflict(request_id) do nothing returning id into v_id;
    if v_id is null then
      select id into v_id from public.orders where request_id=p_request_id;
      return v_id;
    end if;
  else
    select status into v_status from public.orders where id=v_id for update;
    if not found then raise exception 'Pedido inexistente'; end if;
    if v_status in('entregado','cancelado') and not public.lf_is_admin() then
      raise exception 'Solo el administrador puede editar este pedido';
    end if;
    update public.orders
      set customer_id=p_customer_id,customer_name=v_name,notes=p_notes,delivery_date=p_delivery_date,updated_at=now()
      where id=v_id;
    delete from public.order_items where order_id=v_id;
  end if;

  for it in select * from jsonb_array_elements(p_items) loop
    select p.id,p.name,p.price,p.has_flavors,p.active,c.name as category
      into pr
      from public.products p
      join public.categories c on c.id=p.category_id
      where p.id=(it->>'product_id')::uuid;
    if not found then raise exception 'Producto inexistente'; end if;
    if not pr.active then raise exception 'Producto inactivo: %',pr.name; end if;

    q:=(it->>'quantity')::numeric;
    pu:=pr.price;
    if q is null or q<=0 then raise exception 'Cantidad inválida en %',pr.name; end if;
    if pu is null or pu<0 then raise exception 'Falta configurar el precio de %',pr.name; end if;

    v_flavor:=nullif(btrim(it->>'flavor'),'');
    if pr.has_flavors and v_flavor is not null and not exists(
      select 1 from public.flavors where name=v_flavor and active=true
    ) then
      raise exception 'Sabor inexistente o inactivo: %',v_flavor;
    end if;
    if not pr.has_flavors then v_flavor:=null; end if;

    insert into public.order_items(order_id,product_id,product_name,category,flavor,quantity,unit_price,subtotal)
    values(v_id,pr.id,pr.name,pr.category,v_flavor,q,pu,round(q*pu,2));
    v_total:=v_total+round(q*pu,2);
  end loop;

  update public.orders set total=v_total,updated_at=now() where id=v_id;
  return v_id;
end $$;

commit;
