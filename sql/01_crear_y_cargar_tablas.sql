
SHOW FULL TABLES FROM db_comercial;.

-- =============================================================
-- 01. Creación de la base de datos y carga del modelo estrella
-- Fuente: data/processed/*.csv (generados por el notebook)
--   dim_tiempo.csv     1,796 filas
--   dim_productos.csv     11 filas
--   dim_geografia.csv      9 filas
--   fact_ventas.csv      458 filas
-- El script se puede ejecutar varias veces: borra y vuelve a crear las tablas.
-- =============================================================

CREATE DATABASE IF NOT EXISTS db_comercial
    CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE db_comercial;

-- La tabla de hechos se borra primero porque depende de las dimensiones.
DROP TABLE IF EXISTS fact_ventas;
DROP TABLE IF EXISTS dim_tiempo;
DROP TABLE IF EXISTS dim_productos;
DROP TABLE IF EXISTS dim_geografia;

-- -------------------------------------------------------------
-- Dimensiones
-- -------------------------------------------------------------

CREATE TABLE dim_tiempo (
    Fecha            DATE PRIMARY KEY,
    `Año`            INT,
    `Mes Num`        INT,
    `Mes Nombre`     VARCHAR(20),
    Trimestre        VARCHAR(5),
    `Dia Semana Num` INT,
    `Dia Nombre`     VARCHAR(20)
);

CREATE TABLE dim_productos (
    ProductoID               VARCHAR(10) PRIMARY KEY,
    Producto                 VARCHAR(50),
    Categoria                VARCHAR(30),
    Costo_Unitario           DECIMAL(10,2),
    Precio_Unitario_Sugerido DECIMAL(10,2)
);

CREATE TABLE dim_geografia (
    RegionID          VARCHAR(10) PRIMARY KEY,
    Region            VARCHAR(30),
    Departamento_Sede VARCHAR(50),
    Zona              VARCHAR(30)
);

-- -------------------------------------------------------------
-- Tabla de hechos (una fila por transacción)
-- -------------------------------------------------------------

CREATE TABLE fact_ventas (
    TransaccionID         VARCHAR(10) PRIMARY KEY,
    Fecha                 DATE NOT NULL,
    ProductoID            VARCHAR(10) NOT NULL,
    RegionID              VARCHAR(10) NOT NULL,
    Cantidad              INT NOT NULL,
    Precio_Venta_Unitario DECIMAL(10,2) NOT NULL,
    Costo_Unitario_Venta  DECIMAL(10,2) NOT NULL,
    CONSTRAINT fk_ventas_tiempo   FOREIGN KEY (Fecha)      REFERENCES dim_tiempo (Fecha),
    CONSTRAINT fk_ventas_producto FOREIGN KEY (ProductoID) REFERENCES dim_productos (ProductoID),
    CONSTRAINT fk_ventas_region   FOREIGN KEY (RegionID)   REFERENCES dim_geografia (RegionID)
);

-- -------------------------------------------------------------
-- Carga de datos
-- -------------------------------------------------------------

-- Carpeta desde la que MySQL permite cargar archivos.
-- Copia los 4 CSV de data/processed en esa carpeta y ajusta las rutas de abajo.
SHOW VARIABLES LIKE 'secure_file_priv';

-- Los CSV procesados se guardan con fin de línea \r\n (fijado en el notebook).
-- OPTIONALLY ENCLOSED BY '"' es necesario por los productos con comillas
-- en el nombre, por ejemplo: "Monitor 24""" -> Monitor 24"
-- Las dimensiones se cargan antes que la tabla de hechos por las llaves foráneas.

LOAD DATA INFILE 'C:\\ProgramData\\MySQL\\MySQL Server 8.0\\Uploads\\dim_tiempo.csv'
INTO TABLE dim_tiempo
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\r\n'
IGNORE 1 LINES;

LOAD DATA INFILE 'C:\\ProgramData\\MySQL\\MySQL Server 8.0\\Uploads\\dim_productos.csv'
INTO TABLE dim_productos
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\r\n'
IGNORE 1 LINES;

LOAD DATA INFILE 'C:\\ProgramData\\MySQL\\MySQL Server 8.0\\Uploads\\dim_geografia.csv'
INTO TABLE dim_geografia
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\r\n'
IGNORE 1 LINES;

LOAD DATA INFILE 'C:\\ProgramData\\MySQL\\MySQL Server 8.0\\Uploads\\fact_ventas.csv'
INTO TABLE fact_ventas
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\r\n'
IGNORE 1 LINES;

-- -------------------------------------------------------------
-- Validación de la carga
-- -------------------------------------------------------------

-- Filas cargadas frente a las esperadas: la columna "ok" debe ser 1 en las 4 tablas.
SELECT 'dim_tiempo' AS tabla, COUNT(*) AS filas_cargadas, 1796 AS filas_esperadas, COUNT(*) = 1796 AS ok FROM dim_tiempo
UNION ALL
SELECT 'dim_productos', COUNT(*), 11, COUNT(*) = 11 FROM dim_productos
UNION ALL
SELECT 'dim_geografia', COUNT(*), 9, COUNT(*) = 9 FROM dim_geografia
UNION ALL
SELECT 'fact_ventas', COUNT(*), 458, COUNT(*) = 458 FROM fact_ventas;

-- Caracteres invisibles: las 3 columnas deben devolver 0.
-- Un valor mayor indica que quedó un \r al final de la línea: revisa LINES TERMINATED BY.
SELECT
    (SELECT COUNT(*) FROM dim_geografia WHERE Zona LIKE '%\r%')           AS zona_con_r,
    (SELECT COUNT(*) FROM dim_tiempo    WHERE `Dia Nombre` LIKE '%\r%')   AS dia_nombre_con_r,
    (SELECT COUNT(*) FROM dim_productos WHERE Producto LIKE '%"%"%')      AS producto_con_comillas_extra;

-- Totales de control (deben coincidir con el notebook):
-- 458 transacciones · ventas S/ 4,694,783.54 · ganancia S/ 1,776,011.76 · 19,347 unidades
SELECT
    COUNT(*)                                                             AS transacciones,
    SUM(Cantidad * Precio_Venta_Unitario)                                AS ventas,
    SUM(Cantidad * (Precio_Venta_Unitario - Costo_Unitario_Venta))       AS ganancia,
    SUM(Cantidad)                                                        AS unidades,
    MIN(Fecha)                                                           AS primera_venta,
    MAX(Fecha)                                                           AS ultima_venta
FROM fact_ventas;
