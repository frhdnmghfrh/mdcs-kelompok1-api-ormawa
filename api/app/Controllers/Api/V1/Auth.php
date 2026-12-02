<?php

namespace App\Controllers\Api\V1;

use App\Controllers\Api\BaseApi;
use App\Libraries\MahasiswaApiService;
use Firebase\JWT\JWT;

class Auth extends BaseApi
{
    // POST /api/v1/auth/login
    public function login()
    {
        $input = $this->request->getJSON(true) ?? [];

        $rules = [
            'username' => 'required|min_length[3]',
            'password' => 'required',
        ];
        if (! $this->validateData($input, $rules)) {
            return $this->fail('Validasi gagal', 422, $this->validator->getErrors());
        }

        // Default pakai koneksi 'mobile' (least-privilege: baca users & update last_login_at).
        // Client Web boleh mengirim header X-Client-Type: web agar memakai koneksi 'web'.
        $dbGroup = $this->clientType() === 'web' ? 'web' : 'mobile';
        $db      = $this->db($dbGroup);

        $u = $db->table('users')
            ->select('id_user, username, password_hash, role, id_mahasiswa, id_ukm, is_active')
            ->where('username', trim((string) $input['username']))
            ->get()->getRowArray();

        // Pesan sengaja sama untuk semua kasus gagal
        // Kompatibel untuk tipe SMALLINT (0/1) maupun BOOLEAN PostgreSQL ('t'/'f')
        $isActive = in_array($u['is_active'] ?? null, [true, 1, '1', 't', 'true'], true);
        if (! $u || ! $isActive || ! password_verify($input['password'], $u['password_hash'])) {
            return $this->fail('Username atau password salah', 401);
        }

        $db->table('users')->where('id_user', $u['id_user'])
            ->update(['last_login_at' => date('Y-m-d H:i:s')]);

        $idMahasiswa = $u['id_mahasiswa'] !== null ? (int) $u['id_mahasiswa'] : null;
        $nim         = null;

        if ($idMahasiswa !== null) {
            // Ambil NIM mahasiswa tanpa menuntut grant SELECT mahasiswa_ref pada user mobile
            try {
                $mhsRow = $this->db('web')->table('mahasiswa_ref')
                    ->select('nim')
                    ->where('id_mahasiswa', $idMahasiswa)
                    ->get()->getRowArray();
                $nim = $mhsRow['nim'] ?? null;
            } catch (\Throwable $e) {
                log_message('debug', 'Gagal membaca NIM saat login: ' . $e->getMessage());
            }
        }

        $now   = time();
        $token = JWT::encode([
            'iat'  => $now,
            'exp'  => $now + (int) env('JWT_TTL', 3600),
            'sub'  => (int) $u['id_user'],
            'role' => $u['role'],
            'ukm'  => $u['id_ukm'] !== null ? (int) $u['id_ukm'] : null,
            'mhs'  => $idMahasiswa,
            'nim'  => $nim,
            'usr'  => $u['username'],
        ], env('JWT_SECRET'), 'HS256');

        return $this->ok([
            'token'      => $token,
            'token_type' => 'Bearer',
            'expires_in' => (int) env('JWT_TTL', 3600),
            'role'       => $u['role'],
        ], 'Login berhasil');
    }

