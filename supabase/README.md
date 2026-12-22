# La Fábrica 2.0 · SQL revisado

Archivos SQL del proyecto de gestión interna.

## Orden de ejecución

Los seis scripts ya fueron aplicados y verificados en el proyecto Supabase **La fabrica gestion**:

1. `01_esquema.sql` — tablas, columnas e índices.
2. `02_funciones_triggers.sql` — funciones y triggers.
3. `03_seguridad_corregida.sql` — políticas RLS y permisos. Reemplaza el bloque 03 original.
4. `04_catalogo_inicial.sql` — categorías, productos y sabores iniciales.
5. `05_ajustes_funciones.sql` — validación de clientes, productos, sabores y precios desde la base.
6. `06_ajustes_seguridad.sql` — endurecimiento de permisos y optimización de políticas.

## Verificaciones realizadas

- Se confirmó que el usuario administrador original sigue siendo el único perfil con rol `admin`.
- Se conservaron los clientes existentes.
- Se activó RLS en las 11 tablas del esquema público.
- Se confirmó que no hay políticas RLS públicas/anon que hayan sido eliminadas.
- Las funciones internas no quedan ejecutables por `anon`; las funciones RPC necesarias para la app requieren autenticación y validan el rol.
- El catálogo inicial quedó cargado: 5 categorías, 18 productos y 10 sabores (incluido Venezolano).
- Se comprobó dentro de una transacción revertida que los triggers de auditoría y numeración de pedidos funcionan.
- Las migraciones quedaron registradas en Supabase.

## Advertencias restantes

El asesor de Supabase mantiene un aviso de protección contra contraseñas filtradas desactivada en Auth. También señala que algunas funciones `SECURITY DEFINER` son ejecutables por usuarios autenticados; las funciones que necesita la app se mantienen así y verifican permisos internamente. Las funciones auxiliares y de triggers que no necesitan llamadas directas fueron restringidas.

La web pública de pedidos no se modificó. El frontend de gestión interna todavía necesita conectar sus módulos de pedidos, catálogo, producción, reportes y administración a estas tablas y funciones.
