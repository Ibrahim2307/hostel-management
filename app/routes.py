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


# ------------------------------------------------------------------ allocation
@bp.route("/assign", methods=["GET", "POST"])
@roles_required(*ALLOCATORS)
def assign():
    if request.method == "POST":
        f = request.form
        rows, err = run_write(
            "SELECT * FROM fn_assign_bed(%s, %s, %s, %s, %s, %s)",
            (f["student"], blank_to_none(f.get("hostel")), f["start"], f["end"],
             g.user["staff_number"], blank_to_none(f.get("room_type"))))
        if not err:
            r = rows[0]
            flash(f"Assigned {f['student']} to {r['hostel']}-{r['room']}-{r['bed']} at "
                  f"{r['monthly_rate']} per month.", "ok")
        else:
            flash(f"Not assigned: {err}", "err")
        return redirect(url_for("main.assign"))

    today = date.today()
    return render_template(
        "assign.html",
        waiting=query("""SELECT s.student_number, s.first_name, s.last_name, s.gender FROM students s
                         WHERE s.status = 'ACTIVE' AND NOT EXISTS (
                               SELECT 1 FROM allocations a
                               WHERE a.student_id = s.student_id AND a.status = 'ACTIVE')
                         ORDER BY s.student_number"""),
        hostels=query("SELECT hostel_code, hostel_name, gender_policy FROM hostels ORDER BY hostel_name"),
        room_types=query("SELECT type_name FROM room_types ORDER BY capacity"),
        beds=query("SELECT * FROM v_available_beds ORDER BY hostel_code, room_number, bed_label"),
        start=today.isoformat(), end=(today + timedelta(days=120)).isoformat())


@bp.route("/residents")
@roles_required(*ALLOCATORS)
def residents():
    rows = query("""SELECT a.allocation_id, s.student_number, s.first_name || ' ' || s.last_name AS student_name,
                           h.hostel_code || '-' || r.room_number || '-' || b.bed_label AS bed,
                           a.start_date, a.end_date, a.monthly_rate
                    FROM allocations a
                    JOIN students s ON s.student_id = a.student_id
                    JOIN beds b     ON b.bed_id     = a.bed_id
                    JOIN rooms r    ON r.room_id    = b.room_id
                    JOIN hostels h  ON h.hostel_id  = r.hostel_id
                    WHERE a.status = 'ACTIVE' ORDER BY bed""")
    beds = query("""SELECT bed_id, hostel_code, room_number, bed_label, room_type, room_current_gender
                    FROM v_available_beds ORDER BY hostel_code, room_number, bed_label""")
    return render_template("residents.html", rows=rows, beds=beds,
                           effective=(date.today().replace(day=1) + timedelta(days=32)).replace(day=1))


@bp.route("/checkout/<int:allocation_id>", methods=["POST"])
@roles_required(*ALLOCATORS)
def checkout(allocation_id):
    _, err = run_write("""UPDATE allocations SET status = 'COMPLETED', actual_checkout_date = %s
                          WHERE allocation_id = %s AND status = 'ACTIVE' RETURNING allocation_id""",
                       (request.form["checkout"], allocation_id))
    report(err, "Student checked out.", "Check-out failed")
    return redirect(url_for("main.residents"))


@bp.route("/transfer", methods=["POST"])
@roles_required(*ALLOCATORS)
def transfer():
    f = request.form
    target = query("""SELECT h.hostel_code, r.room_number, b.bed_label FROM beds b
                      JOIN rooms r ON r.room_id = b.room_id JOIN hostels h ON h.hostel_id = r.hostel_id
                      WHERE b.bed_id = %s""", (f["bed_id"],))
    if not target:
        flash("Transfer failed: unknown bed.", "err")
        return redirect(url_for("main.residents"))
    t = target[0]
    _, err = run_write("CALL sp_transfer_student(%s, %s, %s, %s, %s)",
                       (f["student"], t["hostel_code"], t["room_number"], t["bed_label"], f["effective"]))
    report(err, f"{f['student']} moves to {t['hostel_code']}-{t['room_number']}-{t['bed_label']} "
                f"from {f['effective']}.", "Transfer failed (nothing was changed)")
    return redirect(url_for("main.residents"))
