-- =============================================================
-- 02. Análisis de ventas comerciales
-- Base: db_comercial (modelo estrella, 458 transacciones, ene-2023 a may-2026)
--
-- Definiciones:
--   ventas         = Cantidad * Precio_Venta_Unitario
--   ganancia       = Cantidad * (Precio_Venta_Unitario - Costo_Unitario_Venta)
--   margen_pct     = ganancia del segmento / ventas del mismo segmento
--                    (tasa sobre el propio segmento)
--   part_*_pct     = valor del segmento / total del periodo analizado
--                    (participación en el total; suman 100% dentro de un corte)
--
-- Periodos:
--   2026 solo tiene datos de enero a mayo. Las comparaciones con el año
--   anterior usan enero-mayo de 2025 (mismo periodo).
--   Las consultas que dicen "2023-2026" usan todo el histórico.
--
-- Los segmentos de cada consulta no se superponen: cada transacción tiene
-- un solo producto, una sola categoría, una sola región y una sola fecha.
-- =============================================================

USE db_comercial;


-- Q1. Indicadores de enero-mayo 2026 frente a enero-mayo 2025
-- Resultado: sql/resultados/csv/01_indicadores_2026_vs_2025.csv
-- Esperado (2026): ventas S/ 557,279.05 · ganancia S/ 207,239.32 · margen 37.19% · 2,995 unidades
-- Variación: ventas -12.58% · ganancia -10.92% · margen +0.70 pp · unidades +39.56%
WITH periodo AS (
    SELECT
        YEAR(f.Fecha)                                                     AS anio,
        COUNT(*)                                                          AS transacciones,
        SUM(f.Cantidad * f.Precio_Venta_Unitario)                         AS ventas,
        SUM(f.Cantidad * (f.Precio_Venta_Unitario - f.Costo_Unitario_Venta)) AS ganancia,
        SUM(f.Cantidad)                                                   AS unidades
    FROM fact_ventas f
    WHERE YEAR(f.Fecha) IN (2025, 2026) AND MONTH(f.Fecha) <= 5
    GROUP BY YEAR(f.Fecha)
),
a AS (SELECT * FROM periodo WHERE anio = 2025),
b AS (SELECT * FROM periodo WHERE anio = 2026)
SELECT 'Ventas (S/)' AS indicador, ROUND(a.ventas, 2) AS ene_may_2025, ROUND(b.ventas, 2) AS ene_may_2026,
       ROUND((b.ventas / a.ventas - 1) * 100, 2) AS variacion, '%' AS tipo_variacion FROM a, b
UNION ALL
SELECT 'Ganancia (S/)', ROUND(a.ganancia, 2), ROUND(b.ganancia, 2),
       ROUND((b.ganancia / a.ganancia - 1) * 100, 2), '%' FROM a, b
UNION ALL
SELECT 'Margen (%)', ROUND(a.ganancia * 100 / a.ventas, 2), ROUND(b.ganancia * 100 / b.ventas, 2),
       ROUND(b.ganancia * 100 / b.ventas - a.ganancia * 100 / a.ventas, 2), 'pp' FROM a, b
UNION ALL
SELECT 'Unidades', a.unidades, b.unidades,
       ROUND((b.unidades / a.unidades - 1) * 100, 2), '%' FROM a, b
UNION ALL
SELECT 'Transacciones', a.transacciones, b.transacciones,
       ROUND((b.transacciones / a.transacciones - 1) * 100, 2), '%' FROM a, b;


-- Q2. Ventas por año (2023-2026)
-- Resultado: sql/resultados/csv/02_ventas_anuales.csv
-- 2026 tiene 5 meses con ventas; no es comparable con un año completo.
SELECT
    YEAR(f.Fecha)                                                              AS anio,
    COUNT(DISTINCT MONTH(f.Fecha))                                             AS meses_con_ventas,
    COUNT(*)                                                                   AS transacciones,
    ROUND(SUM(f.Cantidad * f.Precio_Venta_Unitario), 2)                        AS ventas,
    ROUND(SUM(f.Cantidad * (f.Precio_Venta_Unitario - f.Costo_Unitario_Venta)), 2) AS ganancia,
    ROUND(SUM(f.Cantidad * (f.Precio_Venta_Unitario - f.Costo_Unitario_Venta)) * 100
          / SUM(f.Cantidad * f.Precio_Venta_Unitario), 2)                      AS margen_pct,
    SUM(f.Cantidad)                                                            AS unidades
