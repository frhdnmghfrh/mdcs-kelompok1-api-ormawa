<?php

namespace App\Controllers\Api;

use App\Controllers\BaseController;
use App\Libraries\AuthContext;
use CodeIgniter\HTTP\ResponseInterface;

abstract class BaseApi extends BaseController
{
    protected $helpers = ['db'];
    /** Data user dari token (isi: sub, role, ukm, usr). Null jika tidak login. */
    protected function user(): ?object
    {
        return AuthContext::$user;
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

    /** Petakan error database ke kode HTTP tanpa membocorkan detail server. */
        /** Petakan error database ke kode HTTP tanpa membocorkan detail server. */
    protected function dbError(\Throwable $e): ResponseInterface
    {
        log_message('error', $e->getMessage());

        return match ((int) $e->getCode()) {
            // 45001/45002 hanya dilempar oleh SP & trigger kita, pesannya aman ditampilkan
            45001 => $this->fail($e->getMessage(), 409),
            45002 => $this->fail($e->getMessage(), 422),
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