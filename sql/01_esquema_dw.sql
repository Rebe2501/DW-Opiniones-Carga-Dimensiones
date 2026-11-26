-- =============================================================
-- DW_Opiniones_Rebeca · Rebeca Astacio 2025-2264 · Electiva 1
-- Esquema estrella del análisis de opiniones de clientes.
-- Servidor: .\SQLEXPRESS
-- =============================================================
IF DB_ID(N'DW_Opiniones_Rebeca') IS NULL CREATE DATABASE DW_Opiniones_Rebeca;
GO
USE DW_Opiniones_Rebeca;
GO
CREATE SCHEMA staging;
GO
CREATE SCHEMA etl;
GO

-- ---------- Dimensiones ----------
CREATE TABLE dbo.Dim_Tiempo (
    Id_Tiempo      INT          NOT NULL CONSTRAINT PK_Dim_Tiempo PRIMARY KEY,  -- AAAAMMDD
    Fecha          DATE         NOT NULL,
    Anio           SMALLINT     NOT NULL,
    Semestre       TINYINT      NOT NULL,
    Trimestre      TINYINT      NOT NULL,
    Mes            TINYINT      NOT NULL,
    Nombre_Mes     NVARCHAR(12) NOT NULL,
    Semana_Anio    TINYINT      NOT NULL,
    Dia_Mes        TINYINT      NOT NULL,
    Nombre_Dia     NVARCHAR(10) NOT NULL
);

-- SCD tipo 2: conserva el historial de cambios del cliente
CREATE TABLE dbo.Dim_Cliente (
    Id_Cliente_SK  INT IDENTITY(1,1) CONSTRAINT PK_Dim_Cliente PRIMARY KEY,
    Id_Cliente_NK  INT           NOT NULL,
    Nombre         NVARCHAR(120) NOT NULL,
    Email          NVARCHAR(150) NULL,
    Fecha_Inicio   DATE          NOT NULL,
    Fecha_Fin      DATE          NULL,
    Es_Actual      BIT           NOT NULL CONSTRAINT DF_Cliente_Actual DEFAULT 1
);
CREATE UNIQUE INDEX UX_Dim_Cliente_Actual ON dbo.Dim_Cliente (Id_Cliente_NK) WHERE Es_Actual = 1;

-- SCD tipo 1: la categoría se guarda desnormalizada en el producto
CREATE TABLE dbo.Dim_Producto (
    Id_Producto_SK INT IDENTITY(1,1) CONSTRAINT PK_Dim_Producto PRIMARY KEY,
    Id_Producto_NK INT           NOT NULL CONSTRAINT UQ_Dim_Producto UNIQUE,
    Nombre         NVARCHAR(120) NOT NULL,
    Categoria      NVARCHAR(80)  NOT NULL
);

CREATE TABLE dbo.Dim_Fuente (
    Id_Fuente_SK   INT IDENTITY(1,1) CONSTRAINT PK_Dim_Fuente PRIMARY KEY,
    Id_Fuente_NK   VARCHAR(10)  NOT NULL CONSTRAINT UQ_Dim_Fuente UNIQUE,
    Tipo_Fuente    NVARCHAR(30) NOT NULL,
    Fecha_Carga    DATE         NOT NULL
);

CREATE TABLE dbo.Dim_Canal (
    Id_Canal_SK    INT IDENTITY(1,1) CONSTRAINT PK_Dim_Canal PRIMARY KEY,
    Nombre_Canal   NVARCHAR(50) NOT NULL CONSTRAINT UQ_Dim_Canal UNIQUE,
    Tipo_Canal     NVARCHAR(15) NOT NULL CONSTRAINT CK_Dim_Canal_Tipo CHECK (Tipo_Canal IN (N'ENCUESTA', N'SOCIAL', N'WEB', N'N/D'))
);

