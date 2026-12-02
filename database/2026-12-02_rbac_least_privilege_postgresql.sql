-- =====================================================================
-- 2026-12-02_rbac_least_privilege_postgresql.sql
-- Konfigurasi User PostgreSQL Least-Privilege (Neon) - Rubrik K2
-- Kelompok 1 - Web API Organisasi Mahasiswa (MDCS)
--
-- PENTING:
-- Ganti <PASSWORD_WEB> dan <PASSWORD_MOBILE> saat eksekusi manual.
-- JANGAN PERNAH menyimpan atau meng-commit password asli ke Git!
-- =====================================================================

-- 1. Buat role jika belum ada, atau perbarui passwordnya
DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'ormawa_api_web') THEN
    CREATE ROLE ormawa_api_web WITH LOGIN NOCREATEDB NOCREATEROLE PASSWORD '<PASSWORD_WEB>';
  ELSE
    ALTER ROLE ormawa_api_web WITH LOGIN PASSWORD '<PASSWORD_WEB>';
  END IF;

  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'ormawa_api_mobile') THEN
    CREATE ROLE ormawa_api_mobile WITH LOGIN NOCREATEDB NOCREATEROLE PASSWORD '<PASSWORD_MOBILE>';
  ELSE
    ALTER ROLE ormawa_api_mobile WITH LOGIN PASSWORD '<PASSWORD_MOBILE>';
  END IF;
END
$$;

BEGIN;

-- 2. Cabut hak berlebih bawaan PostgreSQL dari PUBLIC (cegah DDL & eksekusi routine sembarangan)
REVOKE CREATE ON SCHEMA public FROM PUBLIC;
REVOKE EXECUTE ON ALL ROUTINES IN SCHEMA public FROM PUBLIC;

-- 3. Bersihkan grant lama kedua role sebelum menerapkan least-privilege secara eksplisit
REVOKE ALL ON DATABASE neondb FROM ormawa_api_web, ormawa_api_mobile;
REVOKE ALL ON SCHEMA public FROM ormawa_api_web, ormawa_api_mobile;
REVOKE ALL ON ALL TABLES IN SCHEMA public FROM ormawa_api_web, ormawa_api_mobile;
REVOKE ALL ON ALL SEQUENCES IN SCHEMA public FROM ormawa_api_web, ormawa_api_mobile;
REVOKE ALL ON ALL ROUTINES IN SCHEMA public FROM ormawa_api_web, ormawa_api_mobile;

-- 4. Pastikan trigger audit berjalan SECURITY DEFINER (agar log_audit tamper-proof)
--    dan mencatat SESSION_USER (ormawa_api_web / ormawa_api_mobile)
CREATE OR REPLACE FUNCTION public.fn_keanggotaan_audit() RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF TG_OP = 'INSERT' THEN
    INSERT INTO log_audit (tabel, aksi, id_record, data_lama, data_baru, db_user)
    VALUES ('keanggotaan', 'INSERT', NEW.id_keanggotaan, NULL,
            jsonb_build_object('id_mahasiswa', NEW.id_mahasiswa, 'id_ukm', NEW.id_ukm,
                               'id_divisi', NEW.id_divisi, 'id_jabatan', NEW.id_jabatan,
                               'status', NEW.status),
            SESSION_USER);
    RETURN NEW;
  ELSIF TG_OP = 'UPDATE' THEN
    INSERT INTO log_audit (tabel, aksi, id_record, data_lama, data_baru, db_user)
    VALUES ('keanggotaan', 'UPDATE', NEW.id_keanggotaan,
            jsonb_build_object('id_divisi', OLD.id_divisi, 'id_jabatan', OLD.id_jabatan,
                               'status', OLD.status),
            jsonb_build_object('id_divisi', NEW.id_divisi, 'id_jabatan', NEW.id_jabatan,
                               'status', NEW.status),
            SESSION_USER);
    RETURN NEW;
  ELSIF TG_OP = 'DELETE' THEN
    INSERT INTO log_audit (tabel, aksi, id_record, data_lama, data_baru, db_user)
    VALUES ('keanggotaan', 'DELETE', OLD.id_keanggotaan,
            jsonb_build_object('id_mahasiswa', OLD.id_mahasiswa, 'id_ukm', OLD.id_ukm,
                               'id_divisi', OLD.id_divisi, 'id_jabatan', OLD.id_jabatan,
                               'status', OLD.status),
            NULL, SESSION_USER);
    RETURN OLD;
  END IF;
  RETURN NULL;
END;
$$;

