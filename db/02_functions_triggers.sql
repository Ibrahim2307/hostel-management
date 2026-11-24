SET search_path TO hostel, public;

-- F1. fn_billable_months
CREATE OR REPLACE FUNCTION fn_billable_months(p_start DATE, p_end DATE)
RETURNS INT
LANGUAGE sql IMMUTABLE STRICT
AS $$
    SELECT ((EXTRACT(YEAR  FROM p_end) * 12 + EXTRACT(MONTH FROM p_end))
          - (EXTRACT(YEAR  FROM p_start) * 12 + EXTRACT(MONTH FROM p_start)) + 1)::INT;
$$;

-- F2. fn_allocation_amount_due
CREATE OR REPLACE FUNCTION fn_allocation_amount_due(p_allocation_id INT)
RETURNS NUMERIC(10,2)
LANGUAGE sql STABLE
AS $$
    SELECT CASE a.status
             WHEN 'CANCELLED' THEN 0
             WHEN 'COMPLETED' THEN a.monthly_rate * fn_billable_months(a.start_date, a.actual_checkout_date)
             ELSE                  a.monthly_rate * fn_billable_months(a.start_date, a.end_date)
           END::NUMERIC(10,2)
    FROM allocations a
    WHERE a.allocation_id = p_allocation_id;
$$;

-- T1. Allocation validation
CREATE OR REPLACE FUNCTION trg_allocations_validate()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_gender         CHAR(1);
    v_student_status VARCHAR(12);
    v_student_no     VARCHAR(10);
    v_bed_status     VARCHAR(20);
    v_room_id        INT;
    v_room_status    VARCHAR(20);
    v_room_label     TEXT;
    v_policy         VARCHAR(5);
    v_fee            NUMERIC(10,2);
    v_staff_role     VARCHAR(20);
BEGIN
    IF TG_OP = 'UPDATE'
       AND NEW.bed_id     = OLD.bed_id
       AND NEW.student_id = OLD.student_id
       AND NOT (NEW.status = 'ACTIVE' AND OLD.status <> 'ACTIVE') THEN
        RETURN NEW;
    END IF;

    SELECT s.gender, s.status, s.student_number
      INTO v_gender, v_student_status, v_student_no
      FROM students s WHERE s.student_id = NEW.student_id;

    SELECT b.status, r.room_id, r.status, h.gender_policy, rt.monthly_fee,
           h.hostel_code || '-' || r.room_number || '-' || b.bed_label
      INTO v_bed_status, v_room_id, v_room_status, v_policy, v_fee, v_room_label
      FROM beds b
      JOIN rooms r       ON r.room_id       = b.room_id
      JOIN hostels h     ON h.hostel_id     = r.hostel_id
      JOIN room_types rt ON rt.room_type_id = r.room_type_id
     WHERE b.bed_id = NEW.bed_id;

    IF v_gender IS NULL OR v_policy IS NULL THEN
        RETURN NEW;
    END IF;

    IF NEW.monthly_rate IS NULL THEN
        NEW.monthly_rate := v_fee;
    END IF;

    SELECT st.role INTO v_staff_role FROM staff st WHERE st.staff_id = NEW.allocated_by;
    IF v_staff_role IS NOT NULL AND v_staff_role NOT IN ('WARDEN','ADMIN') THEN
        RAISE EXCEPTION 'Staff member % has role %; only WARDEN or ADMIN may allocate beds',
                        NEW.allocated_by, v_staff_role
              USING ERRCODE = 'HM016';
    END IF;

    IF NEW.status = 'CANCELLED' THEN
        RETURN NEW;
    END IF;

    IF v_policy <> 'MIXED' AND v_policy <> v_gender THEN
        RAISE EXCEPTION 'Gender policy violation: student % (%) cannot be placed in % (hostel admits % only)',
                        v_student_no, v_gender, v_room_label, v_policy
              USING ERRCODE = 'HM001',
                    HINT = 'Choose a hostel whose gender_policy matches the student or is MIXED.';
    END IF;

    IF NEW.status = 'ACTIVE' THEN
        IF v_policy = 'MIXED' AND EXISTS (
               SELECT 1
                 FROM allocations a
                 JOIN beds b2     ON b2.bed_id     = a.bed_id
                 JOIN students s2 ON s2.student_id = a.student_id
                WHERE b2.room_id = v_room_id
                  AND a.status   = 'ACTIVE'
                  AND a.allocation_id <> NEW.allocation_id
                  AND s2.gender <> v_gender) THEN
            RAISE EXCEPTION 'Room of bed % already houses students of the other gender', v_room_label
                  USING ERRCODE = 'HM002';
        END IF;

        IF v_student_status <> 'ACTIVE' THEN
            RAISE EXCEPTION 'Student % has status % and cannot be allocated a bed',
                            v_student_no, v_student_status
                  USING ERRCODE = 'HM003';
        END IF;

        IF v_bed_status <> 'IN_SERVICE' THEN
            RAISE EXCEPTION 'Bed % is %', v_room_label, v_bed_status
                  USING ERRCODE = 'HM004';
        END IF;

        IF v_room_status <> 'AVAILABLE' THEN
            RAISE EXCEPTION 'Room of bed % is % and cannot take new residents', v_room_label, v_room_status
                  USING ERRCODE = 'HM005';
        END IF;
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS allocations_validate ON allocations;
CREATE TRIGGER allocations_validate
BEFORE INSERT OR UPDATE ON allocations
FOR EACH ROW EXECUTE FUNCTION trg_allocations_validate();

