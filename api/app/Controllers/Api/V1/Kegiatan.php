<?php

namespace App\Controllers\Api\V1;

use App\Controllers\Api\BaseApi;

class Kegiatan extends BaseApi
{
    private function row($db, int $id): ?array
    {
        return $db->table('kegiatan')->where('id_kegiatan', $id)->get()->getRowArray();
    }

    private function rules(): array
    {
        return [
            'nama_kegiatan'   => 'required|min_length[3]|max_length[150]',
            'deskripsi'       => 'permit_empty|string',
            'lokasi'          => 'permit_empty|max_length[150]',
            'tanggal_mulai'   => 'required|valid_date[Y-m-d H:i:s]',
            'tanggal_selesai' => 'required|valid_date[Y-m-d H:i:s]',
        ];
    }

    private function dataFrom(array $in): array
    {
        return [
            'nama_kegiatan'   => trim($in['nama_kegiatan']),
            'deskripsi'       => $in['deskripsi'] ?? null,
            'lokasi'          => $in['lokasi'] ?? null,
            'tanggal_mulai'   => $in['tanggal_mulai'],
            'tanggal_selesai' => $in['tanggal_selesai'],
        ];
    }

    // GET /api/v1/ukm/{id}/kegiatan  (?page=&per_page=&q=)
    public function index($idUkm = null)
    {
        $db = db_for_role($this->user()->role);
        if (! $db->table('ukm')->where('id_ukm', (int) $idUkm)->countAllResults()) {
            return $this->fail('UKM tidak ditemukan', 404);
        }

        $page = max(1, (int) ($this->request->getGet('page') ?? 1));
        $per  = min(100, max(1, (int) ($this->request->getGet('per_page') ?? 10)));

        $b = $db->table('kegiatan')->where('id_ukm', (int) $idUkm);
        if ($q = $this->request->getGet('q')) {
            $b->like('nama_kegiatan', $q, 'both', null, true);
        }

        $total = (clone $b)->countAllResults(false);
        $rows  = $b->orderBy('tanggal_mulai', 'DESC')->limit($per, ($page - 1) * $per)->get()->getResultArray();

        return $this->ok($rows, 'Daftar kegiatan', 200, [
            'page' => $page, 'per_page' => $per, 'total' => $total, 'total_pages' => (int) ceil($total / $per),
        ]);
    }

    // POST /api/v1/ukm/{id}/kegiatan
    public function create($idUkm = null)
    {
        $idUkm = (int) $idUkm;
        if (! $this->canManageUkm($idUkm)) {
            return $this->fail('Anda tidak berhak mengelola UKM ini', 403);
        }

        $input = $this->request->getJSON(true) ?? [];
        if (! $this->validateData($input, $this->rules())) {
            return $this->fail('Validasi gagal', 422, $this->validator->getErrors());
        }
        if (strtotime($input['tanggal_selesai']) < strtotime($input['tanggal_mulai'])) {
            return $this->fail('Validasi gagal', 422, ['tanggal_selesai' => 'Tanggal selesai tidak boleh lebih awal dari tanggal mulai.']);
        }

        $db = db_for_role($this->user()->role);
        if (! $db->table('ukm')->where('id_ukm', $idUkm)->countAllResults()) {
            return $this->fail('UKM tidak ditemukan', 404);
        }

        $db->transException(true)->transStart();
        try {
            $db->table('kegiatan')->insert(['id_ukm' => $idUkm] + $this->dataFrom($input));
            $id = (int) $db->insertID();
            $db->transComplete();
        } catch (\Throwable $e) {
            return $this->dbError($e);
        }

        $this->response->setHeader('Location', site_url("api/v1/kegiatan/$id"));
        return $this->ok($this->row($db, $id), 'Kegiatan berhasil dibuat', 201);
    }

    // PUT /api/v1/kegiatan/{id}
    public function update($id = null)
    {
        $id  = (int) $id;
        $db  = db_for_role($this->user()->role);
        $row = $this->row($db, $id);

        if (! $row) {
            return $this->fail('Kegiatan tidak ditemukan', 404);
        }
        if (! $this->canManageUkm((int) $row['id_ukm'])) {
            return $this->fail('Anda tidak berhak mengelola UKM ini', 403);
        }

        $input = $this->request->getJSON(true) ?? [];
        $rules = $this->rules() + ['version' => 'required|is_natural_no_zero'];
        if (! $this->validateData($input, $rules)) {
            return $this->fail('Validasi gagal', 422, $this->validator->getErrors());
        }
        if (strtotime($input['tanggal_selesai']) < strtotime($input['tanggal_mulai'])) {
            return $this->fail('Validasi gagal', 422, ['tanggal_selesai' => 'Tanggal selesai tidak boleh lebih awal dari tanggal mulai.']);
        }

        try {
            $db->table('kegiatan')
               ->where(['id_kegiatan' => $id, 'version' => (int) $input['version']])
               ->update($this->dataFrom($input));
            $changed = $db->affectedRows();
        } catch (\Throwable $e) {
            return $this->dbError($e);
        }

        if ($changed === 0) {
            $now = $this->row($db, $id);
            return $this->fail('Konflik update: data sudah diubah pengguna lain. Muat ulang data.', 409,
                ['version_sekarang' => $now['version'] ?? null]);
        }
        return $this->ok($this->row($db, $id), 'Kegiatan berhasil diperbarui');
    }

    // DELETE /api/v1/kegiatan/{id}
    public function delete($id = null)
    {
        $id  = (int) $id;
        $db  = db_for_role($this->user()->role);
        $row = $this->row($db, $id);

        if (! $row) {
            return $this->fail('Kegiatan tidak ditemukan', 404);
        }
        if (! $this->canManageUkm((int) $row['id_ukm'])) {
            return $this->fail('Anda tidak berhak mengelola UKM ini', 403);
        }

        try {
            $db->table('kegiatan')->where('id_kegiatan', $id)->delete();
        } catch (\Throwable $e) {
            return $this->dbError($e);
        }
        return $this->ok(null, 'Kegiatan berhasil dihapus');
    }
}