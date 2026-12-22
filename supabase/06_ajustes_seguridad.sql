-- LA FÁBRICA 2.0 · 06 Ajustes finales de seguridad y políticas
begin;

-- Evita que las políticas administrativas dupliquen SELECT con las políticas de lectura.
drop policy if exists lf_v2_admin_write on public.categories;
drop policy if exists lf_v2_admin_write on public.products;
drop policy if exists lf_v2_admin_write on public.flavors;
drop policy if exists lf_v2_admin_write on public.settings;

do $$
declare t text;
begin
  foreach t in array array['categories','products','flavors','settings'] loop
    execute format('create policy lf_v2_admin_insert on public.%I for insert to authenticated with check(public.lf_is_admin())',t);
    execute format('create policy lf_v2_admin_update on public.%I for update to authenticated using(public.lf_is_admin()) with check(public.lf_is_admin())',t);
    execute format('create policy lf_v2_admin_delete on public.%I for delete to authenticated using(public.lf_is_admin())',t);
  end loop;
end $$;

-- La lectura ya está cubierta por lf_v2_read; las escrituras quedan separadas.
drop policy if exists lf_v2_write on public.production_days;
drop policy if exists lf_v2_write on public.production_items;

create policy lf_v2_production_insert on public.production_days for insert to authenticated with check(public.lf_is_member());
create policy lf_v2_production_update on public.production_days for update to authenticated using(public.lf_is_member()) with check(public.lf_is_member());
create policy lf_v2_production_delete on public.production_days for delete to authenticated using(public.lf_is_member());

create policy lf_v2_production_items_insert on public.production_items for insert to authenticated with check(public.lf_is_member());
create policy lf_v2_production_items_update on public.production_items for update to authenticated using(public.lf_is_member()) with check(public.lf_is_member());
create policy lf_v2_production_items_delete on public.production_items for delete to authenticated using(public.lf_is_member());

-- Optimiza la política de perfiles.
drop policy if exists lf_v2_profile_read on public.profiles;
create policy lf_v2_profile_read on public.profiles for select to authenticated
using(user_id=(select auth.uid()) or (select public.lf_is_admin()));

-- Estas funciones se ejecutan únicamente mediante triggers.
revoke execute on function public.lf_log() from public, anon, authenticated;
revoke execute on function public.lf_set_order_number() from public, anon, authenticated;

-- Función heredada: la app nueva no la utiliza y no debe quedar expuesta como RPC.
revoke execute on function public.is_admin() from public, anon, authenticated;

commit;
