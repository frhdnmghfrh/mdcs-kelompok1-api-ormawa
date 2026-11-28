<?php

namespace App\Filters;

use App\Libraries\AuthContext;
use CodeIgniter\Filters\FilterInterface;
use CodeIgniter\HTTP\RequestInterface;
use CodeIgniter\HTTP\ResponseInterface;

class RoleFilter implements FilterInterface
{
    public function before(RequestInterface $request, $arguments = null)
    {
        $user = AuthContext::$user;

        if (! $user || ! in_array($user->role, $arguments ?? [], true)) {
            return service('response')->setStatusCode(403)->setJSON([
                'status' => 'error', 'message' => 'Anda tidak memiliki hak akses', 'data' => null,
            ]);
        }
    }

    public function after(RequestInterface $request, ResponseInterface $response, $arguments = null)
    {
    }
}