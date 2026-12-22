# La Fábrica 2.0 · SQL revisado

Estos archivos contienen la base SQL recibida y los ajustes de revisión.

## Orden de ejecución en Supabase

1. `01_esquema.sql`
2. El archivo original `02_funciones_triggers.sql` que contiene las funciones `lf_*`.
3. `03_seguridad_corregida.sql` (usar este en lugar del bloque 03 original).
4. El bloque original `04_catalogo_inicial.sql`.
5. `05_ajustes_funciones.sql`.

Los bloques 02 y 04 fueron recibidos en el chat, pero todavía no están guardados como archivos independientes en este repositorio.

## Cambios aplicados en la revisión

- El bloque 03 corregido elimina únicamente políticas cuya lista de roles sea exactamente `{authenticated}`. Conserva políticas exclusivas de `anon` o `public`.
- Si detecta políticas que mezclan `authenticated` con otros roles, aborta para evitar tocar accidentalmente una política compartida.
- El bloque 05 impide crear otro administrador desde el panel.
- Los pedidos toman el precio desde `products.price`; el navegador ya no puede enviar un precio alternativo.
- Los sabores se validan contra `flavors` y deben estar activos.

## Antes de ejecutar

No se ejecutó ningún SQL contra Supabase. Primero hay que revisar el resultado de políticas y verificar que no existan números de pedido duplicados ni más de un día de producción por fecha, porque los índices únicos del esquema podrían fallar si ya hay duplicados.

La web pública de pedidos no se modificó. El `index.html` actual del portal interno tampoco se reemplazó: estos cambios son únicamente SQL y todavía falta conectar los módulos de pedidos, catálogo, producción, reportes y administración en el frontend.