-- T2. Allocation audit trail
CREATE OR REPLACE FUNCTION trg_allocations_audit()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF TG_OP = 'INSERT' THEN
        INSERT INTO allocation_audit (allocation_id, action, new_status, new_bed_id)
        VALUES (NEW.allocation_id, 'INSERT', NEW.status, NEW.bed_id);
    ELSIF NEW.status IS DISTINCT FROM OLD.status OR NEW.bed_id IS DISTINCT FROM OLD.bed_id THEN
        INSERT INTO allocation_audit (allocation_id, action, old_status, new_status, old_bed_id, new_bed_id)
        VALUES (NEW.allocation_id, 'UPDATE', OLD.status, NEW.status, OLD.bed_id, NEW.bed_id);
    END IF;
    RETURN NULL;
END;
$$;

DROP TRIGGER IF EXISTS allocations_audit ON allocations;
CREATE TRIGGER allocations_audit
AFTER INSERT OR UPDATE ON allocations
FOR EACH ROW EXECUTE FUNCTION trg_allocations_audit();

-- T3. Beds may not exceed the capacity of their room type
CREATE OR REPLACE FUNCTION trg_beds_capacity()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_capacity SMALLINT;
    v_existing INT;
BEGIN
    SELECT rt.capacity INTO v_capacity
      FROM rooms r JOIN room_types rt ON rt.room_type_id = r.room_type_id
     WHERE r.room_id = NEW.room_id;

    SELECT count(*) INTO v_existing
      FROM beds b
     WHERE b.room_id = NEW.room_id
       AND b.bed_id <> NEW.bed_id;

    IF v_existing >= v_capacity THEN
        RAISE EXCEPTION 'Room % already has % bed(s); its room type allows %',
                        NEW.room_id, v_existing, v_capacity
              USING ERRCODE = 'HM006';
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS beds_capacity ON beds;
CREATE TRIGGER beds_capacity
BEFORE INSERT OR UPDATE OF room_id ON beds
FOR EACH ROW EXECUTE FUNCTION trg_beds_capacity();

-- T4. Payment validation
CREATE OR REPLACE FUNCTION trg_payments_validate()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_status     VARCHAR(10);
    v_due        NUMERIC(10,2);
    v_paid       NUMERIC(10,2);
    v_staff_role VARCHAR(20);
BEGIN
    SELECT a.status INTO v_status FROM allocations a WHERE a.allocation_id = NEW.allocation_id;
    IF v_status IS NULL THEN
        RETURN NEW;
    END IF;

    IF v_status = 'CANCELLED' THEN
        RAISE EXCEPTION 'Allocation % is CANCELLED; payments cannot be recorded against it',
                        NEW.allocation_id
              USING ERRCODE = 'HM007';
    END IF;

    SELECT st.role INTO v_staff_role FROM staff st WHERE st.staff_id = NEW.received_by;
    IF v_staff_role IS NOT NULL AND v_staff_role NOT IN ('ACCOUNTANT','ADMIN') THEN
        RAISE EXCEPTION 'Staff member % has role %; only ACCOUNTANT or ADMIN may receive payments',
                        NEW.received_by, v_staff_role
              USING ERRCODE = 'HM009';
    END IF;

    v_due := fn_allocation_amount_due(NEW.allocation_id);
    SELECT COALESCE(sum(p.amount), 0) INTO v_paid
      FROM payments p
     WHERE p.allocation_id = NEW.allocation_id
       AND (TG_OP = 'INSERT' OR p.payment_id <> NEW.payment_id);

    IF v_paid + NEW.amount > v_due THEN
        RAISE EXCEPTION 'Payment of % exceeds the outstanding balance of % for allocation %',
                        NEW.amount, v_due - v_paid, NEW.allocation_id
              USING ERRCODE = 'HM008';
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS payments_validate ON payments;
CREATE TRIGGER payments_validate
BEFORE INSERT OR UPDATE ON payments
FOR EACH ROW EXECUTE FUNCTION trg_payments_validate();

