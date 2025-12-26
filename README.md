# Traffic Flow Data Warehouse

Snowflake schema for traffic flow management with OLAP analytics.

## Architecture
- **Dimensions**: time, location, vehicle_type, weather, events
- **Fact Table**: traffic_flow with metrics
- **Aggregations**: daily and hourly tables

## Features
- CUBE, ROLLUP, GROUPING SETS for multidimensional analysis
- Window functions for time series and trend analysis
- Optimized indexes for analytical queries

## Setup
1. Create PostgreSQL database
2. Execute `schema.sql`
3. Load data with `data.sql`
4. Run analytical queries from `analytical_queries.sql` and `window_functions.sql`

## Files
- `schema.sql` - Database schema
- `data.sql` - Sample data
- `analytical_queries.sql` - CUBE/ROLLUP/GROUPING SETS queries
- `window_functions.sql` - Window function queries
