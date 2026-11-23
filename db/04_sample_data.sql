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

-- STUDENTS (55)
INSERT INTO students (student_number, first_name, last_name, gender, date_of_birth, email, phone,
                      programme, year_of_study, status) VALUES
('S1001','Daniel', 'Okafor',   'M','2003-04-12','daniel.okafor@student.uni.edu',  '555-1001','Computer Science',        4,'ACTIVE'),
('S1002','Luca',   'Rossi',    'M','2003-08-30','luca.rossi@student.uni.edu',     '555-1002','Civil Engineering',       4,'ACTIVE'),
('S1003','Arjun',  'Mehta',    'M','2004-01-15','arjun.mehta@student.uni.edu',    '555-1003','Data Science',            3,'ACTIVE'),
('S1004','Mateo',  'Fernandez','M','2004-06-02','mateo.fernandez@student.uni.edu','555-1004','Business Administration', 3,'ACTIVE'),
('S1005','Kwame',  'Mensah',   'M','2004-11-21','kwame.mensah@student.uni.edu',   '555-1005','Mechanical Engineering',  3,'ACTIVE'),
('S1006','Ethan',  'Walker',   'M','2005-03-09','ethan.walker@student.uni.edu',   '555-1006','Economics',               2,'ACTIVE'),
('S1007','Hiroshi','Tanaka',   'M','2005-07-17','hiroshi.tanaka@student.uni.edu', '555-1007','Architecture',            2,'ACTIVE'),
('S1008','Omar',   'Haddad',   'M','2005-02-25','omar.haddad@student.uni.edu',    '555-1008','Medicine',                2,'ACTIVE'),
('S1009','Samuel', 'Njoroge',  'M','2005-10-05','samuel.njoroge@student.uni.edu', '555-1009','Law',                     2,'ACTIVE'),
('S1010','Lukas',  'Schmidt',  'M','2006-05-14','lukas.schmidt@student.uni.edu',  '555-1010','Computer Science',        1,'ACTIVE'),
('S1011','Wei',    'Chen',     'M','2006-09-28','wei.chen@student.uni.edu',       '555-1011','Data Science',            1,'ACTIVE'),
('S1012','Ibrahim','Diallo',   'M','2006-01-19','ibrahim.diallo@student.uni.edu', '555-1012','Civil Engineering',       1,'ACTIVE'),
('S1013','Noah',   'Johnson',  'M','2006-12-03','noah.johnson@student.uni.edu',   '555-1013','Nursing',                 1,'ACTIVE'),
('S1014','Rafael', 'Costa',    'M','2006-03-22','rafael.costa@student.uni.edu',   '555-1014','Economics',               1,'ACTIVE'),
('S1015','Ali',    'Hassan',   'M','2005-08-11','ali.hassan@student.uni.edu',     '555-1015','Mechanical Engineering',  2,'ACTIVE'),
('S1016','Jonas',  'Berg',     'M','2001-06-30','jonas.berg@student.uni.edu',     '555-1016','MSc Data Science',        5,'ACTIVE'),
('S1017','Marco',  'Bianchi',  'M','2006-07-07','marco.bianchi@student.uni.edu',  '555-1017','Architecture',            1,'ACTIVE'),
('S1018','Yusuf',  'Kaya',     'M','2006-02-14','yusuf.kaya@student.uni.edu',     '555-1018','Law',                     1,'ACTIVE'),
('S1019','George', 'Adams',    'M','2002-09-09','george.adams@student.uni.edu',   '555-1019','Business Administration', 4,'GRADUATED'),
('S1020','Victor', 'Petrov',   'M','2004-04-04','victor.petrov@student.uni.edu',  '555-1020','Economics',               3,'SUSPENDED'),
('S1021','Amara',  'Nwosu',    'F','2003-05-20','amara.nwosu@student.uni.edu',    '555-1021','Medicine',                4,'ACTIVE'),
('S1022','Sofia',  'Garcia',   'F','2003-12-01','sofia.garcia@student.uni.edu',   '555-1022','Law',                     4,'ACTIVE'),
('S1023','Priya',  'Sharma',   'F','2004-03-11','priya.sharma@student.uni.edu',   '555-1023','Computer Science',        3,'ACTIVE'),
('S1024','Emma',   'Thompson', 'F','2004-08-08','emma.thompson@student.uni.edu',  '555-1024','Nursing',                 3,'ACTIVE'),
('S1025','Yuki',   'Sato',     'F','2004-10-30','yuki.sato@student.uni.edu',      '555-1025','Architecture',            3,'ACTIVE'),
('S1026','Fatima', 'Al-Sayed', 'F','2005-01-27','fatima.alsayed@student.uni.edu', '555-1026','Data Science',            2,'ACTIVE'),
('S1027','Grace',  'Wanjiru',  'F','2005-06-16','grace.wanjiru@student.uni.edu',  '555-1027','Economics',               2,'ACTIVE'),
('S1028','Chloe',  'Martin',   'F','2005-09-03','chloe.martin@student.uni.edu',   '555-1028','Business Administration', 2,'ACTIVE'),
('S1029','Leila',  'Karimi',   'F','2005-11-25','leila.karimi@student.uni.edu',   '555-1029','Civil Engineering',       2,'ACTIVE'),
('S1030','Hannah', 'Muller',   'F','2006-02-02','hannah.muller@student.uni.edu',  '555-1030','Medicine',                1,'ACTIVE'),
('S1031','Ana',    'Silva',    'F','2004-07-19','ana.silva@student.uni.edu',      '555-1031','Law',                     3,'ACTIVE'),
('S1032','Mei',    'Lin',      'F','2006-04-23','mei.lin@student.uni.edu',        '555-1032','Computer Science',        1,'ACTIVE'),
('S1033','Zara',   'Ahmed',    'F','2006-08-15','zara.ahmed@student.uni.edu',     '555-1033','Nursing',                 1,'ACTIVE'),
('S1034','Olivia', 'Brown',    'F','2006-10-10','olivia.brown@student.uni.edu',   '555-1034','Mechanical Engineering',  1,'ACTIVE'),
('S1035','Nia',    'Adeyemi',  'F','2006-01-05','nia.adeyemi@student.uni.edu',    '555-1035','Economics',               1,'ACTIVE'),
('S1036','Ingrid', 'Larsen',   'F','2000-12-12','ingrid.larsen@student.uni.edu',  '555-1036','MSc Public Health',       5,'ACTIVE'),
('S1037','Aisha',  'Mohammed', 'F','2006-03-30','aisha.mohammed@student.uni.edu', '555-1037','Architecture',            1,'ACTIVE'),
('S1038','Camila', 'Reyes',    'F','2006-06-21','camila.reyes@student.uni.edu',   '555-1038','Data Science',            1,'ACTIVE'),
('S1039','Sarah',  'Cohen',    'F','2002-11-17','sarah.cohen@student.uni.edu',    '555-1039','Medicine',                5,'GRADUATED'),
('S1040','Lena',   'Fischer',  'F','2006-09-09','lena.fischer@student.uni.edu',   '555-1040','Business Administration', 1,'ACTIVE'),
('S1101','Adam',   'Novak',    'M','2005-02-11','adam.novak@student.uni.edu',     '555-1101','Physics',                 2,'ACTIVE'),
('S1102','Kenji',  'Watanabe', 'M','2004-07-23','kenji.watanabe@student.uni.edu', '555-1102','Mathematics',             3,'ACTIVE'),
('S1103','Pedro',  'Alves',    'M','2003-10-02','pedro.alves@student.uni.edu',    '555-1103','Chemistry',               4,'ACTIVE'),
('S1104','Freya',  'Hansen',   'F','2005-05-18','freya.hansen@student.uni.edu',   '555-1104','Psychology',              2,'ACTIVE'),
('S1105','Rosa',   'Moreno',   'F','2006-01-29','rosa.moreno@student.uni.edu',    '555-1105','Physics',                 1,'ACTIVE'),
('S1106','Elias',  'Haddad',   'M','2001-03-14','elias.haddad@student.uni.edu',   '555-1106','MSc Engineering',         5,'ACTIVE'),
('S1107','Naomi',  'Clarke',   'F','2000-08-08','naomi.clarke@student.uni.edu',   '555-1107','MSc Economics',           5,'ACTIVE'),
('S1108','Tomas',  'Horvat',   'M','2006-11-30','tomas.horvat@student.uni.edu',   '555-1108','Mathematics',             1,'ACTIVE'),
('S1109','Ayesha', 'Khan',     'F','2005-04-04','ayesha.khan@student.uni.edu',    '555-1109','Pharmacy',                2,'ACTIVE'),
('S1110','Julia',  'Nowak',    'F','2004-12-12','julia.nowak@student.uni.edu',    '555-1110','Psychology',              3,'ACTIVE'),
('S1111','Esther', 'Mwangi',   'F','2003-06-06','esther.mwangi@student.uni.edu',  '555-1111','Pharmacy',                4,'ACTIVE'),
('S1112','Linh',   'Nguyen',   'F','2006-02-20','linh.nguyen@student.uni.edu',    '555-1112','Chemistry',               1,'ACTIVE'),
('S1113','Oscar',  'Lindgren', 'M','2005-09-15','oscar.lindgren@student.uni.edu', '555-1113','History',                 2,'ACTIVE'),
('S1114','Maya',   'Patel',    'F','2006-05-25','maya.patel@student.uni.edu',     '555-1114','History',                 1,'ACTIVE'),
('S1115','Ines',   'Duarte',   'F','2006-07-01','ines.duarte@student.uni.edu',    '555-1115','Mathematics',             1,'ACTIVE');

