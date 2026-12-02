<?php

namespace App\Controllers\Api\V1;

use App\Controllers\Api\BaseApi;
use CodeIgniter\Database\BaseConnection;

class Jabatan extends BaseApi
{
    /**
     * Konversi nilai is_pengurus (0/1 atau boolean) menjadi integer 0/1.
     * Mengembalikan null jika format tidak valid.
     *
     * @param mixed $value
     */
    public static function parseIsPengurus($value): ?int
    {
        if ($value === null || $value === '') {
            return 0;
        }
        if (is_bool($value)) {
            return $value ? 1 : 0;
        }
        if ($value === 0 || $value === '0') {
            return 0;
        }
        if ($value === 1 || $value === '1') {
            return 1;
        }
        if (is_string($value)) {
            $lower = strtolower(trim($value));
            if ($lower === 'true') {
                return 1;
            }
            if ($lower === 'false') {
                return 0;
            }
        }

        return null;
    }

    /**
     * Find-or-create jabatan secara case-insensitive berdasarkan LOWER(TRIM(nama_jabatan)).
     * Selalu dipanggil menggunakan koneksi 'web' (ormawa_api_web) agar least-privilege mobile tetap terjaga.
     *
     * @return array{created: bool, row: array{id_jabatan: int, nama_jabatan: string, is_pengurus: int}}
     */
    public static function findOrCreate(BaseConnection $webDb, string $namaJabatan, int $isPengurus = 0): array
    {
        $cleanNama  = trim($namaJabatan);
        $lowerNama  = function_exists('mb_strtolower') ? mb_strtolower($cleanNama, 'UTF-8') : strtolower($cleanNama);
        $isPengurus = $isPengurus === 1 ? 1 : 0;

        $findExisting = static function () use ($webDb, $lowerNama): ?array {
            $row = $webDb->table('jabatan')
                ->select('id_jabatan, nama_jabatan, is_pengurus')
                ->where('LOWER(TRIM(nama_jabatan))', $lowerNama)
                ->get()->getRowArray();

            if (! is_array($row)) {
                return null;
            }

            return [
                'id_jabatan'   => (int) $row['id_jabatan'],
                'nama_jabatan' => (string) $row['nama_jabatan'],
                'is_pengurus'  => (int) $row['is_pengurus'],
            ];
        };

        $existing = $findExisting();
        if ($existing !== null) {
            return ['created' => false, 'row' => $existing];
        }

        try {
            $webDb->table('jabatan')->insert([
                'nama_jabatan' => $cleanNama,
                'is_pengurus'  => $isPengurus,
            ]);
            $id = (int) $webDb->insertID();
        } catch (\Throwable $e) {
            $lowerMsg = strtolower($e->getMessage());
            $codeStr  = (string) $e->getCode();
            if (
                $codeStr === '23505'
                || (int) $e->getCode() === 1062
                || str_contains($lowerMsg, 'duplicate key value violates unique constraint')
                || str_contains($lowerMsg, 'uq_jabatan_nama')
            ) {
                $existing = $findExisting();
                if ($existing !== null) {
                    return ['created' => false, 'row' => $existing];
                }
            }

            throw $e;
        }

        $createdRow = null;
        if ($id > 0) {
            $row = $webDb->table('jabatan')
                ->select('id_jabatan, nama_jabatan, is_pengurus')
                ->where('id_jabatan', $id)
                ->get()->getRowArray();

            if (is_array($row)) {
                $createdRow = [
                    'id_jabatan'   => (int) $row['id_jabatan'],
                    'nama_jabatan' => (string) $row['nama_jabatan'],
                    'is_pengurus'  => (int) $row['is_pengurus'],
                ];
            }
        }

        if ($createdRow === null) {
            $createdRow = $findExisting() ?? [
                'id_jabatan'   => $id,
                'nama_jabatan' => $cleanNama,
                'is_pengurus'  => $isPengurus,
            ];
        }

        return ['created' => true, 'row' => $createdRow];
    }

    // POST /api/v1/jabatan  (admin atau pengurus; find-or-create jabatan secara dinamis)
    public function create()
    {
        $input = $this->request->getJSON(true) ?? [];
        if (isset($input['nama_jabatan'])) {
            $input['nama_jabatan'] = trim((string) $input['nama_jabatan']);
        }

        $rules = [
            'nama_jabatan' => 'required|min_length[2]|max_length[100]',
        ];
        if (! $this->validateData($input, $rules)) {
            return $this->fail('Validasi gagal', 422, $this->validator->getErrors());
        }

        $isPengurus = self::parseIsPengurus($input['is_pengurus'] ?? 0);
        if ($isPengurus === null) {
            return $this->fail('Validasi gagal', 422, [
                'is_pengurus' => 'Field is_pengurus harus bernilai 0, 1, atau boolean (true/false).',
            ]);
        }

        // Selalu gunakan koneksi 'web' (ormawa_api_web) untuk operasi INSERT jabatan
        $webDb = $this->db('web');

        try {
            $result = self::findOrCreate($webDb, $input['nama_jabatan'], $isPengurus);
        } catch (\Throwable $e) {
            return $this->dbError($e);
        }

        $row = $result['row'];
        if ($result['created']) {
            $this->response->setHeader('Location', site_url('api/v1/jabatan/' . $row['id_jabatan']));
            return $this->ok($row, 'Jabatan berhasil dibuat', 201);
        }

        return $this->ok($row, 'Jabatan sudah tersedia', 200);
    }
}
