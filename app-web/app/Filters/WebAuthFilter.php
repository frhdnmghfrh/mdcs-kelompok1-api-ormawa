<?php

namespace App\Filters;

use CodeIgniter\Filters\FilterInterface;
use CodeIgniter\HTTP\RequestInterface;
use CodeIgniter\HTTP\ResponseInterface;

/**
 * Memastikan pengguna sudah login dengan token JWT aktif dan memiliki role admin / pengurus.
 */
class WebAuthFilter implements FilterInterface
{
    public function before(RequestInterface $request, $arguments = null)
    {
        $session = session();
        $token   = (string) $session->get('auth_token');
        $user    = $session->get('auth_user');
        $expAt   = (int) $session->get('auth_expires_at');

        if ($token === '' || ! is_array($user)) {
            return redirect()->to('/login')->with('warning', 'Silakan login terlebih dahulu untuk mengakses Web Admin.');
        }

        if ($expAt > 0 && time() >= $expAt) {
            $session->remove(['auth_token', 'auth_user', 'auth_expires_at']);

            return redirect()->to('/login')->with('warning', 'Sesi login Anda telah berakhir. Silakan login kembali.');
        }

        $role = (string) ($user['role'] ?? '');
        if (! in_array($role, ['admin', 'pengurus'], true)) {
            $session->remove(['auth_token', 'auth_user', 'auth_expires_at']);

            return redirect()->to('/login')->with('error', 'Akses ditolak: Web Admin hanya untuk role Admin dan Pengurus UKM.');
        }

        return null;
    }

    public function after(RequestInterface $request, ResponseInterface $response, $arguments = null)
    {
        return null;
    }
}
