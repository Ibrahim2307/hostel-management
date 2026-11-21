CREATE SCHEMA IF NOT EXISTS hostel;
SET search_path TO hostel, public;

-- 1. STAFF
CREATE TABLE IF NOT EXISTS staff (
    staff_id      INT          GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    staff_number  VARCHAR(10)  NOT NULL,
    first_name    VARCHAR(50)  NOT NULL,
    last_name     VARCHAR(50)  NOT NULL,
    role          VARCHAR(20)  NOT NULL,
    email         VARCHAR(120) NOT NULL,
    phone         VARCHAR(20),
    hire_date     DATE         NOT NULL DEFAULT CURRENT_DATE,
    is_active     BOOLEAN      NOT NULL DEFAULT TRUE,
    password_hash TEXT,
    CONSTRAINT uq_staff_number  UNIQUE (staff_number),
    CONSTRAINT uq_staff_email   UNIQUE (email),
    CONSTRAINT ck_staff_role    CHECK (role IN ('WARDEN','ADMIN','ACCOUNTANT','TECHNICIAN')),
    CONSTRAINT ck_staff_email   CHECK (email ~* '^[^@\s]+@[^@\s]+\.[a-z]{2,}$')
);

-- 2. HOSTELS
CREATE TABLE IF NOT EXISTS hostels (
    hostel_id      INT          GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    hostel_code    VARCHAR(5)   NOT NULL,
    hostel_name    VARCHAR(80)  NOT NULL,
    gender_policy  VARCHAR(5)   NOT NULL,
    address        VARCHAR(200) NOT NULL,
    num_floors     SMALLINT     NOT NULL,
    warden_id      INT,
    opened_on      DATE,
    CONSTRAINT uq_hostel_code    UNIQUE (hostel_code),
    CONSTRAINT uq_hostel_name    UNIQUE (hostel_name),
    CONSTRAINT uq_hostel_warden  UNIQUE (warden_id),
    CONSTRAINT ck_hostel_gender  CHECK (gender_policy IN ('M','F','MIXED')),
    CONSTRAINT ck_hostel_floors  CHECK (num_floors BETWEEN 1 AND 30),
    CONSTRAINT fk_hostel_warden  FOREIGN KEY (warden_id) REFERENCES staff (staff_id)
                                 ON UPDATE CASCADE ON DELETE SET NULL
);

-- 3. ROOM_TYPES
CREATE TABLE IF NOT EXISTS room_types (
    room_type_id  SMALLINT      GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    type_name     VARCHAR(20)   NOT NULL,
    capacity      SMALLINT      NOT NULL,
    monthly_fee   NUMERIC(10,2) NOT NULL,
    description   VARCHAR(200),
    CONSTRAINT uq_room_type_name UNIQUE (type_name),
    CONSTRAINT ck_room_type_cap  CHECK (capacity BETWEEN 1 AND 6),
    CONSTRAINT ck_room_type_fee  CHECK (monthly_fee > 0)
);

-- 4. ROOMS
CREATE TABLE IF NOT EXISTS rooms (
    room_id       INT          GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    hostel_id     INT          NOT NULL,
    room_type_id  SMALLINT     NOT NULL,
    room_number   VARCHAR(10)  NOT NULL,
    floor_no      SMALLINT     NOT NULL,
    status        VARCHAR(20)  NOT NULL DEFAULT 'AVAILABLE',
    CONSTRAINT uq_room_per_hostel UNIQUE (hostel_id, room_number),
    CONSTRAINT ck_room_floor      CHECK (floor_no BETWEEN 0 AND 30),
    CONSTRAINT ck_room_status     CHECK (status IN ('AVAILABLE','UNDER_MAINTENANCE','CLOSED')),
    CONSTRAINT fk_room_hostel     FOREIGN KEY (hostel_id)    REFERENCES hostels (hostel_id)
                                  ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_room_type       FOREIGN KEY (room_type_id) REFERENCES room_types (room_type_id)
                                  ON UPDATE CASCADE ON DELETE RESTRICT
);

-- 5. BEDS
CREATE TABLE IF NOT EXISTS beds (
    bed_id     INT          GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    room_id    INT          NOT NULL,
    bed_label  CHAR(1)      NOT NULL,
    status     VARCHAR(20)  NOT NULL DEFAULT 'IN_SERVICE',
    CONSTRAINT uq_bed_per_room UNIQUE (room_id, bed_label),
    CONSTRAINT ck_bed_label    CHECK (bed_label BETWEEN 'A' AND 'F'),
    CONSTRAINT ck_bed_status   CHECK (status IN ('IN_SERVICE','OUT_OF_SERVICE')),
    CONSTRAINT fk_bed_room     FOREIGN KEY (room_id) REFERENCES rooms (room_id)
                               ON UPDATE CASCADE ON DELETE RESTRICT
);

