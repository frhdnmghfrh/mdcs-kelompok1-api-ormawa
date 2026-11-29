<?php

namespace App\Controllers\Api\V1;

use App\Controllers\Api\BaseApi;

class Divisi extends BaseApi
{
    // GET /api/v1/ukm/{id}/divisi
    public function index($idUkm = null)
    {
        $db = db_for_role($this->user()->role);

        if (! $db->table('ukm')->where('id_ukm', (int) $idUkm)->countAllResults()) {
            return $this->fail('UKM tidak ditemukan', 404);
        }

        $rows = $db->table('divisi')->where('id_ukm', (int) $idUkm)
                   ->orderBy('nama_divisi')->get()->getResultArray();
        return $this->ok($rows, 'Daftar divisi');
    }

    // POST /api/v1/ukm/{id}/divisi  (admin / pengurus UKM tsb)
    public function create($idUkm = null)
    {
        $idUkm = (int) $idUkm;
        if (! $this->canManageUkm($idUkm)) {
            return $this->fail('Anda tidak berhak mengelola UKM ini', 403);
        }

        $input = $this->request->getJSON(true) ?? [];
        if (! $this->validateData($input, ['nama_divisi' => 'required|min_length[2]|max_length[100]'])) {
            return $this->fail('Validasi gagal', 422, $this->validator->getErrors());
        }

        $db = db_for_role($this->user()->role);
        if (! $db->table('ukm')->where('id_ukm', $idUkm)->countAllResults()) {
            return $this->fail('UKM tidak ditemukan', 404);
        }

        $db->transException(true)->transStart();
        try {
            $db->table('divisi')->insert(['id_ukm' => $idUkm, 'nama_divisi' => trim($input['nama_divisi'])]);
            $id = (int) $db->insertID();
            $db->transComplete();
        } catch (\Throwable $e) {
            return $this->dbError($e);   // nama divisi kembar di UKM yang sama -> 409
        }

        return $this->ok(['id_divisi' => $id, 'id_ukm' => $idUkm, 'nama_divisi' => trim($input['nama_divisi'])],
            'Divisi berhasil dibuat', 201);
    }

    // DELETE /api/v1/divisi/{id}
    public function delete($id = null)
    {
        $id  = (int) $id;
        $db  = db_for_role($this->user()->role);
        $row = $db->table('divisi')->where('id_divisi', $id)->get()->getRowArray();

        if (! $row) {
            return $this->fail('Divisi tidak ditemukan', 404);
        }
        if (! $this->canManageUkm((int) $row['id_ukm'])) {
            return $this->fail('Anda tidak berhak mengelola UKM ini', 403);
        }

        try {
            $db->table('divisi')->where('id_divisi', $id)->delete();
        } catch (\Throwable $e) {
            return $this->dbError($e);   // masih dipakai anggota -> 409 (RESTRICT)
        }
        return $this->ok(null, 'Divisi berhasil dihapus');
    }
}