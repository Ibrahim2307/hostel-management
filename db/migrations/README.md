# \# Migrations: how to change the schema later

# 

# `db/01\_schema.sql` is the \*\*base schema\*\*. Never edit it once a real database

# exists; put every later change here as a new, numbered file instead:

# 

# ```

# db/migrations/001\_add\_student\_emergency\_contact.sql

# db/migrations/002\_add\_meal\_plans\_table.sql

# ```

# 

# Rules:

# 

# 1\. Name files `NNN\_short\_description.sql`; they run in name order.

# 2\. Each file runs \*\*once\*\*, inside a transaction, and is recorded in

# &#x20;  `public.hostel\_schema\_migrations`. Do not put `BEGIN`/`COMMIT` in the file.

# 3\. Never edit a migration that has already run anywhere; add a new one.

# 4\. Prefer additive changes (`ALTER TABLE ... ADD COLUMN`, new tables).

# 

# Example `001\_add\_student\_emergency\_contact.sql`:

# 

# ```sql

# ALTER TABLE hostel.students ADD COLUMN emergency\_contact VARCHAR(120);

# ```

# 

# Apply with `python manage.py migrate`. The command runs, in order:

# `01\_schema.sql` (safe: IF NOT EXISTS), any new files in this folder,

# then `02\_functions\_triggers.sql` and `03\_views.sql` (both re-runnable),

# so functions and views always match the latest tables.

# 