-- 6. STUDENTS
CREATE TABLE IF NOT EXISTS students (
    student_id      INT          GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    student_number  VARCHAR(10)  NOT NULL,
    first_name      VARCHAR(50)  NOT NULL,
    last_name       VARCHAR(50)  NOT NULL,
    gender          CHAR(1)      NOT NULL,
    date_of_birth   DATE         NOT NULL,
    email           VARCHAR(120) NOT NULL,
    phone           VARCHAR(20),
    programme       VARCHAR(80)  NOT NULL,
    year_of_study   SMALLINT     NOT NULL DEFAULT 1,
    status          VARCHAR(12)  NOT NULL DEFAULT 'ACTIVE',
    created_at      TIMESTAMPTZ  NOT NULL DEFAULT now(),
    CONSTRAINT uq_student_number UNIQUE (student_number),
    CONSTRAINT uq_student_email  UNIQUE (email),
    CONSTRAINT ck_student_gender CHECK (gender IN ('M','F')),
    CONSTRAINT ck_student_dob    CHECK (date_of_birth BETWEEN DATE '1950-01-01' AND DATE '2015-12-31'),
    CONSTRAINT ck_student_email  CHECK (email ~* '^[^@\s]+@[^@\s]+\.[a-z]{2,}$'),
    CONSTRAINT ck_student_year   CHECK (year_of_study BETWEEN 1 AND 7),
    CONSTRAINT ck_student_status CHECK (status IN ('ACTIVE','SUSPENDED','GRADUATED','WITHDRAWN'))
);

-- 7. ALLOCATIONS
CREATE TABLE IF NOT EXISTS allocations (
    allocation_id         INT           GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    student_id            INT           NOT NULL,
    bed_id                INT           NOT NULL,
    allocated_by          INT           NOT NULL,
    start_date            DATE          NOT NULL,
    end_date              DATE          NOT NULL,
    actual_checkout_date  DATE,
    monthly_rate          NUMERIC(10,2) NOT NULL,
    status                VARCHAR(10)   NOT NULL DEFAULT 'ACTIVE',
    created_at            TIMESTAMPTZ   NOT NULL DEFAULT now(),
    CONSTRAINT ck_alloc_status    CHECK (status IN ('ACTIVE','COMPLETED','CANCELLED')),
    CONSTRAINT ck_alloc_dates     CHECK (end_date > start_date),
    CONSTRAINT ck_alloc_checkout  CHECK (actual_checkout_date IS NULL
                                         OR actual_checkout_date BETWEEN start_date AND end_date),
    CONSTRAINT ck_alloc_status_checkout CHECK ((status = 'COMPLETED') = (actual_checkout_date IS NOT NULL)),
    CONSTRAINT ck_alloc_rate      CHECK (monthly_rate > 0),
    CONSTRAINT fk_alloc_student   FOREIGN KEY (student_id)   REFERENCES students (student_id)
                                  ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_alloc_bed       FOREIGN KEY (bed_id)       REFERENCES beds (bed_id)
                                  ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_alloc_staff     FOREIGN KEY (allocated_by) REFERENCES staff (staff_id)
                                  ON UPDATE CASCADE ON DELETE RESTRICT
);

-- 8. PAYMENTS
CREATE TABLE IF NOT EXISTS payments (
    payment_id     INT           GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    allocation_id  INT           NOT NULL,
    amount         NUMERIC(10,2) NOT NULL,
    payment_date   DATE          NOT NULL DEFAULT CURRENT_DATE,
    method         VARCHAR(15)   NOT NULL,
    reference_no   VARCHAR(30)   NOT NULL,
    received_by    INT           NOT NULL,
    notes          VARCHAR(200),
    CONSTRAINT uq_payment_reference UNIQUE (reference_no),
    CONSTRAINT ck_payment_amount    CHECK (amount > 0 AND amount <= 10000),
    CONSTRAINT ck_payment_method    CHECK (method IN ('CASH','CARD','BANK_TRANSFER','MOBILE_MONEY')),
    CONSTRAINT fk_payment_alloc     FOREIGN KEY (allocation_id) REFERENCES allocations (allocation_id)
                                    ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_payment_staff     FOREIGN KEY (received_by)   REFERENCES staff (staff_id)
                                    ON UPDATE CASCADE ON DELETE RESTRICT
);

