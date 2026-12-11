-- EXPLAIN ANALYZE: filter by pickup location, before and after adding an index
-- Runs against the NY taxi data loaded in week_01.
-- Note: pandas created the column as "PULocationID" (mixed case), so it must be double-quoted.
-- If your table is named yellow_taxi_data (ingest_data.py default), change the table name below.

-- 0. (Optional) Pick a zone that is not too common, so the planner will use the index
SELECT "PULocationID", COUNT(*) AS trips
FROM yellow_taxi_trips
GROUP BY 1
ORDER BY 2 DESC;

-- 1. Start clean: make sure the index does not exist yet
DROP INDEX IF EXISTS idx_trips_pulocationid;

-- 2. BEFORE: no index -> expect a (Parallel) Seq Scan
EXPLAIN ANALYZE
SELECT *
FROM yellow_taxi_trips
WHERE "PULocationID" = 50;

-- 3. Add the index and refresh table statistics
CREATE INDEX idx_trips_pulocationid ON yellow_taxi_trips ("PULocationID");
ANALYZE yellow_taxi_trips;

-- 4. AFTER: same query -> expect a Bitmap Index Scan + Bitmap Heap Scan (or an Index Scan)
EXPLAIN ANALYZE
SELECT *
FROM yellow_taxi_trips
WHERE "PULocationID" = 50;