    // POST /api/v1/auth/register (publik, khusus registrasi akun mahasiswa)
    public function register()
    {
        $input = $this->request->getJSON(true) ?? [];
        if (isset($input['nim'])) {
            $input['nim'] = trim((string) $input['nim']);
        }
        if (isset($input['username'])) {
            $input['username'] = trim((string) $input['username']);
        }

        $rules = [
            'nim'      => 'required|regex_match[/^[0-9]{6,20}$/]',
            'username' => 'required|min_length[3]|max_length[50]|regex_match[/^[a-zA-Z0-9._-]+$/]',
            'password' => 'required|min_length[6]|max_length[100]',
            'nama'     => 'permit_empty|min_length[2]|max_length[150]',
            'kelas'    => 'permit_empty|max_length[20]',
        ];
        if (! $this->validateData($input, $rules)) {
            return $this->fail('Validasi gagal', 422, $this->validator->getErrors());
        }

        $nim      = $input['nim'];
        $username = $input['username'];

        // Registrasi butuh INSERT/UPDATE ke mahasiswa_ref dan INSERT ke users -> pakai koneksi 'web'
        $db = $this->db('web');

        if ($db->table('users')->where('username', $username)->countAllResults() > 0) {
            return $this->fail('Username sudah digunakan', 409, ['username' => 'Username sudah terdaftar.']);
        }

        $existingNimUser = $db->table('users u')
            ->select('u.id_user')
            ->join('mahasiswa_ref m', 'm.id_mahasiswa = u.id_mahasiswa')
            ->where('m.nim', $nim)
            ->get()->getRowArray();

        if ($existingNimUser) {
            return $this->fail('NIM tersebut sudah memiliki akun terdaftar', 409, ['nim' => 'NIM sudah terdaftar pada akun lain.']);
        }

        // Validasi & sinkronisasi data mahasiswa dari API Mahasiswa (dengan fallback jika API down)
        $mhsService = new MahasiswaApiService();
        $mhsResult  = $mhsService->findByNim($nim, $input);

        if (! $mhsResult['ok']) {
            return $this->fail($mhsResult['message'], $mhsResult['http_code'], $mhsResult['errors']);
        }

        $refData = $mhsService->toMahasiswaRefData($mhsResult['data'], $mhsResult['source'] === 'api');

        $db->transException(true)->transStart();
        try {
            $mhsRow = $db->table('mahasiswa_ref')
                ->select('id_mahasiswa')
                ->where('nim', $refData['nim'])
                ->get()->getRowArray();

            if (! $mhsRow) {
                $q = $db->table('mahasiswa_ref')
                    ->select('id_mahasiswa')
                    ->where('nim IS NULL', null, false)
                    ->where('nama', $refData['nama']);
                if ($refData['kelas'] === null) {
                    $q->where('kelas IS NULL', null, false);
                } else {
                    $q->where('kelas', $refData['kelas']);
                }
                $mhsRow = $q->get()->getRowArray();
            }

            if ($mhsRow) {
                $idMahasiswa = (int) $mhsRow['id_mahasiswa'];
                $db->table('mahasiswa_ref')
                    ->where('id_mahasiswa', $idMahasiswa)
                    ->update($refData);
            } else {
                $db->table('mahasiswa_ref')->insert($refData);
                $idMahasiswa = (int) $db->insertID();
            }

            // Cek ulang di dalam transaksi jika ada race condition akun dengan id_mahasiswa yang sama
            if ($db->table('users')->where('id_mahasiswa', $idMahasiswa)->countAllResults() > 0) {
                $db->transRollback();
                return $this->fail('NIM tersebut sudah memiliki akun terdaftar', 409, ['nim' => 'NIM sudah terdaftar pada akun lain.']);
            }

            $db->table('users')->insert([
                'username'      => $username,
                'password_hash' => password_hash($input['password'], PASSWORD_BCRYPT),
                'role'          => 'mahasiswa',
                'id_mahasiswa'  => $idMahasiswa,
                'id_ukm'        => null,
                'is_active'     => 1,
            ]);
            $idUser = (int) $db->insertID();

            $db->transComplete();
        } catch (\Throwable $e) {
            return $this->dbError($e);
        }

        $created = $db->table('users u')
            ->select('u.id_user, u.username, u.role, u.id_mahasiswa, u.id_ukm, u.is_active, u.created_at, m.nim, m.nama, m.kelas')
            ->join('mahasiswa_ref m', 'm.id_mahasiswa = u.id_mahasiswa', 'left')
            ->where('u.id_user', $idUser)
            ->get()->getRowArray();

        if (is_array($created)) {
            $created['sumber_data'] = $mhsResult['source'];
        }

        return $this->ok($created, 'Registrasi akun mahasiswa berhasil', 201);
    }

