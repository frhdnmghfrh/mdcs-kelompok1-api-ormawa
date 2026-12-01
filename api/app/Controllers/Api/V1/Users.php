<?php

namespace App\Controllers\Api\V1;

use App\Controllers\Api\BaseApi;
use App\Libraries\MahasiswaApiService;

class Users extends BaseApi
{
    private function userRow($db, int $idUser): ?array
    {
        return $db->table('users u')
            ->select('u.id_user, u.username, u.role, u.id_mahasiswa, u.id_ukm, u.is_active, u.last_login_at, u.created_at, m.nim, m.nama AS nama_mahasiswa, m.kelas, uk.nama_ukm')
            ->join('mahasiswa_ref m', 'm.id_mahasiswa = u.id_mahasiswa', 'left')
            ->join('ukm uk', 'uk.id_ukm = u.id_ukm', 'left')
            ->where('u.id_user', $idUser)
            ->get()->getRowArray();
    }

    // GET /api/v1/users  (khusus admin; ?page=&per_page=&role=&id_ukm=&search=)
    public function index()
    {
        $page = max(1, (int) ($this->request->getGet('page') ?? 1));
        $per  = min(100, max(1, (int) ($this->request->getGet('per_page') ?? 10)));

        // Manajemen akun khusus admin selalu memakai koneksi 'web' (ormawa_api_web)
        $db = $this->db('web');

        $b = $db->table('users u')
            ->select('u.id_user, u.username, u.role, u.id_mahasiswa, u.id_ukm, u.is_active, u.last_login_at, u.created_at, m.nim, m.nama AS nama_mahasiswa, m.kelas, uk.nama_ukm')
            ->join('mahasiswa_ref m', 'm.id_mahasiswa = u.id_mahasiswa', 'left')
            ->join('ukm uk', 'uk.id_ukm = u.id_ukm', 'left');

        if ($role = $this->request->getGet('role')) {
            $b->where('u.role', trim((string) $role));
        }

        $idUkm = $this->request->getGet('id_ukm');
        if ($idUkm !== null && $idUkm !== '') {
            $b->where('u.id_ukm', (int) $idUkm);
        }

        $search = $this->request->getGet('search') ?? $this->request->getGet('q');
        if ($search !== null && trim((string) $search) !== '') {
            $b->like('u.username', trim((string) $search), 'both', null, true);
        }

        $total = (clone $b)->countAllResults(false);
        $rows  = $b->orderBy('u.id_user', 'DESC')
            ->limit($per, ($page - 1) * $per)
            ->get()->getResultArray();

        return $this->ok($rows, 'Daftar pengguna', 200, [
            'page'        => $page,
            'per_page'    => $per,
            'total'       => $total,
            'total_pages' => (int) ceil($total / $per),
        ]);
    }