FROM fact_ventas f
GROUP BY YEAR(f.Fecha)
ORDER BY anio;


-- Q3. Ventas mensuales con variación mensual e interanual (2023-2026)
-- Resultado: sql/resultados/csv/03_ventas_mensuales.csv
-- var_mensual_pct    = frente al mes anterior
-- var_interanual_pct = frente al mismo mes del año anterior
-- part_en_anio_pct   = participación del mes en las ventas de su año
-- Esperado: mayo 2026 = S/ 253,159.46, el 45.43% de enero-mayo 2026
WITH mensual AS (
    SELECT
        YEAR(Fecha)                              AS anio,
        MONTH(Fecha)                             AS mes,
        SUM(Cantidad * Precio_Venta_Unitario)    AS ventas
    FROM fact_ventas
    GROUP BY YEAR(Fecha), MONTH(Fecha)
)
SELECT
    m.anio,
    m.mes,
    ROUND(m.ventas, 2)                                                                  AS ventas,
    ROUND((m.ventas / LAG(m.ventas) OVER (ORDER BY m.anio, m.mes) - 1) * 100, 2)         AS var_mensual_pct,
    ROUND((m.ventas / p.ventas - 1) * 100, 2)                                           AS var_interanual_pct,
    ROUND(m.ventas * 100 / SUM(m.ventas) OVER (PARTITION BY m.anio), 2)                 AS part_en_anio_pct
FROM mensual m
LEFT JOIN mensual p ON p.anio = m.anio - 1 AND p.mes = m.mes
ORDER BY m.anio, m.mes;


-- Q4. Mezcla de categorías: enero-mayo 2025 frente a enero-mayo 2026
-- Resultado: sql/resultados/csv/04_mezcla_categorias.csv
-- Explica por qué suben las unidades (+39.56%) mientras bajan las ventas (-12.58%).
-- Incluye Redes, que no registra ventas en 2026.
WITH por_categoria AS (
    SELECT
        p.Categoria,
        SUM(CASE WHEN YEAR(f.Fecha) = 2025 THEN f.Cantidad ELSE 0 END)                           AS unidades_2025,
        SUM(CASE WHEN YEAR(f.Fecha) = 2026 THEN f.Cantidad ELSE 0 END)                           AS unidades_2026,
        SUM(CASE WHEN YEAR(f.Fecha) = 2025 THEN f.Cantidad * f.Precio_Venta_Unitario ELSE 0 END) AS ventas_2025,
        SUM(CASE WHEN YEAR(f.Fecha) = 2026 THEN f.Cantidad * f.Precio_Venta_Unitario ELSE 0 END) AS ventas_2026
    FROM fact_ventas f
    JOIN dim_productos p ON p.ProductoID = f.ProductoID
    WHERE YEAR(f.Fecha) IN (2025, 2026) AND MONTH(f.Fecha) <= 5
    GROUP BY p.Categoria
)
SELECT
    Categoria,
    unidades_2025,
    unidades_2026,
    ROUND(unidades_2025 * 100 / SUM(unidades_2025) OVER (), 2)   AS part_unidades_2025_pct,
    ROUND(unidades_2026 * 100 / SUM(unidades_2026) OVER (), 2)   AS part_unidades_2026_pct,
    ROUND(ventas_2025, 2)                                        AS ventas_2025,
    ROUND(ventas_2026, 2)                                        AS ventas_2026,
    ROUND((ventas_2026 / ventas_2025 - 1) * 100, 2)              AS var_ventas_pct
FROM por_categoria
ORDER BY ventas_2026 DESC;


