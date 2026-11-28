<?php

namespace App\Controllers\Api\V1;

use App\Controllers\Api\BaseApi;

class Master extends BaseApi
{
    // GET /api/v1/kategori
    public function kategori()
    {
        $db = db_for_role($this->user()->role);
        $rows = $db->table('kategori_ukm')->orderBy('nama_kategori')->get()->getResultArray();
        return $this->ok($rows, 'Daftar kategori UKM');
    }

    // GET /api/v1/jabatan
    public function jabatan()
    {
        $db = db_for_role($this->user()->role);
        $rows = $db->table('jabatan')->orderBy('nama_jabatan')->get()->getResultArray();
        return $this->ok($rows, 'Daftar jabatan');
    }
}