# GME Project

Sistema web de ingeniería y gestión de obras para GME Constructores.

## Estado del proyecto

La versión publicada inicialmente es un prototipo. Se inició una reestructuración v2 en la rama `restructure/s10-inspired-core` para separar catálogos maestros, instancias de presupuesto, APU congelados por versión, subpresupuestos, jerarquía de partidas, procesamiento, control multiempresa y trazabilidad.

- Diseño de datos: `supabase/schema_v2.sql`.
- Arquitectura funcional: `docs/ARQUITECTURA_V2.md`.
- La rama v2 todavía no está desplegada en GitHub Pages y su SQL aún requiere pruebas en una instancia Supabase de desarrollo.

## Primera versión (0.1.0)

Incluye una interfaz funcional de demostración con:
- Gestión de proyectos.
- Hoja de metrados con cálculo dimensional.
- Presupuesto y partidas vinculables a la hoja de metrados.
- Catálogo de insumos clasificado por tipo, familia/subtipo, código interno GME y código de Índice Unificado (IU) del INEI.
- Módulo inicial de fórmula polinómica: monomios, coeficientes, códigos IU, índices base y del mes, validaciones estructurales y cálculo del factor K.
- Esquema Supabase para múltiples fórmulas por proyecto, agrupadas por obra, y hasta ocho monomios por fórmula.
- APU inicial por partida: coeficiente de consumo × precio del recurso, con cálculo automático del precio unitario.
- Presupuesto analítico calculado desde los recursos incorporados a los APU.
- Parámetros económicos.
- Presupuesto analítico referencial.
- Programación Gantt con cálculo CPM básico (relaciones FS).
- Cronograma valorizado referencial.
- Registro de valorizaciones mensuales.
- Curva S, indicadores EVM y escenario lineal de retraso.
- Catálogo de recursos.
- Exportación CSV y respaldo JSON.

## Publicar en GitHub Pages

1. En el repositorio, abre **Settings → Pages**.
2. En **Build and deployment**, selecciona **Deploy from a branch**.
3. Selecciona la rama **main** y la carpeta **/(root)**.
4. Guarda y espera a que GitHub publique el sitio.

URL esperada: https://guive3-beep.github.io/gme-project/

## Ejecutar localmente

Abre `index.html` en un navegador. No requiere compilación para esta primera versión.

## Persistencia actual

Los datos se guardan en el almacenamiento local del navegador. Exporta respaldos JSON. La configuración de URL y clave pública de Supabase se almacena localmente, pero la sincronización todavía no está conectada.

## Supabase

El esquema inicial está en `supabase/schema.sql`. Para usarlo:
1. Crea un proyecto Supabase independiente para GME Project.
2. Ejecuta el SQL desde Supabase → SQL Editor.
3. Define las políticas RLS por organización y membresía antes de habilitar acceso desde el navegador.
4. Integra el cliente Supabase y las operaciones CRUD en el frontend.

Nunca incluyas una clave `service_role` en el frontend. Usa únicamente la clave pública y políticas RLS correctamente configuradas.

## Alcance y limitaciones importantes

Esta versión es un prototipo funcional inicial, no un reemplazo certificado de S10 o Microsoft Project. El APU permite una descomposición básica por recursos y calcula el PU como suma de coeficiente × precio; todavía requiere incorporar rendimientos por cuadrilla, leyes sociales, cargas, desperdicios, transporte, equipos auxiliares y reglas de cálculo específicas. La fórmula polinómica de esta iteración requiere ingreso manual de coeficientes e índices oficiales; todavía no genera automáticamente los coeficientes desde la incidencia del presupuesto ni importa la serie mensual del INEI. La validación no sustituye la revisión de la fórmula aprobada ni del marco normativo aplicable. Los clasificadores del presupuesto analítico son referenciales y deben adecuarse al proyecto y entidad. El CPM considera dependencias FS y duraciones simplificadas; aún no gestiona calendarios, restricciones, adelantos/retrasos ni todos los tipos de vínculo. La proyección lineal no sustituye una reprogramación de ruta crítica. Las valorizaciones aún no calculan reajustes, amortizaciones, retenciones, deductivos ni reglas contractuales.

Antes de utilizarlo en expedientes, licitaciones o valorizaciones oficiales, validar los motores de cálculo y formatos aplicables al contrato y normativa vigente.


## Nueva interfaz GME Project V2

Se incorporó una nueva interfaz de trabajo en [`/v2/`](./v2/index.html), separada del prototipo anterior. Incluye presupuesto jerárquico, catálogo de insumos por tipo, APU por recursos, hoja de metrados, programación Gantt simplificada, registro de valorizaciones, curva S ilustrativa, presupuesto analítico, composición preliminar de fórmula polinómica y exportación CSV/JSON.

