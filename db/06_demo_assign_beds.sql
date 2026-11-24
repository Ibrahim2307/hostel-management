SET search_path TO hostel, public;

DROP TABLE IF EXISTS occupancy_before;
CREATE TEMP TABLE occupancy_before AS SELECT * FROM v_hostel_occupancy;

SELECT * FROM v_hostel_occupancy ORDER BY hostel_code;

SELECT s.student_number, s.first_name, s.last_name, s.gender
FROM students s
WHERE s.status = 'ACTIVE'
  AND NOT EXISTS (SELECT 1 FROM allocations a
                   WHERE a.student_id = s.student_id AND a.status = 'ACTIVE')
ORDER BY s.student_number;

SELECT hostel_code, room_number, room_type, bed_label, monthly_fee, room_current_gender
FROM v_available_beds ORDER BY hostel_code, room_number, bed_label;

SELECT * FROM fn_assign_bed('S1017', NULL, DATE '2026-11-09', DATE '2027-01-31', 'ST006');
SELECT * FROM fn_assign_bed('S1037', 'CH', DATE '2026-11-09', DATE '2027-01-31', 'ST003');
SELECT * FROM fn_assign_bed('S1038', 'OH', DATE '2026-11-09', DATE '2027-01-31', 'ST002', 'DOUBLE');

DO $$
DECLARE
    r RECORD;
BEGIN
    FOR r IN SELECT * FROM (VALUES
                 ('S1020', 'BC', 'suspended student'),
                 ('S1001', 'MH', 'student already holds a bed'),
                 ('S1018', 'CH', 'male student, female-only hostel')) AS t(stu, hostel, why)
    LOOP
        BEGIN
            PERFORM fn_assign_bed(r.stu, r.hostel, DATE '2026-11-09', DATE '2027-01-31', 'ST006');
            RAISE NOTICE 'UNEXPECTED: % (%) was accepted', r.stu, r.why;
        EXCEPTION WHEN OTHERS THEN
            RAISE NOTICE 'Rejected % (%): % [SQLSTATE %]', r.stu, r.why, SQLERRM, SQLSTATE;
        END;
    END LOOP;
END $$;

SELECT hostel_code, room_number, room_type, capacity, occupied_beds, free_beds,
       occupancy_pct, occupancy_state
FROM v_room_occupancy
WHERE (hostel_code, room_number) IN (('BC','201'), ('CH','102'), ('OH','103'))
ORDER BY hostel_code, room_number;

SELECT a.hostel_code,
       b.occupied_beds AS occupied_before,
       a.occupied_beds AS occupied_after,
       b.occupancy_pct AS pct_before,
       a.occupancy_pct AS pct_after,
       a.free_beds     AS free_beds_now
FROM v_hostel_occupancy a
JOIN occupancy_before b USING (hostel_code)
ORDER BY a.hostel_code;
