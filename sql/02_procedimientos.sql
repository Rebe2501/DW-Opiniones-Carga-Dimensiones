-- Procedimientos de carga de dimensiones (los llama la aplicación .NET)
USE DW_Opiniones_Rebeca;
GO
CREATE OR ALTER PROCEDURE etl.sp_Cargar_Dim_Tiempo @Desde DATE, @Hasta DATE
AS
BEGIN
    SET NOCOUNT ON; SET LANGUAGE Spanish;
    DECLARE @antes INT = (SELECT COUNT(*) FROM dbo.Dim_Tiempo);
    WITH Dias AS (
        SELECT @Desde AS Fecha
        UNION ALL SELECT DATEADD(DAY, 1, Fecha) FROM Dias WHERE Fecha < @Hasta
    )
    INSERT dbo.Dim_Tiempo (Id_Tiempo, Fecha, Anio, Semestre, Trimestre, Mes, Nombre_Mes, Semana_Anio, Dia_Mes, Nombre_Dia)
    SELECT CONVERT(INT, FORMAT(Fecha, 'yyyyMMdd')), Fecha, YEAR(Fecha),
           CASE WHEN MONTH(Fecha) <= 6 THEN 1 ELSE 2 END, DATEPART(QUARTER, Fecha), MONTH(Fecha),
           DATENAME(MONTH, Fecha), DATEPART(ISO_WEEK, Fecha), DAY(Fecha), DATENAME(WEEKDAY, Fecha)
    FROM Dias d
    WHERE NOT EXISTS (SELECT 1 FROM dbo.Dim_Tiempo t WHERE t.Fecha = d.Fecha)
    OPTION (MAXRECURSION 0);
    DECLARE @ins INT = @@ROWCOUNT;
    INSERT etl.Auditoria (Proceso, Filas_Origen, Insertadas, Actualizadas)
    VALUES (N'Dim_Tiempo', DATEDIFF(DAY, @Desde, @Hasta) + 1, @ins, 0);
    SELECT @ins AS Insertadas, 0 AS Actualizadas;
END;
GO
-- SCD tipo 2: si cambia el nombre o el correo, cierra la versión vigente y agrega una nueva
CREATE OR ALTER PROCEDURE etl.sp_Cargar_Dim_Cliente
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @hoy DATE = CAST(GETDATE() AS DATE), @origen INT = (SELECT COUNT(*) FROM staging.Cliente);
    BEGIN TRAN;
        UPDATE d SET d.Fecha_Fin = DATEADD(DAY, -1, @hoy), d.Es_Actual = 0
        FROM dbo.Dim_Cliente d JOIN staging.Cliente s ON s.Id_Cliente = d.Id_Cliente_NK
        WHERE d.Es_Actual = 1 AND (d.Nombre <> s.Nombre OR ISNULL(d.Email, N'') <> ISNULL(s.Email, N''));
        DECLARE @cerradas INT = @@ROWCOUNT;

        INSERT dbo.Dim_Cliente (Id_Cliente_NK, Nombre, Email, Fecha_Inicio)
        SELECT s.Id_Cliente, s.Nombre, s.Email, @hoy
        FROM staging.Cliente s
        WHERE NOT EXISTS (SELECT 1 FROM dbo.Dim_Cliente d WHERE d.Id_Cliente_NK = s.Id_Cliente AND d.Es_Actual = 1);
        DECLARE @ins INT = @@ROWCOUNT;
    COMMIT;
    INSERT etl.Auditoria (Proceso, Filas_Origen, Insertadas, Actualizadas) VALUES (N'Dim_Cliente', @origen, @ins, @cerradas);
    SELECT @ins AS Insertadas, @cerradas AS Actualizadas;
END;
GO
CREATE OR ALTER PROCEDURE etl.sp_Cargar_Dim_Producto
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @r TABLE (Accion NVARCHAR(10));
    MERGE dbo.Dim_Producto AS d
    USING staging.Producto AS s ON d.Id_Producto_NK = s.Id_Producto
    WHEN MATCHED AND (d.Nombre <> s.Nombre OR d.Categoria <> s.Categoria)
        THEN UPDATE SET Nombre = s.Nombre, Categoria = s.Categoria
    WHEN NOT MATCHED BY TARGET
        THEN INSERT (Id_Producto_NK, Nombre, Categoria) VALUES (s.Id_Producto, s.Nombre, s.Categoria)
    OUTPUT $action INTO @r;
    DECLARE @ins INT = (SELECT COUNT(*) FROM @r WHERE Accion = N'INSERT'),
            @upd INT = (SELECT COUNT(*) FROM @r WHERE Accion = N'UPDATE');
    INSERT etl.Auditoria (Proceso, Filas_Origen, Insertadas, Actualizadas)
    SELECT N'Dim_Producto', COUNT(*), @ins, @upd FROM staging.Producto;
    SELECT @ins AS Insertadas, @upd AS Actualizadas;
