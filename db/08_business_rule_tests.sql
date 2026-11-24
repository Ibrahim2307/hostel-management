SET search_path TO hostel, public;

CREATE OR REPLACE FUNCTION test_student(p_no TEXT) RETURNS INT
LANGUAGE sql STABLE AS $$ SELECT student_id FROM students WHERE student_number = p_no $$;

CREATE OR REPLACE FUNCTION test_staff(p_no TEXT) RETURNS INT
LANGUAGE sql STABLE AS $$ SELECT staff_id FROM staff WHERE staff_number = p_no $$;

CREATE OR REPLACE FUNCTION test_room(p_hostel TEXT, p_room TEXT) RETURNS INT
LANGUAGE sql STABLE AS $$
    SELECT r.room_id FROM rooms r JOIN hostels h ON h.hostel_id = r.hostel_id
    WHERE h.hostel_code = p_hostel AND r.room_number = p_room $$;

CREATE OR REPLACE FUNCTION test_bed(p_hostel TEXT, p_room TEXT, p_label TEXT) RETURNS INT
LANGUAGE sql STABLE AS $$
    SELECT b.bed_id FROM beds b WHERE b.room_id = test_room(p_hostel, p_room) AND b.bed_label = p_label $$;

CREATE OR REPLACE FUNCTION test_active_alloc(p_no TEXT) RETURNS INT
LANGUAGE sql STABLE AS $$
    SELECT allocation_id FROM allocations WHERE student_id = test_student(p_no) AND status = 'ACTIVE' $$;

CREATE OR REPLACE FUNCTION test_run(p_expected TEXT, p_sql TEXT,
                                    OUT verdict TEXT, OUT sql_state TEXT, OUT message TEXT)
LANGUAGE plpgsql AS $$
DECLARE
    v_rows   BIGINT;
    v_detail TEXT;
BEGIN
    BEGIN
        IF p_sql ~* '\mreturning\M' OR p_sql ~* '^\s*select' THEN
            EXECUTE format('WITH x AS (%s) SELECT count(*), (array_agg(row_to_json(x)::text))[1] FROM x', p_sql)
               INTO v_rows, v_detail;
        ELSE
            EXECUTE p_sql;
            GET DIAGNOSTICS v_rows = ROW_COUNT;
        END IF;
        RAISE EXCEPTION USING ERRCODE = 'TS001',
              MESSAGE = format('accepted: %s row(s) %s', v_rows, COALESCE(v_detail, ''));
    EXCEPTION
        WHEN SQLSTATE 'TS001' THEN
            sql_state := '00000';
            message   := SQLERRM;
        WHEN OTHERS THEN
            sql_state := SQLSTATE;
            message   := SQLERRM;
    END;
    verdict := CASE
                 WHEN p_expected = 'ACCEPT' AND sql_state = '00000' AND v_rows > 0 THEN 'PASS'
                 WHEN p_expected = 'REJECT' AND sql_state <> '00000'             THEN 'PASS'
                 ELSE 'FAIL' END;
END;
$$;

