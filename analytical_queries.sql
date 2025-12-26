SELECT 
    CASE 
        WHEN GROUPING(dt.year) = 1 AND GROUPING(dl.city) = 1 AND GROUPING(dvt.category) = 1 THEN 'Grand Total'
        WHEN GROUPING(dl.city) = 1 AND GROUPING(dvt.category) = 1 THEN CONCAT('Total ', dt.year)
        WHEN GROUPING(dt.year) = 1 AND GROUPING(dvt.category) = 1 THEN CONCAT('Total ', dl.city)
        WHEN GROUPING(dt.year) = 1 AND GROUPING(dl.city) = 1 THEN CONCAT('Total ', dvt.category)
        WHEN GROUPING(dt.year) = 1 THEN CONCAT(dl.city, ' - ', dvt.category)
        WHEN GROUPING(dl.city) = 1 THEN CONCAT(dt.year, ' - ', dvt.category)
        WHEN GROUPING(dvt.category) = 1 THEN CONCAT(dt.year, ' - ', dl.city)
        ELSE CONCAT(dt.year, ' - ', dl.city, ' - ', dvt.category)
    END AS aggregation_level,
    dt.year,
    dl.city,
    dvt.category,
    COUNT(*) AS record_count,
    SUM(ft.vehicle_count) AS total_vehicles,
    ROUND(AVG(ft.avg_speed_kmh), 2) AS avg_speed,
    ROUND(AVG(ft.traffic_density), 4) AS avg_density,
    SUM(ft.delay_seconds) AS total_delay_seconds,
    ROUND(AVG(ft.congestion_level), 2) AS avg_congestion,
    GROUPING(dt.year) AS grp_year,
    GROUPING(dl.city) AS grp_city,
    GROUPING(dvt.category) AS grp_vehicle_type
FROM fact_traffic_flow ft
JOIN dim_time dt ON ft.time_id = dt.time_id
JOIN dim_location dl ON ft.location_id = dl.location_id
JOIN dim_vehicle_type dvt ON ft.vehicle_type_id = dvt.vehicle_type_id
GROUP BY CUBE (dt.year, dl.city, dvt.category)
ORDER BY grp_year, grp_city, grp_vehicle_type, dt.year, dl.city, dvt.category;

SELECT 
    CASE 
        WHEN GROUPING(dt.year) = 1 AND GROUPING(dt.quarter) = 1 AND GROUPING(dt.month) = 1 THEN 'All Time'
        WHEN GROUPING(dt.quarter) = 1 AND GROUPING(dt.month) = 1 THEN CONCAT('Year ', dt.year)
        WHEN GROUPING(dt.month) = 1 THEN CONCAT(dt.year, ' Q', dt.quarter)
        ELSE CONCAT(dt.year, ' Q', dt.quarter, ' M', dt.month)
    END AS time_period,
    dt.year,
    dt.quarter,
    dt.month,
    COUNT(*) AS measurements,
    SUM(ft.vehicle_count) AS total_vehicles,
    ROUND(AVG(ft.avg_speed_kmh), 2) AS avg_speed,
    ROUND(AVG(ft.congestion_level), 2) AS avg_congestion,
    SUM(ft.co2_emissions_kg) AS total_co2_emissions,
    GROUPING(dt.year) AS grp_year,
    GROUPING(dt.quarter) AS grp_quarter,
    GROUPING(dt.month) AS grp_month
FROM fact_traffic_flow ft
JOIN dim_time dt ON ft.time_id = dt.time_id
GROUP BY ROLLUP (dt.year, dt.quarter, dt.month)
ORDER BY dt.year, dt.quarter, dt.month;