END;
GO
CREATE OR ALTER PROCEDURE etl.sp_Cargar_Dim_Fuente
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @r TABLE (Accion NVARCHAR(10));
    MERGE dbo.Dim_Fuente AS d
    USING staging.Fuente AS s ON d.Id_Fuente_NK = s.Id_Fuente
    WHEN MATCHED AND (d.Tipo_Fuente <> s.Tipo_Fuente OR d.Fecha_Carga <> s.Fecha_Carga)
        THEN UPDATE SET Tipo_Fuente = s.Tipo_Fuente, Fecha_Carga = s.Fecha_Carga
    WHEN NOT MATCHED BY TARGET
        THEN INSERT (Id_Fuente_NK, Tipo_Fuente, Fecha_Carga) VALUES (s.Id_Fuente, s.Tipo_Fuente, s.Fecha_Carga)
    OUTPUT $action INTO @r;
    DECLARE @ins INT = (SELECT COUNT(*) FROM @r WHERE Accion = N'INSERT'),
            @upd INT = (SELECT COUNT(*) FROM @r WHERE Accion = N'UPDATE');
    INSERT etl.Auditoria (Proceso, Filas_Origen, Insertadas, Actualizadas)
    SELECT N'Dim_Fuente', COUNT(*), @ins, @upd FROM staging.Fuente;
    SELECT @ins AS Insertadas, @upd AS Actualizadas;
END;
GO
CREATE OR ALTER PROCEDURE etl.sp_Cargar_Dim_Canal
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @r TABLE (Accion NVARCHAR(10));
    MERGE dbo.Dim_Canal AS d
    USING (SELECT DISTINCT Nombre_Canal, Tipo_Canal FROM staging.Canal) AS s ON d.Nombre_Canal = s.Nombre_Canal
    WHEN MATCHED AND d.Tipo_Canal <> s.Tipo_Canal THEN UPDATE SET Tipo_Canal = s.Tipo_Canal
    WHEN NOT MATCHED BY TARGET THEN INSERT (Nombre_Canal, Tipo_Canal) VALUES (s.Nombre_Canal, s.Tipo_Canal)
    OUTPUT $action INTO @r;
    DECLARE @ins INT = (SELECT COUNT(*) FROM @r WHERE Accion = N'INSERT'),
            @upd INT = (SELECT COUNT(*) FROM @r WHERE Accion = N'UPDATE');
    INSERT etl.Auditoria (Proceso, Filas_Origen, Insertadas, Actualizadas)
    SELECT N'Dim_Canal', COUNT(*), @ins, @upd FROM staging.Canal;
    SELECT @ins AS Insertadas, @upd AS Actualizadas;
END;
GO
-- Valores fijos tomados de la columna Clasificación de las encuestas
CREATE OR ALTER PROCEDURE etl.sp_Cargar_Dim_Clasificacion
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @r TABLE (Accion NVARCHAR(10));
    MERGE dbo.Dim_Clasificacion AS d
    USING (VALUES (1, N'Positiva', 4, 5), (2, N'Neutra', 3, 3), (3, N'Negativa', 1, 2), (0, N'Sin clasificar', NULL, NULL))
          AS s (Id, Clasificacion, PMin, PMax) ON d.Id_Clasificacion_SK = s.Id
    WHEN NOT MATCHED BY TARGET THEN
        INSERT (Id_Clasificacion_SK, Clasificacion, Puntaje_Min, Puntaje_Max) VALUES (s.Id, s.Clasificacion, s.PMin, s.PMax)
    OUTPUT $action INTO @r;
    DECLARE @ins INT = (SELECT COUNT(*) FROM @r);
    INSERT etl.Auditoria (Proceso, Filas_Origen, Insertadas, Actualizadas) VALUES (N'Dim_Clasificacion', 4, @ins, 0);
    SELECT @ins AS Insertadas, 0 AS Actualizadas;
END;
GO
