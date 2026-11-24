SET search_path TO hostel, public;

-- Q1 Who lives in Maple Hall right now, room by room?
SELECT r.room_number, b.bed_label, s.student_number,
       s.first_name || ' ' || s.last_name AS student, s.programme, a.start_date
FROM allocations a
JOIN students s ON s.student_id = a.student_id
JOIN beds b     ON b.bed_id     = a.bed_id
JOIN rooms r    ON r.room_id    = b.room_id
JOIN hostels h  ON h.hostel_id  = r.hostel_id
WHERE h.hostel_code = 'MH'
  AND a.status = 'ACTIVE'
ORDER BY r.room_number, b.bed_label;

-- Q2 Free beds a female student could take for under 300 a month, cheapest first
SELECT hostel_name, room_number, room_type, bed_label, monthly_fee, room_current_gender
FROM v_available_beds
WHERE gender_policy IN ('F','MIXED')
  AND (room_current_gender IS NULL OR room_current_gender = 'F')
  AND monthly_fee < 300
ORDER BY monthly_fee, hostel_name, room_number, bed_label;

-- Q3 Waiting list
SELECT s.student_number, s.first_name, s.last_name, s.gender, s.year_of_study
FROM students s
LEFT JOIN allocations a
       ON a.student_id = s.student_id AND a.status = 'ACTIVE'
WHERE s.status = 'ACTIVE'
  AND a.allocation_id IS NULL
ORDER BY s.gender, s.student_number;

-- Q4 Occupancy by hostel and room type
SELECT hostel_code, room_type,
       count(*)                        AS rooms,
       sum(capacity)                   AS capacity,
       sum(occupied_beds)              AS occupied,
       round(100.0 * sum(occupied_beds) / sum(capacity), 1) AS occupancy_pct
FROM v_room_occupancy
GROUP BY hostel_code, room_type
ORDER BY hostel_code, capacity;

-- Q5 Which hostels are less than half full?
SELECT h.hostel_name,
       count(b.bed_id)        AS beds,
       count(a.allocation_id) AS occupied,
       round(100.0 * count(a.allocation_id) / count(b.bed_id), 1) AS occupancy_pct
FROM hostels h
JOIN rooms r ON r.hostel_id = h.hostel_id
JOIN beds b  ON b.room_id   = r.room_id
LEFT JOIN allocations a ON a.bed_id = b.bed_id AND a.status = 'ACTIVE'
GROUP BY h.hostel_name
HAVING 100.0 * count(a.allocation_id) / count(b.bed_id) < 50
ORDER BY occupancy_pct;

-- Q6 Rent collected per month and payment method
SELECT to_char(date_trunc('month', payment_date), 'YYYY-MM') AS month,
       method,
       count(*)    AS payments,
       sum(amount) AS total_collected
FROM payments
GROUP BY date_trunc('month', payment_date), method
ORDER BY month, total_collected DESC;

-- Q7 Students whose total outstanding balance exceeds 900
SELECT student_number, student_name,
       count(*)      AS allocations,
       sum(balance)  AS total_outstanding
FROM v_student_balances
GROUP BY student_number, student_name
HAVING sum(balance) > 900
ORDER BY total_outstanding DESC;

-- Q8 Payments larger than the average payment
SELECT p.reference_no, s.student_number, p.amount, p.payment_date, p.method
FROM payments p
JOIN allocations a ON a.allocation_id = p.allocation_id
JOIN students s    ON s.student_id    = a.student_id
WHERE p.amount > (SELECT avg(amount) FROM payments)
ORDER BY p.amount DESC, p.payment_date;

-- Q9 Rooms that have never had a maintenance request
SELECT h.hostel_code, r.room_number, rt.type_name
FROM rooms r
JOIN hostels h     ON h.hostel_id     = r.hostel_id
JOIN room_types rt ON rt.room_type_id = r.room_type_id
WHERE NOT EXISTS (SELECT 1 FROM maintenance_requests m WHERE m.room_id = r.room_id)
ORDER BY h.hostel_code, r.room_number;

-- Q10 Average time to resolve a ticket, by category
SELECT category,
       count(*)                                                        AS resolved_tickets,
       round(avg(EXTRACT(EPOCH FROM resolved_at - reported_at) / 3600)::NUMERIC, 1) AS avg_hours_to_resolve,
       sum(repair_cost)                                                AS total_cost
FROM maintenance_requests
WHERE status IN ('RESOLVED','CLOSED')
GROUP BY category
HAVING count(*) >= 2
ORDER BY avg_hours_to_resolve DESC;

-- Q11 Technician workload, including technicians with no open tickets
SELECT t.staff_number, t.first_name || ' ' || t.last_name AS technician,
       count(m.request_id)                                     AS open_tickets,
       count(m.request_id) FILTER (WHERE m.priority IN ('HIGH','URGENT')) AS high_or_urgent
