<?php

namespace App\Controllers\Api\V1;

use App\Controllers\Api\BaseApi;
use App\Libraries\MahasiswaApiService;

class Anggota extends BaseApi
{
    public const ALLOWED_STATUS = ['pending', 'aktif', 'nonaktif', 'keluar', 'ditolak'];

    protected function mahasiswaApiService(): MahasiswaApiService
    {
        return new MahasiswaApiService();
    }

    private function statusRule(): string
    {
        return 'required|in_list[' . implode(',', self::ALLOWED_STATUS) . ']';
    }

    /**
     * @return array<string, array<string, string>>
     */
    private function statusMessages(): array
    {
        return [
            'status' => [
                'in_list' => 'Status keanggotaan harus salah satu dari: ' . implode(', ', self::ALLOWED_STATUS) . '.',
            ],
        ];
    }

    // GET /api/v1/ukm/{id}/anggota  (?page=&per_page=&status=&divisi=&q=)
    public function index($idUkm = null)
    {
        $status = $this->request->getGet('status');
        if ($status !== null && trim((string) $status) !== '') {
            $status = trim((string) $status);
            if (! in_array($status, self::ALLOWED_STATUS, true)) {
                return $this->fail('Validasi gagal', 422, [
                    'status' => 'Parameter status harus salah satu dari: ' . implode(', ', self::ALLOWED_STATUS) . '.',
                ]);
            }
        } else {
            $status = null;
        }

        $db = $this->db();

        if (! $db->table('ukm')->where('id_ukm', (int) $idUkm)->countAllResults()) {
            return $this->fail('UKM tidak ditemukan', 404);
        }

        $page = max(1, (int) ($this->request->getGet('page') ?? 1));
        $per  = min(100, max(1, (int) ($this->request->getGet('per_page') ?? 10)));

        $b = $db->table('v_anggota_ukm')->where('id_ukm', (int) $idUkm);
        if ($status !== null) {
            $b->where('status', $status);
        }
        if ($d = $this->request->getGet('divisi')) {
            $b->where('id_divisi', (int) $d);
        }
        if ($q = $this->request->getGet('q')) {
            $b->like('nama', $q, 'both', null, true);
        }

        $total = (clone $b)->countAllResults(false);
        $rows  = $b->orderBy('nama')->limit($per, ($page - 1) * $per)->get()->getResultArray();

        return $this->ok($rows, 'Daftar anggota UKM', 200, [
            'page' => $page, 'per_page' => $per,
            'total' => $total, 'total_pages' => (int) ceil($total / $per),
        ]);
    }

