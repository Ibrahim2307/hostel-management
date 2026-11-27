from conftest import flashes, login, post, sql


def staff_id(number):
    return sql("SELECT staff_id FROM hostel.staff WHERE staff_number = %s", (number,))[0][0]


def active_alloc(student):
    return sql("""SELECT a.allocation_id FROM hostel.allocations a JOIN hostel.students s USING (student_id)
                  WHERE s.student_number = %s AND a.status = 'ACTIVE'""", (student,))[0][0]


def test_health(client):
    r = client.get("/healthz")
    assert r.status_code == 200 and r.get_json() == {"status": "ok"}


def test_security_headers(client):
    r = client.get("/login")
    assert r.headers["X-Frame-Options"] == "DENY"
    assert r.headers["X-Content-Type-Options"] == "nosniff"


def test_pages_require_login(client):
    for path in ["/", "/assign", "/residents", "/payments", "/maintenance"]:
        r = client.get(path)
        assert r.status_code == 302 and "/login" in r.headers["Location"]


def test_wrong_password_and_unknown_user_get_same_message(client):
    for staff, pw in [("ST006", "wrong-pass"), ("ST999", "demo1234"), ("ST002", "demo1234")]:
        r = login(client, staff, pw)
        assert flashes(r) == ["Invalid staff number or password."]


def test_login_and_logout(client):
    r = login(client, "st006")
    assert r.status_code == 302
    assert "Michael Osei" in client.get("/").get_data(as_text=True)
    post(client, "/logout", {})
    assert client.get("/").status_code == 302


def test_post_without_csrf_token_is_rejected(client):
    r = client.post("/login", data={"staff_number": "ST006", "password": "demo1234"})
    assert r.status_code == 400


def test_open_redirect_is_blocked(client):
    client.get("/login")
    r = post(client, "/login?next=//evil.example.com", {"staff_number": "ST006", "password": "demo1234"})
    assert r.headers["Location"] == "/"


def test_deactivated_staff_is_signed_out(client):
    login(client, "ST001")
    sql("UPDATE hostel.staff SET is_active = false WHERE staff_number = 'ST001'")
    assert client.get("/").status_code == 302


def test_role_permissions(client):
    expected = {
        "ST011": {"/": 200, "/maintenance": 200, "/assign": 403, "/residents": 403, "/payments": 403},
        "ST008": {"/": 200, "/maintenance": 200, "/assign": 403, "/residents": 403, "/payments": 200},
        "ST001": {"/": 200, "/maintenance": 200, "/assign": 200, "/residents": 200, "/payments": 403},
        "ST006": {"/": 200, "/maintenance": 200, "/assign": 200, "/residents": 200, "/payments": 200},
    }
    for staff, pages in expected.items():
        post(client, "/logout", {})
        login(client, staff)
        for path, status in pages.items():
            assert client.get(path).status_code == status, (staff, path)


def test_technician_cannot_post_to_payments(client):
    login(client, "ST011")
    r = post(client, "/payments", {"allocation_id": active_alloc("S1012"), "amount": "10", "method": "CASH"})
    assert r.status_code == 403


def test_dashboard_numbers(client):
    login(client, "ST011")
    assert "47 of 103 beds occupied" in client.get("/").get_data(as_text=True)
    assert "badge FULL" in client.get("/?hostel=MH").get_data(as_text=True)
    assert "Rooms in" not in client.get("/?hostel=MH' OR '1'='1").get_data(as_text=True)


def test_assign_bed_records_logged_in_warden(client):
    login(client, "ST001")
    r = post(client, "/assign", {"student": "S1017", "hostel": "", "room_type": "",
                                 "start": "2026-11-09", "end": "2027-01-31"}, follow_redirects=True)
    assert any("BC-201-B" in m for m in flashes(r))
    assert sql("""SELECT st.staff_number FROM hostel.allocations a JOIN hostel.staff st ON st.staff_id = a.allocated_by
                  WHERE a.allocation_id = %s""", (active_alloc("S1017"),)) == [("ST001",)]


