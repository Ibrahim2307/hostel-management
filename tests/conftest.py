import os
import sys
from pathlib import Path

import psycopg2
import pytest

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT))

import manage
from app import create_app

TEST_DB = os.environ.get("TEST_DATABASE_URL", "dbname=hostel_test")
DEMO_PASSWORD = "demo1234"


def sql(statement, params=None):
    conn = psycopg2.connect(TEST_DB)
    try:
        with conn, conn.cursor() as cur:
            cur.execute(statement, params)
            return cur.fetchall() if cur.description else None
    finally:
        conn.close()


@pytest.fixture
def db():
    conn = psycopg2.connect(TEST_DB)
    conn.autocommit = True
    with conn.cursor() as cur:
        cur.execute((ROOT / "db" / "00_reset_dev.sql").read_text(encoding="utf-8"))
    conn.close()
    manage.migrate(TEST_DB)
    manage.seed(TEST_DB)
    return TEST_DB


@pytest.fixture
def app(db):
    app = create_app({"DATABASE_URL": db, "SECRET_KEY": "test-secret", "TESTING": True})
    yield app
    pool = app.extensions.get("hostel_pool")
    if pool:
        pool.closeall()


@pytest.fixture
def client(app):
    return app.test_client()


def csrf(client):
    client.get("/login")
    with client.session_transaction() as s:
        return s["_csrf"]


def post(client, url, data, **kw):
    return client.post(url, data={**data, "_csrf": csrf(client)}, **kw)


def login(client, staff_number, password=DEMO_PASSWORD):
    return post(client, "/login", {"staff_number": staff_number, "password": password})


def flashes(response):
    import html
    import re
    return [html.unescape(m) for m in
            re.findall(r'<div class="flash (?:ok|err)">(.*?)</div>', response.get_data(as_text=True))]