-- ALLOCATIONS (61)
INSERT INTO allocations (student_id, bed_id, allocated_by, start_date, end_date,
                         actual_checkout_date, monthly_rate, status)
SELECT s.student_id, b.bed_id, st.staff_id, v.start_d::DATE, v.end_d::DATE,
       v.checkout::DATE, v.rate::NUMERIC, v.status
FROM (VALUES
    ('S1001','MH','101','A','ST001','2026-02-01','2026-06-30','2026-06-30', 300, 'COMPLETED'),
    ('S1003','BC','102','A','ST004','2026-02-01','2026-06-30','2026-06-30', 250, 'COMPLETED'),
    ('S1005','MH','203','A','ST001','2026-02-01','2026-06-30','2026-06-30', 300, 'COMPLETED'),
    ('S1011','BC','101','A','ST004','2026-02-01','2026-06-30','2026-06-30', 210, 'COMPLETED'),
    ('S1019','MH','302','A','ST001','2026-02-01','2026-06-30','2026-06-30', 430, 'COMPLETED'),
    ('S1021','CH','101','A','ST003','2026-02-01','2026-06-30','2026-06-30', 300, 'COMPLETED'),
    ('S1023','WL','102','A','ST007','2026-02-01','2026-06-30','2026-06-30', 300, 'COMPLETED'),
    ('S1027','CH','202','A','ST003','2026-02-01','2026-06-30','2026-06-30', 210, 'COMPLETED'),
    ('S1031','WL','201','B','ST007','2026-02-01','2026-06-30','2026-04-15', 250, 'COMPLETED'),
    ('S1039','CH','301','A','ST003','2026-02-01','2026-06-30','2026-06-30', 430, 'COMPLETED'),
    ('S1016','OH','202','A','ST002','2026-02-01','2026-06-30','2026-06-30', 300, 'COMPLETED'),
    ('S1036','WL','203','A','ST007','2026-02-01','2026-06-30','2026-06-30', 430, 'COMPLETED'),
    ('S1037','CH','301','A','ST003','2026-09-01','2027-01-31', NULL,       450, 'CANCELLED'),
    ('S1017','BC','202','A','ST004','2026-09-01','2027-01-31', NULL,       320, 'CANCELLED'),
    ('S1001','MH','101','A','ST001','2026-09-01','2027-01-31', NULL, NULL, 'ACTIVE'),
    ('S1002','MH','101','B','ST001','2026-09-01','2027-01-31', NULL, NULL, 'ACTIVE'),
    ('S1003','MH','102','A','ST001','2026-09-01','2027-01-31', NULL, NULL, 'ACTIVE'),
    ('S1004','MH','103','A','ST001','2026-09-01','2027-01-31', NULL, NULL, 'ACTIVE'),
    ('S1005','MH','103','B','ST001','2026-09-01','2027-01-31', NULL, NULL, 'ACTIVE'),
    ('S1006','MH','103','C','ST001','2026-09-01','2027-01-31', NULL, NULL, 'ACTIVE'),
    ('S1007','MH','201','A','ST001','2026-09-01','2027-01-31', NULL, NULL, 'ACTIVE'),
    ('S1008','MH','202','A','ST001','2026-09-01','2027-01-31', NULL, NULL, 'ACTIVE'),
    ('S1009','MH','202','B','ST001','2026-09-01','2027-01-31', NULL, NULL, 'ACTIVE'),
    ('S1010','MH','301','A','ST001','2026-09-01','2027-01-31', NULL, NULL, 'ACTIVE'),
    ('S1011','BC','101','A','ST004','2026-09-01','2027-01-31', NULL, NULL, 'ACTIVE'),
    ('S1012','BC','101','B','ST004','2026-09-01','2027-01-31', NULL, NULL, 'ACTIVE'),
    ('S1013','BC','101','C','ST004','2026-09-01','2027-01-31', NULL, NULL, 'ACTIVE'),
    ('S1014','BC','101','D','ST004','2026-09-01','2027-01-31', NULL, NULL, 'ACTIVE'),
    ('S1015','BC','201','A','ST004','2026-09-01','2027-01-31', NULL, NULL, 'ACTIVE'),
    ('S1016','OH','202','A','ST002','2026-09-01','2027-01-31', NULL, NULL, 'ACTIVE'),
    ('S1021','CH','101','A','ST003','2026-09-01','2027-01-31', NULL, NULL, 'ACTIVE'),
    ('S1022','CH','101','B','ST003','2026-09-01','2027-01-31', NULL, NULL, 'ACTIVE'),
    ('S1023','CH','102','A','ST003','2026-09-01','2027-01-31', NULL, NULL, 'ACTIVE'),
    ('S1024','CH','102','B','ST003','2026-09-01','2027-01-31', NULL, NULL, 'ACTIVE'),
    ('S1025','CH','103','A','ST003','2026-09-01','2027-01-31', NULL, NULL, 'ACTIVE'),
    ('S1026','CH','201','A','ST003','2026-09-01','2027-01-31', NULL, NULL, 'ACTIVE'),
    ('S1027','CH','202','A','ST003','2026-09-01','2027-01-31', NULL, NULL, 'ACTIVE'),
    ('S1028','CH','202','B','ST003','2026-09-01','2027-01-31', NULL, NULL, 'ACTIVE'),
    ('S1029','CH','202','C','ST003','2026-09-01','2027-01-31', NULL, NULL, 'ACTIVE'),
    ('S1030','CH','202','D','ST003','2026-09-01','2027-01-31', NULL, NULL, 'ACTIVE'),
    ('S1031','CH','302','A','ST003','2026-09-01','2027-01-31', NULL, NULL, 'ACTIVE'),
    ('S1032','WL','101','A','ST007','2026-09-01','2027-01-31', NULL, NULL, 'ACTIVE'),
    ('S1033','WL','101','B','ST007','2026-09-01','2027-01-31', NULL, NULL, 'ACTIVE'),
    ('S1034','WL','101','C','ST007','2026-09-01','2027-01-31', NULL, NULL, 'ACTIVE'),
    ('S1035','WL','201','A','ST007','2026-09-01','2027-01-31', NULL, NULL, 'ACTIVE'),
    ('S1036','OH','103','A','ST002','2026-09-01','2027-01-31', NULL, NULL, 'ACTIVE'),
    ('S1101','EL','101','A','ST016','2026-09-01','2027-01-31', NULL, NULL, 'ACTIVE'),
    ('S1102','EL','101','B','ST016','2026-09-01','2027-01-31', NULL, NULL, 'ACTIVE'),
    ('S1103','EL','102','A','ST016','2026-09-01','2027-01-31', NULL, NULL, 'ACTIVE'),
    ('S1104','FH','101','A','ST017','2026-09-01','2027-01-31', NULL, NULL, 'ACTIVE'),
    ('S1105','FH','101','B','ST017','2026-09-01','2027-01-31', NULL, NULL, 'ACTIVE'),
    ('S1106','HC','101','A','ST018','2026-09-01','2027-01-31', NULL, NULL, 'ACTIVE'),
    ('S1107','HC','102','A','ST018','2026-09-01','2027-01-31', NULL, NULL, 'ACTIVE'),
    ('S1108','LH','101','A','ST019','2026-09-01','2027-01-31', NULL, NULL, 'ACTIVE'),
    ('S1109','MG','101','A','ST020','2026-09-01','2027-01-31', NULL, NULL, 'ACTIVE'),
    ('S1110','MG','101','B','ST020','2026-09-01','2027-01-31', NULL, NULL, 'ACTIVE'),
    ('S1111','MG','102','A','ST020','2026-09-01','2027-01-31', NULL, NULL, 'ACTIVE'),
    ('S1112','PG','102','A','ST021','2026-09-01','2027-01-31', NULL, NULL, 'ACTIVE'),
    ('S1113','RH','101','A','ST022','2026-09-01','2027-01-31', NULL, NULL, 'ACTIVE'),
    ('S1114','SH','101','A','ST023','2026-09-01','2027-01-31', NULL, NULL, 'ACTIVE'),
    ('S1115','SH','101','B','ST023','2026-09-01','2027-01-31', NULL, NULL, 'ACTIVE')
) AS v(student_no, hostel, room_no, bed, staff_no, start_d, end_d, checkout, rate, status)
JOIN students s ON s.student_number = v.student_no
JOIN hostels h  ON h.hostel_code    = v.hostel
JOIN rooms r    ON r.hostel_id      = h.hostel_id AND r.room_number = v.room_no
JOIN beds b     ON b.room_id        = r.room_id   AND b.bed_label   = v.bed
JOIN staff st   ON st.staff_number  = v.staff_no
ORDER BY v.start_d, v.status DESC, v.student_no;