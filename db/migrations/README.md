# Migrations: how to change the schema later

`db/01_schema.sql` is the **base schema**. Never edit it once a real database
exists; put every later change here as a new, numbered file instead:

```
db/migrations/001_add_student_emergency_contact.sql
db/migrations/002_add_meal_plans_table.sql
```

Rules:

1. Name files `NNN_short_description.sql`; they run in name order.
2. Each file runs **once**, inside a transaction, and is recorded in
   `public.hostel_schema_migrations`. Do not put `BEGIN`/`COMMIT` in the file.
3. Never edit a migration that has already run anywhere; add a new one.
4. Prefer additive changes (`ALTER TABLE ... ADD COLUMN`, new tables).

Example `001_add_student_emergency_contact.sql`:

```sql
ALTER TABLE hostel.students ADD COLUMN emergency_contact VARCHAR(120);
```

Apply with `python manage.py migrate`. The command runs, in order:
`01_schema.sql` (safe: IF NOT EXISTS), any new files in this folder,
then `02_functions_triggers.sql` and `03_views.sql` (both re-runnable),
so functions and views always match the latest tables.