-- T5. Maintenance workflow
CREATE OR REPLACE FUNCTION trg_maintenance_workflow()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_role VARCHAR(20);
BEGIN
    IF TG_OP = 'UPDATE' AND OLD.status = 'CLOSED' AND NEW.status <> 'CLOSED' THEN
        RAISE EXCEPTION 'Ticket % is CLOSED and cannot be reopened; raise a new ticket', OLD.request_id
              USING ERRCODE = 'HM011';
    END IF;

    IF NEW.assigned_to IS NOT NULL THEN
        SELECT st.role INTO v_role FROM staff st WHERE st.staff_id = NEW.assigned_to;
        IF v_role IS NOT NULL AND v_role <> 'TECHNICIAN' THEN
            RAISE EXCEPTION 'Staff member % is a %, not a TECHNICIAN', NEW.assigned_to, v_role
                  USING ERRCODE = 'HM010';
        END IF;
    END IF;

    IF NEW.status IN ('RESOLVED','CLOSED') AND NEW.resolved_at IS NULL THEN
        NEW.resolved_at := now();
    ELSIF NEW.status IN ('OPEN','IN_PROGRESS') THEN
        NEW.resolved_at := NULL;
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS maintenance_workflow ON maintenance_requests;
CREATE TRIGGER maintenance_workflow
BEFORE INSERT OR UPDATE ON maintenance_requests
FOR EACH ROW EXECUTE FUNCTION trg_maintenance_workflow();

-- F3. fn_assign_bed
CREATE OR REPLACE FUNCTION fn_assign_bed(
    p_student_number VARCHAR,
    p_hostel_code    VARCHAR,
    p_start_date     DATE,
    p_end_date       DATE,
    p_staff_number   VARCHAR,
    p_room_type      VARCHAR DEFAULT NULL)
RETURNS TABLE (allocation_id INT, hostel VARCHAR, room VARCHAR, bed CHAR, monthly_rate NUMERIC)
LANGUAGE plpgsql
AS $$
#variable_conflict use_column
DECLARE
    v_student_id INT;
    v_gender     CHAR(1);
    v_staff_id   INT;
    v_bed_id     INT;
    v_new_id     INT;
