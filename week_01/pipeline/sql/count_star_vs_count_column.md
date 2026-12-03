# COUNT(*) vs COUNT(passenger_count)

## Question

Explain in two sentences why `COUNT(*)` and `COUNT(passenger_count)` return different numbers.

## Answer

`COUNT(*)` counts every row in the table, while `COUNT(passenger_count)` counts only the rows where `passenger_count` is not `NULL`. In `yellow_taxi_trips` that's 1,369,765 versus 1,271,413, and the difference equals the 98,352 trips with a `NULL` `passenger_count`.

## Query

```sql
SELECT
    COUNT(*)                          AS all_rows,
    COUNT(passenger_count)            AS non_null_passenger,
    COUNT(*) - COUNT(passenger_count) AS null_passenger
FROM yellow_taxi_trips;
```

| all_rows | non_null_passenger | null_passenger |
|---:|---:|---:|
| 1,369,765 | 1,271,413 | 98,352 |
