<?php

namespace App\Controllers;

use CodeIgniter\HTTP\RedirectResponse;

class AuthController extends BaseController
{
    public function loginForm()
    {
        if ($this->session->get('auth_token') && is_array($this->session->get('auth_user'))) {
            return redirect()->to('/dashboard');
        }

        return view('auth/login', $this->viewData([
            'pageTitle' => 'Masuk — Web Admin Ormawa TRPL Polmed',
        ]));
    }

    public function login(): RedirectResponse
    {
        $username = trim((string) $this->request->getPost('username'));
        $password = (string) $this->request->getPost('password');

        $loginRes = $this->api->post('/auth/login', [
            'username' => $username,
            'password' => $password,
        ], '');

        if (! $loginRes['ok']) {
            $redirect = redirect()->to('/login')->with('old_input', ['username' => $username]);

            if ($loginRes['code'] === 422 && is_array($loginRes['errors'])) {
                return $redirect
                    ->with('validation_errors', $loginRes['errors'])
                    ->with('error', $loginRes['message']);
            }

            if ($loginRes['code'] === 429) {
                return $redirect->with('warning', 'Terlalu banyak percobaan login (HTTP 429). Tunggu sebentar lalu coba lagi.');
            }

            return $redirect->with('error', $loginRes['message']);
        }

        $data      = is_array($loginRes['data']) ? $loginRes['data'] : [];
        $token     = (string) ($data['token'] ?? '');
        $expiresIn = (int) ($data['expires_in'] ?? 3600);
        $role      = (string) ($data['role'] ?? '');

        if ($token === '') {
            return redirect()->to('/login')->with('error', 'Token autentikasi tidak ditemukan pada respons server API.');
        }

        // Role mahasiswa menggunakan App Mobile (bukan Web Admin)
        if (! in_array($role, ['admin', 'pengurus'], true)) {
            return redirect()->to('/login')
                ->with('old_input', ['username' => $username])
                ->with(
                    'warning',
                    'Akun dengan role "' . $role . '" tidak memiliki akses ke Web Admin. Silakan gunakan Aplikasi Mobile Ormawa.'
                );
        }

        // Ambil profil lengkap pengguna (/me) untuk mengetahui id_user dan id_ukm (khusus pengurus)
        $meRes = $this->api->get('/me', [], $token);
        if (! $meRes['ok'] || ! is_array($meRes['data'])) {
            return redirect()->to('/login')->with('error', 'Gagal memuat profil pengguna dari /me: ' . $meRes['message']);
        }

        $me = $meRes['data'];

        $this->session->set([
            'auth_token'      => $token,
            'auth_expires_at' => time() + $expiresIn,
            'auth_user'       => [
                'id_user'  => (int) ($me['id_user'] ?? 0),
                'username' => (string) ($me['username'] ?? $username),
                'nama'     => isset($me['nama']) && trim((string) $me['nama']) !== '' ? (string) $me['nama'] : null,
                'kelas'    => isset($me['kelas']) && trim((string) $me['kelas']) !== '' ? (string) $me['kelas'] : null,
                'role'     => (string) ($me['role'] ?? $role),
                'id_ukm'   => isset($me['id_ukm']) && $me['id_ukm'] !== null && $me['id_ukm'] !== ''
                    ? (int) $me['id_ukm']
                    : null,
            ],
        ]);

        return redirect()->to('/dashboard')->with(
            'success',
            'Selamat datang, ' . ($me['username'] ?? $username) . ' (' . ucfirst((string) ($me['role'] ?? $role)) . ').'
        );
    }

    public function logout(): RedirectResponse
    {
        $this->clearAuthSession();

        return redirect()->to('/login')->with('success', 'Anda telah keluar dari Web Admin.');
    }

    /**
     * Mengubah alamat Base URL Web API untuk sesi saat ini (berguna saat demo beralih antara localhost dan LAN WiFi).
     */
    public function updateApiConfig(): RedirectResponse
    {
        $action   = (string) $this->request->getPost('action');
        $redirect = (string) $this->request->getPost('redirect_to');
        if ($redirect === '' || ! str_starts_with($redirect, '/')) {
            $redirect = $this->currentUser() ? '/dashboard' : '/login';
        }

        if ($action === 'reset') {
            $this->api->setCustomBaseUrl(null);

            return redirect()->to($redirect)->with('success', 'URL Web API dikembalikan ke default (' . $this->api->getDefaultBaseUrl() . ').');
        }

        $newUrl = trim((string) $this->request->getPost('api_base_url'));
        if (! preg_match('#^https?://[a-zA-Z0-9.\-:]+(/[^\s]*)?$#', $newUrl)) {
            return redirect()->to($redirect)->with('error', 'Format URL Web API tidak valid. Contoh: http://localhost:8080/api/v1');
        }

        $this->api->setCustomBaseUrl($newUrl);

        return redirect()->to($redirect)->with('success', 'URL Web API diubah ke ' . $this->api->getBaseUrl());
    }
}