BEGIN
    SELECT s.student_id, s.gender INTO v_student_id, v_gender
      FROM students s WHERE s.student_number = p_student_number;
    IF v_student_id IS NULL THEN
        RAISE EXCEPTION 'Unknown student number %', p_student_number USING ERRCODE = 'HM014';
    END IF;

    SELECT st.staff_id INTO v_staff_id FROM staff st WHERE st.staff_number = p_staff_number;
    IF v_staff_id IS NULL THEN
        RAISE EXCEPTION 'Unknown staff number %', p_staff_number USING ERRCODE = 'HM014';
    END IF;

    IF p_hostel_code IS NOT NULL
       AND NOT EXISTS (SELECT 1 FROM hostels h WHERE h.hostel_code = p_hostel_code) THEN
        RAISE EXCEPTION 'Unknown hostel code %', p_hostel_code USING ERRCODE = 'HM014';
    END IF;

    IF EXISTS (SELECT 1 FROM allocations a
                WHERE a.student_id = v_student_id AND a.status = 'ACTIVE') THEN
        RAISE EXCEPTION 'Student % already holds an active bed', p_student_number
              USING ERRCODE = 'HM012', HINT = 'Use sp_transfer_student to move the student.';
    END IF;

    SELECT b.bed_id INTO v_bed_id
      FROM beds b
      JOIN rooms r       ON r.room_id       = b.room_id
      JOIN hostels h     ON h.hostel_id     = r.hostel_id
      JOIN room_types rt ON rt.room_type_id = r.room_type_id
     WHERE b.status = 'IN_SERVICE'
       AND r.status = 'AVAILABLE'
       AND h.gender_policy IN (v_gender, 'MIXED')
       AND (p_hostel_code IS NULL OR h.hostel_code = p_hostel_code)
       AND (p_room_type   IS NULL OR rt.type_name  = p_room_type)
       AND NOT EXISTS (SELECT 1 FROM allocations a
                        WHERE a.bed_id = b.bed_id AND a.status = 'ACTIVE')
       AND NOT EXISTS (SELECT 1
                         FROM allocations a
                         JOIN beds b2     ON b2.bed_id     = a.bed_id
                         JOIN students s2 ON s2.student_id = a.student_id
                        WHERE b2.room_id = r.room_id
                          AND a.status = 'ACTIVE'
                          AND s2.gender <> v_gender)
     ORDER BY
           (SELECT count(*) FROM allocations a JOIN beds b3 ON b3.bed_id = a.bed_id
             WHERE b3.room_id = r.room_id AND a.status = 'ACTIVE') = 0,
           (SELECT count(*) FROM beds b4
             WHERE b4.room_id = r.room_id AND b4.status = 'IN_SERVICE'
               AND NOT EXISTS (SELECT 1 FROM allocations a
                                WHERE a.bed_id = b4.bed_id AND a.status = 'ACTIVE')),
           h.hostel_code, r.room_number, b.bed_label
     LIMIT 1
     FOR UPDATE OF b SKIP LOCKED;

    IF v_bed_id IS NULL THEN
        RAISE EXCEPTION 'No suitable free bed for student % (hostel %, room type %)',
                        p_student_number, COALESCE(p_hostel_code, 'any'), COALESCE(p_room_type, 'any')
              USING ERRCODE = 'HM013';
    END IF;

    INSERT INTO allocations (student_id, bed_id, allocated_by, start_date, end_date, monthly_rate)
    VALUES (v_student_id, v_bed_id, v_staff_id, p_start_date, p_end_date, NULL)
    RETURNING allocations.allocation_id INTO v_new_id;

    RETURN QUERY
    SELECT a.allocation_id, h.hostel_code, r.room_number, b.bed_label, a.monthly_rate
      FROM allocations a
      JOIN beds b    ON b.bed_id    = a.bed_id
      JOIN rooms r   ON r.room_id   = b.room_id
      JOIN hostels h ON h.hostel_id = r.hostel_id
     WHERE a.allocation_id = v_new_id;
END;
$$;

-- P1. sp_transfer_student
CREATE OR REPLACE PROCEDURE sp_transfer_student(
    p_student_number VARCHAR,
    p_hostel_code    VARCHAR,
    p_room_number    VARCHAR,
    p_bed_label      CHAR,
    p_effective_date DATE)
LANGUAGE plpgsql
AS $$
DECLARE
    v_old     allocations%ROWTYPE;
    v_bed_id  INT;
BEGIN
    SELECT a.* INTO v_old
      FROM allocations a
      JOIN students s ON s.student_id = a.student_id
     WHERE s.student_number = p_student_number
       AND a.status = 'ACTIVE';
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Student % has no active allocation to transfer', p_student_number
              USING ERRCODE = 'HM015';
    END IF;

    SELECT b.bed_id INTO v_bed_id
      FROM beds b
      JOIN rooms r   ON r.room_id   = b.room_id
      JOIN hostels h ON h.hostel_id = r.hostel_id
     WHERE h.hostel_code = p_hostel_code
       AND r.room_number = p_room_number
       AND b.bed_label   = p_bed_label;
    IF v_bed_id IS NULL THEN
        RAISE EXCEPTION 'Bed %-%-% does not exist', p_hostel_code, p_room_number, p_bed_label
              USING ERRCODE = 'HM014';
    END IF;

    UPDATE allocations
       SET status = 'COMPLETED',
           actual_checkout_date = p_effective_date - 1
     WHERE allocation_id = v_old.allocation_id;

    INSERT INTO allocations (student_id, bed_id, allocated_by, start_date, end_date, monthly_rate)
    VALUES (v_old.student_id, v_bed_id, v_old.allocated_by, p_effective_date, v_old.end_date, NULL);

    RAISE NOTICE 'Student % moved to %-%-% from %',
                 p_student_number, p_hostel_code, p_room_number, p_bed_label, p_effective_date;
END;
$$;