**Estado técnico:** esta interfaz usa `localStorage` del navegador y datos de demostración; todavía no tiene autenticación ni conexión a Supabase. El cronograma no calcula CPM completo; la curva S es ilustrativa y no permite sustentar retrasos contractuales. Los códigos IU y los componentes de fórmula requieren validación con fuentes oficiales y el expediente aplicable. El esquema SQL v2 permanece pendiente de pruebas en una instancia de desarrollo Supabase independiente.

Para abrir la interfaz desde GitHub Pages, una vez que esta rama esté publicada: `https://guive3-beep.github.io/gme-project/v2/`.


## Avance de reestructuración V2 (rama `restructure/s10-inspired-core`)

Se incorporaron los siguientes componentes adicionales:
- Motor de dominio independiente para cálculo de presupuesto, descomposición APU, validación estructural de fórmula polinómica y programación CPM con precedencias FS.
- Validaciones de códigos/partidas, detección de recursos inexistentes en APU y protección contra eliminación de recursos que están siendo utilizados.
- Adaptador opcional Supabase v2 para guardar URL y clave pública, probar conexión, autenticarse, crear una organización mediante RPC y consultar organizaciones.
- Políticas RLS diferenciadas para lectura de miembros y escritura de roles distintos de `viewer`.
- Triggers SQL para impedir referencias cruzadas entre organizaciones, presupuestos y proyectos en componentes de catálogo, partidas, APU, árbol, valorizaciones y dependencias.
- Pruebas de regresión del motor en `v2/tests/core.test.cjs`.

### Qué está comprobado y qué falta

- Los archivos JavaScript de V2 fueron analizados sintácticamente en el entorno de trabajo y se ejecutaron comprobaciones funcionales del motor de cálculo con casos controlados.
- El esquema SQL fue revisado estáticamente para corregir delimitadores de funciones y políticas; **no se ha ejecutado en PostgreSQL/Supabase**. Los triggers y políticas requieren pruebas de integración y revisión de seguridad antes de producción.
- La autenticación y el alta/consulta de organizaciones están preparadas en el conector, pero necesitan la URL y clave pública de un proyecto Supabase exclusivo de GME.
- Los datos de presupuesto, APU, metrados, programación y valorizaciones todavía no se sincronizan con Supabase; continúan en `localStorage`.
- El árbol de presupuesto, las revisiones versionadas, APU congelados, valorizaciones detalladas, pie configurable, fórmula K con índices ingresados e informes CSV ya cuentan con implementación local en V2. La sincronización remota y las validaciones normativas/contractuales siguen pendientes.
- La programación V2 calcula CPM con relaciones FS, SS, FF y SF, desfases y días corridos; no incorpora calendarios laborales, restricciones avanzadas ni nivelación de recursos.

No cargar este esquema en producción ni usar los resultados de demostración como sustento de expediente, licitación, valorización o reajuste contractual sin las pruebas y validaciones correspondientes.


La hoja de presupuesto V2 ahora conserva relaciones padre-hijo entre títulos, subtítulos y partidas en los datos locales, representa el árbol recursivamente, limita el movimiento a elementos hermanos y elimina descendientes junto con su elemento superior. Se añadió validación de tipos de padre y detección de ciclos. Las pruebas automatizadas se ejecutan mediante el workflow `.github/workflows/v2-tests.yml` en GitHub Actions cuando se active para la rama.


Guía de despliegue y seguridad de Supabase V2: [supabase/DEPLOYMENT_V2.md](./supabase/DEPLOYMENT_V2.md).


## V2 — operación local sin Supabase

La rama `restructure/s10-inspired-core` ahora desarrolla una aplicación de trabajo local sin exigir conexión a Supabase. Incluye administración de varios proyectos locales, subpresupuestos, catálogos de unidades/títulos/partidas/recursos, historial de precios, APU con precios congelados, plantillas APU, pie de presupuesto configurable, metrados, programación CPM con vínculos FS/SS/FF/SF y desfases, proyección de retraso, valorización por partida y periodo, curva S derivada de programación/valorizaciones, fórmula K con índices ingresados, versiones del presupuesto e importación/exportación CSV y JSON.

Los datos se conservan en el navegador mediante `localStorage`; no se sincronizan entre equipos o usuarios. Los alcances, límites y procedimientos están descritos en [docs/OPERACION_LOCAL_V2.md](./docs/OPERACION_LOCAL_V2.md). El conector Supabase permanece opcional y no se requiere configurar ni conectar un proyecto para utilizar los módulos locales.

La automatización de GitHub Actions ejecuta pruebas del motor y pruebas de humo para el renderizado de los módulos locales. Consultar el último commit de la rama para conocer el resultado vigente. La V2 sigue en rama de desarrollo y no reemplaza aún la aplicación de `main` ni la versión publicada en Pages.


El catálogo local también incluye títulos reutilizables; las pruebas de humo recorren el módulo y verifican operaciones de proyecto, partida y valorización sin conexión a Supabase.
