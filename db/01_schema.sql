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