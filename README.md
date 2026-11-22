# Hostel Management System

A PostgreSQL database and web app for running student halls of residence:
hostels, rooms and beds, bed allocation, rent payments and maintenance tickets.
Business rules (no double-booked beds, gender policy, no overpayments, and
so on) are enforced **inside the database**, so they hold no matter which app,
script or person touches the data.

The same repository serves three purposes:

| Use | What you run | Needs |
|-----|--------------|-------|
| **University coursework** | SQL scripts in pgAdmin | PostgreSQL + pgAdmin |
| **Local web app / demo** | `python manage.py run` | + Python 3.10+ |
| **Real deployment** | `docker compose up` or any Python host | Docker, or a server with Python + PostgreSQL |

---

## 1. Coursework: run the SQL in pgAdmin (no Python needed)

1. Create a database called `hostel_db` (right-click **Databases → Create → Database**).
2. Select it and open **Tools → Query Tool**.
3. Open each file from the `db/` folder with the folder icon and press **F5**, in this order:

   | File | What it does |
   |------|--------------|
   | `00_reset_dev.sql` | Wipes the hostel schema. Only needed when starting over. **Never on a real database.** |
   | `01_schema.sql` | Tables, constraints, indexes |
   | `02_functions_triggers.sql` | Business rules, `fn_assign_bed`, `sp_transfer_student` |
   | `03_views.sql` | Occupancy, available beds, balances, open tickets |
   | `04_sample_data.sql` | Demo data (15 hostels, 55 students, 103 beds). Load into an empty schema only. |
   | `05_queries.sql` | 18 queries: highlight one and press F5 to see its result |
   | `06_demo_assign_beds.sql` | The "assign beds and calculate occupancy" demo |
   | `07_transactions.sql` | COMMIT / ROLLBACK / SAVEPOINT demos |
   | `08_business_rule_tests.sql` | 45 tests: expect "45 of 45 business-rule tests passed" in **Messages** |

One-command alternative with psql: `psql -d hostel_db -f db/run_all.sql`

---

## 2. Run the web app on your computer

```bash
# 1. Get the code and install the packages (once)
cd hostel-management
python -m venv .venv
#    Windows:      .venv\Scripts\activate
#    macOS/Linux:  source .venv/bin/activate
pip install -r requirements.txt

# 2. Configure (once): copy the template and put your postgres password in DATABASE_URL
#    Windows: copy .env.example .env      macOS/Linux: cp .env.example .env

# 3. Create the tables and load the demo data (once, into an empty database)
python manage.py init

# 4. Start the app, then open http://127.0.0.1:5000
python manage.py run
```

If you already loaded the scripts in pgAdmin, skip step 3: the app uses the same database.

### Demo logins (sample data only)

| Staff number | Name | Role | Can use |
|--------------|------|------|---------|
| ST006 | Michael Osei | ADMIN | everything |
| ST001 | Grace Mwangi | WARDEN | occupancy, assign bed, residents, maintenance |
| ST008 | Fatima Zahra | ACCOUNTANT | occupancy, payments, maintenance (view/raise) |
| ST011 | James Carter | TECHNICIAN | occupancy, maintenance |

Password for all four: `demo1234`.

---

## 3. Run everything with Docker (closest to production)

```bash
cp .env.example .env        # then set SECRET_KEY and POSTGRES_PASSWORD in .env
docker compose up --build
```

- Web app: http://localhost:8000
- Database for pgAdmin: host `localhost`, port `5433`, user `hostel`, database `hostel_db`
- Data is kept in a Docker volume, so it survives restarts and rebuilds.
- Stop with `Ctrl+C`; `docker compose down -v` also deletes the data.

---

## 4. Deploying for real

**Before going live**

- [ ] `APP_ENV=production` and a long random `SECRET_KEY`
      (`python -c "import secrets; print(secrets.token_hex(32))"`)
