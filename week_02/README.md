# Week 2: SQL Window Functions and Query Performance

SQL practice on two PostgreSQL databases, with pgAdmin for querying. Everything runs in Docker.

- **instacart:** small sample tables for window function exercises (first/latest order per customer, deduplicating order events).
- **ny_taxi:** the NYC Yellow Taxi data loaded in week_01, reused here for a rolling 7-day total and an `EXPLAIN ANALYZE` index experiment.

| Component | What it does | Access |
|---|---|---|
| `pgdatabase` | PostgreSQL 18, `instacart` database | `localhost:5433` from your machine, `pgdatabase:5432` from other containers |
| `taxidatabase` | PostgreSQL 18, `ny_taxi` database (week_01's data volume) | `localhost:5434` from your machine, `taxidatabase:5432` from other containers |
| `pgadmin` | Web UI for Postgres | http://localhost:8085 |

Tables:

| Database | Table | Rows | Source |
|---|---|---|---|
| `instacart` | `orders` | 17 | `orders.sql` (loaded on first start) |
| `instacart` | `raw_orders` | 17 | `raw_orders.sql` (loaded on first start) |
| `ny_taxi` | `yellow_taxi_trips` | 1,369,765 | Loaded by week_01 |
| `ny_taxi` | `zones` | 265 | Loaded by week_01 |

## Prerequisites

- [Docker Desktop](https://www.docker.com/products/docker-desktop/) (includes Docker Compose), running
- **week_01 completed:** the taxi data must already be loaded, because `taxidatabase` reuses week_01's Docker volume `pipeline_ny_taxi_postgres_data`. Check that it exists with `docker volume ls`.
- Free ports **5433**, **5434** and **8085**

## Quick start

Run every command from this folder (`week_02`).

### 1. Create your `.env` file

```bash
cp .env.example .env
```

The defaults (`root` / `root`) work as-is for local development. `.env` is git-ignored, so your values stay local.

### 2. Stop week_01's containers

week_01 uses the same ports (5433, 8085). Its database also uses the taxi data volume, and **two Postgres servers must never use the same data volume at once**: that can corrupt it.

```bash
cd ../week_01/pipeline && docker compose stop && cd ../../week_02
```

### 3. Start everything

```bash
docker compose up -d
```

On the first start with an empty volume, Postgres runs `raw_orders.sql` and `orders.sql` to create and fill the instacart tables. To start only the taxi database: `docker compose up -d taxidatabase`.

### 4. Verify

```bash
docker compose exec pgdatabase psql -U root -d instacart -c "\dt"
docker compose exec taxidatabase psql -U root -d ny_taxi -c "SELECT COUNT(*) FROM yellow_taxi_trips;"
```

Expected: tables `orders` and `raw_orders`, and a count of `1369765`.

## Using pgAdmin

1. Open http://localhost:8085 and log in with `PGADMIN_DEFAULT_EMAIL` / `PGADMIN_DEFAULT_PASSWORD` from `.env`.
2. Register two servers (right-click **Servers** → **Register** → **Server**):

| | instacart | ny_taxi |
|---|---|---|
| Host | `pgdatabase` | `taxidatabase` |
| Port | `5432` | `5432` |
| Maintenance database | `instacart` | `ny_taxi` |
| Username / Password | from `.env` | from `.env` |

Use the service names, not `localhost`, because pgAdmin runs in a container.

Files saved in pgAdmin's home folder are written to `./sql/` in this repo, so the queries below can be opened directly from pgAdmin.

## Exercises

### 1. First and latest order per customer: `sql/query_customers_window_fn.sql` (instacart)

**Question:** for every customer, return the first and latest order date and order ID.

Uses `FIRST_VALUE` over two named windows, one sorted oldest-first and one newest-first. `order_id` breaks ties when a customer has two orders on the same date.

```sql
FIRST_VALUE(order_date) OVER w_first  AS first_order_date,
FIRST_VALUE(order_id)   OVER w_latest AS latest_order_id
...
WINDOW
  w_first  AS (PARTITION BY customer_id ORDER BY order_date ASC,  order_id ASC),
  w_latest AS (PARTITION BY customer_id ORDER BY order_date DESC, order_id DESC)
```

`orders.sql` includes edge cases: a customer with a single order (105), a tie on the first date (106), a tie on the latest date (107), and rows inserted out of date order (104).

| customer_id | first_order_date | first_order_id | latest_order_date | latest_order_id |
|---|---|---|---|---|
| 101 | 2024-01-05 | 1 | 2024-04-10 | 8 |
| 102 | 2024-01-10 | 2 | 2024-03-25 | 7 |
| 103 | 2024-02-20 | 4 | 2024-04-25 | 9 |
| 104 | 2024-03-15 | 6 | 2024-05-01 | 10 |
| 105 | 2024-05-10 | 11 | 2024-05-10 | 11 |
| 106 | 2024-05-12 | 12 | 2024-06-01 | 14 |
| 107 | 2024-05-20 | 15 | 2024-06-03 | 17 |

### 2. Latest version of each order: `sql/query_customers_window_fn.sql` (instacart)

**Question:** `raw_orders` receives the same order several times as its status changes. Return only the latest version of each order.

Uses `ROW_NUMBER()` sorted by `updated_at DESC` and keeps row 1 per order:

```sql
ROW_NUMBER() OVER (PARTITION BY order_id, customer_id ORDER BY updated_at DESC) AS most_recent_order
...
WHERE most_recent_order = 1
```

`raw_orders.sql` includes edge cases: versions loaded out of time order (1004), a corrected amount (1002), a cancellation (1005) and an exact duplicate row (1006).

| customer_id | order_id | status | amount | updated_at |
|---|---|---|---|---|
| 101 | 1001 | shipped | 1200.00 | 2024-01-06 09:00 |
| 102 | 1002 | paid | 749.00 | 2024-01-10 15:05 |
| 103 | 1003 | paid | 150.00 | 2024-02-20 17:25 |
| 101 | 1004 | delivered | 450.00 | 2024-03-04 16:45 |
| 104 | 1005 | cancelled | 300.00 | 2024-03-16 11:30 |
| 102 | 1006 | paid | 999.00 | 2024-03-25 13:40 |
| 103 | 1007 | shipped | 25.00 | 2024-04-26 14:00 |

### 3. Rolling 7-day trip total: `sql/rolling_7day_trips.sql` (ny_taxi)

**Question:** return trips per day with a running 7-day total.

Counts trips per day in a CTE, then sums the current day and the 6 days before it:

```sql
SUM(trips) OVER (ORDER BY trip_date
                 RANGE BETWEEN INTERVAL '6 days' PRECEDING AND CURRENT ROW)
```

`RANGE` with an interval always covers 7 calendar days, even if a day has no trips; `ROWS 6 PRECEDING` would stretch back an extra row instead. The query keeps January 2021 only: the week_01 file is `yellow_tripdata_2021-01`, and the 24 rows dated outside that month (2008, 2009, Dec 2020, Feb 2021) are bad timestamps in the source data.

The result has 31 rows. Jan 1–6 build up because the data starts on Jan 1. From Jan 7 the total stays between about 302k and 332k trips. Sundays are the quietest days (~30k trips).

| trip_date | trips | rolling_7day_trips |
|---|---|---|
| 2021-01-01 | 24,827 | 24,827 |
| 2021-01-07 | 50,290 | 276,739 |
| 2021-01-08 | 50,477 | 302,389 |
| … | … | … |
| 2021-01-31 | 31,183 | 329,358 |

### 4. `EXPLAIN ANALYZE` before and after an index: `sql/explain_analyze_index.sql` (ny_taxi)

**Task:** run `EXPLAIN ANALYZE` on a filter by `PULocationID` before and after adding an index, and name the node that changed.

```sql
CREATE INDEX idx_trips_pulocationid ON yellow_taxi_trips ("PULocationID");
```

The **Parallel Seq Scan** (with its **Gather** node) became a **Bitmap Index Scan on `idx_trips_pulocationid`** feeding a **Bitmap Heap Scan**.

| | Zone 50 (9,434 rows) | Zone 7 (1,777 rows) |
|---|---|---|
| Pages read: before → after | 28,748 → 7,893 | 28,748 → 1,635 |
| Execution time: before → after | 36.98 → 26.62 ms (~1.4×) | 60.22 → 4.39 ms (~14×) |

The fewer rows a filter matches, the more the index helps. Full plans and the explanation of why the planner switched are in [`explain_analyze.md`](explain_analyze.md).

## Stopping and cleaning up

```bash
docker compose down        # stop containers, keep data
docker compose down -v     # stop containers AND delete the instacart and pgAdmin data
```

`docker compose down -v` does **not** delete the taxi data. Its volume is declared `external`, so it belongs to week_01.

## Troubleshooting

| Problem | Fix |
|---|---|
| `external volume "pipeline_ny_taxi_postgres_data" not found` | Run week_01 first to create and load the taxi data. |
| Port 5433 or 8085 already in use | Stop week_01's containers (step 2). |
| `orders` or `raw_orders` missing | The `.sql` files only run when the volume is first created. Run them by hand: `docker compose exec -T pgdatabase psql -U root -d instacart < orders.sql`. Both files are safe to re-run. |
| `column "pulocationid" does not exist` | The column was created as `"PULocationID"` (mixed case), so it must be in double quotes. |
| The index is not used in `EXPLAIN ANALYZE` | The zone matches too many rows (e.g. 236 or 237, about 74k each), so a full scan is cheaper. Pick a less common zone, and run `ANALYZE yellow_taxi_trips;` after creating the index. |
