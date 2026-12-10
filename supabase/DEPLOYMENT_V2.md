# Despliegue de Supabase V2 — GME Project

> Estado: guía preparada; el esquema aún no ha sido ejecutado ni validado en una instancia Supabase.

## Requisito previo

Crear un proyecto Supabase nuevo e independiente para GME Project. No reutilizar el proyecto de ACUSMA ni otra aplicación. El esquema V2 se diseñó para una base nueva; no ejecutarlo sobre una base con datos existentes sin preparar una migración específica.

## Instalación

1. En Supabase, crear el proyecto y esperar a que la base de datos esté disponible.
2. Abrir SQL Editor y ejecutar el contenido completo de supabase/schema_v2.sql.
3. Revisar el resultado de ejecución y resolver cualquier error antes de continuar. No asumir que la ejecución fue exitosa por haber pegado el SQL.
4. En Authentication → Providers, habilitar Email si se usará acceso por correo y contraseña. Configurar confirmación de correo de acuerdo con la política de la organización.
5. En Project Settings → API, copiar el Project URL y la clave pública anon/publishable.
6. Abrir GME Project V2 → Base de datos y acceso. Ingresar URL y clave pública, guardar y probar conexión.
7. Crear una cuenta o iniciar sesión. Después, crear la organización GME y los proyectos de trabajo.
8. Probar con dos usuarios de prueba: uno con rol viewer y otro con rol de edición. Confirmar que viewer puede consultar, pero no insertar, actualizar ni eliminar registros.

## Seguridad

- La clave pública anon/publishable está diseñada para uso en navegador; su seguridad depende de RLS.
- Nunca introducir service_role, contraseñas de base de datos ni secretos privados en el frontend, en GitHub o en el chat.
- No desactivar RLS para resolver errores de permisos.
- El esquema diferencia lectura de miembros y escritura de miembros distintos de viewer. Los roles de edición aún no tienen permisos granulares por módulo; la aprobación de valorizaciones y cambios de roles requiere una política específica.
- Ejecutar las pruebas con información ficticia y revisar los registros de Auth y Postgres antes de cargar datos reales.

## Alcance conectado actualmente

El adaptador web permite configurar Supabase, comprobar conexión, crear/iniciar/cerrar sesión, crear una organización mediante gme_create_organization y listar organizaciones y proyectos, además de crear proyectos.

**No están sincronizados todavía** el presupuesto, catálogo de recursos, precios históricos, APU, metrados, árbol de presupuesto, fórmula polinómica, programación ni valorizaciones. Esos módulos permanecen en el almacenamiento local del navegador. La sincronización requiere operaciones transaccionales y pruebas de consistencia; no debe simularse como si ya existiera.

## Pruebas antes de producción

- Ejecutar el SQL completo en una instancia nueva.
- Probar cada política RLS con usuarios de todos los roles.
- Intentar referencias cruzadas entre organizaciones y presupuestos para confirmar que los triggers las rechazan.
- Probar alta, edición, baja, restauración y concurrencia.
- Revisar snapshots, auditoría, integridad referencial y copias de seguridad.
- No migrar a producción hasta que las pruebas estén documentadas y aprobadas.