-- 5. Stored procedures sebagai SECURITY DEFINER + pinned search_path
--    agar ormawa_api_mobile dapat mendaftar/keluar lewat SP tanpa grant INSERT/UPDATE langsung ke tabel
ALTER PROCEDURE public.sp_daftar_anggota(VARCHAR, VARCHAR, VARCHAR, INT, INT, INT, INT)
  SECURITY DEFINER SET search_path = public;
ALTER PROCEDURE public.sp_keluar_ukm(INT, INT)
  SECURITY DEFINER SET search_path = public;
ALTER PROCEDURE public.sp_update_keanggotaan(INT, INT, INT, VARCHAR, INT)
  SECURITY DEFINER SET search_path = public;
ALTER PROCEDURE public.sp_sinkron_mahasiswa(INT, VARCHAR, VARCHAR, VARCHAR)
  SECURITY DEFINER SET search_path = public;

-- 6. Akses koneksi & schema (hanya USAGE, TANPA CREATE / DDL)
GRANT CONNECT ON DATABASE neondb TO ormawa_api_web, ormawa_api_mobile;
GRANT USAGE ON SCHEMA public TO ormawa_api_web, ormawa_api_mobile;

-- =====================================================================
-- 7. HAK AKSES ormawa_api_web (App Web / Admin / Pengurus / Auth register & users)
--    - CRUD tabel operasional & referensi
--    - users: SELECT, INSERT, UPDATE (TANPA DELETE)
--    - log_audit: SELECT saja (read-only)
--    - Tanpa DDL (CREATE/DROP/ALTER/TRUNCATE)
-- =====================================================================
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE
  kategori_ukm,
  ukm,
  divisi,
  jabatan,
  mahasiswa_ref,
  keanggotaan,
  kegiatan
TO ormawa_api_web;

GRANT SELECT, INSERT, UPDATE ON TABLE users TO ormawa_api_web;
GRANT SELECT ON TABLE log_audit TO ormawa_api_web;

GRANT SELECT ON TABLE
  v_anggota_ukm,
  v_ringkasan_ukm,
  v_pengurus_ukm,
  v_mahasiswa_belum_sinkron
TO ormawa_api_web;

GRANT USAGE, SELECT ON SEQUENCE
  kategori_ukm_id_kategori_seq,
  ukm_id_ukm_seq,
  divisi_id_divisi_seq,
  jabatan_id_jabatan_seq,
  mahasiswa_ref_id_mahasiswa_seq,
  keanggotaan_id_keanggotaan_seq,
  kegiatan_id_kegiatan_seq,
  users_id_user_seq
TO ormawa_api_web;

GRANT EXECUTE ON PROCEDURE sp_daftar_anggota(VARCHAR, VARCHAR, VARCHAR, INT, INT, INT, INT) TO ormawa_api_web;
GRANT EXECUTE ON PROCEDURE sp_update_keanggotaan(INT, INT, INT, VARCHAR, INT) TO ormawa_api_web;
GRANT EXECUTE ON PROCEDURE sp_keluar_ukm(INT, INT) TO ormawa_api_web;
GRANT EXECUTE ON PROCEDURE sp_sinkron_mahasiswa(INT, VARCHAR, VARCHAR, VARCHAR) TO ormawa_api_web;

-- =====================================================================
-- 8. HAK AKSES ormawa_api_mobile (App Mobile / Mahasiswa & Default Login)
--    - Hanya SELECT pada tabel publik & view
--    - Login terbatas: SELECT kolom auth & UPDATE last_login_at pada users
--    - Daftar/keluar UKM HANYA melalui sp_daftar_anggota & sp_keluar_ukm
--    - Tidak punya akses ke log_audit, mahasiswa_ref, sp_update_keanggotaan,
--      maupun INSERT/UPDATE/DELETE langsung pada tabel manapun
-- =====================================================================
GRANT SELECT ON TABLE
  kategori_ukm,
  ukm,
  divisi,
  jabatan,
  kegiatan
TO ormawa_api_mobile;

GRANT SELECT ON TABLE
  v_anggota_ukm,
  v_ringkasan_ukm,
  v_pengurus_ukm
TO ormawa_api_mobile;

GRANT SELECT (id_user, username, password_hash, role, id_mahasiswa, id_ukm, is_active)
  ON TABLE users TO ormawa_api_mobile;
GRANT UPDATE (last_login_at)
  ON TABLE users TO ormawa_api_mobile;

GRANT EXECUTE ON PROCEDURE sp_daftar_anggota(VARCHAR, VARCHAR, VARCHAR, INT, INT, INT, INT) TO ormawa_api_mobile;
GRANT EXECUTE ON PROCEDURE sp_keluar_ukm(INT, INT) TO ormawa_api_mobile;

COMMIT;
