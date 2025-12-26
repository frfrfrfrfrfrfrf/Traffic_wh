SELECT 
    dt.date,
    dl.city,
    SUM(ft.vehicle_count) AS daily_vehicles,
    ROUND(AVG(ft.avg_speed_kmh), 2) AS daily_avg_speed,
    AVG(SUM(ft.vehicle_count)) OVER (
        PARTITION BY dl.city 
        ORDER BY dt.date 
        ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
    ) AS vehicles_7day_ma,
    CAST(
        ROUND(
            (AVG(AVG(ft.avg_speed_kmh)) OVER (
                PARTITION BY dl.city 
                ORDER BY dt.date 
                ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
            ))::numeric, 2
        ) AS numeric
    ) AS speed_7day_ma,
    RANK() OVER (
        PARTITION BY dl.city 
        ORDER BY SUM(ft.vehicle_count) DESC
    ) AS traffic_rank,
    CAST(
        ROUND(
            ((SUM(ft.vehicle_count) - LAG(SUM(ft.vehicle_count), 1) OVER (
                PARTITION BY dl.city 
                ORDER BY dt.date
            )) * 100.0 / 
            NULLIF(LAG(SUM(ft.vehicle_count), 1) OVER (
                PARTITION BY dl.city 
                ORDER BY dt.date
            ), 0))::numeric, 2
        ) AS numeric
    ) AS pct_change_prev_day
FROM fact_traffic_flow ft
JOIN dim_time dt ON ft.time_id = dt.time_id
JOIN dim_location dl ON ft.location_id = dl.location_id
GROUP BY dt.date, dl.city
ORDER BY dl.city, dt.date;

WITH hourly_stats AS (
    SELECT 
        dl.city,
        dt.hour,
        dt.day_of_week,
        SUM(ft.vehicle_count) AS hourly_vehicles,
        AVG(ft.avg_speed_kmh) AS hourly_avg_speed,
        AVG(ft.congestion_level) AS hourly_congestion,
        COUNT(*) AS measurements
    FROM fact_traffic_flow ft
    JOIN dim_time dt ON ft.time_id = dt.time_id
    JOIN dim_location dl ON ft.location_id = dl.location_id
    GROUP BY dl.city, dt.hour, dt.day_of_week
)
SELECT 
    city,
    hour,
    day_of_week,
    hourly_vehicles,
    hourly_avg_speed,
    hourly_congestion,
    AVG(hourly_vehicles) OVER (PARTITION BY city, hour) AS avg_vehicles_for_hour,
    AVG(hourly_avg_speed) OVER (PARTITION BY city, hour) AS avg_speed_for_hour,
    CAST(
        ROUND(
            (hourly_vehicles - AVG(hourly_vehicles) OVER (PARTITION BY city, hour)) * 100.0 /
            NULLIF(AVG(hourly_vehicles) OVER (PARTITION BY city, hour), 0)::numeric, 2
        ) AS numeric
    ) AS deviation_from_hourly_avg_pct,
    NTILE(10) OVER (PARTITION BY city ORDER BY hourly_vehicles DESC) AS traffic_percentile,
    CASE 
        WHEN hourly_vehicles > PERCENTILE_CONT(0.95) OVER (PARTITION BY city ORDER BY hourly_vehicles) 
        THEN 'High Anomaly'
        WHEN hourly_vehicles < PERCENTILE_CONT(0.05) OVER (PARTITION BY city ORDER BY hourly_vehicles) 
        THEN 'Low Anomaly'
        ELSE 'Normal'
    END AS anomaly_type
FROM hourly_stats
ORDER BY city, day_of_week, hour;

SELECT DISTINCT
    dl.city,
    SUM(ft.vehicle_count) OVER (PARTITION BY dl.city) AS total_city_vehicles,
    AVG(ft.avg_speed_kmh) OVER (PARTITION BY dl.city) AS city_avg_speed,
    AVG(ft.congestion_level) OVER (PARTITION BY dl.city) AS city_avg_congestion,
    RANK() OVER (ORDER BY SUM(ft.vehicle_count) OVER (PARTITION BY dl.city) DESC) AS rank_by_vehicles,
    RANK() OVER (ORDER BY AVG(ft.avg_speed_kmh) OVER (PARTITION BY dl.city) DESC) AS rank_by_speed,
    RANK() OVER (ORDER BY AVG(ft.congestion_level) OVER (PARTITION BY dl.city) ASC) AS rank_by_congestion,
    CAST(
        ROUND(
            PERCENT_RANK() OVER (ORDER BY SUM(ft.vehicle_count) OVER (PARTITION BY dl.city)) * 100, 2
        ) AS numeric
    ) AS vehicles_percentile,
    CAST(
        ROUND(
            PERCENT_RANK() OVER (ORDER BY AVG(ft.avg_speed_kmh) OVER (PARTITION BY dl.city)) * 100, 2
        ) AS numeric
    ) AS speed_percentile,
    CAST(
        ROUND(
            (SUM(ft.vehicle_count) OVER (
                ORDER BY SUM(ft.vehicle_count) OVER (PARTITION BY dl.city) DESC
                ROWS UNBOUNDED PRECEDING
            ) * 100.0 / 
            SUM(SUM(ft.vehicle_count)) OVER ())::numeric, 2
        ) AS numeric
    ) AS cumulative_traffic_pct