    // POST /api/v1/ukm/{id}/anggota  (admin, pengurus UKM terkait, atau mahasiswa daftar sendiri -> status awal 'pending')
    public function create($idUkm = null)
    {
        $idUkm = (int) $idUkm;
        $user  = $this->user();
        $input = $this->request->getJSON(true) ?? [];

        if (isset($input['nim'])) {
            $input['nim'] = trim((string) $input['nim']);
        }

        // RBAC:
        // - admin: boleh semua UKM
        // - pengurus: hanya UKM yang dikelolanya
        // - mahasiswa: boleh mendaftarkan dirinya sendiri (NIM harus cocok jika akun sudah tertaut NIM)
        if ($user->role === 'pengurus') {
            if (! $this->canManageUkm($idUkm)) {
                return $this->fail('Anda tidak berhak mengelola UKM ini', 403);
            }
        } elseif ($user->role === 'mahasiswa') {
            $ownedNim = null;
            if (! empty($user->nim)) {
                $ownedNim = (string) $user->nim;
            } elseif (preg_match('/^[0-9]{6,20}$/', (string) ($user->usr ?? ''))) {
                $ownedNim = (string) $user->usr;
            }

            if ($ownedNim !== null) {
                if (empty($input['nim'])) {
                    $input['nim'] = $ownedNim;
                } elseif ($input['nim'] !== $ownedNim) {
                    return $this->fail('Mahasiswa hanya dapat mendaftarkan NIM milik sendiri', 403);
                }
            }
        } elseif ($user->role !== 'admin') {
            return $this->fail('Anda tidak memiliki hak akses', 403);
        }

        $rules = [
            'nim'        => 'required|regex_match[/^[0-9]{6,20}$/]',
            'id_divisi'  => 'permit_empty|is_natural_no_zero',
            'id_jabatan' => 'permit_empty|is_natural_no_zero',
            'nama'       => 'permit_empty|min_length[2]|max_length[150]',
            'kelas'      => 'permit_empty|max_length[20]',
        ];
        if (! $this->validateData($input, $rules)) {
            return $this->fail('Validasi gagal', 422, $this->validator->getErrors());
        }

        $db  = $this->db();
        $ukm = $db->table('ukm')->select('id_ukm, status')->where('id_ukm', $idUkm)->get()->getRowArray();
        if (! $ukm) {
            return $this->fail('UKM tidak ditemukan', 404);
        }
        if (($ukm['status'] ?? '') !== 'aktif') {
            return $this->fail('UKM nonaktif tidak dapat menerima anggota baru', 422);
        }

        // Validasi divisi (opsional, harus milik UKM yang sama)
        $idDivisi = ! empty($input['id_divisi']) ? (int) $input['id_divisi'] : null;
        if ($idDivisi !== null) {
            $divExists = $db->table('divisi')
                ->where(['id_divisi' => $idDivisi, 'id_ukm' => $idUkm])
                ->countAllResults();
            if (! $divExists) {
                return $this->fail('Validasi gagal', 422, ['id_divisi' => 'Divisi tidak ditemukan pada UKM ini.']);
            }
        }

        // Tentukan jabatan: mahasiswa selalu mendapat jabatan default 'Anggota' (tidak bisa memilih pengurus)
        if ($user->role === 'mahasiswa' || empty($input['id_jabatan'])) {
            $defaultJab = $db->table('jabatan')
                ->select('id_jabatan')
                ->where('LOWER(nama_jabatan)', 'anggota')
                ->get()->getRowArray();
            if (! $defaultJab) {
                $defaultJab = $db->table('jabatan')
                    ->select('id_jabatan')
                    ->where('is_pengurus', 0)
                    ->orderBy('id_jabatan', 'ASC')
                    ->get()->getRowArray();
            }
            $idJabatan = $defaultJab ? (int) $defaultJab['id_jabatan'] : 5;
        } else {
            $idJabatan = (int) $input['id_jabatan'];
            if (! $db->table('jabatan')->where('id_jabatan', $idJabatan)->countAllResults()) {
                return $this->fail('Validasi gagal', 422, ['id_jabatan' => 'Jabatan tidak ditemukan.']);
            }
        }

        // Ambil & validasi data mahasiswa dari API Mahasiswa (dengan fallback lokal jika diizinkan)
        $mhsService = $this->mahasiswaApiService();
        $mhsResult  = $mhsService->findByNim($input['nim'], $input);
        if (! $mhsResult['ok']) {
            return $this->fail($mhsResult['message'], $mhsResult['http_code'], $mhsResult['errors']);
        }

        $mhs = $mhsResult['data'];

        // Cek duplikasi keanggotaan pada UKM yang sama (uq_kean_mhs_ukm)
        $existing = $db->table('v_anggota_ukm')
            ->select('id_keanggotaan, status')
            ->where(['id_ukm' => $idUkm, 'nim' => $mhs['nim']])
            ->get()->getRowArray();

        if ($existing) {
            if (($existing['status'] ?? '') === 'pending') {
                return $this->fail('Pendaftaran mahasiswa pada UKM ini sedang menunggu persetujuan (pending)', 409, [
                    'id_keanggotaan' => (int) $existing['id_keanggotaan'],
                    'status'         => 'pending',
                ]);
            }

            if (($existing['status'] ?? '') === 'aktif') {
                return $this->fail('Mahasiswa sudah terdaftar aktif pada UKM ini', 409, [
                    'id_keanggotaan' => (int) $existing['id_keanggotaan'],
                    'status'         => 'aktif',
                ]);
            }

            return $this->fail(
                'Mahasiswa sudah memiliki riwayat keanggotaan pada UKM ini. Perbarui status lewat PUT /api/v1/anggota/' . $existing['id_keanggotaan'],
                409,
                ['id_keanggotaan' => (int) $existing['id_keanggotaan'], 'status' => $existing['status']]
            );
        }

        // Upsert mahasiswa_ref + insert keanggotaan (status = 'pending', version = 1) lewat stored procedure sp_daftar_anggota
        $idKeanggotaan = 0;
        try {
            $res = $db->query('CALL sp_daftar_anggota(?,?,?,?,?,?,NULL)', [
                $mhs['nim'],
                $mhs['nama'],
                $mhs['kelas'],
                $idUkm,
                $idDivisi,
                $idJabatan,
            ]);
            if (is_object($res)) {
                $out = $res->getRowArray();
                if (is_array($out) && ! empty($out['p_id_keanggotaan'])) {
                    $idKeanggotaan = (int) $out['p_id_keanggotaan'];
                }
            }
        } catch (\Throwable $e) {
            return $this->dbError($e);
        }

        $query = $db->table('v_anggota_ukm');
        if ($idKeanggotaan > 0) {
            $query->where('id_keanggotaan', $idKeanggotaan);
        } else {
            $query->where(['id_ukm' => $idUkm, 'nim' => $mhs['nim']]);
        }
        $data = $query->get()->getRowArray();

        if (is_array($data)) {
            $idKeanggotaan       = (int) ($data['id_keanggotaan'] ?? $idKeanggotaan);
            $data['sumber_data'] = $mhsResult['source'];
        }

        if ($idKeanggotaan > 0) {
            $this->response->setHeader('Location', site_url("api/v1/anggota/{$idKeanggotaan}"));
        }

        return $this->ok($data, 'Pendaftaran anggota berhasil, menunggu persetujuan pengurus', 201);
    }

