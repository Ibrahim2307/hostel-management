from pathlib import Path

import psycopg2

import manage
from conftest import ROOT, sql


def run_file(db, name):
    conn = psycopg2.connect(db)
    conn.autocommit = True
    try:
        with conn.cursor() as cur:
            cur.execute("SET search_path TO hostel, public")
            cur.execute((ROOT / "db" / name).read_text(encoding="utf-8"))
            return cur.fetchall() if cur.description else None
    finally:
        conn.close()


def test_sample_data_counts(db):
    counts = dict(sql("""SELECT 'hostels', count(*) FROM hostel.hostels UNION ALL
                         SELECT 'students', count(*) FROM hostel.students UNION ALL
                         SELECT 'beds', count(*) FROM hostel.beds UNION ALL
                         SELECT 'allocations', count(*) FROM hostel.allocations"""))
    assert counts == {"hostels": 15, "students": 55, "beds": 103, "allocations": 61}


def test_all_45_business_rule_tests_pass(db):
    rows = run_file(db, "08_business_rule_tests.sql")
    assert len(rows) == 45
    failures = [r for r in rows if r[4] != "PASS"]
    assert failures == []


def test_queries_and_demos_run(db):
    for name in ("05_queries.sql", "06_demo_assign_beds.sql", "07_transactions.sql"):
        run_file(db, name)
    beds = sql("""SELECT s.student_number, h.hostel_code || '-' || r.room_number || '-' || b.bed_label
                  FROM hostel.allocations a JOIN hostel.students s USING (student_id)
                  JOIN hostel.beds b USING (bed_id) JOIN hostel.rooms r ON r.room_id = b.room_id
                  JOIN hostel.hostels h ON h.hostel_id = r.hostel_id
                  WHERE s.student_number IN ('S1017','S1037','S1038') AND a.status = 'ACTIVE'
                  ORDER BY 1""")
    assert beds == [("S1017", "BC-201-B"), ("S1037", "CH-102-C"), ("S1038", "OH-103-B")]


def test_migrate_twice_keeps_data(db):
    before = sql("SELECT count(*) FROM hostel.payments")[0][0]
    manage.migrate(db)
    manage.migrate(db)
    assert sql("SELECT count(*) FROM hostel.payments")[0][0] == before


def test_new_migration_applied_once(db, tmp_path, monkeypatch):
    mig_dir = tmp_path / "migrations"
    mig_dir.mkdir()
    (mig_dir / "001_add_column.sql").write_text(
        "ALTER TABLE hostel.students ADD COLUMN emergency_contact VARCHAR(120);")
    monkeypatch.setattr(manage, "MIGRATIONS_DIR", mig_dir)
    manage.migrate(db)
    manage.migrate(db)
    assert sql("SELECT version FROM public.hostel_schema_migrations") == [("001_add_column.sql",)]


def test_passwords_are_hashed(db):
    rows = sql("SELECT password_hash FROM hostel.staff WHERE password_hash IS NOT NULL")
    assert len(rows) == 4
    assert all(h.startswith(("scrypt:", "pbkdf2:")) and "demo1234" not in h for (h,) in rows)
