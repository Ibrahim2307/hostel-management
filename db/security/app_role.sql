-- Change the password below before running this file.
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'hostel_app') THEN
        CREATE ROLE hostel_app LOGIN PASSWORD 'change-me-now';
    END IF;
    EXECUTE format('GRANT CONNECT ON DATABASE %I TO hostel_app', current_database());
END $$;

GRANT USAGE ON SCHEMA hostel TO hostel_app;
GRANT SELECT ON ALL TABLES IN SCHEMA hostel TO hostel_app;
GRANT INSERT, UPDATE ON hostel.allocations, hostel.payments,
                        hostel.maintenance_requests TO hostel_app;
GRANT INSERT ON hostel.allocation_audit TO hostel_app;
GRANT UPDATE (status) ON hostel.beds TO hostel_app;
GRANT USAGE ON ALL SEQUENCES IN SCHEMA hostel TO hostel_app;
GRANT EXECUTE ON ALL FUNCTIONS  IN SCHEMA hostel TO hostel_app;
GRANT EXECUTE ON ALL PROCEDURES IN SCHEMA hostel TO hostel_app;
