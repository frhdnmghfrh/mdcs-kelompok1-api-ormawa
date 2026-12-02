<?php

namespace App\Controllers\Api;

use App\Controllers\BaseController;
use App\Libraries\AuthContext;
use CodeIgniter\HTTP\ResponseInterface;

abstract class BaseApi extends BaseController
{
    protected $helpers = ['db'];
    /** Data user dari token (isi: sub, role, ukm, mhs, nim, usr). Null jika tidak login. */
    protected function user(): ?object
    {
        return AuthContext::$user;
    }

    /** Ambil tipe client dari header X-Client-Type (web|mobile), jika dikirim. */
    protected function clientType(): ?string
    {
        $raw = strtolower(trim($this->request->getHeaderLine('X-Client-Type')));

        return in_array($raw, ['web', 'mobile'], true) ? $raw : null;
    }

    /** Tentukan grup koneksi DB least-privilege ('web' atau 'mobile') untuk request saat ini. */
    protected function dbGroup(?string $overrideGroup = null): string
    {
        if ($overrideGroup !== null && in_array($overrideGroup, ['web', 'mobile'], true)) {
            return $overrideGroup;
        }

        $method  = strtoupper($this->request->getMethod());
        $isWrite = ! in_array($method, ['GET', 'HEAD', 'OPTIONS'], true);
        $role    = $this->user()->role ?? null;

        return db_group_for_role($role, $this->clientType(), $isWrite);
    }

    /** Ambil koneksi DB least-privilege ('web' atau 'mobile') sesuai role & X-Client-Type. */
    protected function db(?string $overrideGroup = null): \CodeIgniter\Database\BaseConnection
    {
        return \Config\Database::connect($this->dbGroup($overrideGroup));
    }

    protected function ok($data = null, string $msg = 'Berhasil', int $code = 200, array $meta = []): ResponseInterface
    {
        $body = ['status' => 'success', 'message' => $msg, 'data' => $data];
        if ($meta) {
            $body['meta'] = $meta;
        }
        return $this->response->setStatusCode($code)->setJSON($body);
    }

    protected function fail(string $msg, int $code, $errors = null): ResponseInterface
    {
        return $this->response->setStatusCode($code)->setJSON([
            'status'  => 'error',
            'message' => $msg,
            'data'    => null,
            'errors'  => $errors,
        ]);
    }

    /** Petakan error database (PostgreSQL & MySQL) ke kode HTTP tanpa membocorkan detail server. */
    protected function dbError(\Throwable $e): ResponseInterface
    {
        $rawMsg = $e->getMessage();
        log_message('error', $rawMsg);

        // 1. Custom error dari Stored Procedure / Trigger PostgreSQL ([45001] -> 409, [45002] -> 422)
        if (preg_match('/\[45001\]\s*(.+?)(?:\r?\n(?:CONTEXT|DETAIL|HINT):|\z)/s', $rawMsg, $m)) {
            return $this->fail(trim($m[1]), 409);
        }
        if (preg_match('/\[45002\]\s*(.+?)(?:\r?\n(?:CONTEXT|DETAIL|HINT):|\z)/s', $rawMsg, $m)) {
            return $this->fail(trim($m[1]), 422);
        }

        // 2. Fallback pesan error PostgreSQL (pg_query mengembalikan code 0, detail ada di message)
        $lower = strtolower(html_entity_decode($rawMsg, ENT_QUOTES | ENT_HTML5, 'UTF-8'));
        if (str_contains($lower, 'konflik update:')) {
            if (preg_match('/ERROR:\s*(.+?)(?:\r?\n(?:CONTEXT|DETAIL|HINT):|\z)/s', $rawMsg, $m)) {
                return $this->fail(trim($m[1]), 409);
            }
            return $this->fail('Konflik update: data sudah diubah pengguna lain. Muat ulang data.', 409);
        }
        if (str_contains($lower, 'uq_kean_satu_ormawa_aktif')) {
            return $this->fail('Mahasiswa sudah terdaftar aktif di organisasi lain. Keluar terlebih dahulu sebelum mengaktifkan di organisasi ini.', 409);
        }
        if (
            str_contains($lower, 'duplicate key value violates unique constraint')
            || (str_contains($lower, 'update or delete on table') && str_contains($lower, 'foreign key constraint'))
        ) {
            return $this->fail('Konflik data: duplikat atau masih dipakai data lain.', 409);
        }
        if (
            str_contains($lower, 'foreign key constraint')
            || str_contains($lower, 'violates check constraint')
            || str_contains($lower, 'violates not-null constraint')
            || str_contains($lower, 'invalid input syntax')
        ) {
            return $this->fail('Data tidak valid (referensi tidak ada atau melanggar aturan data).', 422);
        }

        // 3. Fallback SQLSTATE string (PDO) & kode error integer (MySQLi)
        $codeStr = (string) $e->getCode();
        if ($codeStr === '42501' || str_contains($lower, 'permission denied')) {
            return $this->fail('Koneksi database tidak memiliki izin untuk operasi ini.', 403);
        }
        if ($codeStr === '23505') {
            return $this->fail('Konflik data: duplikat atau masih dipakai data lain.', 409);
        }
        if (in_array($codeStr, ['23503', '23514', '23502', '22P02'], true)) {
            return $this->fail('Data tidak valid (referensi tidak ada atau melanggar aturan data).', 422);
        }

        return match ((int) $e->getCode()) {
            // 45001/45002 hanya dilempar oleh SP & trigger kita, pesannya aman ditampilkan
            45001 => $this->fail($rawMsg, 409),
            45002 => $this->fail($rawMsg, 422),
            1062, 1451 => $this->fail('Konflik data: duplikat atau masih dipakai data lain.', 409),
            1452, 3819 => $this->fail('Data tidak valid (referensi tidak ada atau melanggar aturan data).', 422),
            default    => $this->fail('Terjadi kesalahan pada server.', 500),
        };
    }

    /** Admin boleh semua UKM; pengurus hanya UKM yang dikelolanya. */
    protected function canManageUkm(int $idUkm): bool
    {
        $u = $this->user();
        return $u->role === 'admin' || ($u->role === 'pengurus' && (int) $u->ukm === $idUkm);
    }
}