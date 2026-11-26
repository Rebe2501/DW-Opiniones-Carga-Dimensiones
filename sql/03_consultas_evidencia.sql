USE DW_Opiniones_Rebeca;
GO
SELECT N'Dim_Tiempo' AS Tabla, COUNT(*) AS Registros FROM dbo.Dim_Tiempo
UNION ALL SELECT N'Dim_Cliente', COUNT(*) FROM dbo.Dim_Cliente
UNION ALL SELECT N'Dim_Producto', COUNT(*) FROM dbo.Dim_Producto
UNION ALL SELECT N'Dim_Fuente', COUNT(*) FROM dbo.Dim_Fuente
UNION ALL SELECT N'Dim_Canal', COUNT(*) FROM dbo.Dim_Canal
UNION ALL SELECT N'Dim_Clasificacion', COUNT(*) FROM dbo.Dim_Clasificacion;

SELECT TOP 8 * FROM dbo.Dim_Cliente ORDER BY Id_Cliente_SK;
SELECT TOP 8 * FROM dbo.Dim_Producto ORDER BY Id_Producto_SK;
SELECT Categoria, COUNT(*) AS Productos FROM dbo.Dim_Producto WHERE Id_Producto_SK > 0 GROUP BY Categoria;
SELECT TOP 8 * FROM dbo.Dim_Fuente ORDER BY Id_Fuente_SK;
SELECT * FROM dbo.Dim_Canal ORDER BY Id_Canal_SK;
SELECT * FROM dbo.Dim_Clasificacion ORDER BY Id_Clasificacion_SK;
SELECT TOP 8 * FROM dbo.Dim_Tiempo WHERE Id_Tiempo > 0 ORDER BY Id_Tiempo;
SELECT * FROM etl.Auditoria ORDER BY Id_Auditoria;
