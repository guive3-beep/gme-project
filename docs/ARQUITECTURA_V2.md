# Arquitectura funcional y de datos — GME Project v2

## Objetivo

Evolucionar el prototipo de GME Project hacia una aplicación multiobra para costos, presupuestos, planificación y control. Se toma como referencia el flujo funcional de sistemas de costos y presupuestos como S10, sin copiar código, interfaz exacta ni estructura de base de datos propietaria.

## Flujo de trabajo de presupuestos

1. Registrar organización y proyectos.
2. Crear uno o varios presupuestos por proyecto: base, contractual, meta, adicional, deductivo o reformulado.
3. Crear subpresupuestos por especialidad o componente.
4. Construir el árbol de presupuesto: títulos, subtítulos y partidas.
5. Insertar partidas desde catálogo o crear partidas propias.
6. Vincular metrados y hojas de cálculo.
7. Elaborar APU por partida a partir de recursos, subpartidas, cuadrillas, rendimientos y precios.
8. Procesar el presupuesto y congelar los precios y descripciones usados.
9. Definir gastos generales y el diseño del pie.
10. Generar relación consolidada de insumos, presupuesto analítico y fórmula polinómica.
11. Emitir reportes, exportar e importar presupuestos.
12. Transferir las partidas aprobadas a programación, valorizaciones y control de obra.

## Principios de datos

### Catálogos maestros vs. datos del presupuesto

Los catálogos son reutilizables y se mantienen independientemente: unidades, recursos, precios históricos, índices unificados y series mensuales, títulos y partidas, composición base de APU.

Al incorporar una partida al presupuesto, el sistema crea una instancia presupuestal. Su APU guarda snapshots de código, descripción, unidad, IU, coeficiente y precio. Modificar el catálogo después no cambia un presupuesto procesado o aprobado.

### Jerarquía

La jerarquía de presentación está separada de los registros económicos:
- project_budgets: versiones/tipos de presupuesto.
- subbudgets: componentes del presupuesto.
- budget_tree: orden y jerarquía de títulos, subtítulos y partidas.
- budget_items: cantidades, unidades, precios y costo directo de cada partida.
- budget_item_apu: recursos/subpartidas congelados en el análisis de cada partida.

### Versionado y trazabilidad

Un presupuesto puede tener varias versiones y tipos. El estado aprobado/bloqueado debe ser inmutable desde la interfaz ordinaria; las modificaciones posteriores deben generar una nueva revisión o versión. budget_revisions conserva snapshots JSON y audit_log está preparado para registrar operaciones.

### Multiempresa y permisos

Cada dato operativo pertenece a una organización. Los proyectos se aíslan por membresía. Los roles iniciales son owner, admin, engineer, budgeter, resident y viewer. Las políticas RLS son parte del diseño, pero deben probarse con cuentas y roles reales antes de producción.

## Módulos de aplicación

### Catálogos
Recursos, unidades, precios históricos, IU/índices, títulos, partidas, plantillas de APU y favoritos.

### Formulación
Datos generales, subpresupuestos, árbol del presupuesto, metrados, APU, procesamiento, gastos generales, pie del presupuesto, fórmula polinómica, relación de insumos y reportes.

### Planeamiento
EDT/WBS, calendarios, dependencias FS/SS/FF/SF, línea base, CPM y cronograma valorizado.

### Ejecución y control
Valorizaciones por periodo y partida, acumulados, reajustes, amortizaciones, retenciones, deductivos/adicionales, costos reales, curva S y EVM.

### Intercambio
Importación/exportación Excel/CSV y respaldos JSON con validación previa, reporte de errores y registro de transferencias.

## Reglas críticas

- No sumar proyectos de distintas monedas sin conversión explícita.
- No alterar snapshots de APU al cambiar el catálogo.
- No asignar IU ni índices oficiales por inferencia.
- Registrar periodo y base de cada índice.
- No asumir IGV, gastos generales, utilidad, retenciones ni amortizaciones: dependen del contrato y configuración aplicable.
- Las valorizaciones deben calcular cantidades del periodo, acumuladas y saldo por partida; no ser solo un monto global.
- El procesamiento debe ser reproducible y transaccional: o se guarda toda la versión procesada, o no se guarda ninguna parte.
- Mantener identificadores UUID, claves foráneas, restricciones, índices y RLS.

## Estado de implementación

- supabase/schema_v2.sql: primera versión del modelo relacional normalizado.
- El frontend actual sigue siendo el prototipo monolítico y guarda en localStorage.
- Aún falta implementar la capa de acceso a datos Supabase, autenticación, CRUD transaccional, migración de datos locales, interfaz v2 y pruebas RLS.
- No ejecutar el esquema en una base productiva sin revisión y pruebas en un proyecto Supabase independiente de GME.

## Implementación incremental y controles añadidos

La interfaz V2 incorpora un motor de dominio separado (`core.js`) para mantener los cálculos fuera de la capa de presentación. El presupuesto conserva su cálculo desde partidas y precios unitarios; el APU calcula el costo unitario a partir de factores y precios del catálogo; la validación de fórmula revisa suma de coeficientes, umbral, número de monomios y cantidad de IU declaradas; el cronograma calcula fechas tempranas/tardías y holgura con relaciones FS sobre días corridos.

El conector `db.js` permite configurar el cliente público de Supabase, iniciar/cerrar sesión, crear una organización mediante la función RPC y consultar membresías. No contiene clave privilegiada. La pantalla de conexión deja explícito que el resto de módulos aún no está sincronizado.

El SQL V2 añade controles RLS para que el rol `viewer` sea de solo lectura y triggers que verifican referencias dentro de la misma organización, presupuesto o proyecto. Estos controles son una base de diseño, no una certificación: deben probarse con usuarios y datos de prueba en un proyecto Supabase aislado antes de cualquier uso real.

## Pendientes de cierre funcional

1. Ejecutar y corregir el SQL en PostgreSQL/Supabase de desarrollo; añadir pruebas de RLS para cada rol.
2. Construir la jerarquía persistente proyecto → presupuesto → subpresupuesto → títulos/subtítulos → partidas, conectada a `budget_tree` y `budget_items`.
3. Integrar CRUD transaccional de catálogos, unidades, precios históricos y plantillas APU; al insertar en un presupuesto, guardar snapshots inmutables de descripción, unidad, IU y precio.
4. Completar procesamiento de presupuesto, gastos generales y pie configurable, impuestos y reportes.
5. Integrar hojas de metrados con sus fórmulas, parciales y vínculo con partidas.
6. Completar fórmula polinómica con IU y series oficiales verificadas, periodos base/mes, coeficientes derivados de incidencia y validación normativa.
7. Completar programación con calendarios, vínculos FS/SS/FF/SF, restricciones, ruta crítica y cronograma valorizado.
8. Completar valorización mensual por partida, acumulados, reajustes, amortizaciones, retenciones, deductivos y estados de aprobación conforme al contrato.
9. Generar curva S desde el cronograma valorizado y la ejecución real; calcular escenarios de retraso con supuestos explícitos.
10. Ejecutar pruebas automatizadas de interfaz, persistencia, permisos, importación/exportación y restauración; luego publicar una versión de prueba en Pages.