CREATE TABLE dbo.Dim_Clasificacion (
    Id_Clasificacion_SK TINYINT      NOT NULL CONSTRAINT PK_Dim_Clasificacion PRIMARY KEY,
    Clasificacion       NVARCHAR(15) NOT NULL CONSTRAINT UQ_Dim_Clasificacion UNIQUE,
    Puntaje_Min         TINYINT      NULL,
    Puntaje_Max         TINYINT      NULL
);

-- ---------- Hecho (siguiente entrega) ----------
CREATE TABLE dbo.Fact_Opinion (
    Id_Opinion          BIGINT IDENTITY(1,1) CONSTRAINT PK_Fact_Opinion PRIMARY KEY,
    Id_Tiempo           INT     NOT NULL CONSTRAINT FK_Fact_Tiempo        REFERENCES dbo.Dim_Tiempo (Id_Tiempo),
    Id_Cliente_SK       INT     NOT NULL CONSTRAINT FK_Fact_Cliente       REFERENCES dbo.Dim_Cliente (Id_Cliente_SK),
    Id_Producto_SK      INT     NOT NULL CONSTRAINT FK_Fact_Producto      REFERENCES dbo.Dim_Producto (Id_Producto_SK),
    Id_Canal_SK         INT     NOT NULL CONSTRAINT FK_Fact_Canal         REFERENCES dbo.Dim_Canal (Id_Canal_SK),
    Id_Clasificacion_SK TINYINT NOT NULL CONSTRAINT FK_Fact_Clasificacion REFERENCES dbo.Dim_Clasificacion (Id_Clasificacion_SK),
    Id_Externo          VARCHAR(40) NOT NULL,
    Puntaje             TINYINT NULL,
    Cantidad            INT     NOT NULL CONSTRAINT DF_Fact_Cantidad DEFAULT 1
);

-- ---------- Staging ----------
CREATE TABLE staging.Cliente  (Id_Cliente INT, Nombre NVARCHAR(120), Email NVARCHAR(150));
CREATE TABLE staging.Producto (Id_Producto INT, Nombre NVARCHAR(120), Categoria NVARCHAR(80));
CREATE TABLE staging.Fuente   (Id_Fuente VARCHAR(10), Tipo_Fuente NVARCHAR(30), Fecha_Carga DATE);
CREATE TABLE staging.Canal    (Nombre_Canal NVARCHAR(50), Tipo_Canal NVARCHAR(15));

-- ---------- Auditoría ----------
CREATE TABLE etl.Auditoria (
    Id_Auditoria  INT IDENTITY(1,1) PRIMARY KEY,
    Proceso       NVARCHAR(60)  NOT NULL,
    Filas_Origen  INT           NOT NULL,
    Insertadas    INT           NOT NULL,
    Actualizadas  INT           NOT NULL,
    Fecha_Hora    DATETIME2(0)  NOT NULL CONSTRAINT DF_Auditoria_Fecha DEFAULT SYSDATETIME()
);
GO

-- ---------- Miembros desconocidos ----------
SET IDENTITY_INSERT dbo.Dim_Cliente ON;
INSERT dbo.Dim_Cliente (Id_Cliente_SK, Id_Cliente_NK, Nombre, Email, Fecha_Inicio) VALUES (0, 0, N'Cliente anónimo o no identificado', NULL, '1900-01-01');
SET IDENTITY_INSERT dbo.Dim_Cliente OFF;
SET IDENTITY_INSERT dbo.Dim_Producto ON;
INSERT dbo.Dim_Producto (Id_Producto_SK, Id_Producto_NK, Nombre, Categoria) VALUES (0, 0, N'Producto no identificado', N'N/D');
SET IDENTITY_INSERT dbo.Dim_Producto OFF;
SET IDENTITY_INSERT dbo.Dim_Canal ON;
INSERT dbo.Dim_Canal (Id_Canal_SK, Nombre_Canal, Tipo_Canal) VALUES (0, N'No definido', N'N/D');
SET IDENTITY_INSERT dbo.Dim_Canal OFF;
INSERT dbo.Dim_Tiempo VALUES (0, '1900-01-01', 1900, 1, 1, 1, N'N/D', 1, 1, N'N/D');
GO
