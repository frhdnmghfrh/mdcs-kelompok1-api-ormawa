-- =====================================================================
-- 2026-12-02_keanggotaan_satu_ormawa_aktif.sql
-- Migrasi PostgreSQL (Neon) - Aturan Bisnis:
-- 1 mahasiswa maksimal berstatus 'aktif' di 1 Ormawa sekaligus.
--
-- 1. Merapikan 5 baris keanggotaan eksisting yang sebelumnya ganda aktif.
-- 2. Membuat partial unique index uq_kean_satu_ormawa_aktif pada
--    keanggotaan (id_mahasiswa) WHERE status = 'aktif'.
-- =====================================================================

BEGIN;

-- 1. Perapian 5 data eksisting dengan >1 status 'aktif' per id_mahasiswa
-- id_mahasiswa=3 (Abel Prayer Lubis): pertahankan 228 (HMPS) aktif, ubah 190 (UKM Multimedia - Calon Anggota) ke pending
UPDATE keanggotaan SET status = 'pending'  WHERE id_keanggotaan = 190 AND id_mahasiswa = 3  AND status = 'aktif';

-- id_mahasiswa=21 (PUTRI MASHITA NURIYADI): pertahankan 215 (HMPS) aktif, ubah 192 (UKM Karate) ke nonaktif
UPDATE keanggotaan SET status = 'nonaktif' WHERE id_keanggotaan = 192 AND id_mahasiswa = 21 AND status = 'aktif';

-- id_mahasiswa=23 (HAZIQ AL FAREZA): pertahankan 187 (UKM KMK - Wakil Koordinator) aktif, ubah 261 (DPM - Calon Anggota) ke pending
UPDATE keanggotaan SET status = 'pending'  WHERE id_keanggotaan = 261 AND id_mahasiswa = 23 AND status = 'aktif';

-- id_mahasiswa=24 (ENJELINA MERICI SITANGGANG): pertahankan 262 (DPM) aktif, ubah 224 (HMPS) ke nonaktif
UPDATE keanggotaan SET status = 'nonaktif' WHERE id_keanggotaan = 224 AND id_mahasiswa = 24 AND status = 'aktif';

-- id_mahasiswa=25 (NUR AFIQAH AZZAHARA GINTING): pertahankan 263 (DPM - Ketua Umum) aktif, ubah 191 (HMPS - Bendahara 1) ke nonaktif
UPDATE keanggotaan SET status = 'nonaktif' WHERE id_keanggotaan = 191 AND id_mahasiswa = 25 AND status = 'aktif';

-- id_mahasiswa=35: pertahankan 232 (UKM Islam / Divisi MAI - Anggota) aktif, ubah 189 (UKM Multimedia - Calon Anggota) ke pending
UPDATE keanggotaan SET status = 'pending'  WHERE id_keanggotaan = 189 AND id_mahasiswa = 35 AND status = 'aktif';

-- 2. Partial unique index: 1 mahasiswa hanya boleh memiliki 1 baris status = 'aktif'
CREATE UNIQUE INDEX IF NOT EXISTS uq_kean_satu_ormawa_aktif
ON keanggotaan (id_mahasiswa)
WHERE status = 'aktif';

COMMIT;