-- 9. MAINTENANCE_REQUESTS
CREATE TABLE IF NOT EXISTS maintenance_requests (
    request_id     INT           GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    room_id        INT           NOT NULL,
    reported_by    INT,
    assigned_to    INT,
    category       VARCHAR(15)   NOT NULL,
    priority       VARCHAR(6)    NOT NULL DEFAULT 'MEDIUM',
    title          VARCHAR(100)  NOT NULL,
    description    TEXT,
    status         VARCHAR(12)   NOT NULL DEFAULT 'OPEN',
    reported_at    TIMESTAMPTZ   NOT NULL DEFAULT now(),
    resolved_at    TIMESTAMPTZ,
    repair_cost    NUMERIC(10,2) NOT NULL DEFAULT 0,
    CONSTRAINT ck_maint_category CHECK (category IN ('PLUMBING','ELECTRICAL','FURNITURE','HVAC',
                                                     'CLEANING','INTERNET','PEST_CONTROL','OTHER')),
    CONSTRAINT ck_maint_priority CHECK (priority IN ('LOW','MEDIUM','HIGH','URGENT')),
    CONSTRAINT ck_maint_status   CHECK (status IN ('OPEN','IN_PROGRESS','RESOLVED','CLOSED')),
    CONSTRAINT ck_maint_cost     CHECK (repair_cost >= 0),
    CONSTRAINT ck_maint_assigned CHECK (status = 'OPEN' OR assigned_to IS NOT NULL),
    CONSTRAINT ck_maint_resolved CHECK ((status IN ('RESOLVED','CLOSED')) = (resolved_at IS NOT NULL)),
    CONSTRAINT ck_maint_times    CHECK (resolved_at IS NULL OR resolved_at >= reported_at),
    CONSTRAINT fk_maint_room     FOREIGN KEY (room_id)     REFERENCES rooms (room_id)
                                 ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_maint_student  FOREIGN KEY (reported_by) REFERENCES students (student_id)
                                 ON UPDATE CASCADE ON DELETE SET NULL,
    CONSTRAINT fk_maint_staff    FOREIGN KEY (assigned_to) REFERENCES staff (staff_id)
                                 ON UPDATE CASCADE ON DELETE RESTRICT
);

-- 10. ALLOCATION_AUDIT
CREATE TABLE IF NOT EXISTS allocation_audit (
    audit_id       BIGINT       GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    allocation_id  INT          NOT NULL,
    action         VARCHAR(10)  NOT NULL,
    old_status     VARCHAR(10),
    new_status     VARCHAR(10),
    old_bed_id     INT,
    new_bed_id     INT,
    changed_by     TEXT         NOT NULL DEFAULT current_user,
    changed_at     TIMESTAMPTZ  NOT NULL DEFAULT now(),
    CONSTRAINT ck_audit_action CHECK (action IN ('INSERT','UPDATE')),
    CONSTRAINT fk_audit_alloc  FOREIGN KEY (allocation_id) REFERENCES allocations (allocation_id)
                               ON UPDATE CASCADE ON DELETE RESTRICT
);

-- INDEXES

CREATE UNIQUE INDEX IF NOT EXISTS uq_alloc_active_bed
    ON allocations (bed_id) WHERE status = 'ACTIVE';

CREATE UNIQUE INDEX IF NOT EXISTS uq_alloc_active_student
    ON allocations (student_id) WHERE status = 'ACTIVE';

CREATE INDEX IF NOT EXISTS ix_alloc_student_start
    ON allocations (student_id, start_date DESC);

CREATE INDEX IF NOT EXISTS ix_payments_alloc_date
    ON payments (allocation_id, payment_date);

CREATE INDEX IF NOT EXISTS ix_maint_room_status
    ON maintenance_requests (room_id, status);

CREATE INDEX IF NOT EXISTS ix_maint_open_by_tech
    ON maintenance_requests (assigned_to, priority)
    WHERE status IN ('OPEN','IN_PROGRESS');

CREATE INDEX IF NOT EXISTS ix_students_name
    ON students (last_name, first_name);

CREATE INDEX IF NOT EXISTS ix_rooms_type ON rooms (room_type_id);

CREATE INDEX IF NOT EXISTS ix_audit_alloc_time ON allocation_audit (allocation_id, changed_at);

COMMENT ON TABLE allocations IS 'Associative entity: which student holds which bed, when, at what rate.';
COMMENT ON COLUMN staff.password_hash IS 'Salted scrypt/PBKDF2 hash (never plain text); NULL = staff member cannot log in.';
COMMENT ON INDEX uq_alloc_active_bed IS 'Enforces one active occupant per bed; partial unique index.';