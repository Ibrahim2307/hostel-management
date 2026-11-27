import argparse
import getpass
import os
import sys
from pathlib import Path

import psycopg2

ROOT = Path(__file__).resolve().parent
DB_DIR = ROOT / "db"
MIGRATIONS_DIR = DB_DIR / "migrations"
TRACKING_TABLE = "public.hostel_schema_migrations"


def load_dotenv(path=ROOT / ".env"):
    if not path.exists():
        return
    for line in path.read_text(encoding="utf-8").splitlines():
        line = line.strip()
        if line and not line.startswith("#") and "=" in line:
            key, value = line.split("=", 1)
            os.environ.setdefault(key.strip(), value.strip().strip('"').strip("'"))


def database_url():
    load_dotenv()
    url = os.environ.get("DATABASE_URL")
    if not url:
        sys.exit("DATABASE_URL is not set. Copy .env.example to .env and edit it.")
    return url


def connect(url=None, autocommit=False):
    conn = psycopg2.connect(url or database_url())
    conn.autocommit = autocommit
    return conn


def run_sql_file(conn, path):
    shown = path.relative_to(ROOT) if path.is_relative_to(ROOT) else path
    print(f"  running {shown}")
    with conn.cursor() as cur:
        cur.execute(path.read_text(encoding="utf-8"))


def migrate(url=None):
    conn = connect(url)
    try:
        with conn:
            run_sql_file(conn, DB_DIR / "01_schema.sql")
            with conn.cursor() as cur:
                cur.execute(f"""CREATE TABLE IF NOT EXISTS {TRACKING_TABLE} (
                                    version    TEXT PRIMARY KEY,
                                    applied_at TIMESTAMPTZ NOT NULL DEFAULT now())""")
                cur.execute(f"SELECT version FROM {TRACKING_TABLE}")
                done = {r[0] for r in cur.fetchall()}
        pending = [p for p in sorted(MIGRATIONS_DIR.glob("*.sql")) if p.name not in done]
        for path in pending:
            with conn:
                run_sql_file(conn, path)
                with conn.cursor() as cur:
                    cur.execute(f"INSERT INTO {TRACKING_TABLE} (version) VALUES (%s)", (path.name,))
        with conn:
            run_sql_file(conn, DB_DIR / "02_functions_triggers.sql")
            run_sql_file(conn, DB_DIR / "03_views.sql")
        print(f"Schema up to date ({len(pending)} new migration(s) applied).")
    finally:
        conn.close()


def is_empty(conn):
    with conn.cursor() as cur:
        cur.execute("SELECT count(*) FROM hostel.students")
        return cur.fetchone()[0] == 0


def seed(url=None):
    conn = connect(url, autocommit=True)
    try:
        if not is_empty(conn):
            sys.exit("Refusing to seed: the database already contains students.")
        run_sql_file(conn, DB_DIR / "04_sample_data.sql")
        print("Sample data loaded. Demo logins: ST006/ST001/ST008/ST011, password demo1234.")
    finally:
        conn.close()


def init(url=None):
    migrate(url)
    if os.environ.get("LOAD_SAMPLE_DATA", "false").lower() in ("1", "true", "yes"):
        conn = connect(url)
        try:
            empty = is_empty(conn)
        finally:
            conn.close()
        if empty:
            seed(url)
        else:
            print("Database already has data; sample data not loaded.")


def set_password(staff_number, password=None, url=None):
    from werkzeug.security import generate_password_hash
    if password is None:
        password = getpass.getpass(f"New password for {staff_number}: ")
        if password != getpass.getpass("Repeat: "):
            sys.exit("Passwords do not match.")
    if len(password) < 8:
        sys.exit("Use at least 8 characters.")
    conn = connect(url)
    try:
        with conn, conn.cursor() as cur:
            cur.execute("UPDATE hostel.staff SET password_hash = %s WHERE staff_number = %s AND is_active",
                        (generate_password_hash(password), staff_number))
            if cur.rowcount == 0:
                sys.exit(f"No active staff member {staff_number}.")
        print(f"Password set for {staff_number}.")
    finally:
        conn.close()


def reset_dev(url=None):
    if os.environ.get("APP_ENV", "development") == "production":
        sys.exit("reset-dev is disabled when APP_ENV=production.")
    conn = connect(url, autocommit=True)
    try:
        run_sql_file(conn, DB_DIR / "00_reset_dev.sql")
        print("Development database wiped.")
    finally:
        conn.close()


def main(argv=None):
    parser = argparse.ArgumentParser(description="Hostel Management System admin commands")
    sub = parser.add_subparsers(dest="command", required=True)
    sub.add_parser("migrate", help="create or upgrade the schema (never deletes data)")
    sub.add_parser("seed", help="load demo data into an empty database")
    sub.add_parser("init", help="migrate, then seed if LOAD_SAMPLE_DATA=true")
    sp = sub.add_parser("set-password", help="set a staff member's login password")
    sp.add_argument("staff_number")
    rd = sub.add_parser("reset-dev", help="delete everything (development only)")
    rd.add_argument("--yes", action="store_true", help="confirm you really want to wipe the database")
    sub.add_parser("run", help="start the development web server")
    args = parser.parse_args(argv)

    if args.command == "migrate":
        migrate()
    elif args.command == "seed":
        seed()
    elif args.command == "init":
        init()
    elif args.command == "set-password":
        set_password(args.staff_number)
    elif args.command == "reset-dev":
        if not args.yes:
            sys.exit("This deletes ALL hostel data. Re-run with --yes to confirm.")
        reset_dev()
    elif args.command == "run":
        database_url()
        from app import create_app
        create_app().run(host="127.0.0.1", port=int(os.environ.get("PORT", 5000)), debug=True)


if __name__ == "__main__":
    main()
