import os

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

try:
    connection = psycopg2.connect(
        dbname = DATABASE,
        user = USER,
        password = PASSWORD,
        host = HOST,
        port = PORT
    )
    print("Database connection Successful!")

    cursor = connection.cursor()
    sql_file_createtables = "sql/create_tables.sql"
    with open(sql_file_createtables, "r") as file:
        sql_script = file.read()

    cursor.execute(sql_script)

    connection.commit()
    print("SQL Script executed and committed successfully!")

    list_of_mappings = [
        ("data/users.csv", "users"),
        ("data/accounts.csv", "accounts"),
        ("data/transactions.csv", "transactions"),
        ("data/events.csv", "events"),
        ("data/sessions.csv", "sessions")
    ]

    for csv_path, table_name in list_of_mappings:
        with open(csv_path, "r") as file:
            copy_query = f"COPY {table_name} FROM STDIN WITH CSV HEADER"
            cursor.copy_expert(copy_query, file)
            print(f"Data successfully loaded into {table_name}!")
    connection.commit()
    


    cursor.close()
    connection.close()
    print("Connection closed cleanly")

except Exception as error:
    print(f"Error: Unable to connect to the database. Reason: {error}")