DROP TABLE IF EXISTS test_results;
CREATE TEMP TABLE test_results AS
SELECT c.test_id, c.rule, c.description, c.expected, t.verdict, t.sql_state, t.message
FROM (VALUES
('V01','BR-01/03/04','Register a new, complete student record', 'ACCEPT',
 $$INSERT INTO students (student_number, first_name, last_name, gender, date_of_birth, email, programme)
   VALUES ('S1041','Tom','Baker','M','2006-05-05','tom.baker@student.uni.edu','Physics')
   RETURNING student_number, status, year_of_study$$),
('V02','BR-06..12','fn_assign_bed finds a free bed for waiting student S1040', 'ACCEPT',
 $$SELECT * FROM fn_assign_bed('S1040','WL', DATE '2026-11-09', DATE '2027-01-31', 'ST007')$$),
('V03','BR-14','Manual allocation: rate left NULL is snapshotted from the fee', 'ACCEPT',
 $$INSERT INTO allocations (student_id, bed_id, allocated_by, start_date, end_date, monthly_rate)
   VALUES (test_student('S1018'), test_bed('MH','203','A'), test_staff('ST001'),
           '2026-11-09', '2027-01-31', NULL)
   RETURNING allocation_id, monthly_rate, status$$),
('V04','BR-15/16','Accountant records a payment within the balance', 'ACCEPT',
 $$INSERT INTO payments (allocation_id, amount, method, reference_no, received_by)
   VALUES (test_active_alloc('S1012'), 220, 'CARD', 'RCPT-TEST-V04', test_staff('ST009'))
   RETURNING amount, payment_date$$),
('V05','BR-11','Repaired bed MH-202-D returns to service', 'ACCEPT',
 $$UPDATE beds SET status = 'IN_SERVICE' WHERE bed_id = test_bed('MH','202','D')
   RETURNING bed_label, status$$),
('V06','BR-17','Ticket assigned to a technician and started', 'ACCEPT',
 $$UPDATE maintenance_requests SET assigned_to = test_staff('ST015'), status = 'IN_PROGRESS'
   WHERE title = 'Wardrobe hinge loose' RETURNING status, assigned_to$$),
('V07','BR-18','Ticket resolved: trigger stamps resolved_at', 'ACCEPT',
 $$UPDATE maintenance_requests SET assigned_to = test_staff('ST014'), status = 'RESOLVED', repair_cost = 20
   WHERE title = 'Radiator valve stuck' RETURNING status, resolved_at IS NOT NULL AS resolved_at_stamped$$),
('V08','BR-13/20','Student S1002 checks out early', 'ACCEPT',
 $$UPDATE allocations SET status = 'COMPLETED', actual_checkout_date = '2026-12-15'
   WHERE allocation_id = test_active_alloc('S1002') RETURNING status, actual_checkout_date$$),
('V09','BR-02','New room MH-303 (number unused in that hostel)', 'ACCEPT',
 $$INSERT INTO rooms (hostel_id, room_type_id, room_number, floor_no)
   VALUES ((SELECT hostel_id FROM hostels WHERE hostel_code = 'MH'),
           (SELECT room_type_id FROM room_types WHERE type_name = 'SINGLE'), '303', 3)
   RETURNING room_number, status$$),
('V10','BR-13','Allocation of S1022 cancelled', 'ACCEPT',
 $$UPDATE allocations SET status = 'CANCELLED'
   WHERE allocation_id = test_active_alloc('S1022') RETURNING status$$),

('I01','BR-01','Duplicate student number', 'REJECT',
 $$INSERT INTO students (student_number, first_name, last_name, gender, date_of_birth, email, programme)
   VALUES ('S1001','Copy','Cat','M','2005-01-01','copy.cat@student.uni.edu','Law')$$),
('I02','BR-01','Duplicate student email', 'REJECT',
 $$INSERT INTO students (student_number, first_name, last_name, gender, date_of_birth, email, programme)
   VALUES ('S1042','Dup','Email','F','2005-01-01','mei.lin@student.uni.edu','Law')$$),
('I03','BR-02','Room number already used in the same hostel', 'REJECT',
 $$INSERT INTO rooms (hostel_id, room_type_id, room_number, floor_no)
   VALUES ((SELECT hostel_id FROM hostels WHERE hostel_code = 'MH'), 2, '101', 1)$$),
('I04','BR-03','Student without a last name', 'REJECT',
 $$INSERT INTO students (student_number, first_name, last_name, gender, date_of_birth, email, programme)
   VALUES ('S1043','No',NULL,'M','2005-01-01','no.name@student.uni.edu','Law')$$),
('I05','BR-04','Gender outside the allowed list', 'REJECT',
 $$UPDATE students SET gender = 'X' WHERE student_number = 'S1001'$$),
('I06','BR-04','Year of study 9', 'REJECT',
 $$UPDATE students SET year_of_study = 9 WHERE student_number = 'S1001'$$),
('I07','BR-04','Malformed email address', 'REJECT',
 $$UPDATE students SET email = 'not-an-email' WHERE student_number = 'S1001'$$),
('I08','BR-05','Fifth bed in a QUAD room', 'REJECT',
 $$INSERT INTO beds (room_id, bed_label) VALUES (test_room('MH','202'), 'E')$$),
('I09','BR-06','Double-booking an occupied bed (MH-101-A)', 'REJECT',
 $$INSERT INTO allocations (student_id, bed_id, allocated_by, start_date, end_date, monthly_rate)
   VALUES (test_student('S1018'), test_bed('MH','101','A'), test_staff('ST001'), '2026-11-09', '2027-01-31', NULL)$$),
('I10','BR-07','Second active bed for a student who already has one', 'REJECT',
 $$INSERT INTO allocations (student_id, bed_id, allocated_by, start_date, end_date, monthly_rate)
   VALUES (test_student('S1001'), test_bed('MH','203','A'), test_staff('ST001'), '2026-11-09', '2027-01-31', NULL)$$),
('I11','BR-08','Male student in female-only Cedar Hall', 'REJECT',
 $$INSERT INTO allocations (student_id, bed_id, allocated_by, start_date, end_date, monthly_rate)
   VALUES (test_student('S1018'), test_bed('CH','301','A'), test_staff('ST003'), '2026-11-09', '2027-01-31', NULL)$$),
('I12','BR-09','Female student into a MIXED-hostel room a man occupies', 'REJECT',
 $$INSERT INTO allocations (student_id, bed_id, allocated_by, start_date, end_date, monthly_rate)
   VALUES (test_student('S1040'), test_bed('OH','202','B'), test_staff('ST002'), '2026-11-09', '2027-01-31', NULL)$$),
('I13','BR-10','Suspended student gets a bed', 'REJECT',
 $$INSERT INTO allocations (student_id, bed_id, allocated_by, start_date, end_date, monthly_rate)
   VALUES (test_student('S1020'), test_bed('MH','203','A'), test_staff('ST001'), '2026-11-09', '2027-01-31', NULL)$$),
('I14','BR-11','Bed that is OUT_OF_SERVICE (MH-202-D)', 'REJECT',
 $$INSERT INTO allocations (student_id, bed_id, allocated_by, start_date, end_date, monthly_rate)
   VALUES (test_student('S1018'), test_bed('MH','202','D'), test_staff('ST001'), '2026-11-09', '2027-01-31', NULL)$$),
('I15','BR-11','Room UNDER_MAINTENANCE (CH-203)', 'REJECT',
 $$INSERT INTO allocations (student_id, bed_id, allocated_by, start_date, end_date, monthly_rate)
   VALUES (test_student('S1040'), test_bed('CH','203','A'), test_staff('ST003'), '2026-11-09', '2027-01-31', NULL)$$),
('I16','BR-12','Accountant tries to allocate a bed', 'REJECT',
 $$INSERT INTO allocations (student_id, bed_id, allocated_by, start_date, end_date, monthly_rate)
   VALUES (test_student('S1018'), test_bed('MH','203','A'), test_staff('ST008'), '2026-11-09', '2027-01-31', NULL)$$),
('I17','BR-13','End date before start date', 'REJECT',
 $$INSERT INTO allocations (student_id, bed_id, allocated_by, start_date, end_date, monthly_rate)
   VALUES (test_student('S1018'), test_bed('MH','203','A'), test_staff('ST001'), '2027-01-31', '2026-11-09', NULL)$$),
('I18','BR-13','COMPLETED without a checkout date', 'REJECT',
 $$UPDATE allocations SET status = 'COMPLETED' WHERE allocation_id = test_active_alloc('S1004')$$),
('I19','BR-15','Negative payment', 'REJECT',
 $$INSERT INTO payments (allocation_id, amount, method, reference_no, received_by)
   VALUES (test_active_alloc('S1012'), -50, 'CASH', 'RCPT-TEST-I19', test_staff('ST009'))$$),
('I20','BR-15','Payment against a CANCELLED allocation', 'REJECT',
 $$INSERT INTO payments (allocation_id, amount, method, reference_no, received_by)
   VALUES ((SELECT allocation_id FROM allocations
             WHERE student_id = test_student('S1037') AND status = 'CANCELLED'),
           100, 'CASH', 'RCPT-TEST-I20', test_staff('ST009'))$$),
('I21','BR-15','Payment above the balance (S1007 already paid in full)', 'REJECT',
 $$INSERT INTO payments (allocation_id, amount, method, reference_no, received_by)
   VALUES (test_active_alloc('S1007'), 100, 'CARD', 'RCPT-TEST-I21', test_staff('ST009'))$$),
('I22','BR-16','Technician receives a payment', 'REJECT',
 $$INSERT INTO payments (allocation_id, amount, method, reference_no, received_by)
   VALUES (test_active_alloc('S1012'), 100, 'CASH', 'RCPT-TEST-I22', test_staff('ST011'))$$),
('I23','BR-01','Duplicate payment reference number', 'REJECT',
 $$INSERT INTO payments (allocation_id, amount, method, reference_no, received_by)
   VALUES (test_active_alloc('S1012'), 100, 'CASH', 'RCPT-2026-08-FULL-S1007', test_staff('ST009'))$$),
('I24','BR-04','Unknown payment method', 'REJECT',
 $$INSERT INTO payments (allocation_id, amount, method, reference_no, received_by)
   VALUES (test_active_alloc('S1012'), 100, 'CHEQUE', 'RCPT-TEST-I24', test_staff('ST009'))$$),
('I25','BR-17','Ticket started with no technician', 'REJECT',
 $$UPDATE maintenance_requests SET status = 'IN_PROGRESS' WHERE title = 'Bed D slats cracked'$$),
('I26','BR-17','Ticket assigned to a warden', 'REJECT',
 $$UPDATE maintenance_requests SET assigned_to = test_staff('ST001') WHERE title = 'Bed D slats cracked'$$),
('I27','BR-18','Reopen a CLOSED ticket', 'REJECT',
 $$UPDATE maintenance_requests SET status = 'IN_PROGRESS' WHERE title = 'Shower drain blocked'$$),
('I28','BR-18','resolved_at earlier than reported_at', 'REJECT',
 $$UPDATE maintenance_requests SET resolved_at = reported_at - INTERVAL '1 day' WHERE title = 'Sink leaking'$$),
('I29','BR-19','Delete a hostel that still has rooms', 'REJECT',
 $$DELETE FROM hostels WHERE hostel_code = 'MH'$$),
('I30','BR-19','Delete a student with allocation history', 'REJECT',
 $$DELETE FROM students WHERE student_number = 'S1001'$$),
('I31','BR-19','Delete an allocation (has payments and audit rows)', 'REJECT',
 $$DELETE FROM allocations WHERE allocation_id = test_active_alloc('S1004')$$),
('I32','BR-19','Room in a hostel that does not exist', 'REJECT',
 $$INSERT INTO rooms (hostel_id, room_type_id, room_number, floor_no) VALUES (999, 1, '999', 1)$$),
('I33','BR-19','Allocation for a bed that does not exist', 'REJECT',
 $$INSERT INTO allocations (student_id, bed_id, allocated_by, start_date, end_date, monthly_rate)
   VALUES (test_student('S1018'), 99999, test_staff('ST001'), '2026-11-09', '2027-01-31', 300)$$),
('I34','BR-21','Same warden for a second hostel', 'REJECT',
 $$INSERT INTO hostels (hostel_code, hostel_name, gender_policy, address, num_floors, warden_id)
   VALUES ('PH','Pine House','M','1 Hill Road', 2, test_staff('ST001'))$$),
('I35','BR-04','Room type with capacity 8', 'REJECT',
 $$INSERT INTO room_types (type_name, capacity, monthly_fee) VALUES ('DORM8', 8, 150)$$)
) AS c(test_id, rule, description, expected, stmt)
CROSS JOIN LATERAL test_run(c.expected, c.stmt) AS t;

DO $$
DECLARE
    v_pass INT; v_total INT;
BEGIN
    SELECT count(*) FILTER (WHERE verdict = 'PASS'), count(*) INTO v_pass, v_total FROM test_results;
    RAISE NOTICE '% of % business-rule tests passed', v_pass, v_total;
END $$;

SELECT test_id, rule, description, expected, verdict, sql_state, message
FROM test_results
ORDER BY left(test_id, 1) DESC, test_id;
