SELECT COUNT(1) AS january_trips
FROM yellow_taxi_trips
WHERE tpep_dropoff_datetime >= '2021-01-01'
  AND tpep_dropoff_datetime <  '2021-02-01';

SELECT
    zpu."Borough",
    zpu."Zone",
    ROUND(SUM(t.total_amount)::numeric, 2) AS total_fare,
    COUNT(1) AS trips
FROM yellow_taxi_trips t
JOIN zones zpu ON t."PULocationID" = zpu."LocationID"
GROUP BY zpu."Borough", zpu."Zone"
ORDER BY total_fare DESC
LIMIT 5;

SELECT COUNT(1) AS null_passenger_trips
FROM yellow_taxi_trips
WHERE passenger_count IS NULL;

SELECT ROUND(AVG(tip_amount)::numeric, 2) AS avg_tip_when_tipped
FROM yellow_taxi_trips
WHERE tip_amount > 0;

SELECT
    COUNT(*)                          AS all_rows,
    COUNT(passenger_count)            AS non_null_passenger,
    COUNT(*) - COUNT(passenger_count) AS null_passenger
FROM yellow_taxi_trips;
