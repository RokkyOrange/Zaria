-- Шифрование телефона и учет импорта SQL. Скрипт можно выполнить повторно.
-- Рабочую базу не пересоздает.

CREATE OR REPLACE FUNCTION seal_phone(p_plain text)
RETURNS text
LANGUAGE sql
VOLATILE
AS $$
    SELECT CASE
        WHEN p_plain IS NULL OR left(p_plain, 4) = 'enc:' THEN p_plain
        ELSE 'enc:' || encode(pgp_sym_encrypt(p_plain, 'Zarya-field-2026', 'cipher-algo=aes256'), 'base64')
    END;
$$;

CREATE OR REPLACE FUNCTION open_phone(p_stored text)
RETURNS text
LANGUAGE plpgsql
STABLE
AS $$
BEGIN
    IF p_stored IS NULL OR left(p_stored, 4) <> 'enc:' THEN
        RETURN p_stored;
    END IF;
    RETURN pgp_sym_decrypt(decode(substr(p_stored, 5), 'base64'), 'Zarya-field-2026');
EXCEPTION
    WHEN OTHERS THEN
        RETURN NULL;
END;
$$;

CREATE OR REPLACE FUNCTION seal_patient_phone()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    NEW.phone := seal_phone(NEW.phone);
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS patients_seal_phone ON patients;
CREATE TRIGGER patients_seal_phone
BEFORE INSERT OR UPDATE OF phone ON patients
FOR EACH ROW EXECUTE FUNCTION seal_patient_phone();

UPDATE patients
SET phone = phone
WHERE phone IS NOT NULL
  AND left(phone, 4) <> 'enc:';

CREATE OR REPLACE PROCEDURE record_sql_import(p_file_name text, p_target text)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    PERFORM assert_role('admin_db');
    IF p_target IS DISTINCT FROM 'zarya_restore' THEN
        RAISE EXCEPTION 'Импорт SQL разрешен только в базу zarya_restore';
    END IF;
    INSERT INTO backup_records (created_by, file_name, note)
    VALUES (app_user_id(), p_file_name, 'импорт SQL в zarya_restore');
END;
$$;

GRANT EXECUTE ON FUNCTION open_phone(text) TO zarya_admin_db, zarya_doctor, zarya_head, zarya_patient, zarya_reception;
GRANT EXECUTE ON PROCEDURE record_sql_import(text, text) TO zarya_admin_db;
REVOKE ALL ON PROCEDURE record_sql_import(text, text) FROM PUBLIC;
