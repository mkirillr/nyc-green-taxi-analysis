CREATE OR REPLACE TABLE taxi_zones AS
SELECT LocationID AS location_id, Zone AS zone, Borough AS borough
FROM zones_df;


CREATE OR REPLACE TABLE trips_in_month AS
SELECT
    CAST(lpep_pickup_datetime AS TIMESTAMP) AS pickup_datetime,
    CAST(lpep_dropoff_datetime AS TIMESTAMP) AS dropoff_datetime,
    PULocationID AS pickup_zone_id,
    DOLocationID AS dropoff_zone_id,
    trip_distance AS distance_miles,
    fare_amount,
    total_amount,
    CAST(RatecodeID AS INTEGER) AS rate_code,
    CAST(payment_type AS INTEGER) AS payment_type,
    CAST(trip_type AS INTEGER) AS trip_type,
    source_month
FROM source_trips_df
WHERE lpep_pickup_datetime >= CAST(source_month || '-01' AS DATE)
  AND lpep_pickup_datetime < CAST(source_month || '-01' AS DATE) + INTERVAL '1 month';


CREATE OR REPLACE VIEW trip_details AS
SELECT
    t.*,
    CASE
        WHEN t.source_month IN ('2022-12', '2023-01', '2023-02') THEN '2022/23'
        ELSE '2023/24'
    END AS winter_period,
    CAST(t.pickup_datetime AS DATE) AS pickup_date,
    MONTH(t.pickup_datetime) AS pickup_month,
    ISODOW(t.pickup_datetime) AS pickup_weekday,
    HOUR(t.pickup_datetime) AS pickup_hour,
    EPOCH(t.dropoff_datetime - t.pickup_datetime) / 60.0 AS duration_raw,
    COALESCE(pu.zone, 'Неизвестно') AS pickup_zone,
    COALESCE(do_zone.zone, 'Неизвестно') AS dropoff_zone,
    COALESCE(pu.borough, 'Неизвестно') AS pickup_borough,
    COALESCE(do_zone.borough, 'Неизвестно') AS dropoff_borough
FROM trips_in_month AS t
LEFT JOIN taxi_zones AS pu ON t.pickup_zone_id = pu.location_id
LEFT JOIN taxi_zones AS do_zone ON t.dropoff_zone_id = do_zone.location_id;


CREATE OR REPLACE TABLE trips AS
SELECT
    *,
    pickup_borough AS pickup_borough_label,
    dropoff_borough AS dropoff_borough_label,
    COALESCE(CAST(rate_code AS VARCHAR), 'Пропуск') AS rate_label,
    CASE WHEN distance_miles > 0 AND distance_miles <= 100
        THEN distance_miles * 1.609344 END AS distance_km,
    CASE WHEN duration_raw > 0 AND duration_raw <= 180
        THEN duration_raw END AS duration_minutes,
    CASE WHEN total_amount >= 0 AND ISFINITE(total_amount)
        THEN total_amount END AS payment_amount,
    CASE WHEN rate_code = 1 AND fare_amount > 0 AND ISFINITE(fare_amount)
           AND distance_miles > 0 AND distance_miles <= 100
        THEN fare_amount END AS fare_for_km,
    CASE WHEN rate_code = 1 AND fare_amount > 0 AND ISFINITE(fare_amount)
           AND distance_miles > 0 AND distance_miles <= 100
        THEN distance_miles * 1.609344 END AS distance_for_fare_km,
    COALESCE(CAST(payment_type AS VARCHAR), 'Пропуск') AS payment_label,
    CASE
        WHEN payment_type = 1 THEN 1
        WHEN payment_type = 2 THEN 0
    END AS is_card,
    CASE
        WHEN distance_miles > 0 AND distance_miles <= 100
        THEN CASE WHEN distance_miles * 1.609344 <= 3 THEN 1 ELSE 0 END
    END AS is_short_trip,
    CASE
        WHEN pickup_borough IN ('Bronx', 'Brooklyn', 'Manhattan', 'Queens', 'Staten Island')
         AND dropoff_borough IN ('Bronx', 'Brooklyn', 'Manhattan', 'Queens', 'Staten Island')
        THEN CASE WHEN pickup_borough <> dropoff_borough THEN 1 ELSE 0 END
    END AS is_interborough
FROM trip_details;
