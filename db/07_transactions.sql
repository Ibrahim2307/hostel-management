SET search_path TO hostel, public;

BEGIN;

UPDATE allocations
   SET status = 'COMPLETED', actual_checkout_date = DATE '2026-10-31'
 WHERE student_id = (SELECT student_id FROM students WHERE student_number = 'S1003')
   AND status = 'ACTIVE';

INSERT INTO allocations (student_id, bed_id, allocated_by, start_date, end_date, monthly_rate)
SELECT s.student_id, b.bed_id, st.staff_id, DATE '2026-11-01', DATE '2027-01-31', NULL
FROM students s
CROSS JOIN beds b
JOIN rooms r   ON r.room_id   = b.room_id
JOIN hostels h ON h.hostel_id = r.hostel_id
JOIN staff st  ON st.staff_number = 'ST001'
WHERE s.student_number = 'S1003'
  AND h.hostel_code = 'MH' AND r.room_number = '301' AND b.bed_label = 'B';

COMMIT;

SELECT student_number, bed, allocation_status, start_date, billed_until,
       monthly_rate, amount_due, amount_paid, balance
FROM v_student_balances
WHERE student_number = 'S1003'
ORDER BY start_date;

SELECT au.allocation_id, au.action, au.old_status, au.new_status, au.changed_at
FROM allocation_audit au
JOIN allocations a ON a.allocation_id = au.allocation_id
JOIN students s    ON s.student_id    = a.student_id
WHERE s.student_number = 'S1003'
ORDER BY au.audit_id;

SELECT count(*) AS active_before FROM allocations WHERE status = 'ACTIVE';

BEGIN;

UPDATE allocations
   SET status = 'COMPLETED', actual_checkout_date = end_date
 WHERE status = 'ACTIVE';

SELECT hostel_code, occupied_beds, occupancy_pct FROM v_hostel_occupancy ORDER BY hostel_code;

ROLLBACK;

SELECT count(*) AS active_after_rollback FROM allocations WHERE status = 'ACTIVE';

BEGIN;

INSERT INTO payments (allocation_id, amount, payment_date, method, reference_no, received_by)
SELECT a.allocation_id, 220.00, DATE '2026-11-06', 'MOBILE_MONEY', 'RCPT-2026-11-DEMO3-S1009', st.staff_id
FROM allocations a
JOIN students s ON s.student_id    = a.student_id
JOIN staff st   ON st.staff_number = 'ST010'
WHERE s.student_number = 'S1009' AND a.status = 'ACTIVE';

SAVEPOINT before_discount;

UPDATE allocations SET monthly_rate = monthly_rate * 0.5
 WHERE student_id = (SELECT student_id FROM students WHERE student_number = 'S1009')
   AND status = 'ACTIVE';

SELECT monthly_rate AS rate_after_discount
FROM allocations a JOIN students s USING (student_id)
WHERE s.student_number = 'S1009' AND a.status = 'ACTIVE';

ROLLBACK TO SAVEPOINT before_discount;

COMMIT;

SELECT student_number, monthly_rate, amount_paid, balance
FROM v_student_balances
WHERE student_number = 'S1009' AND allocation_status = 'ACTIVE';

CALL sp_transfer_student('S1014', 'BC', '102', 'A', DATE '2026-12-01');

DO $$
BEGIN
    CALL sp_transfer_student('S1015', 'MH', '101', 'A', DATE '2026-12-01');
    RAISE NOTICE 'UNEXPECTED: transfer succeeded';
EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'Transfer rolled back: % [SQLSTATE %]', SQLERRM, SQLSTATE;
END $$;

SELECT s.student_number, h.hostel_code || '-' || r.room_number || '-' || b.bed_label AS bed,
       a.status, a.start_date, a.actual_checkout_date
FROM allocations a
JOIN students s ON s.student_id = a.student_id
JOIN beds b     ON b.bed_id     = a.bed_id
JOIN rooms r    ON r.room_id    = b.room_id
JOIN hostels h  ON h.hostel_id  = r.hostel_id
WHERE s.student_number IN ('S1014','S1015')
  AND a.start_date >= DATE '2026-09-01'
ORDER BY s.student_number, a.start_date;
