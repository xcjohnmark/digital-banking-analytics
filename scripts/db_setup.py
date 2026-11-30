import os
from pathlib import Path

import psycopg2
from dotenv import load_dotenv

load_dotenv()

DATABASE = os.getenv("DB_NAME")
USER = os.getenv("DB_USER")
PASSWORD = os.getenv("DB_PASSWORD")
HOST = os.getenv("DB_HOST")
PORT = os.getenv("DB_PORT")

missing = [name for name in ("DB_NAME", "DB_USER", "DB_PASSWORD", "DB_HOST", "DB_PORT") if not os.getenv(name)]
if missing:
    raise SystemExit(f"Missing in .env: {', '.join(missing)}. Copy .env.example to .env and fill it in.")

# Paths are relative to the project folder, so the script works from any directory
PROJECT_DIR = Path(__file__).resolve().parent.parent
SCHEMA_FILE = PROJECT_DIR / "sql" / "create_tables.sql"
DATA_DIR = PROJECT_DIR / "data"

# Parent tables first, so the foreign keys resolve while loading
TABLES = ["users", "accounts", "transactions", "events", "sessions"]

missing_csvs = [f"data/{table}.csv" for table in TABLES if not (DATA_DIR / f"{table}.csv").exists()]
if missing_csvs:
    raise SystemExit(f"Missing {', '.join(missing_csvs)}. Run scripts/generate_data.py first.")

try:
    connection = psycopg2.connect(dbname=DATABASE, user=USER, password=PASSWORD, host=HOST, port=PORT)
except psycopg2.OperationalError as error:
    raise SystemExit(f"Could not connect to the database: {error}")

try:
    # Everything runs in one transaction: if any step fails, the database is left as it was
    with connection, connection.cursor() as cursor:
        cursor.execute(SCHEMA_FILE.read_text(encoding="utf-8"))
        print("Recreated tables")

        for table in TABLES:
            with open(DATA_DIR / f"{table}.csv", encoding="utf-8") as file:
                cursor.copy_expert(f"COPY {table} FROM STDIN WITH CSV HEADER", file)
            print(f"Loaded {cursor.rowcount:,} rows into {table}")
finally:
    connection.close()
