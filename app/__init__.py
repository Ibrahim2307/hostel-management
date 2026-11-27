import hmac
import os
import secrets
from datetime import timedelta
from pathlib import Path

from flask import Flask, abort, jsonify, render_template, request, session


def _load_dotenv():
    env_file = Path(__file__).resolve().parent.parent / ".env"
    if env_file.exists():
        for line in env_file.read_text(encoding="utf-8").splitlines():
            line = line.strip()
            if line and not line.startswith("#") and "=" in line:
                key, value = line.split("=", 1)
                os.environ.setdefault(key.strip(), value.strip().strip('"').strip("'"))


def _flag(name, default="false"):
    return os.environ.get(name, default).lower() in ("1", "true", "yes")


def create_app(overrides=None):
    _load_dotenv()
    app = Flask(__name__)
    env = os.environ.get("APP_ENV", "development")
    app.config.update(
        APP_ENV=env,
        DATABASE_URL=os.environ.get("DATABASE_URL"),
        SECRET_KEY=os.environ.get("SECRET_KEY"),
        DB_POOL_MAX=int(os.environ.get("DB_POOL_MAX", "10")),
        SESSION_COOKIE_HTTPONLY=True,
        SESSION_COOKIE_SAMESITE="Lax",
        SESSION_COOKIE_SECURE=_flag("SESSION_COOKIE_SECURE", "true" if env == "production" else "false"),
        PERMANENT_SESSION_LIFETIME=timedelta(hours=8),
        CSRF_ENABLED=True,
    )
    if overrides:
        app.config.update(overrides)

    if not app.config["DATABASE_URL"]:
        raise RuntimeError("DATABASE_URL is not set (copy .env.example to .env).")
    if not app.config["SECRET_KEY"]:
        if env == "production":
            raise RuntimeError("SECRET_KEY must be set in production.")
        app.config["SECRET_KEY"] = secrets.token_hex(32)

    if _flag("TRUST_PROXY"):
        from werkzeug.middleware.proxy_fix import ProxyFix
        app.wsgi_app = ProxyFix(app.wsgi_app, x_for=1, x_proto=1, x_host=1)

    def csrf_token():
        if "_csrf" not in session:
            session["_csrf"] = secrets.token_urlsafe(32)
        return session["_csrf"]

    app.jinja_env.globals["csrf_token"] = csrf_token

    @app.before_request
    def csrf_protect():
        if request.method == "POST" and app.config["CSRF_ENABLED"]:
            expected, sent = session.get("_csrf"), request.form.get("_csrf")
            if not expected or not sent or not hmac.compare_digest(expected, sent):
                abort(400, description="This form has expired. Reload the page and try again.")

    @app.after_request
    def security_headers(resp):
        resp.headers.setdefault("X-Content-Type-Options", "nosniff")
        resp.headers.setdefault("X-Frame-Options", "DENY")
        resp.headers.setdefault("Referrer-Policy", "same-origin")
        return resp

    from . import auth, routes
    app.register_blueprint(auth.bp)
    app.register_blueprint(routes.bp)

    @app.route("/healthz")
    def healthz():
        from .db import query
        try:
            query("SELECT 1 AS ok")
            return jsonify(status="ok")
        except Exception:
            return jsonify(status="database unavailable"), 503

    for code in (400, 403, 404, 500):
        app.register_error_handler(
            code, lambda e, code=code: (render_template("error.html", code=code, error=e), code))

    return app
