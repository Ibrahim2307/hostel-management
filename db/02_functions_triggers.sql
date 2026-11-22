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