-- Q5. Categorías en enero-mayo 2026
-- Resultado: sql/resultados/csv/05_categorias_2026.csv
-- Esperado: Accesorios margen 54.48% y 87.88% de las unidades;
--           Tecnología margen 29.15%, 58.15% de las ventas y 45.58% de la ganancia.
SELECT
    p.Categoria,
    COUNT(*)                                                                          AS transacciones,
    ROUND(SUM(f.Cantidad * f.Precio_Venta_Unitario), 2)                               AS ventas,
    ROUND(SUM(f.Cantidad * (f.Precio_Venta_Unitario - f.Costo_Unitario_Venta)), 2)    AS ganancia,
    SUM(f.Cantidad)                                                                   AS unidades,
    ROUND(SUM(f.Cantidad * (f.Precio_Venta_Unitario - f.Costo_Unitario_Venta)) * 100
          / SUM(f.Cantidad * f.Precio_Venta_Unitario), 2)                             AS margen_pct,
    ROUND(SUM(f.Cantidad * f.Precio_Venta_Unitario) * 100
          / SUM(SUM(f.Cantidad * f.Precio_Venta_Unitario)) OVER (), 2)                AS part_ventas_pct,
    ROUND(SUM(f.Cantidad * (f.Precio_Venta_Unitario - f.Costo_Unitario_Venta)) * 100
          / SUM(SUM(f.Cantidad * (f.Precio_Venta_Unitario - f.Costo_Unitario_Venta))) OVER (), 2) AS part_ganancia_pct,
    ROUND(SUM(f.Cantidad) * 100 / SUM(SUM(f.Cantidad)) OVER (), 2)                    AS part_unidades_pct
FROM fact_ventas f
JOIN dim_productos p ON p.ProductoID = f.ProductoID
WHERE YEAR(f.Fecha) = 2026
GROUP BY p.Categoria
ORDER BY ventas DESC;


-- Q6. Productos en enero-mayo 2026
-- Resultado: sql/resultados/csv/06_productos_2026.csv
-- Incluye todos los productos del catálogo (Router WiFi 6 aparece con 0 ventas).
-- part_en_categoria_pct = ventas del producto / ventas de su categoría
-- Esperado: Silla Gamer 93.67% de Mobiliario; Laptop 44.09% de Tecnología y margen 25.85%.
-- Ojo: varios productos tienen 1 sola transacción en el periodo.
WITH ventas_producto AS (
    SELECT
        p.Categoria,
        p.Producto,
        COUNT(f.TransaccionID)                                                         AS transacciones,
        COALESCE(SUM(f.Cantidad * f.Precio_Venta_Unitario), 0)                         AS ventas,
        COALESCE(SUM(f.Cantidad * (f.Precio_Venta_Unitario - f.Costo_Unitario_Venta)), 0) AS ganancia,
        COALESCE(SUM(f.Cantidad), 0)                                                   AS unidades
    FROM dim_productos p
    LEFT JOIN fact_ventas f
           ON f.ProductoID = p.ProductoID AND YEAR(f.Fecha) = 2026
    GROUP BY p.Categoria, p.Producto
)
SELECT
    Categoria,
    Producto,
    transacciones,
    ROUND(ventas, 2)                                                               AS ventas,
    ROUND(ganancia, 2)                                                             AS ganancia,
    unidades,
    ROUND(ganancia * 100 / NULLIF(ventas, 0), 2)                                   AS margen_pct,
    ROUND(ventas / NULLIF(unidades, 0), 2)                                         AS precio_promedio,
    ROUND(ventas * 100 / NULLIF(SUM(ventas) OVER (PARTITION BY Categoria), 0), 2)  AS part_en_categoria_pct,
    ROUND(ventas * 100 / SUM(ventas) OVER (), 2)                                   AS part_ventas_pct,
    ROUND(unidades * 100 / SUM(unidades) OVER (), 2)                               AS part_unidades_pct
FROM ventas_producto
ORDER BY Categoria, ventas DESC;


