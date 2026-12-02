# Web Admin Ormawa TRPL Polmed (`app-web`)

Aplikasi 1 (**Web Admin**) untuk proyek akhir mata kuliah **Manajemen Database Client Server (PLMKB502)**, Kelompok 1 — Program Studi D-4 Teknologi Rekayasa Perangkat Lunak, Politeknik Negeri Medan.

Aplikasi ini dibangun menggunakan **CodeIgniter 4** sebagai **pure REST API client**: seluruh autentikasi, pembacaan data, dan proses CRUD dijalankan melalui **Web API Ormawa (`api/`)** dengan token **JWT (Bearer)** — **tidak mengakses database PostgreSQL secara langsung**.

## Arsitektur

```text
[App 1: Web Admin (CI4, port 8000)] ──HTTP + JWT──▶ [Web API Ormawa (CI4, port 8080)] ──▶ [Neon PostgreSQL]
[App 2: Mobile App]                 ──HTTP + JWT──▶
```

## Fitur Utama (Kriteria K6 & K7)

- **Autentikasi & Role Guard (`POST /api/v1/auth/login`, `GET /api/v1/me`)**
  - Memakai endpoint login yang sama dengan App Mobile.
  - Token JWT disimpan pada session server CI4 dan otomatis dikirim pada header `Authorization: Bearer <token>`.
  - Pemisahan role:
    - **`admin`**: akses penuh seluruh UKM/LPM (tambah, ubah semua field, hapus) beserta divisi, kegiatan, pengurus, dan anggota.
    - **`pengurus`**: hanya dapat mengelola UKM miliknya (ubah deskripsi UKM, kelola divisi, kegiatan, jabatan pengurus, dan anggota UKM sendiri).
    - **`mahasiswa`**: ditolak masuk ke Web Admin dengan pesan yang mengarahkan ke App Mobile.
- **Dashboard Ringkas**
  - Kartu KPI (total UKM/LPM aktif, anggota aktif, pengurus, divisi, kegiatan).
  - Grafik interaktif **Jumlah Anggota Aktif & Pengurus per UKM** dari database view `v_ringkasan_ukm`.
- **CRUD Lengkap Lewat Web API**
  - **UKM & LPM**: pencarian (`q`), filter (`jenis`, `status`), pagination, tambah, ubah, hapus (dengan penanganan relasi `409 Conflict`).
  - **Pengurus & Anggota**: pencarian, filter status/divisi/pengurus, **pendaftaran anggota baru via NIM terintegrasi API Mahasiswa** (`POST /ukm/{id}/anggota` → `sp_daftar_anggota`), ubah divisi/jabatan/status (`sp_update_keanggotaan`), keluarkan anggota (`sp_keluar_ukm` dengan `?version=N`).
  - **Divisi**: lihat, tambah, hapus (dengan penanganan `409` jika masih dipakai anggota).
  - **Kegiatan**: pencarian, pagination, tambah, ubah, hapus, dan validasi rentang tanggal (`422`).
  - **Manajemen Pengguna (Admin)**: lihat daftar akun (`GET /users`) dengan filter role/UKM/search dan buat akun baru `admin`, `pengurus`, atau `mahasiswa` (`POST /users`).
- **Least-Privilege DB Client Header**: setiap request dari `ApiClient` mengirim header `X-Client-Type: web` agar API menggunakan koneksi PostgreSQL `ormawa_api_web`.
- **Penanganan Konflik Update (*Optimistic Locking*) & Error API**
  - Setiap `PUT` (UKM, Kegiatan, Anggota) dan `DELETE` anggota mengirim nilai `version` terakhir.
  - Saat terjadi bentrok update (**HTTP 409 Conflict**), aplikasi menampilkan banner peringatan konflik dengan perbandingan versi yang dikirim vs `errors.version_sekarang` dari server serta tombol **Muat Ulang Data Terbaru**.
  - Penanganan seragam untuk `401` (auto logout & redirect login), `403` (akses ditolak), `404`, `409`, `422` (validasi per field), dan `429` (rate limit).
- **Konfigurasi Server API Dinamis (Untuk Demo)**
  - Dapat mengganti Base URL API langsung dari halaman Login maupun Sidebar (misalnya dari `http://localhost:8080/api/v1` ke IP server WiFi `http://192.168.100.20:8080/api/v1`).

## Prasyarat

- PHP 8.2+ (dengan ekstensi `curl`, `intl`, `mbstring`, `openssl`)
- Composer
- Server **Web API Ormawa (`api/`)** sedang berjalan (lokal di port `8080` atau pada server jaringan)

## Cara Menjalankan

1. Masuk ke folder `app-web` dan pasang dependensi:
   ```bash
   cd app-web
   composer install
   ```
2. Salin `.env.example` menjadi `.env`:
   ```bash
   cp .env.example .env
   ```
   Secara default `API_BASE_URL` sudah diarahkan ke Web API online di Render (`https://mdcs-kelompok1-api-ormawa.onrender.com/api/v1`). Jika ingin memakai API lokal, ubah ke `http://localhost:8080/api/v1`.
3. Jalankan Web Admin (dari folder `app-web/`):
   ```bash
   php spark serve --port 8000
   ```
4. Buka browser ke `http://localhost:8000`. *(Catatan: pada request pertama setelah server Render gratis tidur >15 menit, proses login awal mungkin membutuhkan ~50 detik untuk cold start.)*

## Skenario Demo Konflik Update (K7)

1. Login sebagai `admin` dan buka halaman detail salah satu UKM (misal terlihat badge `v1`) pada **2 tab browser sekaligus** (Tab A & Tab B).
2. Di **Tab A**, buka modal **Edit UKM**, ubah deskripsi, lalu klik **Simpan Perubahan** → berhasil, versi naik menjadi `v2`.
3. Di **Tab B** (tanpa refresh, masih memegang `v1`), buka modal **Edit UKM**, ubah deskripsi, lalu klik **Simpan Perubahan**.
4. Web API membalas **HTTP 409 Conflict**, dan Tab B menampilkan banner **Konflik Update Terdeteksi** (`Versi Anda: v1` vs `Versi Server Terbaru: v2`) beserta tombol **Muat Ulang Data Terbaru** tanpa menimpa perubahan dari Tab A.

## Struktur Folder Utama

```text
app-web/
├── app/
│   ├── Config/         App.php, Filters.php, Routes.php, Security.php
│   ├── Controllers/    BaseController, AuthController, DashboardController,
│   │                   UkmController, DivisiController, KegiatanController, AnggotaController
│   ├── Filters/        WebAuthFilter, AdminOnlyFilter
│   ├── Libraries/      ApiClient.php (HTTP client terpusat ke REST API)
│   └── Views/
│       ├── layouts/    admin.php
│       ├── auth/       login.php
│       ├── dashboard/  index.php
│       └── ukm/        index.php, detail.php
├── .env.example
└── README.md
```

## Pengembang (App 1 — Web Admin)

- **Haziq Al-Fareza** — Kelompok 1 MDCS, D-4 TRPL Politeknik Negeri Medan
