# EXPLAIN ANALYZE: Filtering by `PULocationID` Before and After an Index

**Task:** Run `EXPLAIN ANALYZE` on a filter by `pulocationid` before and after adding an index. Paste both plans and name the node that changed.

`EXPLAIN ANALYZE` runs the query and shows the plan Postgres used, with actual row counts and timings for each step (node).

**Setup:** Postgres 18, table `yellow_taxi_trips` (1,369,765 rows, 225 MB). SQL: [`sql/explain_analyze_index.sql`](sql/explain_analyze_index.sql)

```sql
EXPLAIN ANALYZE SELECT * FROM yellow_taxi_trips WHERE "PULocationID" = <zone>;

CREATE INDEX idx_trips_pulocationid ON yellow_taxi_trips ("PULocationID");
ANALYZE yellow_taxi_trips;   -- refresh planner statistics

EXPLAIN ANALYZE SELECT * FROM yellow_taxi_trips WHERE "PULocationID" = <zone>;
```

## Zone 50 (9,434 rows)

**Before (no index)**

```
 Gather  (cost=1000.00..37877.59 rows=9954 width=138) (actual time=0.323..36.503 rows=9434.00 loops=1)
   Workers Planned: 2
   Workers Launched: 2
   Buffers: shared hit=1128 read=27620
   ->  Parallel Seq Scan on yellow_taxi_trips  (cost=0.00..35882.19 rows=4148 width=138) (actual time=0.168..32.132 rows=3144.67 loops=3)
         Filter: ("PULocationID" = 50)
         Rows Removed by Filter: 453444
         Buffers: shared hit=1128 read=27620
 Planning:
   Buffers: shared hit=53 read=3 dirtied=3
 Planning Time: 1.046 ms
 Execution Time: 36.982 ms
```

**After (`idx_trips_pulocationid`)**

```
 Bitmap Heap Scan on yellow_taxi_trips  (cost=110.03..19812.06 rows=9497 width=138) (actual time=2.244..26.178 rows=9434.00 loops=1)
   Recheck Cond: ("PULocationID" = 50)
   Heap Blocks: exact=7879
   Buffers: shared hit=462 read=7431
   ->  Bitmap Index Scan on idx_trips_pulocationid  (cost=0.00..107.65 rows=9497 width=0) (actual time=1.215..1.217 rows=9434.00 loops=1)
         Index Cond: ("PULocationID" = 50)
         Index Searches: 1
         Buffers: shared hit=3 read=11
 Planning:
   Buffers: shared hit=74 read=1
 Planning Time: 0.214 ms
 Execution Time: 26.622 ms
```

## Zone 7 (1,777 rows)

**Before (no index)**

```
 Gather  (cost=1000.00..37078.49 rows=1963 width=138) (actual time=0.813..60.073 rows=1777.00 loops=1)
   Workers Planned: 2
   Workers Launched: 2
   Buffers: shared hit=9274 read=19474
   ->  Parallel Seq Scan on yellow_taxi_trips  (cost=0.00..35882.19 rows=818 width=138) (actual time=0.382..53.511 rows=592.33 loops=3)
         Filter: ("PULocationID" = 7)
         Rows Removed by Filter: 455996
         Buffers: shared hit=9274 read=19474
 Planning:
   Buffers: shared hit=56
 Planning Time: 0.219 ms
 Execution Time: 60.221 ms
```

**After (`idx_trips_pulocationid`)**

```
 Bitmap Heap Scan on yellow_taxi_trips  (cost=22.58..5807.82 rows=1826 width=138) (actual time=0.672..4.269 rows=1777.00 loops=1)
   Recheck Cond: ("PULocationID" = 7)
   Heap Blocks: exact=1631
   Buffers: shared hit=752 read=883
   ->  Bitmap Index Scan on idx_trips_pulocationid  (cost=0.00..22.12 rows=1826 width=0) (actual time=0.213..0.214 rows=1777.00 loops=1)
         Index Cond: ("PULocationID" = 7)
         Index Searches: 1
         Buffers: shared read=4
 Planning:
   Buffers: shared hit=72 read=1
 Planning Time: 0.365 ms
 Execution Time: 4.387 ms
```

## Which node changed?

For both zones, the **Parallel Seq Scan** (with its **Gather** node) was replaced by a **Bitmap Index Scan on `idx_trips_pulocationid`** feeding a **Bitmap Heap Scan**.

- **Before:** Postgres reads the whole table and discards rows that don't match (`Filter`, `Rows Removed by Filter`).
- **After:** Postgres finds the matching rows in the index (`Index Cond`) and reads only the table pages that contain them.

### Why it changed

The Postgres planner estimates a cost for each way it could run the query and picks the cheapest one.

- **Without an index**, a full table scan is the only option. Postgres splits it across worker processes to make it faster.
- **After `CREATE INDEX` and `ANALYZE`**, the planner has a second option. The refreshed statistics tell it the filter matches less than 1% of the rows. Looking those rows up in the index is estimated to cost far less than scanning all 1.37 million rows (zone 50: 19,812 vs 37,878; zone 7: 5,808 vs 37,078), so it switches plans.
- It uses a **bitmap** scan rather than a plain Index Scan because thousands of rows match. The bitmap lets Postgres read each table page once, in order, instead of jumping back and forth for each row.

| | Zone 50 | Zone 7 |
|---|---|---|
| Matching rows | 9,434 (0.7%) | 1,777 (0.13%) |
| Pages read: before → after | 28,748 → 7,893 | 28,748 → 1,635 |
| Execution time: before → after | 36.98 → 26.62 ms (~1.4×) | 60.22 → 4.39 ms (~14×) |

The fewer rows a filter matches, the more the index helps. Without the index, Postgres reads the whole table whatever the value. With it, Postgres reads only the pages that hold matching rows.