-- Q7. Top 5 productos por margen % en enero-mayo 2026
-- Resultado: sql/resultados/csv/07_top5_margen_2026.csv
-- Valida el gráfico "Top 5 productos por margen %" del dashboard.
-- ranking_ganancia muestra que el mayor margen no coincide con la mayor ganancia.
WITH ventas_producto AS (
    SELECT
        p.Producto,
        p.Categoria,
        COUNT(*)                                                                    AS transacciones,
        SUM(f.Cantidad * f.Precio_Venta_Unitario)                                   AS ventas,
        SUM(f.Cantidad * (f.Precio_Venta_Unitario - f.Costo_Unitario_Venta))        AS ganancia
    FROM fact_ventas f
    JOIN dim_productos p ON p.ProductoID = f.ProductoID
    WHERE YEAR(f.Fecha) = 2026
    GROUP BY p.Producto, p.Categoria
),
ranking AS (
    SELECT
        Producto,
        Categoria,
        transacciones,
        ROUND(ganancia * 100 / ventas, 2)                 AS margen_pct,
        ROUND(ganancia, 2)                                AS ganancia,
        RANK() OVER (ORDER BY ganancia / ventas DESC)     AS ranking_margen,
        RANK() OVER (ORDER BY ganancia DESC)              AS ranking_ganancia
    FROM ventas_producto
)
SELECT *
FROM ranking
WHERE ranking_margen <= 5
ORDER BY ranking_margen;


-- Q8. Regiones en enero-mayo 2026
-- Resultado: sql/resultados/csv/08_regiones_2026.csv
-- Esperado: Norte 30.00% de las ventas; Centro margen 28.79% (el más bajo).
SELECT
    g.Region,
    g.Zona,
    COUNT(*)                                                                          AS transacciones,
    ROUND(SUM(f.Cantidad * f.Precio_Venta_Unitario), 2)                               AS ventas,
    ROUND(SUM(f.Cantidad * (f.Precio_Venta_Unitario - f.Costo_Unitario_Venta)), 2)    AS ganancia,
    ROUND(SUM(f.Cantidad * (f.Precio_Venta_Unitario - f.Costo_Unitario_Venta)) * 100
          / SUM(f.Cantidad * f.Precio_Venta_Unitario), 2)                             AS margen_pct,
    ROUND(SUM(f.Cantidad * f.Precio_Venta_Unitario) * 100
          / SUM(SUM(f.Cantidad * f.Precio_Venta_Unitario)) OVER (), 2)                AS part_ventas_pct,
    ROUND(SUM(f.Cantidad * (f.Precio_Venta_Unitario - f.Costo_Unitario_Venta)) * 100
          / SUM(SUM(f.Cantidad * (f.Precio_Venta_Unitario - f.Costo_Unitario_Venta))) OVER (), 2) AS part_ganancia_pct
FROM fact_ventas f
JOIN dim_geografia g ON g.RegionID = f.RegionID
WHERE YEAR(f.Fecha) = 2026
GROUP BY g.Region, g.Zona
ORDER BY ventas DESC;


-- Q9. Ganancia por región frente al promedio regional (2023-2026)
-- Resultado: sql/resultados/csv/09_regiones_vs_promedio.csv
-- promedio_regional = ganancia total / 9 regiones
SELECT
    Region,
    transacciones,
    ganancia,
    ROUND(AVG(ganancia) OVER (), 2)                                   AS promedio_regional,
    ROUND(ganancia - AVG(ganancia) OVER (), 2)                        AS diferencia_vs_promedio,
    CASE WHEN ganancia > AVG(ganancia) OVER () THEN 'Sobre el promedio'
         ELSE 'Bajo el promedio' END                                  AS posicion,
    ROUND(ganancia * 100 / SUM(ganancia) OVER (), 2)                  AS part_ganancia_pct
FROM (
    SELECT
        g.Region,
        COUNT(*)                                                                        AS transacciones,
        ROUND(SUM(f.Cantidad * (f.Precio_Venta_Unitario - f.Costo_Unitario_Venta)), 2)  AS ganancia
    FROM fact_ventas f
    JOIN dim_geografia g ON g.RegionID = f.RegionID
    GROUP BY g.Region
) r
ORDER BY ganancia DESC;


