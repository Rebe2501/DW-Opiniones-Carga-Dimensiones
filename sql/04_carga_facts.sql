-- =============================================================
-- DW_Opiniones_Rebeca · Carga del hecho Fact_Opinion
-- Se ejecuta una vez, después de 01 y 02, y antes de dotnet run.
-- Regla (decisión A): solo entran opiniones cuyo cliente, producto,
-- fecha y canal existen en las dimensiones. Lo demás se descarta y se cuenta.
-- =============================================================
USE DW_Opiniones_Rebeca;
SET QUOTED_IDENTIFIER ON;
GO
IF OBJECT_ID(N'staging.Opinion') IS NULL
CREATE TABLE staging.Opinion (
    Fuente           CHAR(1)      NOT NULL,   -- E encuesta, S red social, W reseña web
    Id_Original      VARCHAR(20)  NOT NULL,
    Id_Cliente       INT          NULL,       -- NULL = sin cliente o código no numérico
    Id_Producto      INT          NULL,
    Fecha            DATE         NOT NULL,
    Canal            NVARCHAR(50) NOT NULL,
    Id_Clasificacion TINYINT      NOT NULL,   -- 1 Positiva, 2 Neutra, 3 Negativa, 0 Sin clasificar
    Puntaje          TINYINT      NULL
);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = N'UX_Fact_Opinion_Externo')
    CREATE UNIQUE INDEX UX_Fact_Opinion_Externo ON dbo.Fact_Opinion (Id_Externo);
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = N'CK_Fact_Opinion_Puntaje')
    ALTER TABLE dbo.Fact_Opinion ADD CONSTRAINT CK_Fact_Opinion_Puntaje CHECK (Puntaje IS NULL OR Puntaje BETWEEN 1 AND 5);
IF COL_LENGTH(N'etl.Auditoria', N'Descartadas') IS NULL
    ALTER TABLE etl.Auditoria ADD Descartadas INT NULL;
GO
CREATE OR ALTER PROCEDURE etl.sp_Cargar_Fact_Opinion
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    BEGIN TRAN;

    -- Opiniones que ya estaban cargadas (una segunda ejecución no las repite)
    SELECT s.Fuente, COUNT(*) AS Existentes INTO #previas
    FROM staging.Opinion s
    WHERE EXISTS (SELECT 1 FROM dbo.Fact_Opinion f WHERE f.Id_Externo = s.Fuente + s.Id_Original)
    GROUP BY s.Fuente;

    DECLARE @ins TABLE (Fuente CHAR(1));
    INSERT dbo.Fact_Opinion (Id_Tiempo, Id_Cliente_SK, Id_Producto_SK, Id_Canal_SK, Id_Clasificacion_SK, Id_Externo, Puntaje, Cantidad)
    OUTPUT LEFT(inserted.Id_Externo, 1) INTO @ins
    SELECT t.Id_Tiempo, c.Id_Cliente_SK, p.Id_Producto_SK, k.Id_Canal_SK, s.Id_Clasificacion,
           s.Fuente + s.Id_Original, s.Puntaje, 1
    FROM staging.Opinion s
    JOIN dbo.Dim_Tiempo t        ON t.Fecha = s.Fecha AND t.Id_Tiempo > 0
    JOIN dbo.Dim_Cliente c       ON c.Id_Cliente_NK = s.Id_Cliente AND c.Es_Actual = 1 AND c.Id_Cliente_SK > 0
    JOIN dbo.Dim_Producto p      ON p.Id_Producto_NK = s.Id_Producto AND p.Id_Producto_SK > 0
    JOIN dbo.Dim_Canal k         ON k.Nombre_Canal = s.Canal AND k.Id_Canal_SK > 0
    JOIN dbo.Dim_Clasificacion x ON x.Id_Clasificacion_SK = s.Id_Clasificacion
    WHERE NOT EXISTS (SELECT 1 FROM dbo.Fact_Opinion f WHERE f.Id_Externo = s.Fuente + s.Id_Original);

    -- Auditoría por fuente: origen, insertadas, descartadas (no cruzan con dimensiones)
    INSERT etl.Auditoria (Proceso, Filas_Origen, Insertadas, Actualizadas, Descartadas)
    SELECT N'Fact_Opinion · ' + CASE o.Fuente WHEN 'E' THEN N'Encuestas' WHEN 'S' THEN N'Redes sociales' ELSE N'Reseñas web' END,
           o.Origen, ISNULL(i.Insertadas, 0), 0,
           o.Origen - ISNULL(i.Insertadas, 0) - ISNULL(pv.Existentes, 0)
    FROM (SELECT Fuente, COUNT(*) AS Origen FROM staging.Opinion GROUP BY Fuente) o
    LEFT JOIN (SELECT Fuente, COUNT(*) AS Insertadas FROM @ins GROUP BY Fuente) i ON i.Fuente = o.Fuente
    LEFT JOIN #previas pv ON pv.Fuente = o.Fuente;

    COMMIT;
    SELECT (SELECT COUNT(*) FROM @ins) AS Insertadas, 0 AS Actualizadas;
END;
GO
