-- =====================================================================
-- 2026-12-02_keanggotaan_status_pending.sql
-- Migrasi PostgreSQL (Neon):
-- 1. Menambahkan status 'pending' dan 'ditolak' pada constraint ck_kean_status
--    tanpa menghapus nilai status eksisting ('aktif', 'nonaktif', 'keluar').
-- 2. Memperbarui sp_daftar_anggota agar pendaftaran anggota baru tersimpan
--    dengan status awal 'pending' (menunggu persetujuan pengurus/admin).
-- =====================================================================

BEGIN;

ALTER TABLE keanggotaan
  DROP CONSTRAINT IF EXISTS ck_kean_status;

ALTER TABLE keanggotaan
  ADD CONSTRAINT ck_kean_status
  CHECK (status IN ('pending', 'aktif', 'nonaktif', 'keluar', 'ditolak'));

CREATE OR REPLACE PROCEDURE public.sp_daftar_anggota(
  IN    p_nim            VARCHAR(20),
  IN    p_nama           VARCHAR(150),
  IN    p_kelas          VARCHAR(20),
  IN    p_id_ukm         INT,
  IN    p_id_divisi      INT,
  IN    p_id_jabatan     INT,
  INOUT p_id_keanggotaan INT DEFAULT NULL
)
LANGUAGE plpgsql
AS $$
DECLARE
  v_status_ukm VARCHAR(10);
  v_id_mhs     INT;
BEGIN
  IF p_nim IS NULL OR p_nim !~ '^[0-9]{6,20}$' THEN
    RAISE EXCEPTION '[45002] NIM wajib diisi dan berformat angka (ambil dari API Mahasiswa)'
      USING ERRCODE = '45002';
  END IF;

  IF p_nama IS NULL OR CHAR_LENGTH(TRIM(p_nama)) = 0 THEN
    RAISE EXCEPTION '[45002] Nama mahasiswa wajib diisi'
      USING ERRCODE = '45002';
  END IF;

  SELECT status INTO v_status_ukm FROM ukm WHERE id_ukm = p_id_ukm FOR UPDATE;
  IF v_status_ukm IS NULL THEN
    RAISE EXCEPTION '[45002] UKM tidak ditemukan'
      USING ERRCODE = '45002';
  END IF;

  SELECT id_mahasiswa INTO v_id_mhs
  FROM mahasiswa_ref WHERE nim = p_nim LIMIT 1 FOR UPDATE;

  IF v_id_mhs IS NULL THEN
    SELECT id_mahasiswa INTO v_id_mhs
    FROM mahasiswa_ref
    WHERE nim IS NULL AND nama = TRIM(p_nama) AND kelas IS NOT DISTINCT FROM p_kelas
    LIMIT 1 FOR UPDATE;
  END IF;

  IF v_id_mhs IS NULL THEN
    INSERT INTO mahasiswa_ref (nim, nama, kelas, last_sync_at)
    VALUES (p_nim, TRIM(p_nama), p_kelas, CURRENT_TIMESTAMP)
    RETURNING id_mahasiswa INTO v_id_mhs;
  ELSE
    UPDATE mahasiswa_ref
    SET nim = p_nim, nama = TRIM(p_nama), kelas = p_kelas, last_sync_at = CURRENT_TIMESTAMP
    WHERE id_mahasiswa = v_id_mhs;
  END IF;

  INSERT INTO keanggotaan (id_mahasiswa, id_ukm, id_divisi, id_jabatan, status)
  VALUES (v_id_mhs, p_id_ukm, p_id_divisi, p_id_jabatan, 'pending')
  RETURNING id_keanggotaan INTO p_id_keanggotaan;
END;
$$;

COMMIT;
