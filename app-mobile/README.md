# App Mobile Ormawa TRPL Polmed (Flutter)

Aplikasi client mobile berbasis **Flutter** untuk Proyek Akhir **Manajemen Database Client Server (PLMKB502)** Kelompok 1. Aplikasi ini terhubung ke **Web API Ormawa (`api/`)** melalui REST API + autentikasi JWT (tidak mengakses database secara langsung).

## Fitur Utama

- **Autentikasi JWT & Role-Based Access (`admin`, `pengurus`, `mahasiswa`)**
  - Login via `POST /api/v1/auth/login` dan profil sesi via `GET /api/v1/me`.
  - Token otomatis dikirim melalui header `Authorization: Bearer <token>`.
  - Penanganan otomatis `401` (paksa login ulang), `403` (akses ditolak), `404`, `409` (konflik data/versi), `422` (tampil error per field), dan `429` (rate limit).
- **Jelajah & CRUD UKM / LPM**
  - Pencarian (`q`), filter `jenis` (`UKM`/`LPM`), filter `status` (`aktif`/`nonaktif`), dan pagination (`meta`).
  - Admin dapat membuat, mengubah (dengan `version`), dan menghapus UKM.
  - Pengurus dapat mengubah deskripsi UKM yang dikelolanya (dengan `version`).
- **Divisi, Kegiatan, dan Anggota**
  - Daftar & kelola Divisi (`GET/POST /ukm/{id}/divisi`, `DELETE /divisi/{id}`).
  - Daftar, cari, pagination & CRUD Kegiatan (`GET/POST /ukm/{id}/kegiatan`, `PUT/DELETE /kegiatan/{id}`) dengan date-time picker format `YYYY-MM-DD HH:MM:SS` dan `version`.
  - Daftar, cari, filter status & divisi Anggota (`GET /ukm/{id}/anggota`), ubah keanggotaan (`PUT /anggota/{id}` via `sp_update_keanggotaan`), dan keluar dari UKM (`DELETE /anggota/{id}?version=N` via `sp_keluar_ukm`, termasuk mahasiswa keluar dari keanggotaannya sendiri).
- **Optimistic Locking (`version` + HTTP `409`)**
  - Setiap `PUT` (UKM, Kegiatan, Anggota) dan `DELETE /anggota/{id}` otomatis mengirim `version` dari `GET` terakhir.
  - Jika terjadi konflik `409`, aplikasi menampilkan dialog konflik beserta `version_sekarang` dan tombol **Muat Ulang Data**.
- **Pengaturan Server API Dinamis**
  - Default langsung terhubung ke server Web API online di Render dan dapat diganti dari halaman Login maupun Sidebar tanpa rebuild:
    - Render Online (Default): `https://mdcs-kelompok1-api-ormawa.onrender.com/api/v1` *(cold-start paket gratis Render ~50 detik jika tidak diakses >15 menit)*
    - Emulator Android (Lokal): `http://10.0.2.2:8080/api/v1`
    - HP Fisik (LAN): `http://192.168.100.20:8080/api/v1`
    - Localhost (Web/Desktop): `http://localhost:8080/api/v1`

## Prasyarat

- Flutter SDK `>= 3.24` (diuji pada Flutter `3.47.2` / Dart `3.13.2`)
- Android Studio / Android SDK (untuk Emulator atau HP Android)
- Web API (`api/`) sudah berjalan (lihat `../api/README.md`)

## Cara Menjalankan

```bash
cd app-mobile
flutter pub get
flutter run
```

Jika Android SDK meminta persetujuan lisensi saat build pertama kali, jalankan:

```bash
flutter doctor --android-licenses
```

## Struktur Folder `lib/`

```text
lib/
├── main.dart
├── core/       # api_config, api_client (Dio + interceptor), api_exception, app_theme, json_helpers
├── models/     # pagination_meta, user_session, master_models, ukm_model, divisi_model, kegiatan_model, anggota_model
├── services/   # auth_service, ormawa_repository
├── widgets/    # status_badge, server_settings_dialog, pagination_bar, api_error_view
└── screens/    # login_screen, home_shell, ukm_list_screen, ukm_detail_screen, profile_screen, dialogs/
```

## Pengujian

```bash
flutter analyze
flutter test
```
