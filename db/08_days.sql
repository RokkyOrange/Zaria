-- Окна и смены на 15, 16 и 17 декабря 2026. Повторный запуск ничего не дублирует.

UPDATE beds b
SET status = 'sanitation'
FROM wards w
WHERE w.id = b.ward_id
  AND w.number = '401'
  AND b.number = '1'
  AND b.status = 'free'
  AND NOT EXISTS (SELECT 1 FROM beds WHERE status = 'sanitation');

INSERT INTO shifts (staff_id, department_id, starts_at, ends_at)
SELECT s.id, d.id,
       (v.day + v.start_at::time) AT TIME ZONE 'Europe/Moscow',
       (v.day + v.end_at::time) AT TIME ZONE 'Europe/Moscow'
FROM (VALUES
    (DATE '2026-12-15', 'smirnova', 'Женская консультация', '08:00', '14:00'),
    (DATE '2026-12-15', 'smirnova', 'Родильное отделение', '14:00', '20:00'),
    (DATE '2026-12-15', 'kuznetsova', 'Отделение патологии беременности', '08:00', '20:00'),
    (DATE '2026-12-15', 'belova', 'Женская консультация', '08:00', '20:00'),
    (DATE '2026-12-16', 'smirnova', 'Женская консультация', '08:00', '14:00'),
    (DATE '2026-12-16', 'smirnova', 'Родильное отделение', '14:00', '20:00'),
    (DATE '2026-12-16', 'kuznetsova', 'Отделение патологии беременности', '08:00', '20:00'),
    (DATE '2026-12-16', 'belova', 'Женская консультация', '08:00', '20:00'),
    (DATE '2026-12-17', 'smirnova', 'Женская консультация', '08:00', '14:00'),
    (DATE '2026-12-17', 'smirnova', 'Родильное отделение', '14:00', '20:00'),
    (DATE '2026-12-17', 'kuznetsova', 'Отделение патологии беременности', '08:00', '20:00'),
    (DATE '2026-12-17', 'belova', 'Женская консультация', '08:00', '20:00')
) AS v(day, login, department_name, start_at, end_at)
JOIN users u ON u.login = v.login
JOIN staff s ON s.user_id = u.id
JOIN departments d ON d.name = v.department_name
WHERE NOT EXISTS (
    SELECT 1 FROM shifts sh
    WHERE sh.staff_id = s.id
      AND sh.department_id = d.id
      AND sh.starts_at = (v.day + v.start_at::time) AT TIME ZONE 'Europe/Moscow'
);

INSERT INTO appointments (doctor_id, room_id, starts_at, duration_min, status)
SELECT s.id, rm.id,
       (v.day + v.start_at::time) AT TIME ZONE 'Europe/Moscow',
       20,
       'free'
FROM (VALUES
    (DATE '2026-12-15', '10:00'),
    (DATE '2026-12-15', '10:20'),
    (DATE '2026-12-15', '10:40'),
    (DATE '2026-12-15', '16:00'),
    (DATE '2026-12-15', '16:20'),
    (DATE '2026-12-15', '16:40'),
    (DATE '2026-12-15', '18:00'),
    (DATE '2026-12-15', '18:20'),
    (DATE '2026-12-15', '18:40'),
    (DATE '2026-12-16', '10:00'),
    (DATE '2026-12-16', '10:20'),
    (DATE '2026-12-16', '10:40'),
    (DATE '2026-12-16', '16:00'),
    (DATE '2026-12-16', '16:20'),
    (DATE '2026-12-16', '16:40'),
    (DATE '2026-12-16', '18:00'),
    (DATE '2026-12-16', '18:20'),
    (DATE '2026-12-16', '18:40'),
    (DATE '2026-12-17', '10:00'),
    (DATE '2026-12-17', '10:20'),
    (DATE '2026-12-17', '10:40'),
    (DATE '2026-12-17', '16:00'),
    (DATE '2026-12-17', '16:20'),
    (DATE '2026-12-17', '16:40'),
    (DATE '2026-12-17', '18:00'),
    (DATE '2026-12-17', '18:20'),
    (DATE '2026-12-17', '18:40')
) AS v(day, start_at)
JOIN users u ON u.login = 'smirnova'
JOIN staff s ON s.user_id = u.id
JOIN rooms rm ON rm.number = '12'
WHERE NOT EXISTS (
    SELECT 1 FROM appointments a
    WHERE a.doctor_id = s.id
      AND a.starts_at = (v.day + v.start_at::time) AT TIME ZONE 'Europe/Moscow'
      AND a.status <> 'cancelled'
);

INSERT INTO appointments (doctor_id, room_id, patient_id, starts_at, duration_min, status)
SELECT s.id, rm.id, p.id,
       (v.day + v.start_at::time) AT TIME ZONE 'Europe/Moscow',
       20,
       'booked'
FROM (VALUES
    (DATE '2026-12-15', '11:00'),
    (DATE '2026-12-15', '17:00'),
    (DATE '2026-12-16', '11:00'),
    (DATE '2026-12-16', '17:00'),
    (DATE '2026-12-17', '11:00'),
    (DATE '2026-12-17', '17:00')
) AS v(day, start_at)
JOIN users u ON u.login = 'smirnova'
JOIN staff s ON s.user_id = u.id
JOIN rooms rm ON rm.number = '12'
JOIN patients p ON p.user_id = (SELECT id FROM users WHERE login = 'morozova')
WHERE NOT EXISTS (
    SELECT 1 FROM appointments a
    WHERE a.doctor_id = s.id
      AND a.starts_at = (v.day + v.start_at::time) AT TIME ZONE 'Europe/Moscow'
      AND a.status <> 'cancelled'
);
