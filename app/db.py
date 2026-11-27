import os
import threading

import psycopg2
import psycopg2.extras
from flask import current_app
from psycopg2.pool import ThreadedConnectionPool

_lock = threading.Lock()

CONSTRAINT_MESSAGES = {
    "uq_alloc_active_bed": "That bed already has an active resident.",
    "uq_alloc_active_student": "This student already holds a bed.",
    "uq_payment_reference": "That receipt number has already been used.",
    "ck_payment_amount": "The amount must be greater than 0 and at most 10,000.",
    "ck_alloc_dates": "The end date must be after the start date.",
    "ck_alloc_checkout": "The checkout date must fall inside the stay (start to end date).",
    "ck_maint_assigned": "Assign a technician before moving a ticket out of OPEN.",
    "ck_maint_cost": "Repair cost cannot be negative.",
}
NOTHING_CHANGED = "Nothing was changed (the record may no longer be in the expected state)."


def _pool():
    ext = current_app.extensions
    pool, pid = ext.get("hostel_pool"), ext.get("hostel_pool_pid")
    if pool is None or pid != os.getpid():
        with _lock:
            if ext.get("hostel_pool") is None or ext.get("hostel_pool_pid") != os.getpid():
                ext["hostel_pool"] = ThreadedConnectionPool(
                    1, current_app.config["DB_POOL_MAX"], current_app.config["DATABASE_URL"],
                    options="-c search_path=hostel,public")
                ext["hostel_pool_pid"] = os.getpid()
    return ext["hostel_pool"]


def _release(conn, broken=False):
    if not broken:
        try:
            conn.rollback()
        except psycopg2.Error:
            broken = True
    del conn.notices[:]
    _pool().putconn(conn, close=broken)


def query(sql, params=None):
    conn, broken = _pool().getconn(), False
    try:
        with conn.cursor(cursor_factory=psycopg2.extras.RealDictCursor) as cur:
            cur.execute(sql, params)
            return cur.fetchall()
    except psycopg2.Error:
        broken = bool(conn.closed)
        raise
    finally:
        _release(conn, broken)


def run_write(sql, params=None):
    conn, broken = _pool().getconn(), False
    try:
        with conn:
            with conn.cursor(cursor_factory=psycopg2.extras.RealDictCursor) as cur:
                cur.execute(sql, params)
                rows = cur.fetchall() if cur.description else []
                if cur.rowcount == 0 and not rows:
                    return None, NOTHING_CHANGED
                return rows, None
    except psycopg2.Error as e:
        if conn.closed or not e.pgcode:
            broken = True
            raise
        return None, describe_error(e)
    finally:
        _release(conn, broken)


def describe_error(e):
    diag = e.diag
    if diag.constraint_name in CONSTRAINT_MESSAGES:
        text = CONSTRAINT_MESSAGES[diag.constraint_name]
    else:
        text = diag.message_primary or str(e).strip()
    if diag.message_hint:
        text = text.rstrip(".") + f". Hint: {diag.message_hint}"
    return f"{text} [SQLSTATE {e.pgcode or '?'}]"
