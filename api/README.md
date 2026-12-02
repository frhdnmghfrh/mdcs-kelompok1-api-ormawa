# Web API Ormawa TRPL Polmed

Web API data organisasi mahasiswa (UKM, LPM, HMPS, Eksekutif, dan Legislatif) untuk proyek akhir Manajemen Database Client Server (PLMKB502), Kelompok 1. API ini menghubungkan **App Web** (admin dan pengurus) dan **App Mobile** (mahasiswa) ke satu database PostgreSQL (Neon). Kedua aplikasi tidak mengakses database secara langsung.

- Framework: CodeIgniter 4 (PHP 8.2+)
- Database: PostgreSQL / Neon (`neondb`, SSL `sslmode=require`)
- Autentikasi: JWT (Bearer token) dengan role `admin`, `pengurus`, `mahasiswa`

## Prasyarat

- PHP 8.2 atau lebih baru dengan ekstensi `pgsql`, `pdo_pgsql`, `openssl`, `intl`, `mbstring`, dan `curl`
- Composer
- PostgreSQL 15+ / Neon PostgreSQL

## Instalasi

1. Siapkan database PostgreSQL (skema tabel, seed data, view, stored procedure, dan trigger).
2. Pasang dependensi:
   ```bash
   cd api
   composer install
   ```
3. Salin `.env.example` menjadi `.env`, lalu isi kredensial Neon PostgreSQL (`hostname`, `database`, `username`, `password`, `sslmode=require`, `options='endpoint=...'`) dan `JWT_SECRET`. Contoh membuat secret:
   ```bash
   php -r "echo bin2hex(random_bytes(32));"
   ```
4. Buat akun admin pertama. Buat hash password:
   ```bash
   php -r "echo password_hash('PASSWORD_ADMIN', PASSWORD_BCRYPT);"
   ```
   lalu di PostgreSQL:
   ```sql
   INSERT INTO users (username, password_hash, role) VALUES ('admin', 'HASH_DI_ATAS', 'admin');
   ```
5. Jalankan server:
   ```bash
   php spark serve
   ```
   API berjalan di `http://localhost:8080/api/v1`.

## Dokumentasi API

- Swagger UI: `http://localhost:8080/docs/index.html`
- Spesifikasi OpenAPI: `public/docs/openapi.yaml`
- Postman collection: `docs/` (folder dokumentasi repository)

## Ringkasan endpoint

| Method | Endpoint | Keterangan | Role |
|---|---|---|---|
| POST | `/auth/login` | Login, mengembalikan token JWT | semua |
| GET | `/me` | Data pengguna login | semua |
| GET | `/kategori`, `/jabatan` | Data pendukung | semua |
| GET | `/ukm` | Daftar UKM (pagination, filter `q`, `jenis`, `status`) | semua |
| GET | `/ukm/{id}` | Detail UKM | semua |
| POST | `/ukm` | Tambah UKM | admin |
| PUT | `/ukm/{id}` | Ubah UKM (wajib `version`) | admin, pengurus UKM tsb |
| DELETE | `/ukm/{id}` | Hapus UKM | admin |
| GET | `/ukm/{id}/divisi` | Daftar divisi | semua |
| POST | `/ukm/{id}/divisi` | Tambah divisi | admin, pengurus UKM tsb |
| DELETE | `/divisi/{id}` | Hapus divisi | admin, pengurus UKM tsb |
| GET | `/ukm/{id}/kegiatan` | Daftar kegiatan | semua |
| POST | `/ukm/{id}/kegiatan` | Tambah kegiatan | admin, pengurus UKM tsb |
| PUT | `/kegiatan/{id}` | Ubah kegiatan (wajib `version`) | admin, pengurus UKM tsb |
| DELETE | `/kegiatan/{id}` | Hapus kegiatan | admin, pengurus UKM tsb |
| GET | `/ukm/{id}/anggota` | Daftar anggota | semua |
| PUT | `/anggota/{id}` | Ubah divisi, jabatan, status (wajib `version`) | admin, pengurus UKM tsb |
| DELETE | `/anggota/{id}?version=N` | Keluar dari UKM | admin, pengurus, mahasiswa (milik sendiri) |

## Format response

```json
{ "status": "success", "message": "Daftar UKM", "data": [], "meta": { "page": 1, "per_page": 10, "total": 0, "total_pages": 0 } }
```
Error: `{ "status": "error", "message": "...", "data": null, "errors": { } }`

| Kode | Arti |
|---|---|
| 200 / 201 | Berhasil / data dibuat |
| 401 | Token tidak ada atau tidak valid |
| 403 | Role atau kepemilikan data tidak sesuai |
| 404 | Data tidak ditemukan |
| 409 | Konflik versi (data sudah diubah pihak lain), duplikat, atau masih dipakai |
| 422 | Input tidak valid |
| 429 | Terlalu banyak permintaan (rate limit) |

## Keamanan

- Token JWT (HS256) berlaku 1 jam, dikirim lewat header `Authorization: Bearer <token>`
- Akses berdasarkan role, dan pengurus hanya dapat mengelola UKM miliknya
- Dua user database dengan hak akses minimal: `ormawa_api_web` (admin dan pengurus) dan `ormawa_api_mobile` (mahasiswa)
- Query memakai Query Builder dan parameter binding (mencegah SQL injection)
- Rate limiting: sekitar 300 permintaan per menit per IP untuk seluruh API, dan 10 percobaan per menit untuk login
- CORS hanya untuk origin yang terdaftar di `app/Config/Cors.php`
- Optimistic locking lewat kolom `version` untuk mencegah update yang saling menimpa

## Struktur folder

```
api/
├── app/
│   ├── Config/          Routes, Filters, Cors, Database
│   ├── Controllers/Api/ BaseApi dan V1/ (Auth, Ukm, Divisi, Kegiatan, Anggota, Master)
│   ├── Filters/         AuthFilter, RoleFilter, ThrottleFilter
│   ├── Helpers/         db_helper.php (pemilih koneksi per role)
│   └── Libraries/       AuthContext
└── public/docs/         Swagger UI dan openapi.yaml
```

## Anggota kelompok

Zhaskia Rinjani (Ketua)
Andrew Simanjuntak
Farahdina Maghfirah
Haziq Al-Fareza
Yasinta Azahra