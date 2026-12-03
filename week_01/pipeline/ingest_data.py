import click
import pandas as pd
from sqlalchemy import create_engine
from tqdm.auto import tqdm


URL = "https://github.com/DataTalksClub/nyc-tlc-data/releases/download/yellow/yellow_tripdata_2021-01.csv.gz"
ZONES_URL = "https://github.com/DataTalksClub/nyc-tlc-data/releases/download/misc/taxi_zone_lookup.csv"
CHUNK_SIZE = 100_000

dtype = {
    "VendorID": "Int64",
    "passenger_count": "Int64",
    "trip_distance": "float64",
    "RatecodeID": "Int64",
    "store_and_fwd_flag": "string",
    "PULocationID": "Int64",
    "DOLocationID": "Int64",
    "payment_type": "Int64",
    "fare_amount": "float64",
    "extra": "float64",
    "mta_tax": "float64",
    "tip_amount": "float64",
    "tolls_amount": "float64",
    "improvement_surcharge": "float64",
    "total_amount": "float64",
    "congestion_surcharge": "float64",
}

parse_dates = [
    "tpep_pickup_datetime",
    "tpep_dropoff_datetime",
]


@click.command()
@click.option('--pg-user', default='root', help='PostgreSQL user')
@click.option('--pg-pass', default='root', help='PostgreSQL password')
@click.option('--pg-host', default='localhost', help='PostgreSQL host')
@click.option('--pg-port', default=5433, type=int, help='PostgreSQL port')
@click.option('--pg-db', default='ny_taxi', help='PostgreSQL database name')
@click.option('--target-table', default='yellow_taxi_data', help='Target table name')
def run(pg_user, pg_pass, pg_host, pg_port, pg_db, target_table):
    engine = create_engine(
        f"postgresql+psycopg://{pg_user}:{pg_pass}@{pg_host}:{pg_port}/{pg_db}"
    )

    df_iter = pd.read_csv(
        URL,
        dtype=dtype,
        parse_dates=parse_dates,
        iterator=True,
        chunksize=CHUNK_SIZE,
    )

    # January 2021 has 1,369,765 rows -> 14 total chunks of 100,000
    pbar = tqdm(df_iter, total=14, desc="Ingesting NYC Taxi data", unit="chunk")

    for idx, df_chunk in enumerate(pbar):
        if idx == 0:
            # Create table schema on the first chunk
            df_chunk.head(0).to_sql(
                name=target_table,
                con=engine,
                if_exists="replace",
                index=False,
            )

        df_chunk.to_sql(
            name=target_table,
            con=engine,
            if_exists="append",
            index=False,
        )

        # Dynamically show current chunk size in the progress bar
        pbar.set_postfix(rows_in_chunk=len(df_chunk))

    # Load the taxi zone lookup table (small, so no chunking needed)
    df_zones = pd.read_csv(ZONES_URL)
    df_zones.to_sql(name="zones", con=engine, if_exists="replace", index=False)
    print(f"Loaded {len(df_zones)} rows into 'zones'")

    print("Ingestion complete!")


if __name__ == "__main__":
    run()
