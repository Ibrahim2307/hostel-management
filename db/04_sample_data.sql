-- DEMO DATA ONLY: includes demo logins with the published password demo1234. Never load it into a real deployment.
SET search_path TO hostel, public;

BEGIN;

-- STAFF (24)
INSERT INTO staff (staff_number, first_name, last_name, role, email, phone, hire_date) VALUES
('ST001','Grace',  'Mwangi',   'WARDEN',     'grace.mwangi@uni.edu',    '555-0101', '2015-08-01'),
('ST002','Thomas', 'Becker',   'WARDEN',     'thomas.becker@uni.edu',   '555-0102', '2017-01-15'),
('ST003','Aisha',  'Bello',    'WARDEN',     'aisha.bello@uni.edu',     '555-0103', '2018-07-01'),
('ST004','Peter',  'Novak',    'WARDEN',     'peter.novak@uni.edu',     '555-0104', '2012-03-01'),
('ST005','Sofia',  'Lindqvist','WARDEN',     'sofia.lindqvist@uni.edu', '555-0105', '2026-10-01'),
('ST006','Michael','Osei',     'ADMIN',      'michael.osei@uni.edu',    '555-0106', '2014-09-01'),
('ST007','Laura',  'Martin',   'ADMIN',      'laura.martin@uni.edu',    '555-0107', '2020-02-01'),
('ST008','Fatima', 'Zahra',    'ACCOUNTANT', 'fatima.zahra@uni.edu',    '555-0108', '2016-05-01'),
('ST009','David',  'Kim',      'ACCOUNTANT', 'david.kim@uni.edu',       '555-0109', '2019-11-01'),
('ST010','Elena',  'Petrova',  'ACCOUNTANT', 'elena.petrova@uni.edu',   '555-0110', '2021-06-01'),
('ST011','James',  'Carter',   'TECHNICIAN', 'james.carter@uni.edu',    '555-0111', '2013-04-01'),
('ST012','Ravi',   'Sharma',   'TECHNICIAN', 'ravi.sharma@uni.edu',     '555-0112', '2016-08-15'),
('ST013','Carlos', 'Mendes',   'TECHNICIAN', 'carlos.mendes@uni.edu',   '555-0113', '2018-01-10'),
('ST014','Nadia',  'Rahman',   'TECHNICIAN', 'nadia.rahman@uni.edu',    '555-0114', '2022-09-01'),
('ST015','Joseph', 'Achieng',  'TECHNICIAN', 'joseph.achieng@uni.edu',  '555-0115', '2026-09-15'),
('ST016','Hassan', 'Ali',      'WARDEN',     'hassan.ali@uni.edu',      '555-0116', '2016-09-01'),
('ST017','Maria',  'Santos',   'WARDEN',     'maria.santos@uni.edu',    '555-0117', '2017-09-01'),
('ST018','Kofi',   'Boateng',  'WARDEN',     'kofi.boateng@uni.edu',    '555-0118', '2018-02-01'),
('ST019','Anna',   'Kowalski', 'WARDEN',     'anna.kowalski@uni.edu',   '555-0119', '2019-09-01'),
('ST020','Ben',    'Okoro',    'WARDEN',     'ben.okoro@uni.edu',       '555-0120', '2020-01-15'),
('ST021','Julia',  'Weber',    'WARDEN',     'julia.weber@uni.edu',     '555-0121', '2021-09-01'),
('ST022','Tariq',  'Aziz',     'WARDEN',     'tariq.aziz@uni.edu',      '555-0122', '2022-08-01'),
('ST023','Clara',  'Dubois',   'WARDEN',     'clara.dubois@uni.edu',    '555-0123', '2023-09-01'),
('ST024','Musa',   'Bello',    'WARDEN',     'musa.bello@uni.edu',      '555-0124', '2024-01-10');

-- HOSTELS (15)
INSERT INTO hostels (hostel_code, hostel_name, gender_policy, address, num_floors, warden_id, opened_on)
SELECT v.code, v.name, v.policy, v.addr, v.floors, st.staff_id, v.opened::DATE
FROM (VALUES
    ('MH','Maple Hall',   'M',     '12 College Road', 3, 'ST001', '2005-09-01'),
    ('CH','Cedar Hall',   'F',     '14 College Road', 3, 'ST003', '2008-09-01'),
    ('OH','Oak House',    'MIXED', '3 Park Lane',     2, 'ST002', '2015-09-01'),
    ('BC','Birch Court',  'M',     '40 River Street', 2, 'ST004', '1998-09-01'),
    ('WL','Willow Lodge', 'F',     '42 River Street', 2, NULL,    '2019-09-01'),
    ('EL','Elm Lodge',    'M',     '5 Orchard Way',   1, 'ST016', '2010-09-01'),
    ('FH','Fir House',    'F',     '7 Orchard Way',   1, 'ST017', '2011-09-01'),
    ('HC','Hazel Court',  'MIXED', '20 Mill Lane',    1, 'ST018', '2013-09-01'),
    ('LH','Larch House',  'M',     '22 Mill Lane',    1, 'ST019', '2014-09-01'),
    ('MG','Magnolia Grove','F',    '1 Garden Row',    1, 'ST020', '2016-09-01'),
    ('PG','Poplar Grove', 'F',     '3 Garden Row',    1, 'ST021', '2017-09-01'),
    ('RH','Rowan House',  'M',     '9 Station Road',  1, 'ST022', '2018-09-01'),
    ('SH','Spruce House', 'F',     '11 Station Road', 1, 'ST023', '2020-09-01'),
    ('TC','Teak Court',   'MIXED', '30 Harbour View', 1, 'ST024', '2022-09-01'),
    ('YH','Yew House',    'M',     '32 Harbour View', 1, NULL,    '2026-09-01')
) AS v(code, name, policy, addr, floors, warden, opened)
LEFT JOIN staff st ON st.staff_number = v.warden
ORDER BY v.opened;

