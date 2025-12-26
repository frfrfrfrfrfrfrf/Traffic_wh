CREATE TABLE dim_time (
    time_id INT PRIMARY KEY,
    date DATE NOT NULL,
    year INT NOT NULL,
    quarter INT NOT NULL,
    month INT NOT NULL,
    day_of_week INT NOT NULL,
    hour INT NOT NULL,
    is_weekend BOOLEAN NOT NULL,
    is_rush_hour BOOLEAN NOT NULL,
    season VARCHAR(10) NOT NULL
);

CREATE TABLE dim_location (
    location_id INT PRIMARY KEY,
    city VARCHAR(50) NOT NULL,
    district VARCHAR(50) NOT NULL,
    street_name VARCHAR(100) NOT NULL,
    coordinates POINT NOT NULL,
    zone_type VARCHAR(20) NOT NULL,
    population_density INT NOT NULL
);

CREATE TABLE dim_vehicle_type (
    vehicle_type_id INT PRIMARY KEY,
    category VARCHAR(30) NOT NULL,
    fuel_type VARCHAR(20) NOT NULL,
    avg_capacity INT NOT NULL,
    emission_factor DECIMAL(5,3) NOT NULL
);

CREATE TABLE dim_weather (
    weather_id INT PRIMARY KEY,
    condition VARCHAR(30) NOT NULL,
    temperature_celsius DECIMAL(4,1) NOT NULL,
    visibility_km DECIMAL(4,1) NOT NULL,
    wind_speed_kmh DECIMAL(4,1) NOT NULL,
    precipitation_mm DECIMAL(4,1) NOT NULL
);

CREATE TABLE dim_event (
    event_id INT PRIMARY KEY,
    event_type VARCHAR(30) NOT NULL,
    impact_level INT NOT NULL,
    duration_minutes INT NOT NULL
);

CREATE TABLE fact_traffic_flow (
    traffic_id BIGINT PRIMARY KEY,
    time_id INT NOT NULL REFERENCES dim_time(time_id),
    location_id INT NOT NULL REFERENCES dim_location(location_id),
    vehicle_type_id INT NOT NULL REFERENCES dim_vehicle_type(vehicle_type_id),
    weather_id INT NOT NULL REFERENCES dim_weather(weather_id),
    event_id INT NOT NULL REFERENCES dim_event(event_id),
    
    vehicle_count INT NOT NULL,
    avg_speed_kmh DECIMAL(5,2) NOT NULL,
    traffic_density DECIMAL(8,4) NOT NULL,
    congestion_level INT NOT NULL,
    travel_time_seconds INT NOT NULL,
    delay_seconds INT NOT NULL,
    fuel_consumption_liters DECIMAL(8,3) NOT NULL,
    co2_emissions_kg DECIMAL(8,4) NOT NULL
);

CREATE INDEX idx_fact_traffic_time ON fact_traffic_flow(time_id);
CREATE INDEX idx_fact_traffic_location ON fact_traffic_flow(location_id);
CREATE INDEX idx_fact_traffic_vehicle ON fact_traffic_flow(vehicle_type_id);
CREATE INDEX idx_fact_traffic_weather ON fact_traffic_flow(weather_id);
CREATE INDEX idx_fact_traffic_event ON fact_traffic_flow(event_id);

CREATE INDEX idx_fact_traffic_time_location ON fact_traffic_flow(time_id, location_id);
CREATE INDEX idx_fact_traffic_time_vehicle ON fact_traffic_flow(time_id, vehicle_type_id);

CREATE TABLE agg_traffic_daily (
    date DATE NOT NULL,
    location_id INT NOT NULL,
    vehicle_type_id INT NOT NULL,
    
    total_vehicles INT NOT NULL,
    avg_speed_kmh DECIMAL(5,2) NOT NULL,
    avg_density DECIMAL(8,4) NOT NULL,
    total_delay_minutes INT NOT NULL,
    total_fuel_liters DECIMAL(10,3) NOT NULL,
    total_co2_kg DECIMAL(10,4) NOT NULL,
    
    PRIMARY KEY (date, location_id, vehicle_type_id)
);

CREATE TABLE agg_traffic_hourly (
    datetime_hour TIMESTAMP NOT NULL,
    location_id INT NOT NULL,
    
    total_vehicles INT NOT NULL,
    avg_speed_kmh DECIMAL(5,2) NOT NULL,
    avg_congestion DECIMAL(3,2) NOT NULL,
    peak_hour BOOLEAN NOT NULL,
    
    PRIMARY KEY (datetime_hour, location_id)
);
