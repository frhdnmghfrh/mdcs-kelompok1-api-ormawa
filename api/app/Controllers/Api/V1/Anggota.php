<?php

namespace App\Controllers\Api\V1;

use App\Controllers\Api\BaseApi;

class Anggota extends BaseApi
{
    // GET /api/v1/ukm/{id}/anggota  (?page=&per_page=&status=&divisi=&q=)
    public function index($idUkm = null)
    {
        $db = db_for_role($this->user()->role);

        if (! $db->table('ukm')->where('id_ukm', (int) $idUkm)->countAllResults()) {
            return $this->fail('UKM tidak ditemukan', 404);
        }

        $page = max(1, (int) ($this->request->getGet('page') ?? 1));
        $per  = min(100, max(1, (int) ($this->request->getGet('per_page') ?? 10)));

        $b = $db->table('v_anggota_ukm')->where('id_ukm', (int) $idUkm);
        if ($s = $this->request->getGet('status')) {
            $b->where('status', $s);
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

        // PUT /api/v1/anggota/{id}  -> sp_update_keanggotaan (optimistic locking)
    public function update($id = null)
    {
        $id = (int) $id;
        $db = db_for_role($this->user()->role);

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
            'status'     => 'required|in_list[aktif,nonaktif,keluar]',
            'version'    => 'required|is_natural_no_zero',
            'id_divisi'  => 'permit_empty|is_natural_no_zero',
        ];
        if (! $this->validateData($input, $rules)) {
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
        $db   = db_for_role($user->role);

        $version = $this->request->getGet('version');
        if (! ctype_digit((string) $version) || (int) $version < 1) {
            return $this->fail('Validasi gagal', 422, ['version' => 'Parameter version wajib diisi (angka).']);
        }

        $row = $db->table('v_anggota_ukm')->select('id_keanggotaan, id_ukm, nim')
                  ->where('id_keanggotaan', $id)->get()->getRowArray();
        if (! $row) {
            return $this->fail('Keanggotaan tidak ditemukan', 404);
        }

        if ($user->role === 'mahasiswa') {
            // Mahasiswa hanya boleh keluar dari keanggotaannya sendiri (username = NIM)
            if ((string) $row['nim'] !== (string) $user->usr) {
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