# La Fábrica · Gestión interna

## Base de datos

Los seis scripts SQL de esta carpeta ya fueron aplicados y verificados en el proyecto Supabase **La fabrica gestion**. Incluyen esquema, funciones, seguridad RLS, catálogo inicial y ajustes de permisos.

## Aplicación web

El archivo `index.html` contiene la aplicación interna publicada con GitHub Pages. La página pública de pedidos está en otro repositorio y no se modifica desde acá.

### Módulos disponibles

- **Inicio:** contadores, últimos pedidos y producción del día.
- **Clientes:** alta, edición, búsqueda y activación/desactivación.
- **Pedidos:** creación y edición con varios productos/sabores, cálculo de totales desde los precios del catálogo y cambios de estado.
- **Producción:** planificación por fecha, carga de productos/sabores/cantidades, seguimiento de elaboraciones realizadas y comparación con pedidos.
- **Historial:** búsqueda por período, cliente y estado; reporte de ventas entregadas por producto y sabor.
- **Catálogo:** (solo administrador) productos, precios, categorías y sabores; permite activar/desactivar productos.
- **Administración:** (solo administrador) habilitar o retirar acceso de familia a usuarios que ya hayan iniciado sesión.

### Seguridad y comportamiento

- Acceso mediante Supabase Auth con enlace por correo.
- Roles `admin` y `familia` verificados desde `profiles`.
- RLS habilitado en las 11 tablas públicas.
- La escritura de pedidos se realiza mediante `lf_save_order`, que calcula el precio desde `products.price`; el navegador no decide el precio.
- Los pedidos entregados o cancelados solo pueden editarse por el administrador.
- Los usuarios familia no pueden modificar el catálogo ni administrar accesos.
- No se eliminan físicamente clientes; se desactivan para conservar el historial.

### Notas

- La comparación de producción considera pedidos pendientes, confirmados y en preparación con fecha de entrega hasta la fecha elegida (o sin fecha de entrega).
- El reporte de ventas toma pedidos con estado `entregado` y usa la fecha de creación del pedido.
- La tabla `production_days` admite un solo registro por fecha.