SELECT 
    CASE 
        WHEN GROUPING(dl.city) = 0 AND GROUPING(dvt.category) = 0 AND GROUPING(dw.condition) = 0 THEN 'City-Vehicle-Weather'
        WHEN GROUPING(dl.city) = 0 AND GROUPING(dvt.category) = 0 THEN 'City-Vehicle'
        WHEN GROUPING(dl.city) = 0 AND GROUPING(dw.condition) = 0 THEN 'City-Weather'
        WHEN GROUPING(dvt.category) = 0 AND GROUPING(dw.condition) = 0 THEN 'Vehicle-Weather'
        WHEN GROUPING(dl.city) = 0 THEN 'City Only'
        WHEN GROUPING(dvt.category) = 0 THEN 'Vehicle Only'
        WHEN GROUPING(dw.condition) = 0 THEN 'Weather Only'
        ELSE 'Grand Total'
    END AS analysis_type,
    dl.city,
    dvt.category,
    dw.condition,
    COUNT(*) AS observations,
    SUM(ft.vehicle_count) AS total_vehicles,
    ROUND(AVG(ft.avg_speed_kmh), 2) AS avg_speed,
    ROUND(AVG(ft.traffic_density), 4) AS avg_density,
    ROUND(AVG(ft.congestion_level), 2) AS avg_congestion,
    SUM(ft.delay_seconds) AS total_delay,
    GROUPING(dl.city) AS grp_city,
    GROUPING(dvt.category) AS grp_vehicle,
    GROUPING(dw.condition) AS grp_weather
FROM fact_traffic_flow ft
JOIN dim_location dl ON ft.location_id = dl.location_id
JOIN dim_vehicle_type dvt ON ft.vehicle_type_id = dvt.vehicle_type_id
JOIN dim_weather dw ON ft.weather_id = dw.weather_id
GROUP BY GROUPING SETS (
    (dl.city, dvt.category, dw.condition),
    (dl.city, dvt.category),
    (dl.city, dw.condition),
    (dvt.category, dw.condition),
    (dl.city),
    (dvt.category),
    (dw.condition),
    ()
)
ORDER BY 
    CASE 
        WHEN GROUPING(dl.city) = 0 AND GROUPING(dvt.category) = 0 AND GROUPING(dw.condition) = 0 THEN 1
        WHEN GROUPING(dl.city) = 0 AND GROUPING(dvt.category) = 0 THEN 2
        WHEN GROUPING(dl.city) = 0 AND GROUPING(dw.condition) = 0 THEN 3
        WHEN GROUPING(dvt.category) = 0 AND GROUPING(dw.condition) = 0 THEN 4
        WHEN GROUPING(dl.city) = 0 THEN 5
        WHEN GROUPING(dvt.category) = 0 THEN 6
        WHEN GROUPING(dw.condition) = 0 THEN 7
        ELSE 8
    END,
    dl.city, dvt.category, dw.condition;

WITH peak_hours AS (
    SELECT 
        dl.city,
        dvt.category,
        dt.hour,
        COUNT(*) AS measurements,
        SUM(ft.vehicle_count) AS total_vehicles,
        ROUND(AVG(ft.avg_speed_kmh), 2) AS avg_speed,
        ROUND(AVG(ft.congestion_level), 2) AS avg_congestion,
        RANK() OVER (PARTITION BY dl.city, dvt.category ORDER BY SUM(ft.vehicle_count) DESC) AS traffic_rank
    FROM fact_traffic_flow ft
    JOIN dim_time dt ON ft.time_id = dt.time_id
    JOIN dim_location dl ON ft.location_id = dl.location_id
    JOIN dim_vehicle_type dvt ON ft.vehicle_type_id = dvt.vehicle_type_id
    WHERE dt.is_rush_hour = true
    GROUP BY dl.city, dvt.category, dt.hour
)

SELECT 
    CASE 
        WHEN GROUPING(ph.city) = 1 AND GROUPING(ph.category) = 1 THEN 'All Cities - All Vehicles'
        WHEN GROUPING(ph.city) = 1 THEN CONCAT('All Cities - ', ph.category)
        WHEN GROUPING(ph.category) = 1 THEN CONCAT(ph.city, ' - All Vehicles')
        ELSE CONCAT(ph.city, ' - ', ph.category)
    END AS peak_analysis,
    ph.city,
    ph.category,
    ph.hour,
    ph.total_vehicles,
    ph.avg_speed,
    ph.avg_congestion,
    GROUPING(ph.city) AS grp_city,
    GROUPING(ph.category) AS grp_category
FROM peak_hours ph
WHERE ph.traffic_rank <= 3
GROUP BY CUBE (ph.city, ph.category, ph.hour, ph.total_vehicles, ph.avg_speed, ph.avg_congestion)
ORDER BY grp_city, grp_category, ph.city, ph.category, ph.total_vehicles DESC;