def test_assign_bed_rule_violations(client):
    login(client, "ST006")
    cases = [({"student": "S1018", "hostel": "CH"}, "HM013"),
             ({"student": "S1018", "hostel": "MH", "start": "2027-01-31", "end": "2026-11-09"}, "end date"),
             ({"student": "S1020", "hostel": "MH"}, "HM003")]
    for data, expected in cases:
        form = {"room_type": "", "start": "2026-11-09", "end": "2027-01-31", **data}
        r = post(client, "/assign", form, follow_redirects=True)
        assert any(expected in m for m in flashes(r)), (data, flashes(r))


def test_checkout_and_transfer(client):
    login(client, "ST006")
    r = post(client, f"/checkout/{active_alloc('S1002')}", {"checkout": "2028-01-01"}, follow_redirects=True)
    assert any("23514" in m for m in flashes(r))
    r = post(client, f"/checkout/{active_alloc('S1002')}", {"checkout": "2026-12-15"}, follow_redirects=True)
    assert flashes(r) == ["Student checked out."]

    free_bed = sql("""SELECT b.bed_id FROM hostel.beds b JOIN hostel.rooms r USING (room_id)
                      JOIN hostel.hostels h USING (hostel_id)
                      WHERE h.hostel_code = 'BC' AND r.room_number = '102' AND b.bed_label = 'A'""")[0][0]
    r = post(client, "/transfer", {"student": "S1014", "bed_id": free_bed, "effective": "2026-12-01"},
             follow_redirects=True)
    assert any("moves to BC-102-A" in m for m in flashes(r))

    taken_bed = sql("""SELECT b.bed_id FROM hostel.beds b JOIN hostel.rooms r USING (room_id)
                       JOIN hostel.hostels h USING (hostel_id)
                       WHERE h.hostel_code = 'MH' AND r.room_number = '101' AND b.bed_label = 'A'""")[0][0]
    old = active_alloc("S1015")
    r = post(client, "/transfer", {"student": "S1015", "bed_id": taken_bed, "effective": "2026-12-01"},
             follow_redirects=True)
    assert any("nothing was changed" in m for m in flashes(r))
    assert active_alloc("S1015") == old


def test_payment_flow(client):
    login(client, "ST008")
    alloc = active_alloc("S1012")
    r = post(client, "/payments", {"allocation_id": alloc, "amount": "220.00", "method": "CARD"},
             follow_redirects=True)
    assert any("Payment recorded" in m for m in flashes(r))
    assert sql("""SELECT st.staff_number FROM hostel.payments p JOIN hostel.staff st ON st.staff_id = p.received_by
                  WHERE p.reference_no LIKE 'WEB-%%'""") == [("ST008",)]
    r = post(client, "/payments", {"allocation_id": alloc, "amount": "5000", "method": "CARD"},
             follow_redirects=True)
    assert any("HM008" in m for m in flashes(r))


def test_maintenance_flow(client):
    login(client, "ST011")
    room = sql("""SELECT r.room_id FROM hostel.rooms r JOIN hostel.hostels h USING (hostel_id)
                  WHERE h.hostel_code = 'EL' AND r.room_number = '101'""")[0][0]
    r = post(client, "/maintenance/new", {"room_id": room, "category": "PLUMBING", "priority": "HIGH",
                                          "title": "Leaking tap"}, follow_redirects=True)
    assert flashes(r) == ["Ticket raised."]
    tid = sql("SELECT request_id FROM hostel.maintenance_requests WHERE title = 'Leaking tap'")[0][0]
    r = post(client, f"/maintenance/{tid}/update", {"assigned_to": "", "status": "IN_PROGRESS", "repair_cost": ""},
             follow_redirects=True)
    assert any("Assign a technician" in m for m in flashes(r))
    r = post(client, f"/maintenance/{tid}/update",
             {"assigned_to": staff_id("ST012"), "status": "RESOLVED", "repair_cost": "35"}, follow_redirects=True)
    assert flashes(r) == [f"Ticket {tid} updated."]
    assert sql("SELECT resolved_at IS NOT NULL FROM hostel.maintenance_requests WHERE request_id = %s",
               (tid,)) == [(True,)]


def test_accountant_cannot_update_tickets(client):
    login(client, "ST008")
    r = post(client, "/maintenance/1/update", {"status": "CLOSED"})
    assert r.status_code == 403
