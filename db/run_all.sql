\set ON_ERROR_STOP on
\echo '=== 00 reset (development only) ==='
\ir 00_reset_dev.sql
\echo '=== 01 schema: tables, constraints, indexes ==='
\ir 01_schema.sql
\echo '=== 02 functions, triggers, procedure ==='
\ir 02_functions_triggers.sql
\echo '=== 03 views ==='
\ir 03_views.sql
\echo '=== 04 sample data ==='
\ir 04_sample_data.sql
\echo '=== 05 queries (Q1-Q18) ==='
\ir 05_queries.sql
\echo '=== 06 demo: assign beds and calculate occupancy ==='
\ir 06_demo_assign_beds.sql
\echo '=== 07 transactions: COMMIT, ROLLBACK, SAVEPOINT, atomic failure ==='
\ir 07_transactions.sql
\echo '=== 08 business-rule tests (expect 45 of 45 passed) ==='
\ir 08_business_rule_tests.sql
\echo '=== Done ==='
