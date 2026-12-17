# Análisis de ventas comerciales con SQL y Power BI

¿Por qué bajaron las ventas de 2026 frente al mismo periodo de 2025 y qué categorías, productos y regiones explican el resultado? Analicé **458 transacciones** de un dataset simulado (enero de 2023 a mayo de 2026) con Python, construí un modelo estrella en MySQL con 12 consultas de análisis y presenté los resultados en un dashboard de Power BI de cuatro páginas. En **enero–mayo de 2026 las ventas bajaron 12.58%** frente a enero–mayo de 2025 (de S/ 637,508.76 a S/ 557,279.05), mientras que **las unidades vendidas subieron 39.56%**: el aumento se concentró en Accesorios, una categoría de precio unitario bajo.

**Stack:** Python · Pandas · Plotly Express · MySQL · Power BI (Power Query y DAX)

[Dashboard](#dashboard-en-power-bi) · [Datos y limpieza](#datos-y-limpieza) · [Consultas SQL](#análisis-con-sql) · [Hallazgos](#principales-hallazgos) · [Recomendaciones](#recomendaciones-de-negocio) · [Reproducibilidad](#reproducibilidad)

## Dashboard en Power BI

Por defecto, el dashboard muestra el último año con datos (enero–mayo de 2026) y lo compara con los mismos meses del año anterior. Los filtros de año y mes recalculan todas las páginas, y los títulos de Tendencia y Regiones indican el periodo que se compara.

### 1. Resumen

![Resumen: indicadores de ventas, ganancia, margen y unidades frente al mismo periodo del año anterior, ventas mensuales por año, margen por categoría y top 5 productos por margen](docs/dashboard/01_resumen.png)

### 2. Tendencia

![Tendencia: ventas acumuladas frente al año anterior, ventas mensuales 2026 vs. 2025 y crecimiento mensual](docs/dashboard/02_tendencia.png)

### 3. Regiones

![Regiones: ventas por zona y por región frente al mismo periodo del año anterior](docs/dashboard/03_regiones.png)

### 4. Detalle de ventas

![Detalle de ventas: ventas frente a margen por producto, matriz por categoría y producto y top 4 productos por ventas](docs/dashboard/04_detalle_ventas.png)

[Descargar archivo Power BI (.pbix)](powerbi/Ventas_Comerciales.pbix).

El modelo usa una tabla de fechas creada con DAX (`DateTable`) en lugar de `dim_tiempo`, y las medidas están organizadas en una tabla `Medidas` con carpetas numeradas (base, año seleccionado, año anterior, acumulado YTD, mensual, rankings, títulos y auxiliares).

## Flujo de trabajo

```mermaid
flowchart LR
    A[CSV originales] --> B[Validación y EDA en Python]
    B --> C[CSV procesados]
    C --> D[Modelo estrella en MySQL]
    D --> E[12 consultas de análisis]
    C --> F[Dashboard en Power BI]
```

## Datos y limpieza

**Fuente:** dataset simulado que generé con IA, primero para practicar consultas SQL y después como base de este proyecto. No representa a una empresa real.

| Tabla | Filas | [Original](data/raw) | [Procesado](data/processed) |
|---|---:|---|---|
| Ventas (hechos) | 458 | [`fact_ventas.csv`](data/raw/fact_ventas.csv) | [`fact_ventas.csv`](data/processed/fact_ventas.csv) |
| Productos | 11 | [`Dim_Productos.csv`](data/raw/Dim_Productos.csv) | [`dim_productos.csv`](data/processed/dim_productos.csv) |
| Regiones | 9 | [`Dim_Geografia.csv`](data/raw/Dim_Geografia.csv) | [`dim_geografia.csv`](data/processed/dim_geografia.csv) |
| Calendario | 1,796 | [`Dim_Tiempo.csv`](data/raw/Dim_Tiempo.csv) | [`dim_tiempo.csv`](data/processed/dim_tiempo.csv) |

Los archivos originales usan punto y coma como separador y coma decimal. Los procesados son la entrada de MySQL y de Power BI.

En el [notebook de limpieza y análisis exploratorio](notebooks/ventas_limpieza_eda.ipynb) validé que no hubiera nulos, duplicados, transacciones sin producto, región o fecha, cantidades o precios no válidos ni ventas con precio menor al costo. **No fue necesario eliminar registros.** La limpieza consistió en estandarizar el formato sin cambiar los valores: separador coma, punto decimal, UTF-8 sin BOM, fechas `AAAA-MM-DD` y fin de línea `\r\n`. El notebook comprueba que los archivos procesados, al volver a leerse, son idénticos a los originales.

### Modelo de datos

```mermaid
erDiagram
    dim_tiempo ||--o{ fact_ventas : "Fecha"
    dim_productos ||--o{ fact_ventas : "ProductoID"
    dim_geografia ||--o{ fact_ventas : "RegionID"
    fact_ventas {
        varchar TransaccionID PK
        date Fecha FK
        varchar ProductoID FK
        varchar RegionID FK
        int Cantidad
        decimal Precio_Venta_Unitario
        decimal Costo_Unitario_Venta
    }
    dim_productos {
        varchar ProductoID PK
        varchar Producto
        varchar Categoria
        decimal Costo_Unitario
        decimal Precio_Unitario_Sugerido
    }
    dim_geografia {
        varchar RegionID PK
        varchar Region
        varchar Departamento_Sede
        varchar Zona
    }
    dim_tiempo {
        date Fecha PK "más año, mes, trimestre y día"
    }
```

## Análisis con SQL

[Creación y carga del modelo estrella](sql/01_crear_y_cargar_tablas.sql) · [Consultas de análisis](sql/02_analisis_ventas.sql)

El script de carga se puede ejecutar varias veces (borra y vuelve a crear las tablas), define las llaves foráneas y termina con una validación: filas esperadas por tabla, ausencia de caracteres invisibles y totales de control.

| Consulta | Qué analiza | Resultado destacado | Evidencia |
|---|---|---|---|
| Q1. Indicadores 2026 vs. 2025 | Ventas, ganancia, margen y unidades de enero–mayo | Ventas −12.58% · unidades +39.56% · margen +0.70 pp | [CSV](sql/resultados/csv/01_indicadores_2026_vs_2025.csv) · [Captura](sql/resultados/capturas/01_indicadores_2026_vs_2025.png) |
| Q2. Ventas por año | Ventas, ganancia y margen de 2023 a 2026 | 2023–2025 entre S/ 1.29 y 1.54 millones por año; 2026 solo tiene 5 meses | [CSV](sql/resultados/csv/02_ventas_anuales.csv) · [Captura](sql/resultados/capturas/02_ventas_anuales.png) |
| Q3. Ventas mensuales | Variación mensual, interanual y peso del mes en su año | Mayo de 2026: S/ 253,159.46, el 45.43% de enero–mayo | [CSV](sql/resultados/csv/03_ventas_mensuales.csv) · [Captura](sql/resultados/capturas/03_ventas_mensuales.png) |
| Q4. Mezcla de categorías | Unidades y ventas por categoría, enero–mayo 2025 vs. 2026 | Accesorios pasa de 74.65% a 87.88% de las unidades | [CSV](sql/resultados/csv/04_mezcla_categorias.csv) · [Captura](sql/resultados/capturas/04_mezcla_categorias.png) |
| Q5. Categorías 2026 | Margen y participación en ventas, ganancia y unidades | Tecnología: margen 29.15%, pero 58.15% de las ventas | [CSV](sql/resultados/csv/05_categorias_2026.csv) · [Captura](sql/resultados/capturas/05_categorias_2026.png) |
| Q6. Productos 2026 | Margen, precio promedio y peso dentro de su categoría | Laptop: 44.09% de Tecnología y margen 25.85% | [CSV](sql/resultados/csv/06_productos_2026.csv) · [Captura](sql/resultados/capturas/06_productos_2026.png) |
| Q7. Top 5 por margen 2026 | Ranking por margen frente a ranking por ganancia | Mouse lidera en margen (56.85%) y es 5.º en ganancia | [CSV](sql/resultados/csv/07_top5_margen_2026.csv) · [Captura](sql/resultados/capturas/07_top5_margen_2026.png) |
| Q8. Regiones 2026 | Ventas, ganancia, margen y participación por región | Norte: 30.00% de las ventas; Centro: margen 28.79% | [CSV](sql/resultados/csv/08_regiones_2026.csv) · [Captura](sql/resultados/capturas/08_regiones_2026.png) |
| Q9. Regiones vs. promedio | Ganancia de 2023–2026 frente al promedio regional | 4 de 9 regiones superan el promedio de S/ 197,334.64 | [CSV](sql/resultados/csv/09_regiones_vs_promedio.csv) · [Captura](sql/resultados/capturas/09_regiones_vs_promedio.png) |
| Q10. Pareto ABC | Concentración de las ventas de 2023–2026 por producto | 7 de 11 productos suman el primer 80% de las ventas | [CSV](sql/resultados/csv/10_pareto_productos.csv) · [Captura](sql/resultados/capturas/10_pareto_productos.png) |
| Q11. Producto líder por categoría | Producto con más ventas en cada categoría (2023–2026) | Laptop: 38.46% de las ventas de Tecnología | [CSV](sql/resultados/csv/11_top_producto_por_categoria.csv) · [Captura](sql/resultados/capturas/11_top_producto_por_categoria.png) |
| Q12. Transacciones sobre el promedio | Tasa y participación de transacciones con ganancia superior al promedio | Tecnología: 66.87% de sus transacciones y 57.37% del total | [CSV](sql/resultados/csv/12_transacciones_sobre_promedio.csv) · [Captura](sql/resultados/capturas/12_transacciones_sobre_promedio.png) |

Los KPI de la página Resumen, la matriz de Detalle de ventas, el crecimiento mensual de Tendencia y las ventas por región coinciden con las consultas Q1, Q5–Q6, Q3 y Q8.

## Principales hallazgos

- **Caída de ventas con más unidades:** frente a enero–mayo de 2025, las ventas de 2026 bajan **12.58%** y la ganancia **10.92%** (de S/ 232,632.04 a S/ 207,239.32). Las unidades suben **39.56%** (de 2,146 a 2,995), el margen sube **0.70 puntos porcentuales** (de 36.49% a 37.19%) y las transacciones bajan de 63 a 46.
- **Cambio en la mezcla:** las unidades de Accesorios pasan de 1,602 a 2,632 y su participación en las unidades, de **74.65% a 87.88%**. En el mismo periodo, las ventas de Tecnología bajan **18.26%** y Redes (Router WiFi 6) no registra ventas, tras S/ 16,162.36 en enero–mayo de 2025.
- **El mayor margen no es la mayor ganancia:** en 2026, Accesorios tiene el margen más alto (**54.48%**) y el 87.88% de las unidades, pero solo el **23.55%** de las ventas. Tecnología tiene el margen más bajo (**29.15%**) y aporta el **58.15%** de las ventas y el **45.58%** de la ganancia.
- **Laptop:** es el producto con más ventas en 2026 (S/ 142,893.67, el **44.09%** de Tecnología) y el de menor margen (**25.85%**). En todo el histórico concentra el **23.13%** de las ventas.
- **Concentración en mayo:** mayo de 2026 suma S/ 253,159.46, el **45.43%** de las ventas de enero–mayo y un crecimiento de **236.31%** frente a abril.
- **Regiones:** en 2026, Norte concentra el **30.00%** de las ventas con 16 transacciones, y Centro registra el margen más bajo (**28.79%**). En 2023–2026, Lima, Norte, Centro y Sur superan la ganancia promedio por región (S/ 197,334.64).
- **Ventas poco concentradas:** se necesitan **7 de los 11 productos** para llegar al 80% de las ventas de 2023–2026. Los productos de mayor margen en 2026 (Mouse, Audífonos Bluetooth y Webcam HD) son clase B o C por ventas.

El **margen** es una tasa: divide la ganancia de un segmento entre sus propias ventas. La **participación** divide el valor de un segmento entre el total del periodo; las participaciones de un mismo corte suman 100%. Los segmentos no se superponen: cada transacción tiene un solo producto, una sola categoría y una sola región.

## Recomendaciones de negocio

1. **Seguir ventas y ganancia junto con las unidades.** En este periodo, las unidades subieron mientras las ventas bajaban, porque el aumento se concentró en productos de precio bajo. Un indicador de precio promedio por unidad o de ventas por transacción ayudaría a detectarlo antes.
2. **Revisar precio y costo de Laptop.** Combina el mayor peso en ventas con el menor margen del catálogo; conviene comparar su costo unitario y su precio de venta con los de Laptop Gamer y Monitor 24" antes de decidir un ajuste.
3. **Investigar la ausencia de ventas de Redes en 2026.** Router WiFi 6 representa el 5.42% de las ventas históricas; hay que confirmar si se trata de un problema de stock, de catálogo o de demanda.
4. **Analizar el margen de Centro.** Es la segunda región por ventas en 2026 y la de menor margen; desglosarla por producto permitiría ver si se debe a la mezcla o a los precios.
5. **No decidir con productos o regiones de pocas ventas.** Webcam HD, Audífonos Bluetooth y Escritorio Ergonómico tienen una sola transacción en 2026, y cinco regiones tienen entre una y cuatro; hay que revisar su histórico antes de definir acciones.

## Reproducibilidad

1. Instala Jupyter, Pandas y Plotly. Desde `notebooks/`, ejecuta [`ventas_limpieza_eda.ipynb`](notebooks/ventas_limpieza_eda.ipynb). El notebook lee los CSV de `data/raw/` y genera los cuatro archivos de `data/processed/`, siempre con fin de línea `\r\n`.
2. En MySQL, revisa `secure_file_priv`, copia los cuatro CSV procesados en esa carpeta y ajusta las rutas del [script de creación y carga](sql/01_crear_y_cargar_tablas.sql). Al final, el script debe mostrar `ok = 1` en las cuatro tablas (458, 11, 9 y 1,796 filas), cero caracteres invisibles y ventas totales de **S/ 4,694,783.54**.
3. Ejecuta el [script de análisis](sql/02_analisis_ventas.sql). Los resultados deben coincidir con los archivos de [`sql/resultados/csv/`](sql/resultados/csv).
4. Abre el [archivo de Power BI](powerbi/Ventas_Comerciales.pbix). En **Transformar datos → Administrar parámetros**, cambia `RutaProcessed` a la ruta de tu carpeta `data/processed/` (con `\` al final) y pulsa **Cerrar y aplicar**. Compara los KPI de la página Resumen con la consulta Q1.

## Limitaciones

- Los datos son simulados: los patrones sirven para practicar el análisis, pero no describen un negocio real.
- 2026 solo tiene datos de enero a mayo (46 transacciones). Por eso las comparaciones se hacen con el mismo periodo de 2025, y varios productos y regiones tienen muy pocas ventas en 2026.
- El análisis describe asociaciones; no prueba las causas de la caída de ventas.
- Cada región tiene una sola zona, así que el gráfico por zona de la página Regiones repite la información de la tabla por región.
- El gráfico de ventas acumuladas usa la versión gratuita de Zebra BI, que muestra su marca de agua y un subtítulo automático ("and by") que no se puede quitar.
- El reporte no está publicado en la web; se comparten las capturas y el archivo `.pbix`.

## Siguientes pasos

- Descomponer la variación de ventas en efecto volumen, precio y mezcla.
- Analizar el ticket promedio y la frecuencia de compra por región.
- Publicar el reporte en la web y automatizar la actualización de los datos.

## Autor

Bryan Ventura | Ingeniería Industrial · Data Analytics · Business Intelligence

[GitHub](https://github.com/bryanventura-data) · [LinkedIn](https://www.linkedin.com/in/bryanventuravela/)
