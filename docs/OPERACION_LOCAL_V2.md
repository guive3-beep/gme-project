# GME Project V2 — funcionamiento local sin Supabase

## Estado de operación

La V2 puede utilizarse sin configurar Supabase. Los datos se guardan en el almacenamiento local del navegador mediante localStorage. Cada proyecto local tiene una copia independiente y se puede exportar/importar un respaldo JSON.

Esto significa que los datos quedan en el navegador y perfil del equipo donde se registran. No hay sincronización entre equipos, usuarios ni navegadores; limpiar los datos del navegador puede eliminarlos. Mantener respaldos JSON es responsabilidad del usuario.

## Módulos locales incorporados

1. **Proyectos locales:** alta y cambio entre proyectos con datos aislados.
2. **Subpresupuestos:** división por componentes/sectores y selección del subpresupuesto activo.
3. **Catálogo de títulos:** biblioteca reutilizable de títulos para estructurar nuevos presupuestos.
3. **Presupuesto:** árbol de títulos, subtítulos y partidas; edición, inserción, movimiento, duplicación y eliminación con descendientes.
4. **Catálogo de recursos:** materiales, mano de obra, equipos, servicios, subcontratos y otros; unidad, IU y precio.
5. **Historial de precios:** registra fecha, precio anterior, nuevo precio y referencia cuando se modifica el catálogo.
6. **Unidades:** mantenimiento de unidades locales y control básico de uso.
7. **Catálogo de partidas:** copia de partidas y APU para reutilización entre presupuestos del mismo proyecto.
8. **APU:** factores de consumo, costo por recurso, edición de factores y aplicación del costo calculado a la partida. Cada línea nueva conserva el precio, descripción, tipo y unidad del recurso al momento de incorporarla.
9. **Plantillas APU:** guardar y aplicar descomposiciones de recursos.
10. **Metrados:** hojas por partida con número, largo, ancho y alto; el metrado se acumula en la partida.
11. **Programación:** actividades, duraciones, precedencias FS, CPM con vínculos FS, SS, FF y SF, desfases (lag), holgura, ruta crítica y asignación de partidas presupuestales.
12. **Valorizaciones:** cantidades ejecutadas por partida y periodo; congela el precio unitario usado en el periodo y valida el metrado acumulado contra la cantidad contractual.
13. **Curva S:** curva programada ponderada por el valor de las partidas vinculadas a actividades y curva real a partir de valorizaciones registradas.
14. **Presupuesto analítico:** agrupación por tipo de recurso y monto de partidas sin APU descompuesto.
15. **Fórmula polinómica:** validación aritmética de coeficientes y formato IU; cálculo K solo para monomios con un IU y valores base/actual ingresados.
16. **Proyección de retraso:** estimación CPM basada en avance real declarado, precedencias FS y ritmo lineal; permite ingresar un costo indirecto diario para estimar impacto económico por extensión.
16. **Versiones del presupuesto:** instantáneas locales y restauración con copia de seguridad previa.
17. **Importación y exportación:** CSV para presupuesto jerárquico, insumos, historial de precios, APU, analítico, metrados, valorizaciones y programación; JSON para respaldo integral.

## Reglas de cálculo y límites conocidos

- El presupuesto calcula costo directo desde metrado × precio unitario, GG y utilidad sobre costo directo, incorpora componentes configurables fijos o porcentuales en el pie, y calcula el IGV sobre el subtotal resultante. Verifica la base tributaria y las condiciones del contrato antes de utilizarlo en un expediente.
- El APU calcula factor × precio de recurso. Los precios congelados conservan la base del APU; al editar el recurso del catálogo no se altera esa línea ya registrada.
- Los metrados automáticos se basan en la unidad: m² = N × L × A; m³ = N × L × A × H; otras unidades = N × L. Las fórmulas especiales deben revisarse manualmente.
- CPM admite relaciones FS, SS, FF y SF, con desfases positivos o negativos; utiliza días corridos y duraciones deterministas. No incorpora calendarios laborales, restricciones, adelantos/retardos, vínculos SS/FF/SF, nivelación ni recursos.
- La curva S programada se calcula linealmente dentro de la duración CPM de cada actividad y solo pondera partidas asignadas a actividades. No distribuye automáticamente el saldo sin asignación.
- La valorización registra metrado mensual por partida y precio unitario guardado en el momento del registro. No implementa todavía adelantos, amortizaciones, retenciones, reajustes, deductivos, controversias ni circuito de aprobación.
- La fórmula K usa K = suma de coeficiente × índice actual / índice base cuando cada monomio tiene un único IU. Los monomios con múltiples IU requieren definir y validar su composición y ponderaciones; no se inventan.
- Los IU, precios, rendimientos, GG, utilidad, IGV, metrados, fechas y datos de muestra deben ser verificados por el responsable del proyecto. No son índices oficiales ni valores contractuales.
- El almacenamiento local no ofrece control multiusuario, auditoría centralizada, recuperación de servidor ni permisos.

## Pruebas

El repositorio incorpora pruebas automatizadas de motor y una prueba de humo que renderiza todos los módulos locales sin iniciar sesión ni conectar Supabase. El resultado vigente debe consultarse en GitHub Actions para el commit más reciente de esta rama.

## Pendiente antes de usar en producción

- Prueba visual manual en navegadores y resoluciones de escritorio/móvil.
- Revisión profesional de reglas de presupuesto, impuestos y normativa de reajuste aplicable.
- Validación de importación CSV con archivos externos reales y exportaciones de Excel de terceros.
- Completar calendarios, tipos de vínculo, restricciones, ruta crítica y proyección de retrasos.
- Completar componentes contractuales de valorización y fórmula polinómica con series oficiales verificadas.
- Integración de persistencia remota y multiusuario solo cuando se autorice la conexión Supabase.
- Pruebas de recuperación, integridad, migración y seguridad antes de producción.

Esta documentación describe el alcance implementado en modo local; no equivale a certificación técnica, normativa o contractual.
