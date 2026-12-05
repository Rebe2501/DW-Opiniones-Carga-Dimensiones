# Resumen para el PDF · Carga de hechos · DW_Opiniones_Rebeca

Rebeca Mary Astacio Bryan · 2025-2264 · Electiva 1 · Prof. Francis Ramírez · Sección 2026-C-3 · ITLA

- Fecha de ejecución: 2026-12-04, primera carga a las 23:38:58 y segunda a las 23:39:04 (hora local, según `etl.Auditoria`).
- Servidor: `.\SQLEXPRESS` · Base: `DW_Opiniones_Rebeca` · App: consola .NET 9 `OpinionesDW.Dimensiones` (net9.0).

## 1. Identificación del hecho

`dbo.Fact_Opinion`
- Grano: una fila por opinión (una encuesta, un comentario en redes o una reseña web).
- Claves foráneas: `Id_Tiempo` → Dim_Tiempo, `Id_Cliente_SK` → Dim_Cliente, `Id_Producto_SK` → Dim_Producto, `Id_Canal_SK` → Dim_Canal, `Id_Clasificacion_SK` → Dim_Clasificacion.
- Clave de origen: `Id_Externo` = prefijo de fuente (E, S, W) + ID original (p. ej. `E1`, `ST0001`, `WW0001`), con índice único `UX_Fact_Opinion_Externo`.
- Medidas: `Cantidad` (= 1, conteo de opiniones) y `Puntaje` (1–5; NULL en redes sociales, que no tienen nota). CHECK: Puntaje NULL o entre 1 y 5.
- `Dim_Fuente` no se enlaza al hecho porque las opiniones no traen IdFuente.

## 2. Proceso funcional

1. Origen: `surveys_part1.csv` (500), `social_comments.csv` (200) y `web_reviews.csv` (200), leídos con CsvHelper (`PipelineHechos`, después de las dimensiones).
2. Normalización y validación en C#: se quita el prefijo C/P de los IDs (C019 → 19); vacío o no numérico → NULL. Clasificación: encuestas Positiva = 1, Neutra = 2, Negativa = 3; web por Rating (4–5 = 1, 3 = 2, 1–2 = 3); redes = 0 (Sin clasificar). Puntaje fuera de 1–5 → NULL. ID repetido en la misma fuente se toma una vez.
3. Staging: `TRUNCATE staging.Opinion` + `SqlBulkCopy`.
4. `etl.sp_Cargar_Fact_Opinion` (en una transacción): cruza con Dim_Tiempo (fecha), Dim_Cliente (**versión vigente**, `Es_Actual = 1`), Dim_Producto, Dim_Canal (encuestas y redes por su Fuente; web = "Sitio web") y Dim_Clasificacion. No usa miembros desconocidos (0).
5. Inserción sin duplicados: `WHERE NOT EXISTS` sobre `Id_Externo` + índice único.
6. Auditoría por fuente en `etl.Auditoria` (Filas_Origen, Insertadas, Descartadas). Las ya cargadas no se cuentan como descartadas.

**Regla de cliente vigente (SCD 2):** no se cruza por fecha porque `Dim_Cliente.Fecha_Inicio` es el día de la carga (2026) y las opiniones son de 2024–2025; ese cruce dejaría todas las opiniones sin cliente.

## 3. Decisión A y "solo lo necesario": resultados reales

Solo se cargan las opiniones que cruzan con un cliente y un producto existentes. Lo demás se descarta y se cuenta; no se inventan clientes ni productos.

1.ª ejecución (`etl.Auditoria` Id 19–21):

| Fuente | Origen | Insertadas | Descartadas | Motivo |
|---|---|---|---|---|
| Encuestas | 500 | 6 | 494 | IdCliente o IdProducto fuera de los catálogos (clientes 1–500, productos 1–200; las encuestas llegan a 9983 y 997) |
| Redes sociales | 200 | 112 | 88 | Comentario sin cliente (anónimo) |
| Reseñas web | 200 | 200 | 0 | — |
| **Total** | **900** | **318** | **582** | |

2.ª ejecución (idempotencia, Id 28–30): Encuestas 500/0/494 · Redes sociales 200/0/88 · Reseñas web 200/0/0 → **0 insertadas**. Los descartes se repiten porque son las mismas filas que no cruzan.

- Las dimensiones salieron con 0 insertadas y 0 actualizadas en ambas ejecuciones.
- `SELECT COUNT(*) FROM dbo.Fact_Opinion` = **318**.
- Integridad: Duplicados = **0**, Con_Desconocido = **0**.

## 4. Consultas de análisis

Por canal y clasificación:

| Tipo | Canal | Clasificación | Opiniones | Puntaje promedio |
|---|---|---|---|---|
| ENCUESTA | EncuestaInterna | Negativa | 2 | 1.50 |
| ENCUESTA | EncuestaInterna | Neutra | 2 | 3.00 |
| ENCUESTA | EncuestaInterna | Positiva | 2 | 4.00 |
| SOCIAL | Facebook | Sin clasificar | 38 | — |
| SOCIAL | Instagram | Sin clasificar | 47 | — |
| SOCIAL | Twitter | Sin clasificar | 27 | — |
| WEB | Sitio web | Negativa | 68 | 1.46 |
| WEB | Sitio web | Neutra | 49 | 3.00 |
| WEB | Sitio web | Positiva | 83 | 4.51 |

Por categoría de producto: Electrónica 74 · Juguetes 73 · Hogar 71 · Ropa 50 · Deportes 50.

Por mes:

| Año-mes | Opiniones | Año-mes | Opiniones |
|---|---|---|---|
| 2024-09 | 11 | 2025-03 | 18 |
| 2024-10 | 14 | 2025-04 | 21 |
| 2024-11 | 19 | 2025-05 | 18 |
| 2024-12 | 22 | 2025-06 | 32 |
| 2025-01 | 21 | 2025-07 | 54 |
| 2025-02 | 13 | 2025-08 | 57 |
| | | 2025-09 | 18 |

## 5. Evidencias (`evidencias/`)

- `carga_facts_1.txt`, `carga_facts_2.txt`: salida de las dos ejecuciones.
- `verificacion_dimensiones.txt`: `sql/03_consultas_evidencia.sql`.
- `verificacion_facts.txt`: `sql/05_evidencia_facts.sql`.
- `bitacora_facts.txt`: `SELECT * FROM etl.Auditoria WHERE Proceso LIKE 'Fact_Opinion%'`.
- Se conservan `carga_1.txt`, `carga_2.txt` y `verificacion.txt` de la carga de dimensiones.

## 6. Cambios al código y problemas

- No se cambió el código entregado: compiló sin advertencias ni errores. No hizo falta convertir `Id_Clasificacion` ni `Puntaje` a byte; SqlBulkCopy los cargó sin error.
- Se ejecutó `dotnet build` y luego `dotnet run --no-build` (mismo programa, solo para separar la compilación de la salida guardada).
- Problemas: ninguno.
