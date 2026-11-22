SET search_path TO hostel, public;

-- V1. v_room_occupancy
CREATE OR REPLACE VIEW v_room_occupancy AS
SELECT h.hostel_code,
       h.hostel_name,
       h.gender_policy,
       r.room_id,
       r.room_number,
       r.floor_no,
       rt.type_name                                              AS room_type,
       rt.capacity,
       r.status                                                  AS room_status,
       count(b.bed_id) FILTER (WHERE b.status = 'IN_SERVICE')    AS beds_in_service,
       count(a.allocation_id)                                    AS occupied_beds,
       CASE WHEN r.status = 'AVAILABLE'
            THEN count(b.bed_id) FILTER (WHERE b.status = 'IN_SERVICE'
                                           AND a.allocation_id IS NULL)
            ELSE 0 END                                           AS free_beds,
       round(100.0 * count(a.allocation_id) / rt.capacity, 1)    AS occupancy_pct,
       CASE WHEN r.status <> 'AVAILABLE'                    THEN 'UNAVAILABLE'
            WHEN count(a.allocation_id) = 0                 THEN 'EMPTY'
            WHEN count(b.bed_id) FILTER (WHERE b.status = 'IN_SERVICE'
                                           AND a.allocation_id IS NULL) = 0
                                                            THEN 'FULL'
            ELSE 'PARTIAL' END                               AS occupancy_state
FROM rooms r
JOIN hostels h     ON h.hostel_id     = r.hostel_id
JOIN room_types rt ON rt.room_type_id = r.room_type_id
LEFT JOIN beds b        ON b.room_id = r.room_id
LEFT JOIN allocations a ON a.bed_id  = b.bed_id AND a.status = 'ACTIVE'
GROUP BY h.hostel_code, h.hostel_name, h.gender_policy,
         r.room_id, r.room_number, r.floor_no, rt.type_name, rt.capacity, r.status;

-- V2. v_hostel_occupancy
CREATE OR REPLACE VIEW v_hostel_occupancy AS
SELECT hostel_code,
       hostel_name,
       gender_policy,
       count(*)                                         AS rooms,
       sum(capacity)                                    AS design_capacity,
       sum(beds_in_service)                             AS beds_in_service,
       sum(occupied_beds)                               AS occupied_beds,
       sum(free_beds)                                   AS free_beds,
       round(100.0 * sum(occupied_beds) / sum(capacity), 1) AS occupancy_pct
FROM v_room_occupancy
GROUP BY hostel_code, hostel_name, gender_policy;

-- V3. v_available_beds
CREATE OR REPLACE VIEW v_available_beds AS
SELECT h.hostel_code,
       h.hostel_name,
       h.gender_policy,
       r.room_number,
       r.floor_no,
       rt.type_name   AS room_type,
       rt.monthly_fee,
       b.bed_id,
       b.bed_label,
       (SELECT min(s.gender)
          FROM allocations a
          JOIN beds b2     ON b2.bed_id     = a.bed_id
          JOIN students s  ON s.student_id  = a.student_id
         WHERE b2.room_id = r.room_id AND a.status = 'ACTIVE') AS room_current_gender
FROM beds b
JOIN rooms r       ON r.room_id       = b.room_id
JOIN hostels h     ON h.hostel_id     = r.hostel_id
JOIN room_types rt ON rt.room_type_id = r.room_type_id
WHERE b.status = 'IN_SERVICE'
  AND r.status = 'AVAILABLE'
  AND NOT EXISTS (SELECT 1 FROM allocations a
                   WHERE a.bed_id = b.bed_id AND a.status = 'ACTIVE');

-- V4. v_student_balances
CREATE OR REPLACE VIEW v_student_balances AS
WITH paid AS (
    SELECT allocation_id, sum(amount) AS amount_paid, max(payment_date) AS last_payment
    FROM payments
    GROUP BY allocation_id
)
SELECT s.student_number,
       s.first_name || ' ' || s.last_name                     AS student_name,
       a.allocation_id,
       h.hostel_code || '-' || r.room_number || '-' || b.bed_label AS bed,
       a.start_date,
       COALESCE(a.actual_checkout_date, a.end_date)           AS billed_until,
       a.status                                               AS allocation_status,
       a.monthly_rate,
       fn_allocation_amount_due(a.allocation_id)              AS amount_due,
       COALESCE(p.amount_paid, 0)                             AS amount_paid,
       fn_allocation_amount_due(a.allocation_id) - COALESCE(p.amount_paid, 0) AS balance,
       p.last_payment
FROM allocations a
JOIN students s ON s.student_id = a.student_id
JOIN beds b     ON b.bed_id     = a.bed_id
JOIN rooms r    ON r.room_id    = b.room_id
JOIN hostels h  ON h.hostel_id  = r.hostel_id
LEFT JOIN paid p ON p.allocation_id = a.allocation_id
WHERE a.status <> 'CANCELLED';

-- V5. v_open_maintenance
CREATE OR REPLACE VIEW v_open_maintenance AS
SELECT m.request_id,
       h.hostel_code || '-' || r.room_number                AS room,
       m.category,
       m.priority,
       m.title,
       m.status,
       m.reported_at,
       COALESCE(t.first_name || ' ' || t.last_name, '(unassigned)') AS technician,
       CASE m.priority WHEN 'URGENT' THEN 1 WHEN 'HIGH' THEN 2
                       WHEN 'MEDIUM' THEN 3 ELSE 4 END        AS priority_rank
FROM maintenance_requests m
JOIN rooms r   ON r.room_id   = m.room_id
JOIN hostels h ON h.hostel_id = r.hostel_id
LEFT JOIN staff t ON t.staff_id = m.assigned_to
WHERE m.status IN ('OPEN','IN_PROGRESS');
