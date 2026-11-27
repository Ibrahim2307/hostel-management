from functools import wraps
from urllib.parse import urlparse

from flask import Blueprint, abort, flash, g, redirect, render_template, request, session, url_for
from werkzeug.security import check_password_hash, generate_password_hash

from .db import query

bp = Blueprint("auth", __name__)

_DUMMY_HASH = generate_password_hash("not-a-real-password")

ROLES = ("ADMIN", "WARDEN", "ACCOUNTANT", "TECHNICIAN")


@bp.before_app_request
def load_current_user():
    g.user = None
    staff_id = session.get("staff_id")
    if staff_id:
        rows = query("""SELECT staff_id, staff_number, first_name || ' ' || last_name AS name, role
                        FROM staff WHERE staff_id = %s AND is_active AND password_hash IS NOT NULL""",
                     (staff_id,))
        if rows:
            g.user = rows[0]
        else:
            session.clear()


def login_required(view):
    @wraps(view)
    def wrapped(*args, **kwargs):
        if g.user is None:
            return redirect(url_for("auth.login", next=request.path))
        return view(*args, **kwargs)
    return wrapped


def roles_required(*roles):
    def decorator(view):
        @wraps(view)
        @login_required
        def wrapped(*args, **kwargs):
            if g.user["role"] not in roles:
                abort(403)
            return view(*args, **kwargs)
        return wrapped
    return decorator


def _safe_next(target):
    if target and target.startswith("/") and not target.startswith("//") and not urlparse(target).netloc:
        return target
    return url_for("main.dashboard")


@bp.route("/login", methods=["GET", "POST"])
def login():
    if request.method == "POST":
        staff_number = request.form.get("staff_number", "").strip().upper()
        password = request.form.get("password", "")
        rows = query("""SELECT staff_id, password_hash FROM staff
                        WHERE staff_number = %s AND is_active AND password_hash IS NOT NULL""",
                     (staff_number,))
        stored = rows[0]["password_hash"] if rows else _DUMMY_HASH
        if check_password_hash(stored, password) and rows:
            session.clear()
            session.permanent = True
            session["staff_id"] = rows[0]["staff_id"]
            return redirect(_safe_next(request.args.get("next")))
        flash("Invalid staff number or password.", "err")
    return render_template("login.html")


@bp.route("/logout", methods=["POST"])
def logout():
    session.clear()
    flash("You have been signed out.", "ok")
    return redirect(url_for("auth.login"))