    // PUT /api/v1/anggota/{id}  -> sp_update_keanggotaan (optimistic locking; dukung persetujuan pending -> aktif / ditolak)
    public function update($id = null)
    {
        $id = (int) $id;
        $db = $this->db();

        $row = $db->table('keanggotaan')->select('id_keanggotaan, id_ukm')
                  ->where('id_keanggotaan', $id)->get()->getRowArray();
        if (! $row) {
            return $this->fail('Keanggotaan tidak ditemukan', 404);
        }
        if (! $this->canManageUkm((int) $row['id_ukm'])) {
            return $this->fail('Anda tidak berhak mengelola UKM ini', 403);
        }

        $input = $this->request->getJSON(true) ?? [];
        $rules = [
            'id_jabatan' => 'required|is_natural_no_zero',
            'status'     => $this->statusRule(),
            'version'    => 'required|is_natural_no_zero',
            'id_divisi'  => 'permit_empty|is_natural_no_zero',
        ];
        if (! $this->validateData($input, $rules, $this->statusMessages())) {
            return $this->fail('Validasi gagal', 422, $this->validator->getErrors());
        }

        $divisi = ! empty($input['id_divisi']) ? (int) $input['id_divisi'] : null;

        try {
            $db->query('CALL sp_update_keanggotaan(?,?,?,?,?)', [
                $id, $divisi, (int) $input['id_jabatan'], $input['status'], (int) $input['version'],
            ]);
        } catch (\Throwable $e) {
            return $this->dbError($e);   // 45001 -> 409 konflik versi
        }

        $data = $db->table('v_anggota_ukm')->where('id_keanggotaan', $id)->get()->getRowArray();
        return $this->ok($data, 'Keanggotaan diperbarui');
    }

    // DELETE /api/v1/anggota/{id}?version=N  -> sp_keluar_ukm (anggota keluar, riwayat tetap ada)
    public function leave($id = null)
    {
        $id   = (int) $id;
        $user = $this->user();
        $db   = $this->db();

        $version = $this->request->getGet('version');
        if (! ctype_digit((string) $version) || (int) $version < 1) {
            return $this->fail('Validasi gagal', 422, ['version' => 'Parameter version wajib diisi (angka).']);
        }

        $row = $db->table('v_anggota_ukm')->select('id_keanggotaan, id_mahasiswa, id_ukm, nim')
                  ->where('id_keanggotaan', $id)->get()->getRowArray();
        if (! $row) {
            return $this->fail('Keanggotaan tidak ditemukan', 404);
        }

        if ($user->role === 'mahasiswa') {
            // Mahasiswa hanya boleh keluar dari keanggotaannya sendiri (cocok via id_mahasiswa, nim JWT, atau username=NIM)
            $isOwner = (! empty($user->mhs) && (int) $row['id_mahasiswa'] === (int) $user->mhs)
                || (! empty($user->nim) && (string) $row['nim'] === (string) $user->nim)
                || (! empty($row['nim']) && (string) $row['nim'] === (string) $user->usr);

            if (! $isOwner) {
                return $this->fail('Anda hanya boleh keluar dari keanggotaan Anda sendiri', 403);
            }
        } elseif (! $this->canManageUkm((int) $row['id_ukm'])) {
            return $this->fail('Anda tidak berhak mengelola UKM ini', 403);
        }

        try {
            $db->query('CALL sp_keluar_ukm(?,?)', [$id, (int) $version]);
        } catch (\Throwable $e) {
            return $this->dbError($e);
        }
        return $this->ok(null, 'Berhasil keluar dari UKM');
    }
}