- [ ] `LOAD_SAMPLE_DATA=false`: the demo data contains a published password
- [ ] Served over HTTPS, with `SESSION_COOKIE_SECURE=true`
- [ ] `TRUST_PROXY=true` if a reverse proxy or the hosting platform terminates HTTPS
- [ ] App connects as the restricted role from `db/security/app_role.sql`, not the owner
- [ ] Daily backups: `pg_dump -Fc hostel_db > backup_$(date +%F).dump`
- [ ] First real login created (below)

**Option A: any Linux server or VM (university server, VPS).** Install Docker, copy
the repository, fill in `.env` as above, run `docker compose up -d --build`, and put
an HTTPS reverse proxy (Caddy or Nginx) in front of port 8000.

**Option B: a hosting platform with managed PostgreSQL.** Create a PostgreSQL
database on the platform, then deploy this repository either from the `Dockerfile`
or as a Python app with:

- Build: `pip install -r requirements.txt`
- Start: `python manage.py init && gunicorn --workers 3 --bind 0.0.0.0:$PORT wsgi:app`
- Environment: `DATABASE_URL`, `SECRET_KEY`, `APP_ENV=production`, `TRUST_PROXY=true`, `LOAD_SAMPLE_DATA=false`
- Health check path: `/healthz`

On Windows servers use `waitress-serve --port=8000 wsgi:app` instead of gunicorn.

**Creating the first real login.** Add the staff member (pgAdmin, or SQL):

```sql
INSERT INTO hostel.staff (staff_number, first_name, last_name, role, email)
VALUES ('A001', 'Your', 'Name', 'ADMIN', 'you@your-university.edu');
```

then give them a password: `python manage.py set-password A001`
(with Docker: `docker compose exec web python manage.py set-password A001`).

---

## 5. Changing the database later

Never edit `01_schema.sql` once a real database exists. Add a numbered file to
`db/migrations/` (see `db/migrations/README.md`) and run `python manage.py migrate`.
Each migration runs once and is recorded; `migrate` never deletes data and is
safe to run on every deployment (the Docker image runs it on every start).

## 6. Tests

```bash
pip install -r requirements-dev.txt
createdb hostel_test                     # a database the tests may wipe
pytest                                   # uses TEST_DATABASE_URL, default dbname=hostel_test
```

23 tests cover the SQL layer (all 45 business-rule tests, demos, migrations) and
the web app (logins, roles, CSRF, every page's main flow and its rule violations).
`.github/workflows/ci.yml` runs the coursework scripts and the tests on every push
to GitHub.

## 7. Project layout

```
app/                  web app (Flask)
  __init__.py         configuration, CSRF, security headers, /healthz
  auth.py             login, logout, role checks
  db.py               connection pool, SQL helpers, error messages
  routes.py           pages: occupancy, assign, residents, payments, maintenance
  templates/, static/ HTML and CSS
db/                   00-08 SQL scripts, migrations/, security/app_role.sql
tests/                pytest suite
manage.py             migrate | seed | init | set-password | reset-dev | run
wsgi.py               entry point for gunicorn / waitress
Dockerfile, docker-compose.yml, .env.example
```

## 8. Security notes

- Passwords are stored only as salted scrypt hashes; login errors never reveal
  whether a staff number exists.
- Every form carries a CSRF token; sessions expire after 8 hours; cookies are
  HttpOnly and SameSite=Lax (and Secure in production).
- All SQL uses bound parameters (no string building), so input cannot inject SQL.
- Roles are checked in the app *and* the database re-checks who may allocate beds
  and receive payments.
- The optional `hostel_app` role cannot delete rows, change the schema, or edit
  staff records or passwords.

## 9. Ideas for extending it

Student self-service portal (view balance, report faults); wardens restricted to
their own hostel; email reminders for arrears; online payments; room-change
requests; CSV import of new intakes; login rate limiting; reports as PDF.

Before publishing the code (for example on GitHub), agree as a team on a licence
such as MIT and add a `LICENSE` file.
