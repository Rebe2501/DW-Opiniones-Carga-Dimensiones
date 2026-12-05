USE DW_Opiniones_Rebeca;
GO
-- Total del hecho
SELECT COUNT(*) AS Filas_Fact_Opinion FROM dbo.Fact_Opinion;

-- Origen, insertadas y descartadas por fuente (última ejecución de cada fuente)
SELECT a.Proceso, a.Filas_Origen, a.Insertadas, a.Descartadas, a.Fecha_Hora
FROM etl.Auditoria a
WHERE a.Proceso LIKE N'Fact_Opinion%'
ORDER BY a.Id_Auditoria DESC;

-- Hechos por canal y clasificación
SELECT k.Tipo_Canal, k.Nombre_Canal, x.Clasificacion, COUNT(*) AS Opiniones, AVG(CAST(f.Puntaje AS DECIMAL(4,2))) AS Puntaje_Promedio
FROM dbo.Fact_Opinion f
JOIN dbo.Dim_Canal k ON k.Id_Canal_SK = f.Id_Canal_SK
JOIN dbo.Dim_Clasificacion x ON x.Id_Clasificacion_SK = f.Id_Clasificacion_SK
GROUP BY k.Tipo_Canal, k.Nombre_Canal, x.Clasificacion
ORDER BY k.Tipo_Canal, k.Nombre_Canal, x.Clasificacion;

-- Opiniones por categoría de producto
SELECT p.Categoria, COUNT(*) AS Opiniones
FROM dbo.Fact_Opinion f JOIN dbo.Dim_Producto p ON p.Id_Producto_SK = f.Id_Producto_SK
GROUP BY p.Categoria ORDER BY Opiniones DESC;

-- Opiniones por año y mes
SELECT t.Anio, t.Mes, COUNT(*) AS Opiniones
FROM dbo.Fact_Opinion f JOIN dbo.Dim_Tiempo t ON t.Id_Tiempo = f.Id_Tiempo
GROUP BY t.Anio, t.Mes ORDER BY t.Anio, t.Mes;

-- Integridad: no debe haber Id_Externo repetidos ni miembros desconocidos (0)
SELECT COUNT(*) - COUNT(DISTINCT Id_Externo) AS Duplicados,
       SUM(CASE WHEN Id_Cliente_SK = 0 OR Id_Producto_SK = 0 OR Id_Canal_SK = 0 THEN 1 ELSE 0 END) AS Con_Desconocido
FROM dbo.Fact_Opinion;
