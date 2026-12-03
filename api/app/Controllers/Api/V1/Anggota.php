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

    /**
     * Cari id_jabatan default untuk anggota biasa ('Anggota' / is_pengurus = 0).
     */
    private function defaultAnggotaJabatanId($db): int
    {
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

        return $defaultJab ? (int) $defaultJab['id_jabatan'] : 5;
    }

    /**
     * Resolve id_jabatan dari input `id_jabatan` ATAU `nama_jabatan` (+ opsional `is_pengurus`).
     * Operasi INSERT jabatan baru selalu menggunakan koneksi 'web' (ormawa_api_web).
     *
     * @param array<string,mixed> $input
     *
     * @return array{ok: bool, id_jabatan: ?int, response: ?\CodeIgniter\HTTP\ResponseInterface}
     */
    private function resolveJabatanId(array $input, bool $required, $db): array
    {
        $hasId   = isset($input['id_jabatan']) && $input['id_jabatan'] !== '' && $input['id_jabatan'] !== null;
        $namaJab = isset($input['nama_jabatan']) ? trim((string) $input['nama_jabatan']) : '';
        $hasNama = $namaJab !== '';

        if ($hasId) {
            $idJabatan = (int) $input['id_jabatan'];
            if (! $db->table('jabatan')->where('id_jabatan', $idJabatan)->countAllResults()) {
                return [
                    'ok'         => false,
                    'id_jabatan' => null,
                    'response'   => $this->fail('Validasi gagal', 422, ['id_jabatan' => 'Jabatan tidak ditemukan.']),
                ];
            }

            return ['ok' => true, 'id_jabatan' => $idJabatan, 'response' => null];
        }

        if ($hasNama) {
            $isPengurus = Jabatan::parseIsPengurus($input['is_pengurus'] ?? 0);
            if ($isPengurus === null) {
                return [
                    'ok'         => false,
                    'id_jabatan' => null,
                    'response'   => $this->fail('Validasi gagal', 422, [
                        'is_pengurus' => 'Field is_pengurus harus bernilai 0, 1, atau boolean (true/false).',
                    ]),
                ];
            }

            try {
                $resolved = Jabatan::findOrCreate($this->db('web'), $namaJab, $isPengurus);
            } catch (\Throwable $e) {
                return [
                    'ok'         => false,
                    'id_jabatan' => null,
                    'response'   => $this->dbError($e),
                ];
            }

            return ['ok' => true, 'id_jabatan' => (int) $resolved['row']['id_jabatan'], 'response' => null];
        }

        if ($required) {
            return [
                'ok'         => false,
                'id_jabatan' => null,
                'response'   => $this->fail('Validasi gagal', 422, [
                    'id_jabatan' => 'id_jabatan atau nama_jabatan wajib diisi.',
                ]),
            ];
        }

        return ['ok' => true, 'id_jabatan' => $this->defaultAnggotaJabatanId($db), 'response' => null];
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
            return $this->fail('Ormawa tidak ditemukan', 404);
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

        $syncParam = strtolower(trim((string) ($this->request->getGet('sync') ?? '')));
        if (in_array($syncParam, ['1', 'true', 'yes'], true) && $rows !== []) {
            $syncResult = $this->syncRowsFromMahasiswaApi($rows);
            $rows       = $syncResult['rows'];
        }

        return $this->ok($rows, 'Daftar anggota Ormawa', 200, [
            'page' => $page, 'per_page' => $per,
            'total' => $total, 'total_pages' => (int) ceil($total / $per),
        ]);
    }

    // POST /api/v1/ukm/{id}/anggota/sync  (admin atau pengurus UKM terkait: sinkron ulang nama & kelas dari API Mahasiswa)
    public function sync($idUkm = null)
    {
        $idUkm = (int) $idUkm;
        if (! $this->canManageUkm($idUkm)) {
            return $this->fail('Anda tidak berhak mengelola Ormawa ini', 403);
        }

        $db = $this->db('web');
        if (! $db->table('ukm')->where('id_ukm', $idUkm)->countAllResults()) {
            return $this->fail('Ormawa tidak ditemukan', 404);
        }

        $rows = $db->table('v_anggota_ukm')
            ->where('id_ukm', $idUkm)
            ->where('nim IS NOT NULL', null, false)
            ->where("TRIM(nim) != ''", null, false)
            ->get()->getResultArray();

        if ($rows === []) {
            return $this->ok([
                'total_checked' => 0,
                'updated'       => 0,
                'unchanged'     => 0,
                'failed'        => 0,
            ], 'Belum ada anggota ber-NIM pada Ormawa ini untuk disinkronkan.');
        }

        $syncResult = $this->syncRowsFromMahasiswaApi($rows);

        $summary = [
            'total_checked' => $syncResult['total_checked'],
            'updated'       => $syncResult['updated'],
            'unchanged'     => $syncResult['unchanged'],
            'failed'        => $syncResult['failed'],
        ];

        $msg = $syncResult['updated'] > 0
            ? "Sinkronisasi API Mahasiswa selesai: {$syncResult['updated']} data mahasiswa diperbarui."
            : ($syncResult['failed'] > 0 && $syncResult['unchanged'] === 0
                ? 'Sinkronisasi gagal menghubungi API Mahasiswa. Coba beberapa saat lagi.'
                : 'Sinkronisasi API Mahasiswa selesai: seluruh data sudah terbaru.');

        return $this->ok($summary, $msg);
    }

    /**
     * Sinkronisasi ulang nama & kelas pada mahasiswa_ref dari API Mahasiswa eksternal berdasarkan NIM.
     *
     * @param list<array<string,mixed>> $rows
     *
     * @return array{rows: list<array<string,mixed>>, total_checked: int, updated: int, unchanged: int, failed: int}
     */
    private function syncRowsFromMahasiswaApi(array $rows): array
    {
        $mhsService = $this->mahasiswaApiService();
        $webDb      = $this->db('web');
        $checked    = [];
        $updated    = 0;
        $unchanged  = 0;
        $failed     = 0;

        foreach ($rows as $idx => $row) {
            $nim = isset($row['nim']) ? trim((string) $row['nim']) : '';
            $idMhs = isset($row['id_mahasiswa']) ? (int) $row['id_mahasiswa'] : 0;
            if ($nim === '' || $idMhs <= 0) {
                continue;
            }

            if (! array_key_exists($nim, $checked)) {
                try {
                    $res = $mhsService->findByNim($nim);
                    if (! empty($res['ok']) && ($res['source'] ?? '') === 'api' && is_array($res['data'] ?? null)) {
                        $refData = $mhsService->toMahasiswaRefData($res['data'], true);
                        $changed = trim((string) ($row['nama'] ?? '')) !== trim((string) ($refData['nama'] ?? ''))
                            || trim((string) ($row['kelas'] ?? '')) !== trim((string) ($refData['kelas'] ?? ''));

                        $webDb->table('mahasiswa_ref')
                            ->where('id_mahasiswa', $idMhs)
                            ->update([
                                'nama'         => $refData['nama'],
                                'kelas'        => $refData['kelas'],
                                'last_sync_at' => $refData['last_sync_at'],
                            ]);

                        $checked[$nim] = $refData;
                        if ($changed) {
                            $updated++;
                        } else {
                            $unchanged++;
                        }
                    } else {
                        $checked[$nim] = null;
                        $failed++;
                    }
                } catch (\Throwable $e) {
                    log_message('warning', 'Gagal sinkron NIM {nim}: {msg}', ['nim' => $nim, 'msg' => $e->getMessage()]);
                    $checked[$nim] = null;
                    $failed++;
                }
            }

            if (is_array($checked[$nim] ?? null)) {
                $rows[$idx]['nama']  = $checked[$nim]['nama'];
                $rows[$idx]['kelas'] = $checked[$nim]['kelas'];
            }
        }

        return [
            'rows'          => $rows,
            'total_checked' => count($checked),
            'updated'       => $updated,
            'unchanged'     => $unchanged,
            'failed'        => $failed,
        ];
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
        if (isset($input['nama_jabatan'])) {
            $input['nama_jabatan'] = trim((string) $input['nama_jabatan']);
        }

        // RBAC:
        // - admin: boleh semua UKM
        // - pengurus: hanya UKM yang dikelolanya
        // - mahasiswa: boleh mendaftarkan dirinya sendiri (NIM harus cocok jika akun sudah tertaut NIM)
        if ($user->role === 'pengurus') {
            if (! $this->canManageUkm($idUkm)) {
                return $this->fail('Anda tidak berhak mengelola Ormawa ini', 403);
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
            'nim'          => 'required|regex_match[/^[0-9]{6,20}$/]',
            'id_divisi'    => 'permit_empty|is_natural_no_zero',
            'id_jabatan'   => 'permit_empty|is_natural_no_zero',
            'nama_jabatan' => 'permit_empty|min_length[2]|max_length[100]',
            'nama'         => 'permit_empty|min_length[2]|max_length[150]',
            'kelas'        => 'permit_empty|max_length[20]',
        ];
        if (! $this->validateData($input, $rules)) {
            return $this->fail('Validasi gagal', 422, $this->validator->getErrors());
        }

        $db  = $this->db();
        $ukm = $db->table('ukm')->select('id_ukm, status')->where('id_ukm', $idUkm)->get()->getRowArray();
        if (! $ukm) {
            return $this->fail('Ormawa tidak ditemukan', 404);
        }
        if (($ukm['status'] ?? '') !== 'aktif') {
            return $this->fail('Ormawa nonaktif tidak dapat menerima anggota baru', 422);
        }

        // Validasi divisi (opsional, harus milik UKM yang sama)
        $idDivisi = ! empty($input['id_divisi']) ? (int) $input['id_divisi'] : null;
        if ($idDivisi !== null) {
            $divExists = $db->table('divisi')
                ->where(['id_divisi' => $idDivisi, 'id_ukm' => $idUkm])
                ->countAllResults();
            if (! $divExists) {
                return $this->fail('Validasi gagal', 422, ['id_divisi' => 'Divisi tidak ditemukan pada Ormawa ini.']);
            }
        }

        // Tentukan jabatan:
        // - role mahasiswa: selalu dipaksa jabatan default 'Anggota' (tidak boleh buat/pilih jabatan pengurus)
        // - role admin/pengurus: dukung id_jabatan ATAU nama_jabatan (+ opsional is_pengurus), default 'Anggota'
        if ($user->role === 'mahasiswa') {
            $idJabatan = $this->defaultAnggotaJabatanId($db);
        } else {
            $jabRes = $this->resolveJabatanId($input, false, $db);
            if (! $jabRes['ok']) {
                return $jabRes['response'];
            }
            $idJabatan = (int) $jabRes['id_jabatan'];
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
                return $this->fail('Pendaftaran mahasiswa pada Ormawa ini sedang menunggu persetujuan (pending)', 409, [
                    'id_keanggotaan' => (int) $existing['id_keanggotaan'],
                    'status'         => 'pending',
                ]);
            }

            if (($existing['status'] ?? '') === 'aktif') {
                return $this->fail('Mahasiswa sudah terdaftar aktif pada Ormawa ini', 409, [
                    'id_keanggotaan' => (int) $existing['id_keanggotaan'],
                    'status'         => 'aktif',
                ]);
            }

            return $this->fail(
                'Mahasiswa sudah memiliki riwayat keanggotaan pada Ormawa ini. Perbarui status lewat PUT /api/v1/anggota/' . $existing['id_keanggotaan'],
                409,
                ['id_keanggotaan' => (int) $existing['id_keanggotaan'], 'status' => $existing['status']]
            );
        }

        // Aturan bisnis: 1 mahasiswa maksimal aktif di 1 Ormawa sekaligus
        $activeOther = $db->table('v_anggota_ukm')
            ->select('id_keanggotaan, id_ukm, nama_ukm')
            ->where(['nim' => $mhs['nim'], 'status' => 'aktif'])
            ->where('id_ukm !=', $idUkm)
            ->get()->getRowArray();

        if ($activeOther) {
            return $this->fail(
                'Mahasiswa sudah terdaftar aktif di ' . $activeOther['nama_ukm'] . '. Keluar terlebih dahulu sebelum mendaftar ke organisasi lain.',
                409,
                [
                    'id_ukm_aktif'   => (int) $activeOther['id_ukm'],
                    'nama_ukm_aktif' => $activeOther['nama_ukm'],
                ]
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

    // PUT /api/v1/anggota/{id}  -> sp_update_keanggotaan (optimistic locking; dukung persetujuan pending -> aktif / ditolak & jabatan dinamis)
    public function update($id = null)
    {
        $id = (int) $id;
        $db = $this->db();

        $row = $db->table('keanggotaan')->select('id_keanggotaan, id_mahasiswa, id_ukm')
                  ->where('id_keanggotaan', $id)->get()->getRowArray();
        if (! $row) {
            return $this->fail('Keanggotaan tidak ditemukan', 404);
        }
        if (! $this->canManageUkm((int) $row['id_ukm'])) {
            return $this->fail('Anda tidak berhak mengelola Ormawa ini', 403);
        }

        $input = $this->request->getJSON(true) ?? [];
        if (isset($input['nama_jabatan'])) {
            $input['nama_jabatan'] = trim((string) $input['nama_jabatan']);
        }

        $rules = [
            'id_jabatan'   => 'permit_empty|is_natural_no_zero',
            'nama_jabatan' => 'permit_empty|min_length[2]|max_length[100]',
            'status'       => $this->statusRule(),
            'version'      => 'required|is_natural_no_zero',
            'id_divisi'    => 'permit_empty|is_natural_no_zero',
        ];
        if (! $this->validateData($input, $rules, $this->statusMessages())) {
            return $this->fail('Validasi gagal', 422, $this->validator->getErrors());
        }

        $jabRes = $this->resolveJabatanId($input, true, $db);
        if (! $jabRes['ok']) {
            return $jabRes['response'];
        }
        $idJabatan = (int) $jabRes['id_jabatan'];

        $idMahasiswa = (int) $row['id_mahasiswa'];
        $idUkm       = (int) $row['id_ukm'];

        // Aturan bisnis: 1 mahasiswa maksimal aktif di 1 Ormawa sekaligus
        if ($input['status'] === 'aktif') {
            $activeOther = $db->table('v_anggota_ukm')
                ->select('id_keanggotaan, id_ukm, nama_ukm')
                ->where(['id_mahasiswa' => $idMahasiswa, 'status' => 'aktif'])
                ->where('id_ukm !=', $idUkm)
                ->get()->getRowArray();

            if ($activeOther) {
                return $this->fail(
                    'Mahasiswa sudah terdaftar aktif di ' . $activeOther['nama_ukm'] . '. Keluar terlebih dahulu sebelum mengaktifkan di organisasi lain.',
                    409,
                    [
                        'id_ukm_aktif'   => (int) $activeOther['id_ukm'],
                        'nama_ukm_aktif' => $activeOther['nama_ukm'],
                    ]
                );
            }
        }

        $divisi = ! empty($input['id_divisi']) ? (int) $input['id_divisi'] : null;

        try {
            $db->query('CALL sp_update_keanggotaan(?,?,?,?,?)', [
                $id, $divisi, $idJabatan, $input['status'], (int) $input['version'],
            ]);
        } catch (\Throwable $e) {
            // Tangkap race condition pelanggaran unique index uq_kean_satu_ormawa_aktif (SQLSTATE 23505)
            $lower = strtolower($e->getMessage());
            if (str_contains($lower, 'uq_kean_satu_ormawa_aktif') || (string) $e->getCode() === '23505') {
                $activeOther = $db->table('v_anggota_ukm')
                    ->select('id_keanggotaan, id_ukm, nama_ukm')
                    ->where(['id_mahasiswa' => $idMahasiswa, 'status' => 'aktif'])
                    ->where('id_ukm !=', $idUkm)
                    ->get()->getRowArray();

                if ($activeOther) {
                    return $this->fail(
                        'Mahasiswa sudah terdaftar aktif di ' . $activeOther['nama_ukm'] . '. Keluar terlebih dahulu sebelum mengaktifkan di organisasi lain.',
                        409,
                        [
                            'id_ukm_aktif'   => (int) $activeOther['id_ukm'],
                            'nama_ukm_aktif' => $activeOther['nama_ukm'],
                        ]
                    );
                }
            }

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
            return $this->fail('Anda tidak berhak mengelola Ormawa ini', 403);
        }

        try {
            $db->query('CALL sp_keluar_ukm(?,?)', [$id, (int) $version]);
        } catch (\Throwable $e) {
            return $this->dbError($e);
        }
        return $this->ok(null, 'Berhasil keluar dari Ormawa');
    }
}
