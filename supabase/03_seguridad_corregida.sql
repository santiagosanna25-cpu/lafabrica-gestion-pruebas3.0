-- LA FÁBRICA 2.0 · 03 Seguridad corregida
-- Reemplaza políticas exclusivas de authenticated. Conserva políticas anon/public.
-- Si encuentra una política mixta (authenticated + otro rol), aborta para revisión manual.
begin;

do $$
declare r record; t text;
begin
  if exists (
    select 1 from pg_policies
    where schemaname='public'
      and tablename in ('profiles','customers','orders','order_items','production_days','production_items','categories','products','flavors','settings','activity_log')
      and 'authenticated'=any(roles)
      and roles <> array['authenticated']::name[]
  ) then
    raise exception 'Hay políticas que combinan authenticated con otros roles. Revisalas antes de continuar; no se modificó ninguna política.';
  end if;

  for r in
    select tablename,policyname from pg_policies
    where schemaname='public'
      and roles=array['authenticated']::name[]
      and tablename in ('profiles','customers','orders','order_items','production_days','production_items','categories','products','flavors','settings','activity_log')
  loop
    execute format('drop policy %I on public.%I',r.policyname,r.tablename);
  end loop;

  foreach t in array array['profiles','customers','orders','order_items','production_days','production_items','categories','products','flavors','settings','activity_log'] loop
    execute format('alter table public.%I enable row level security',t);
    execute format('grant select,insert,update,delete on public.%I to authenticated',t);
  end loop;

  foreach t in array array['customers','orders','order_items','production_days','production_items','categories','products','flavors','settings'] loop
    execute format('create policy lf_v2_read on public.%I for select to authenticated using(public.lf_is_member())',t);
  end loop;

  foreach t in array array['production_days','production_items'] loop
    execute format('create policy lf_v2_write on public.%I for all to authenticated using(public.lf_is_member()) with check(public.lf_is_member())',t);
  end loop;

  foreach t in array array['categories','products','flavors','settings'] loop
    execute format('create policy lf_v2_admin_write on public.%I for all to authenticated using(public.lf_is_admin()) with check(public.lf_is_admin())',t);
  end loop;
end $$;

create policy lf_v2_customer_insert on public.customers for insert to authenticated with check(public.lf_is_member());
create policy lf_v2_customer_update on public.customers for update to authenticated using(public.lf_is_member()) with check(public.lf_is_member());
create policy lf_v2_customer_delete on public.customers for delete to authenticated using(public.lf_is_admin());
create policy lf_v2_profile_read on public.profiles for select to authenticated using(user_id=auth.uid() or public.lf_is_admin());
create policy lf_v2_activity_read on public.activity_log for select to authenticated using(public.lf_is_admin());

grant usage on all sequences in schema public to authenticated;

do $$ declare f regprocedure;
begin
  for f in
    select oid::regprocedure from pg_proc
    where pronamespace='public'::regnamespace and proname like 'lf\_%' escape '\'
  loop
    execute format('revoke execute on function %s from public, anon',f);
    execute format('grant execute on function %s to authenticated',f);
  end loop;
end $$;

commit;

select tablename,policyname,roles,cmd,qual,with_check
from pg_policies where schemaname='public' order by tablename,policyname;
