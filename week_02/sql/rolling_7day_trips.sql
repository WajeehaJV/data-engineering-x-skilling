WITH daily_trips AS (
    SELECT
        tpep_pickup_datetime::date AS trip_date,
        COUNT(*)                   AS trips
    FROM yellow_taxi_trips
    WHERE tpep_pickup_datetime >= '2021-01-01'
      AND tpep_pickup_datetime <  '2021-02-01'
    GROUP BY 1
)
SELECT
    trip_date,
    trips,
    SUM(trips) OVER (
        ORDER BY trip_date
        RANGE BETWEEN INTERVAL '6 days' PRECEDING AND CURRENT ROW
    ) AS rolling_7day_trips
FROM daily_trips
ORDER BY trip_date;
