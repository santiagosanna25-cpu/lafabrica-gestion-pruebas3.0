-- LA FÁBRICA 2.0 · 04 Catálogo inicial. No pisa precios ya editados.
begin;
insert into public.categories(name,sort) values('Quesos',1),('Quesillos',2),('Salames',3),('Dulces',4),('Otros productos',5) on conflict(name) do nothing;
insert into public.products(name,category_id,price,unit,has_flavors)
select v.n,c.id,v.p::numeric,v.u,v.f from (values
 ('Criollitos','Quesos',4800,'unidad',true),('Al vacío','Quesos',5000,'unidad',true),
 ('Queso criollo','Quesos',8300,'unidad',true),('Queso criollo grande','Quesos',8800,'unidad',true),
 ('Medianos','Quesos',5800,'unidad',true),('Cáscara roja','Quesos',8500,'unidad',true),
 ('Holanda','Quesos',8500,'unidad',true),('Semiduro','Quesos',9000,'unidad',true),('Barra','Quesos',10000,'unidad',true),
 ('Quesillos postre','Quesillos',19000,'unidad',false),('Salames','Salames',17500,'kg',false),
 ('Provoletas','Otros productos',null,'unidad',false),('Rollitos','Otros productos',null,'unidad',false),
 ('Caciocavallo','Otros productos',null,'unidad',false),('Dulce de leche','Dulces',null,'unidad',false),
 ('Dulce de cayote','Dulces',null,'unidad',false),('Ricota','Otros productos',null,'unidad',false),
 ('Yogur griego','Otros productos',null,'unidad',false)
) v(n,cat,p,u,f) join public.categories c on c.name=v.cat on conflict(name) do nothing;
insert into public.flavors(name) select unnest(array['Natural','Orégano','Ají','Chimi','Pimienta','Provenzal','Albahaca','Pesto','Locoto','Venezolano']) on conflict(name) do nothing;
commit;