-- Q10. Clasificación ABC (Pareto) de productos por ventas (2023-2026)
-- Resultado: sql/resultados/csv/10_pareto_productos.csv
-- Clase A: productos que suman el primer 80% de las ventas.
-- Clase B: los siguientes hasta el 95%. Clase C: el resto.
-- Se clasifica con el acumulado ANTERIOR al producto, para que el producto
-- que cruza el 80% quede en A.
WITH ventas_producto AS (
    SELECT
        p.Producto,
        p.Categoria,
        SUM(f.Cantidad * f.Precio_Venta_Unitario) AS ventas
    FROM fact_ventas f
    JOIN dim_productos p ON p.ProductoID = f.ProductoID
    GROUP BY p.Producto, p.Categoria
),
acumulado AS (
    SELECT
        Producto,
        Categoria,
        ventas,
        ventas * 100 / SUM(ventas) OVER ()                                                      AS part_ventas,
        SUM(ventas) OVER (ORDER BY ventas DESC ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW)
            * 100 / SUM(ventas) OVER ()                                                         AS part_acumulada
    FROM ventas_producto
)
SELECT
    Producto,
    Categoria,
    ROUND(ventas, 2)               AS ventas,
    ROUND(part_ventas, 2)          AS part_ventas_pct,
    ROUND(part_acumulada, 2)       AS part_acumulada_pct,
    CASE WHEN part_acumulada - part_ventas < 80 THEN 'A'
         WHEN part_acumulada - part_ventas < 95 THEN 'B'
         ELSE 'C' END              AS clase_abc
FROM acumulado
ORDER BY ventas DESC;


-- Q11. Producto con más ventas en cada categoría (2023-2026)
-- Resultado: sql/resultados/csv/11_top_producto_por_categoria.csv
WITH ventas_producto AS (
    SELECT
        p.Categoria,
        p.Producto,
        SUM(f.Cantidad * f.Precio_Venta_Unitario)                              AS ventas,
        SUM(f.Cantidad * (f.Precio_Venta_Unitario - f.Costo_Unitario_Venta))   AS ganancia
    FROM fact_ventas f
    JOIN dim_productos p ON p.ProductoID = f.ProductoID
    GROUP BY p.Categoria, p.Producto
),
ranking AS (
    SELECT
        Categoria,
        Producto,
        ventas,
        ganancia,
        ventas * 100 / SUM(ventas) OVER (PARTITION BY Categoria)                AS part_en_categoria,
        COUNT(*) OVER (PARTITION BY Categoria)                                  AS productos_en_categoria,
        ROW_NUMBER() OVER (PARTITION BY Categoria ORDER BY ventas DESC)         AS puesto
    FROM ventas_producto
)
SELECT
    Categoria,
    Producto,
    ROUND(ventas, 2)                       AS ventas,
    ROUND(ganancia * 100 / ventas, 2)      AS margen_pct,
    ROUND(part_en_categoria, 2)            AS part_en_categoria_pct,
    productos_en_categoria
FROM ranking
WHERE puesto = 1
ORDER BY ventas DESC;


-- Q12. Transacciones con ganancia superior al promedio, por categoría (2023-2026)
-- Resultado: sql/resultados/csv/12_transacciones_sobre_promedio.csv
-- promedio = ganancia promedio por transacción de todo el histórico
-- tasa_sobre_promedio_pct = transacciones sobre el promedio / transacciones de la categoría
-- part_del_total_pct      = transacciones sobre el promedio de la categoría /
--                           todas las transacciones sobre el promedio
WITH base AS (
    SELECT
        p.Categoria,
        f.Cantidad * (f.Precio_Venta_Unitario - f.Costo_Unitario_Venta) AS ganancia
    FROM fact_ventas f
    JOIN dim_productos p ON p.ProductoID = f.ProductoID
),
promedio AS (
    SELECT AVG(ganancia) AS ganancia_promedio FROM base
)
SELECT
    b.Categoria,
    ROUND(MAX(pr.ganancia_promedio), 2)                                               AS ganancia_promedio_tx,
    COUNT(*)                                                                          AS transacciones,
    SUM(b.ganancia > pr.ganancia_promedio)                                            AS tx_sobre_promedio,
    ROUND(SUM(b.ganancia > pr.ganancia_promedio) * 100 / COUNT(*), 2)                 AS tasa_sobre_promedio_pct,
    ROUND(SUM(b.ganancia > pr.ganancia_promedio) * 100
          / SUM(SUM(b.ganancia > pr.ganancia_promedio)) OVER (), 2)                   AS part_del_total_pct
FROM base b
CROSS JOIN promedio pr
GROUP BY b.Categoria
ORDER BY tx_sobre_promedio DESC;
