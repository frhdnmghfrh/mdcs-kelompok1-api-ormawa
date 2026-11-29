<?php

namespace App\Controllers\Api\V1;

use App\Controllers\Api\BaseApi;

class Ukm extends BaseApi
{
    // GET /api/v1/ukm  (?page=&per_page=&q=&jenis=&status=)
    public function index()
    {
        $page = max(1, (int) ($this->request->getGet('page') ?? 1));
        $per  = min(100, max(1, (int) ($this->request->getGet('per_page') ?? 10)));
        $db   = db_for_role($this->user()->role);

        $b = $db->table('v_ringkasan_ukm');
        if ($q = $this->request->getGet('q')) {
            $b->like('nama_ukm', $q, 'both', null, true);
        }
        if ($jenis = $this->request->getGet('jenis')) {
            $b->where('jenis', $jenis);
        }
        if ($status = $this->request->getGet('status')) {
            $b->where('status', $status);
        }

        $total = (clone $b)->countAllResults(false);
        $rows  = $b->orderBy('nama_ukm')->limit($per, ($page - 1) * $per)->get()->getResultArray();

        return $this->ok($rows, 'Daftar UKM', 200, [
            'page' => $page, 'per_page' => $per,
            'total' => $total, 'total_pages' => (int) ceil($total / $per),
        ]);
    }

    // GET /api/v1/ukm/{id}
    public function show($id = null)
    {
        $db  = db_for_role($this->user()->role);
        $row = $db->table('ukm u')
            ->select('u.id_ukm, u.jenis, u.nama_ukm, u.deskripsi, u.status, u.version, k.nama_kategori')
            ->join('kategori_ukm k', 'k.id_kategori = u.id_kategori')
            ->where('u.id_ukm', (int) $id)
            ->get()->getRowArray();

        if (! $row) {
            return $this->fail('UKM tidak ditemukan', 404);
        }
        return $this->ok($row, 'Detail UKM');
    }
        // Helper: ambil satu baris UKM lengkap dengan nama kategori
    private function ukmRow($db, int $id): ?array
    {
        return $db->table('ukm u')
            ->select('u.id_ukm, u.jenis, u.nama_ukm, u.deskripsi, u.status, u.version, k.nama_kategori')
            ->join('kategori_ukm k', 'k.id_kategori = u.id_kategori')
            ->where('u.id_ukm', $id)
            ->get()->getRowArray();
    }

    // POST /api/v1/ukm  (admin)
    public function create()
    {
        $input = $this->request->getJSON(true) ?? [];
        $rules = [
            'id_kategori' => 'required|is_natural_no_zero',
            'jenis'       => 'required|in_list[UKM,LPM]',
            'nama_ukm'    => 'required|min_length[2]|max_length[100]',
            'deskripsi'   => 'permit_empty|string',
            'status'      => 'permit_empty|in_list[aktif,nonaktif]',
        ];
        if (! $this->validateData($input, $rules)) {
            return $this->fail('Validasi gagal', 422, $this->validator->getErrors());
        }

        $db = db_for_role($this->user()->role);
        $db->transException(true)->transStart();
        try {
            $db->table('ukm')->insert([
                'id_kategori' => (int) $input['id_kategori'],
                'jenis'       => $input['jenis'],
                'nama_ukm'    => trim($input['nama_ukm']),
                'deskripsi'   => $input['deskripsi'] ?? null,
                'status'      => $input['status'] ?? 'aktif',
            ]);
            $id = (int) $db->insertID();
            $db->transComplete();
        } catch (\Throwable $e) {
            return $this->dbError($e);
        }

        $this->response->setHeader('Location', site_url("api/v1/ukm/$id"));
        return $this->ok($this->ukmRow($db, $id), 'UKM berhasil dibuat', 201);
    }

    // PUT /api/v1/ukm/{id}  (admin: semua field; pengurus: hanya deskripsi UKM miliknya)
    public function update($id = null)
    {
        $id   = (int) $id;
        $user = $this->user();

        if ($user->role === 'pengurus' && (int) $user->ukm !== $id) {
            return $this->fail('Anda hanya boleh mengubah UKM yang Anda kelola', 403);
        }

        $input   = $this->request->getJSON(true) ?? [];
        $rules   = ['version' => 'required|is_natural_no_zero', 'deskripsi' => 'permit_empty|string'];
        $allowed = ['deskripsi'];

        if ($user->role === 'admin') {
            $rules += [
                'id_kategori' => 'required|is_natural_no_zero',
                'jenis'       => 'required|in_list[UKM,LPM]',
                'nama_ukm'    => 'required|min_length[2]|max_length[100]',
                'status'      => 'required|in_list[aktif,nonaktif]',
            ];
            $allowed = ['id_kategori', 'jenis', 'nama_ukm', 'deskripsi', 'status'];
        }

        if (! $this->validateData($input, $rules)) {
            return $this->fail('Validasi gagal', 422, $this->validator->getErrors());
        }

        $db = db_for_role($user->role);
        if (! $this->ukmRow($db, $id)) {
            return $this->fail('UKM tidak ditemukan', 404);
        }

        $data = array_intersect_key($input, array_flip($allowed));
        if (isset($data['nama_ukm'])) {
            $data['nama_ukm'] = trim($data['nama_ukm']);
        }
        if (! $data) {
            return $this->fail('Tidak ada data yang diubah', 422);
        }

        try {
            // Optimistic locking: hanya berhasil jika version masih sama
            $db->table('ukm')
               ->where(['id_ukm' => $id, 'version' => (int) $input['version']])
               ->update($data);
            $changed = $db->affectedRows();
        } catch (\Throwable $e) {
            return $this->dbError($e);
        }

        if ($changed === 0) {
            $now = $this->ukmRow($db, $id);
            return $this->fail(
                'Konflik update: data sudah diubah pengguna lain. Muat ulang data.',
                409,
                ['version_sekarang' => $now['version'] ?? null]
            );
        }

        return $this->ok($this->ukmRow($db, $id), 'UKM berhasil diperbarui');
    }

    // DELETE /api/v1/ukm/{id}  (admin)
    public function delete($id = null)
    {
        $id = (int) $id;
        $db = db_for_role($this->user()->role);

        if (! $this->ukmRow($db, $id)) {
            return $this->fail('UKM tidak ditemukan', 404);
        }

        try {
            $db->table('ukm')->where('id_ukm', $id)->delete();
        } catch (\Throwable $e) {
            return $this->dbError($e);   // 1451 (masih punya anggota/divisi) -> 409
        }

        return $this->ok(null, 'UKM berhasil dihapus');
    }
}