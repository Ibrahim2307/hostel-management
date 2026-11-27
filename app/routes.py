import secrets
from datetime import date, timedelta

from flask import Blueprint, flash, g, redirect, render_template, request, url_for

from .auth import login_required, roles_required
from .db import query, run_write

bp = Blueprint("main", __name__)

ALLOCATORS = ("ADMIN", "WARDEN")
CASHIERS = ("ADMIN", "ACCOUNTANT")
TICKET_EDITORS = ("ADMIN", "WARDEN", "TECHNICIAN")


def blank_to_none(value):
    value = (value or "").strip()
    return value or None


def report(err, ok_message, fail_prefix):
    if err:
        flash(f"{fail_prefix}: {err}", "err")
    else:
        flash(ok_message, "ok")


# ------------------------------------------------------------------ occupancy
@bp.route("/")
@login_required
def dashboard():
    hostels = query("SELECT * FROM v_hostel_occupancy ORDER BY hostel_name")
    totals = query("""SELECT COALESCE(sum(design_capacity), 0) AS capacity,
                             COALESCE(sum(occupied_beds), 0)   AS occupied,
                             COALESCE(sum(free_beds), 0)       AS free,
                             COALESCE(round(100.0 * sum(occupied_beds) / NULLIF(sum(design_capacity), 0), 1), 0) AS pct
                      FROM v_hostel_occupancy""")[0]
    selected = request.args.get("hostel")
    rooms = []
    if selected:
        rooms = query("SELECT * FROM v_room_occupancy WHERE hostel_code = %s ORDER BY room_number",
                      (selected,))
    return render_template("dashboard.html", hostels=hostels, totals=totals, rooms=rooms, selected=selected)
