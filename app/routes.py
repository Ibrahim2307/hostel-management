import secrets
from datetime import date, timedelta

import psycopg2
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
    try:
        target = query("""SELECT h.hostel_code, r.room_number, b.bed_label FROM beds b
                          JOIN rooms r ON r.room_id = b.room_id JOIN hostels h ON h.hostel_id = r.hostel_id
                          WHERE b.bed_id = %s""", (f["bed_id"],))
    except psycopg2.DataError:
        target = []
    if not target:
        flash("Transfer failed: unknown bed.", "err")
        return redirect(url_for("main.residents"))
    t = target[0]
    _, err = run_write("CALL sp_transfer_student(%s, %s, %s, %s, %s)",
                       (f["student"], t["hostel_code"], t["room_number"], t["bed_label"], f["effective"]))
    report(err, f"{f['student']} moves to {t['hostel_code']}-{t['room_number']}-{t['bed_label']} "
                f"from {f['effective']}.", "Transfer failed (nothing was changed)")
    return redirect(url_for("main.residents"))


# ------------------------------------------------------------------ payments
@bp.route("/payments", methods=["GET", "POST"])
@roles_required(*CASHIERS)
def payments():
    if request.method == "POST":
        f = request.form
        reference = f"WEB-{date.today():%Y%m%d}-{f['allocation_id']}-{secrets.token_hex(3)}"
        rows, err = run_write(
            """INSERT INTO payments (allocation_id, amount, method, reference_no, received_by)
               VALUES (%s, %s, %s, %s, %s) RETURNING reference_no""",
            (f["allocation_id"], f["amount"], f["method"], reference, g.user["staff_id"]))
        report(err, f"Payment recorded, receipt {rows[0]['reference_no']}." if rows else "",
               "Payment refused")
        return redirect(url_for("main.payments"))

    balances = query("SELECT * FROM v_student_balances WHERE balance > 0 ORDER BY balance DESC, student_number")
    return render_template("payments.html", balances=balances,
                           outstanding=sum(b["balance"] for b in balances))


# ------------------------------------------------------------------ maintenance
@bp.route("/maintenance")
@login_required
def maintenance():
    return render_template(
        "maintenance.html",
        tickets=query("SELECT * FROM v_open_maintenance ORDER BY priority_rank, reported_at"),
        rooms=query("""SELECT r.room_id, h.hostel_code || '-' || r.room_number AS label FROM rooms r
                       JOIN hostels h ON h.hostel_id = r.hostel_id ORDER BY label"""),
        technicians=query("""SELECT staff_id, first_name || ' ' || last_name AS name FROM staff
                             WHERE role = 'TECHNICIAN' AND is_active ORDER BY staff_number"""),
        can_edit=g.user["role"] in TICKET_EDITORS)


@bp.route("/maintenance/new", methods=["POST"])
@login_required
def new_ticket():
    f = request.form
    _, err = run_write("""INSERT INTO maintenance_requests (room_id, category, priority, title, description)
                          VALUES (%s, %s, %s, %s, %s) RETURNING request_id""",
                       (f["room_id"], f["category"], f["priority"], f["title"],
                        f"Raised in web app by {g.user['staff_number']}"))
    report(err, "Ticket raised.", "Ticket not saved")
    return redirect(url_for("main.maintenance"))


@bp.route("/maintenance/<int:request_id>/update", methods=["POST"])
@roles_required(*TICKET_EDITORS)
def update_ticket(request_id):
    f = request.form
    _, err = run_write("""UPDATE maintenance_requests
                          SET assigned_to = COALESCE(%s, assigned_to),
                              status      = %s,
                              repair_cost = COALESCE(%s, repair_cost)
                          WHERE request_id = %s RETURNING request_id""",
                       (blank_to_none(f.get("assigned_to")), f["status"],
                        blank_to_none(f.get("repair_cost")), request_id))
    report(err, f"Ticket {request_id} updated.", f"Ticket {request_id} not updated")
    return redirect(url_for("main.maintenance"))