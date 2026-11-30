<?php

namespace App\Filters;

use CodeIgniter\Filters\FilterInterface;
use CodeIgniter\HTTP\RequestInterface;
use CodeIgniter\HTTP\ResponseInterface;

/**
 * Membatasi endpoint tertentu hanya untuk role admin.
 */
class AdminOnlyFilter implements FilterInterface
{
    public function before(RequestInterface $request, $arguments = null)
    {
        $user = session('auth_user');
        if (! is_array($user) || ($user['role'] ?? '') !== 'admin') {
            return redirect()->to('/ukm')->with('error', 'Akses ditolak (HTTP 403): Fitur ini hanya tersedia untuk Admin.');
        }

        return null;
    }

    public function after(RequestInterface $request, ResponseInterface $response, $arguments = null)
    {
        return null;
    }
}