-- ROOM TYPES (4)
INSERT INTO room_types (type_name, capacity, monthly_fee, description) VALUES
('SINGLE', 1, 450.00, 'Private room, desk, wardrobe'),
('DOUBLE', 2, 320.00, 'Shared by two students'),
('TRIPLE', 3, 260.00, 'Shared by three students'),
('QUAD',   4, 220.00, 'Shared by four students, bunk beds');

-- ROOMS (52)
INSERT INTO rooms (hostel_id, room_type_id, room_number, floor_no, status)
SELECT h.hostel_id, rt.room_type_id, v.room_no, v.floor_no, v.status
FROM (VALUES
    ('MH','101','DOUBLE',1,'AVAILABLE'), ('MH','102','DOUBLE',1,'AVAILABLE'),
    ('MH','103','TRIPLE',1,'AVAILABLE'), ('MH','201','SINGLE',2,'AVAILABLE'),
    ('MH','202','QUAD',  2,'AVAILABLE'), ('MH','203','DOUBLE',2,'AVAILABLE'),
    ('MH','301','TRIPLE',3,'AVAILABLE'), ('MH','302','SINGLE',3,'AVAILABLE'),
    ('CH','101','DOUBLE',1,'AVAILABLE'), ('CH','102','TRIPLE',1,'AVAILABLE'),
    ('CH','103','SINGLE',1,'AVAILABLE'), ('CH','201','DOUBLE',2,'AVAILABLE'),
    ('CH','202','QUAD',  2,'AVAILABLE'), ('CH','203','DOUBLE',2,'UNDER_MAINTENANCE'),
    ('CH','301','SINGLE',3,'AVAILABLE'), ('CH','302','TRIPLE',3,'AVAILABLE'),
    ('OH','101','SINGLE',1,'AVAILABLE'), ('OH','102','SINGLE',1,'AVAILABLE'),
    ('OH','103','DOUBLE',1,'AVAILABLE'), ('OH','201','SINGLE',2,'AVAILABLE'),
    ('OH','202','DOUBLE',2,'AVAILABLE'), ('OH','203','SINGLE',2,'AVAILABLE'),
    ('BC','101','QUAD',  1,'AVAILABLE'), ('BC','102','TRIPLE',1,'AVAILABLE'),
    ('BC','201','DOUBLE',2,'AVAILABLE'), ('BC','202','DOUBLE',2,'AVAILABLE'),
    ('BC','203','SINGLE',2,'CLOSED'),
    ('WL','101','QUAD',  1,'AVAILABLE'), ('WL','102','DOUBLE',1,'AVAILABLE'),
    ('WL','201','TRIPLE',2,'AVAILABLE'), ('WL','202','DOUBLE',2,'AVAILABLE'),
    ('WL','203','SINGLE',2,'AVAILABLE'),
    ('EL','101','DOUBLE',1,'AVAILABLE'), ('EL','102','SINGLE',1,'AVAILABLE'),
    ('FH','101','DOUBLE',1,'AVAILABLE'), ('FH','102','SINGLE',1,'AVAILABLE'),
    ('HC','101','SINGLE',1,'AVAILABLE'), ('HC','102','DOUBLE',1,'AVAILABLE'),
    ('LH','101','TRIPLE',1,'AVAILABLE'), ('LH','102','SINGLE',1,'AVAILABLE'),
    ('MG','101','DOUBLE',1,'AVAILABLE'), ('MG','102','SINGLE',1,'AVAILABLE'),
    ('PG','101','QUAD',  1,'AVAILABLE'), ('PG','102','SINGLE',1,'AVAILABLE'),
    ('RH','101','DOUBLE',1,'AVAILABLE'), ('RH','102','DOUBLE',1,'AVAILABLE'),
    ('SH','101','TRIPLE',1,'AVAILABLE'), ('SH','102','SINGLE',1,'AVAILABLE'),
    ('TC','101','SINGLE',1,'AVAILABLE'), ('TC','102','DOUBLE',1,'AVAILABLE'),
    ('YH','101','DOUBLE',1,'AVAILABLE'), ('YH','102','SINGLE',1,'AVAILABLE')
) AS v(hostel, room_no, room_type, floor_no, status)
JOIN hostels h     ON h.hostel_code = v.hostel
JOIN room_types rt ON rt.type_name  = v.room_type
ORDER BY h.hostel_id, v.room_no;

-- BEDS (103)
INSERT INTO beds (room_id, bed_label)
SELECT r.room_id, chr(64 + g)
FROM rooms r
JOIN room_types rt ON rt.room_type_id = r.room_type_id
CROSS JOIN LATERAL generate_series(1, rt.capacity) AS g
ORDER BY r.room_id, g;

UPDATE beds b SET status = 'OUT_OF_SERVICE'
FROM rooms r JOIN hostels h ON h.hostel_id = r.hostel_id
WHERE b.room_id = r.room_id
  AND (h.hostel_code, r.room_number, b.bed_label) IN (('MH','202','D'), ('WL','101','D'));