    // POST /api/v1/users  (khusus admin: buat akun admin, pengurus, atau mahasiswa)
    public function create()
    {
        $input = $this->request->getJSON(true) ?? [];
        if (isset($input['username'])) {
            $input['username'] = trim((string) $input['username']);
        }
        if (isset($input['nim'])) {
            $input['nim'] = trim((string) $input['nim']);
        }

        $rules = [
            'username'     => 'required|min_length[3]|max_length[50]|regex_match[/^[a-zA-Z0-9._-]+$/]',
            'password'     => 'required|min_length[6]|max_length[100]',
            'role'         => 'required|in_list[admin,pengurus,mahasiswa]',
            'id_ukm'       => 'permit_empty|is_natural_no_zero',
            'id_mahasiswa' => 'permit_empty|is_natural_no_zero',
            'nim'          => 'permit_empty|regex_match[/^[0-9]{6,20}$/]',
            'nama'         => 'permit_empty|min_length[2]|max_length[150]',
            'kelas'        => 'permit_empty|max_length[20]',
            'is_active'    => 'permit_empty|in_list[0,1]',
        ];
        if (! $this->validateData($input, $rules)) {
            return $this->fail('Validasi gagal', 422, $this->validator->getErrors());
        }

        $db       = $this->db('web');
        $username = $input['username'];
        $role     = $input['role'];
        $isActive = isset($input['is_active']) && $input['is_active'] !== '' ? (int) $input['is_active'] : 1;

        // Validasi khusus role pengurus: wajib memiliki id_ukm yang valid di tabel ukm
        $idUkm = null;
        if ($role === 'pengurus') {
            if (empty($input['id_ukm'])) {
                return $this->fail('Validasi gagal', 422, ['id_ukm' => 'id_ukm wajib diisi untuk role pengurus.']);
            }
            $idUkm = (int) $input['id_ukm'];
            if (! $db->table('ukm')->where('id_ukm', $idUkm)->countAllResults()) {
                return $this->fail('Validasi gagal', 422, ['id_ukm' => 'UKM tidak ditemukan.']);
            }
        }

        // Cek duplikasi username
        if ($db->table('users')->where('username', $username)->countAllResults() > 0) {
            return $this->fail('Username sudah digunakan', 409, ['username' => 'Username sudah terdaftar.']);
        }

        // Validasi opsional relasi mahasiswa (via id_mahasiswa atau nim)
        $idMahasiswa = null;
        $refData     = null;

        if (! empty($input['id_mahasiswa'])) {
            $idMahasiswa = (int) $input['id_mahasiswa'];
            if (! $db->table('mahasiswa_ref')->where('id_mahasiswa', $idMahasiswa)->countAllResults()) {
                return $this->fail('Validasi gagal', 422, ['id_mahasiswa' => 'Data mahasiswa tidak ditemukan.']);
            }
            if ($db->table('users')->where('id_mahasiswa', $idMahasiswa)->countAllResults() > 0) {
                return $this->fail('Mahasiswa tersebut sudah memiliki akun', 409, ['id_mahasiswa' => 'id_mahasiswa sudah terhubung dengan akun lain.']);
            }
        } elseif (! empty($input['nim'])) {
            $existingNimUser = $db->table('users u')
                ->select('u.id_user')
                ->join('mahasiswa_ref m', 'm.id_mahasiswa = u.id_mahasiswa')
                ->where('m.nim', $input['nim'])
                ->get()->getRowArray();

            if ($existingNimUser) {
                return $this->fail('NIM tersebut sudah memiliki akun terdaftar', 409, ['nim' => 'NIM sudah terdaftar pada akun lain.']);
            }

            $mhsService = new MahasiswaApiService();
            $mhsResult  = $mhsService->findByNim($input['nim'], $input);
            if (! $mhsResult['ok']) {
                return $this->fail($mhsResult['message'], $mhsResult['http_code'], $mhsResult['errors']);
            }

            $refData = $mhsService->toMahasiswaRefData($mhsResult['data'], $mhsResult['source'] === 'api');
        }

        $db->transException(true)->transStart();
        try {
            if ($refData !== null) {
                $mhsRow = $db->table('mahasiswa_ref')
                    ->select('id_mahasiswa')
                    ->where('nim', $refData['nim'])
                    ->get()->getRowArray();

                if ($mhsRow) {
                    $idMahasiswa = (int) $mhsRow['id_mahasiswa'];
                    $db->table('mahasiswa_ref')->where('id_mahasiswa', $idMahasiswa)->update($refData);
                } else {
                    $db->table('mahasiswa_ref')->insert($refData);
                    $idMahasiswa = (int) $db->insertID();
                }

                if ($db->table('users')->where('id_mahasiswa', $idMahasiswa)->countAllResults() > 0) {
                    $db->transRollback();
                    return $this->fail('NIM tersebut sudah memiliki akun terdaftar', 409, ['nim' => 'NIM sudah terdaftar pada akun lain.']);
                }
            }

            $db->table('users')->insert([
                'username'      => $username,
                'password_hash' => password_hash($input['password'], PASSWORD_BCRYPT),
                'role'          => $role,
                'id_mahasiswa'  => $idMahasiswa,
                'id_ukm'        => $idUkm,
                'is_active'     => $isActive,
            ]);
            $idUser = (int) $db->insertID();

            $db->transComplete();
        } catch (\Throwable $e) {
            return $this->dbError($e);
        }

        $this->response->setHeader('Location', site_url("api/v1/users/{$idUser}"));

        return $this->ok($this->userRow($db, $idUser), 'Akun pengguna berhasil dibuat', 201);
    }
}
