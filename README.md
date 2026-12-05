# DW de Opiniones de Clientes: carga de dimensiones y hechos

Aplicación de consola en .NET 9 que llena las dimensiones de `DW_Opiniones_Rebeca` (SQL Server Express).

**Flujo:** CSV de origen → limpieza en C# → tablas `staging.*` (SqlBulkCopy) → procedimientos `etl.sp_Cargar_Dim_*` → tablas `dbo.Dim_*` → auditoría en `etl.Auditoria`.

| Dimensión | Origen | Tipo de carga |
|---|---|---|
| Dim_Tiempo | Rango de fechas de las opiniones y cargas | Inserción de días faltantes |
| Dim_Cliente | clients.csv | SCD tipo 2 (historial) |
| Dim_Producto | products.csv | SCD tipo 1 (MERGE) |
| Dim_Fuente | fuente_datos.csv | SCD tipo 1 (MERGE) |
| Dim_Canal | Columna Fuente de encuestas y comentarios + sitio web | MERGE |
| Dim_Clasificacion | Catálogo Positiva / Neutra / Negativa | Fija |
| **Fact_Opinion** | Encuestas, comentarios sociales y reseñas web | `staging.Opinion` → `etl.sp_Cargar_Fact_Opinion`; solo entra lo que cruza con las dimensiones; `Id_Externo` único |

## Ejecución

```powershell
sqlcmd -S .\SQLEXPRESS -E -b -f 65001 -I -i sql\01_esquema_dw.sql
sqlcmd -S .\SQLEXPRESS -E -b -f 65001 -I -i sql\02_procedimientos.sql
sqlcmd -S .\SQLEXPRESS -E -b -f 65001 -I -i sql\04_carga_facts.sql
dotnet run --project src\OpinionesDW.Dimensiones
sqlcmd -S .\SQLEXPRESS -E -b -f 65001 -I -i sql\03_consultas_evidencia.sql
sqlcmd -S .\SQLEXPRESS -E -b -f 65001 -I -i sql\05_evidencia_facts.sql
```

**Autora:** Rebeca Mary Astacio Bryan (2025-2264), Electiva 1, 2026-C-3.
