<?php

namespace App\Filters;

use App\Libraries\AuthContext;
use CodeIgniter\Filters\FilterInterface;
use CodeIgniter\HTTP\RequestInterface;
use CodeIgniter\HTTP\ResponseInterface;
use Firebase\JWT\JWT;
use Firebase\JWT\Key;

class AuthFilter implements FilterInterface
{
    public function before(RequestInterface $request, $arguments = null)
    {
        $header = $request->getHeaderLine('Authorization');

        if (! preg_match('/^Bearer\s+(.+)$/i', $header, $m)) {
            return $this->deny('Token tidak ditemukan', 401);
        }

        try {
            AuthContext::$user = JWT::decode($m[1], new Key(env('JWT_SECRET'), 'HS256'));
        } catch (\Throwable $e) {
            return $this->deny('Token tidak valid atau sudah kedaluwarsa', 401);
        }
    }

    public function after(RequestInterface $request, ResponseInterface $response, $arguments = null)
    {
    }

    private function deny(string $msg, int $code): ResponseInterface
    {
        return service('response')->setStatusCode($code)->setJSON([
            'status' => 'error', 'message' => $msg, 'data' => null,
        ]);
    }
}