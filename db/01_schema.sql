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