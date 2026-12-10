# Despliegue de Supabase V2 — GME Project

> Estado: el proyecto Supabase de GME ya está configurado como destino predeterminado del conector web. El esquema SQL todavía debe ejecutarse y probarse en el proyecto.

## Proyecto configurado

- Project URL: `https://tjjvbtavaypxrgrkxsxx.supabase.co`
- Clave: publishable key configurada en `v2/db.js` para uso público desde el navegador.
- No se incluye ninguna clave `service_role`, contraseña de base de datos ni secreto administrativo.

La URL y la clave pública también aparecen precargadas en la vista **Base de datos / acceso**. El usuario puede guardarlas desde esa pantalla si modifica la configuración en su navegador.

## Paso pendiente: desplegar el esquema

1. Abrir el proyecto GME en Supabase.
2. Ir a SQL Editor.
3. Abrir el archivo `supabase/schema_v2.sql` de esta rama y copiar su contenido completo.
4. Ejecutarlo en el SQL Editor.
5. Revisar el resultado de ejecución y confirmar que termina sin errores. No asumir que se ejecutó correctamente por haber pegado el SQL.
6. En Authentication → Providers, habilitar Email si se usará acceso por correo y contraseña. Configurar confirmación de correo de acuerdo con la política de la organización.
7. Abrir GME Project V2 → Base de datos / acceso y pulsar **Probar conexión**. La pantalla diferencia entre conexión API y disponibilidad del esquema.

**No se debe crear aún una organización ni cargar datos reales hasta confirmar que el esquema se ejecutó correctamente.**

## Seguridad

- La clave `sb_publishable_…` está diseñada para uso público desde el navegador; su seguridad depende de RLS.
- Nunca introducir `service_role`, contraseñas de base de datos ni secretos privados en el frontend, en GitHub o en el chat.
- No desactivar RLS para resolver errores de permisos.
- El esquema diferencia lectura de miembros y escritura de miembros distintos de viewer; los roles de edición aún no tienen permisos granulares por módulo.
- Ejecutar las pruebas con información ficticia y revisar los registros de Auth y Postgres antes de cargar datos reales.

## Alcance conectado

El adaptador web permite configurar Supabase, comprobar conexión, crear/iniciar/cerrar sesión, crear una organización mediante `gme_create_organization` y listar organizaciones y proyectos, además de crear proyectos.

**Todavía no están sincronizados** el presupuesto, catálogo de recursos, precios históricos, APU, metrados, árbol de presupuesto, fórmula polinómica, programación ni valorizaciones. Esos módulos permanecen en el almacenamiento local del navegador. La sincronización requiere operaciones transaccionales y pruebas de consistencia; no debe presentarse como implementada.

## Pruebas antes de producción

- Ejecutar el SQL completo en el proyecto GME y comprobar que no haya errores.
- Probar cada política RLS con usuarios de todos los roles.
- Intentar referencias cruzadas entre organizaciones y presupuestos para confirmar que los triggers las rechazan.
- Probar alta, edición, baja, restauración y concurrencia.
- Revisar snapshots, auditoría, integridad referencial y copias de seguridad.
- No migrar a producción hasta que las pruebas estén documentadas y aprobadas.