FROM staff t
LEFT JOIN maintenance_requests m
       ON m.assigned_to = t.staff_id AND m.status IN ('OPEN','IN_PROGRESS')
WHERE t.role = 'TECHNICIAN'
GROUP BY t.staff_number, technician
ORDER BY open_tickets DESC, t.staff_number;

-- Q12 Hostels and wardens side by side
SELECT h.hostel_name,
       w.staff_number,
       w.first_name || ' ' || w.last_name AS warden
FROM hostels h
FULL OUTER JOIN (SELECT * FROM staff WHERE role = 'WARDEN') w
             ON w.staff_id = h.warden_id
ORDER BY h.hostel_name NULLS LAST;

-- Q13 Students who have lived in more than one hostel
SELECT s.student_number, s.first_name || ' ' || s.last_name AS student,
       count(DISTINCT h.hostel_id)                             AS hostels_lived_in,
       string_agg(DISTINCT h.hostel_code, ', ')                AS hostel_codes
FROM allocations a
JOIN students s ON s.student_id = a.student_id
JOIN beds b     ON b.bed_id     = a.bed_id
JOIN rooms r    ON r.room_id    = b.room_id
JOIN hostels h  ON h.hostel_id  = r.hostel_id
WHERE a.status <> 'CANCELLED'
GROUP BY s.student_number, student
HAVING count(DISTINCT h.hostel_id) > 1
ORDER BY s.student_number;

-- Q14 Arrears as at 30 November 2026
WITH params AS (SELECT DATE '2026-11-30' AS as_of),
paid AS (
    SELECT allocation_id, sum(amount) AS paid FROM payments GROUP BY allocation_id
)
SELECT s.student_number, s.first_name || ' ' || s.last_name AS student,
       a.monthly_rate,
       fn_billable_months(a.start_date, p.as_of) * a.monthly_rate          AS due_to_date,
       COALESCE(pd.paid, 0)                                                AS paid,
       fn_billable_months(a.start_date, p.as_of) * a.monthly_rate
         - COALESCE(pd.paid, 0)                                            AS arrears
FROM allocations a
CROSS JOIN params p
JOIN students s ON s.student_id = a.student_id
LEFT JOIN paid pd ON pd.allocation_id = a.allocation_id
WHERE a.status = 'ACTIVE'
  AND fn_billable_months(a.start_date, p.as_of) * a.monthly_rate > COALESCE(pd.paid, 0)
ORDER BY arrears DESC, s.student_number;

-- Q15 Most expensive repair in each hostel
SELECT hostel_code, room_number, title, repair_cost
FROM (
    SELECT h.hostel_code, r.room_number, m.title, m.repair_cost,
           RANK() OVER (PARTITION BY h.hostel_code ORDER BY m.repair_cost DESC) AS cost_rank
    FROM maintenance_requests m
    JOIN rooms r   ON r.room_id   = m.room_id
    JOIN hostels h ON h.hostel_id = r.hostel_id
    WHERE m.repair_cost > 0
) ranked
WHERE cost_rank = 1
ORDER BY repair_cost DESC;

-- Q16 Profile of current residents per hostel by gender and year of study
SELECT h.hostel_code,
       count(*)                                       AS residents,
       count(*) FILTER (WHERE s.gender = 'M')         AS male,
       count(*) FILTER (WHERE s.gender = 'F')         AS female,
       count(*) FILTER (WHERE s.year_of_study = 1)    AS first_years,
       round(avg(s.year_of_study), 2)                 AS avg_year
FROM allocations a
JOIN students s ON s.student_id = a.student_id
JOIN beds b     ON b.bed_id     = a.bed_id
JOIN rooms r    ON r.room_id    = b.room_id
JOIN hostels h  ON h.hostel_id  = r.hostel_id
WHERE a.status = 'ACTIVE'
GROUP BY h.hostel_code
ORDER BY residents DESC;

-- Q17 Returning students
SELECT s.student_number,
       spring.monthly_rate AS spring_rate,
       fall.monthly_rate   AS fall_rate,
       fall.monthly_rate - spring.monthly_rate AS rate_change
FROM allocations spring
JOIN allocations fall ON fall.student_id = spring.student_id
                     AND fall.status     = 'ACTIVE'
                     AND spring.status   = 'COMPLETED'
JOIN students s ON s.student_id = fall.student_id
ORDER BY rate_change DESC, s.student_number;

-- Q18 Index check
SET enable_seqscan = off;
EXPLAIN
SELECT allocation_id FROM allocations WHERE bed_id = 5 AND status = 'ACTIVE';
RESET enable_seqscan;