FROM fact_traffic_flow ft
JOIN dim_location dl ON ft.location_id = dl.location_id
ORDER BY rank_by_vehicles;

WITH weather_impact AS (
    SELECT 
        dw.condition,
        dw.temperature_celsius,
        dl.city,
        dt.date,
        SUM(ft.vehicle_count) AS daily_vehicles,
        AVG(ft.avg_speed_kmh) AS daily_avg_speed,
        AVG(ft.congestion_level) AS daily_congestion
    FROM fact_traffic_flow ft
    JOIN dim_weather dw ON ft.weather_id = dw.weather_id
    JOIN dim_location dl ON ft.location_id = dl.location_id
    JOIN dim_time dt ON ft.time_id = dt.time_id
    GROUP BY dw.condition, dw.temperature_celsius, dl.city, dt.date
)
SELECT 
    condition,
    temperature_celsius,
    city,
    date,
    daily_vehicles,
    daily_avg_speed,
    daily_congestion,
    LAG(daily_vehicles, 1) OVER (PARTITION BY city ORDER BY date) AS prev_day_vehicles,
    LAG(daily_avg_speed, 1) OVER (PARTITION BY city ORDER BY date) AS prev_day_speed,
    LEAD(daily_vehicles, 1) OVER (PARTITION BY city ORDER BY date) AS next_day_vehicles,
    LEAD(daily_avg_speed, 1) OVER (PARTITION BY city ORDER BY date) AS next_day_speed,
    AVG(daily_vehicles) OVER (
        PARTITION BY city 
        ORDER BY date 
        ROWS BETWEEN 3 PRECEDING AND 3 FOLLOWING
    ) AS vehicles_7day_centered_ma,
    CASE 
        WHEN daily_vehicles < AVG(daily_vehicles) OVER (PARTITION BY city ORDER BY date ROWS BETWEEN 7 PRECEDING AND 7 FOLLOWING) * 0.7 
        THEN 'Severe Impact'
        WHEN daily_vehicles < AVG(daily_vehicles) OVER (PARTITION BY city ORDER BY date ROWS BETWEEN 7 PRECEDING AND 7 FOLLOWING) * 0.85 
        THEN 'Moderate Impact'
        WHEN daily_vehicles > AVG(daily_vehicles) OVER (PARTITION BY city ORDER BY date ROWS BETWEEN 7 PRECEDING AND 7 FOLLOWING) * 1.15 
        THEN 'Increased Traffic'
        ELSE 'Normal'
    END AS weather_impact_level
FROM weather_impact
ORDER BY city, date;

WITH route_performance AS (
    SELECT 
        dl.city,
        dl.street_name,
        dt.hour,
        ft.travel_time_seconds,
        ft.delay_seconds,
        ft.vehicle_count,
        CASE 
            WHEN ft.travel_time_seconds > 0 
            THEN (ft.travel_time_seconds - ft.delay_seconds) * 100.0 / ft.travel_time_seconds
            ELSE 0
        END AS efficiency_pct,
        ft.traffic_density
    FROM fact_traffic_flow ft
    JOIN dim_location dl ON ft.location_id = dl.location_id
    JOIN dim_time dt ON ft.time_id = dt.time_id
)
SELECT 
    city,
    street_name,
    hour,
    travel_time_seconds,
    delay_seconds,
    efficiency_pct,
    traffic_density,
    vehicle_count,
    RANK() OVER (PARTITION BY city ORDER BY travel_time_seconds DESC) AS slowest_rank,
    RANK() OVER (PARTITION BY city ORDER BY efficiency_pct ASC) AS worst_efficiency_rank,
    DENSE_RANK() OVER (PARTITION BY city ORDER BY traffic_density DESC) AS density_rank,
    AVG(efficiency_pct) OVER (
        PARTITION BY city, street_name 
        ORDER BY hour 
        ROWS BETWEEN 2 PRECEDING AND 2 FOLLOWING
    ) AS efficiency_5hour_ma,
    CASE 
        WHEN RANK() OVER (PARTITION BY city ORDER BY travel_time_seconds DESC) <= 5 
             AND RANK() OVER (PARTITION BY city ORDER BY efficiency_pct ASC) <= 5
        THEN 'Critical Problem Zone'
        WHEN RANK() OVER (PARTITION BY city ORDER BY travel_time_seconds DESC) <= 10
        THEN 'High Delay Zone'
        WHEN efficiency_pct < 70
        THEN 'Low Efficiency'
        ELSE 'Normal'
    END AS zone_status
FROM route_performance
ORDER BY city, slowest_rank;
