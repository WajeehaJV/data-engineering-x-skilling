# NYC Taxi Ingestion Pipeline

Loads the NYC Yellow Taxi trip data (January 2021) and the taxi zone lookup table into PostgreSQL, with pgAdmin for querying. Everything runs in Docker.

| Component | What it does | Access |
|---|---|---|
| `pgdatabase` | PostgreSQL 18 | `localhost:5433` from your machine, `pgdatabase:5432` from other containers |
| `pgadmin` | Web UI for Postgres | http://localhost:8085 |
| `taxi_ingest` | Python script (`ingest_data.py`) that downloads the data and loads it | Run once with `docker run` |

Tables created:

| Table | Rows | Source |
|---|---|---|
| `yellow_taxi_trips` | 1,369,765 | `yellow_tripdata_2021-01.csv.gz` |
| `zones` | 265 | `taxi_zone_lookup.csv` |

## Prerequisites

- [Docker Desktop](https://www.docker.com/products/docker-desktop/) (includes Docker Compose), running
- Internet access (the script downloads about 20 MB of data from GitHub)
- Free ports **5433** and **8085**

Python and uv are **not** required. The ingest script runs inside its own container.

## Quick start

Run every command from this folder (`week_01/pipeline`). Each command is a single line, so it works in PowerShell, Git Bash, macOS and Linux.

### 1. Create your `.env` file

```bash
cp .env.example .env
```

The defaults (`root` / `root`) work as-is for local development. `.env` is git-ignored, so your values stay local.

### 2. Start Postgres and pgAdmin

```bash
docker compose up -d
```

Wait a few seconds for Postgres to start. To check that it's ready:

```bash
docker compose exec pgdatabase pg_isready
```

It should print `accepting connections`.

### 3. Build the ingest image

```bash
docker build -t taxi_ingest:v001 .
```

### 4. Run the ingestion

```bash
docker run -it --rm --network=pipeline_default taxi_ingest:v001 --pg-user=root --pg-pass=root --pg-host=pgdatabase --pg-port=5432 --pg-db=ny_taxi --target-table=yellow_taxi_trips
```

This takes about a minute. The output should end with:

```
Loaded 265 rows into 'zones'
Ingestion complete!
```

If you changed the user, password or database in `.env`, use the same values here.

### 5. Verify

```bash
docker compose exec pgdatabase psql -U root -d ny_taxi -c "SELECT COUNT(*) FROM yellow_taxi_trips;"
docker compose exec pgdatabase psql -U root -d ny_taxi -c "SELECT COUNT(*) FROM zones;"
```

Expected counts: `1369765` and `265`.

## Using pgAdmin

1. Open http://localhost:8085 and log in with `PGADMIN_DEFAULT_EMAIL` / `PGADMIN_DEFAULT_PASSWORD` from `.env`.
2. Right-click **Servers** → **Register** → **Server**.
3. **General** tab: Name = `ny_taxi` (any name works).
4. **Connection** tab:
   - Host: `pgdatabase` (not `localhost`, because pgAdmin runs in a container)
   - Port: `5432`
   - Maintenance database: `ny_taxi`
   - Username / Password: values from `.env`
5. Save, then open **ny_taxi → Databases → ny_taxi**, right-click it and choose **Query Tool**.

Example query (trips with pickup and drop-off zones):

```sql
SELECT
    t.tpep_pickup_datetime,
    t.total_amount,
    CONCAT(zpu."Borough", ' | ', zpu."Zone") AS pickup_loc,
    CONCAT(zdo."Borough", ' | ', zdo."Zone") AS dropoff_loc
FROM yellow_taxi_trips t
JOIN zones zpu ON t."PULocationID" = zpu."LocationID"
JOIN zones zdo ON t."DOLocationID" = zdo."LocationID"
LIMIT 100;
```

### Saved queries

Files you save in pgAdmin's home folder are written to `./sql/` in this repo, so you can commit them. `sql/sql_refresher.sql` contains practice queries.

## Configuration

### Ingest script options

| Option | Default | Notes |
|---|---|---|
| `--pg-user` | `root` | |
| `--pg-pass` | `root` | |
| `--pg-host` | `localhost` | Use `pgdatabase` when running in Docker |
| `--pg-port` | `5433` | Use `5432` when running in Docker |
| `--pg-db` | `ny_taxi` | |
| `--target-table` | `yellow_taxi_data` | The queries above expect `yellow_taxi_trips` |

### Ports: 5432 vs 5433

`docker-compose.yaml` maps host port **5433** to the container's port **5432**:

- From another container on the `pipeline_default` network: `pgdatabase:5432`
- From your machine (DBeaver, pgcli, Python): `localhost:5433`

## Running the script without Docker (optional)

Requires [uv](https://docs.astral.sh/uv/). Postgres must already be running (step 2).

```bash
uv sync
uv run python ingest_data.py --target-table=yellow_taxi_trips
```

The defaults (`localhost:5433`) point at the Docker Postgres.

## Stopping and cleaning up

```bash
docker compose down        # stop containers, keep data
docker compose down -v     # stop containers AND delete all database and pgAdmin data
```

## Troubleshooting

| Problem | Fix |
|---|---|
| `network pipeline_default not found` | Run `docker compose up -d` first. The network name comes from the folder name (`pipeline`). Check it with `docker network ls`. |
| `connection refused ... port 5433` | Inside Docker, use `--pg-port=5432`. |
| `relation "zones" does not exist` | Rebuild the image (step 3) after editing `ingest_data.py`, then run step 4 again. The image keeps a copy of the script from the last build. |
| `column "pulocationid" does not exist` when using `psql -c` in PowerShell | PowerShell strips the double quotes. Run the query in pgAdmin instead. |
| Changed `POSTGRES_PASSWORD` in `.env` but login fails | Postgres only reads it when the volume is first created. Run `docker compose down -v` to start fresh, or change it with `ALTER USER`. |
| Port 5433 or 8085 already in use | Change the left-hand port in `docker-compose.yaml`, for example `"5434:5432"`. |