    // POST /api/v1/auth/forgot-password (publik, khusus reset password mandiri akun mahasiswa)
    public function forgotPassword()
    {
        $input = $this->request->getJSON(true) ?? [];
        foreach (['username', 'nim', 'kelas'] as $field) {
            if (isset($input[$field])) {
                $input[$field] = trim((string) $input[$field]);
            }
        }

        $rules = [
            'username'                  => 'required|min_length[3]|max_length[50]',
            'nim'                       => 'required|regex_match[/^[0-9]{6,20}$/]',
            'kelas'                     => 'required|min_length[2]|max_length[20]',
            'new_password'              => 'required|min_length[6]|max_length[100]',
            'new_password_confirmation' => 'permit_empty|matches[new_password]',
        ];
        $messages = [
            'new_password_confirmation' => [
                'matches' => 'Konfirmasi password baru harus sama dengan password baru.',
            ],
        ];
        if (! $this->validateData($input, $rules, $messages)) {
            return $this->fail('Validasi gagal', 422, $this->validator->getErrors());
        }

        $normalizeKelas = static fn (string $v): string => strtolower((string) preg_replace('/\s+/', ' ', trim($v)));

        // Reset password butuh SELECT mahasiswa_ref dan UPDATE users.password_hash -> pakai koneksi 'web'
        $db = $this->db('web');

        $row = $db->table('users u')
            ->select('u.id_user, u.username, u.role, u.is_active, m.nim, m.kelas')
            ->join('mahasiswa_ref m', 'm.id_mahasiswa = u.id_mahasiswa', 'inner')
            ->where('u.username', $input['username'])
            ->where('m.nim', $input['nim'])
            ->get()->getRowArray();

        $isActive     = in_array($row['is_active'] ?? null, [true, 1, '1', 't', 'true'], true);
        $storedKelas  = isset($row['kelas']) ? trim((string) $row['kelas']) : '';
        $kelasMatches = $storedKelas !== '' && $normalizeKelas($storedKelas) === $normalizeKelas($input['kelas']);

        // Demi keamanan: hanya akun mahasiswa aktif yang lolos verifikasi username + NIM + kelas.
        // Pesan kesalahan dibuat seragam untuk mencegah enumerasi akun.
        if (! $row || ! $isActive || ($row['role'] ?? '') !== 'mahasiswa' || ! $kelasMatches) {
            return $this->fail(
                'Data verifikasi (username, NIM, atau kelas) tidak cocok, atau akun tidak mendukung reset mandiri. Pengurus/Admin silakan hubungi Administrator.',
                400
            );
        }

        try {
            $db->table('users')
                ->where('id_user', (int) $row['id_user'])
                ->update([
                    'password_hash' => password_hash((string) $input['new_password'], PASSWORD_BCRYPT),
                ]);
        } catch (\Throwable $e) {
            return $this->dbError($e);
        }

        return $this->ok([
            'id_user'  => (int) $row['id_user'],
            'username' => $row['username'],
            'role'     => $row['role'],
        ], 'Password berhasil diperbarui. Silakan login menggunakan password baru Anda.');
    }

    // GET /api/v1/me
    public function me()
    {
        $u           = $this->user();
        $idMahasiswa = isset($u->mhs) && $u->mhs !== null ? (int) $u->mhs : null;
        $nim         = isset($u->nim) && trim((string) $u->nim) !== '' ? trim((string) $u->nim) : null;
        $nama        = null;
        $kelas       = null;

        $lookupNim = $nim;
        if ($lookupNim === null && ($u->role ?? null) === 'mahasiswa' && preg_match('/^[0-9]{6,20}$/', (string) ($u->usr ?? ''))) {
            $lookupNim = (string) $u->usr;
        }

        if ($idMahasiswa !== null || $lookupNim !== null) {
            try {
                // Gunakan koneksi 'web' agar pembacaan mahasiswa_ref tetap aman saat user mobile tidak memiliki grant SELECT mahasiswa_ref
                $builder = $this->db('web')->table('mahasiswa_ref')
                    ->select('id_mahasiswa, nim, nama, kelas');

                if ($idMahasiswa !== null) {
                    $builder->where('id_mahasiswa', $idMahasiswa);
                } else {
                    $builder->where('nim', $lookupNim);
                }

                $mhsRow = $builder->get()->getRowArray();

                // Fallback pencarian berdasarkan NIM jika id_mahasiswa tidak ditemukan di mahasiswa_ref
                if (! $mhsRow && $idMahasiswa !== null && $lookupNim !== null) {
                    $mhsRow = $this->db('web')->table('mahasiswa_ref')
                        ->select('id_mahasiswa, nim, nama, kelas')
                        ->where('nim', $lookupNim)
                        ->get()->getRowArray();
                }

                if (is_array($mhsRow)) {
                    if ($idMahasiswa === null && isset($mhsRow['id_mahasiswa'])) {
                        $idMahasiswa = (int) $mhsRow['id_mahasiswa'];
                    }
                    if ($nim === null && isset($mhsRow['nim']) && trim((string) $mhsRow['nim']) !== '') {
                        $nim = trim((string) $mhsRow['nim']);
                    }
                    $nama  = isset($mhsRow['nama']) && trim((string) $mhsRow['nama']) !== '' ? (string) $mhsRow['nama'] : null;
                    $kelas = isset($mhsRow['kelas']) && trim((string) $mhsRow['kelas']) !== '' ? (string) $mhsRow['kelas'] : null;
                }
            } catch (\Throwable $e) {
                log_message('debug', 'Gagal membaca profil mahasiswa_ref pada /me: ' . $e->getMessage());
            }
        }

        return $this->ok([
            'id_user'      => $u->sub,
            'username'     => $u->usr,
            'role'         => $u->role,
            'id_ukm'       => $u->ukm ?? null,
            'id_mahasiswa' => $idMahasiswa,
            'nim'          => $nim,
            'nama'         => $nama,
            'kelas'        => $kelas,
        ]);
    }
}
