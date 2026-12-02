<?php

namespace App\Controllers;

use CodeIgniter\HTTP\RedirectResponse;

class UsersController extends BaseController
{
    public function index()
    {
        $page    = max(1, (int) ($this->request->getGet('page') ?? 1));
        $perPage = min(50, max(5, (int) ($this->request->getGet('per_page') ?? 10)));
        $search  = trim((string) ($this->request->getGet('search') ?? ''));
        $role    = trim((string) ($this->request->getGet('role') ?? ''));
        $idUkm   = trim((string) ($this->request->getGet('id_ukm') ?? ''));

        $usersRes = $this->api->get('/users', [
            'page'     => $page,
            'per_page' => $perPage,
            'search'   => $search,
            'role'     => $role,
            'id_ukm'   => $idUkm,
        ]);

        if ($redirect = $this->handleUnauthorized($usersRes)) {
            return $redirect;
        }

        $ukmRes = $this->api->get('/ukm', ['per_page' => 100, 'page' => 1]);
        if ($redirect = $this->handleUnauthorized($ukmRes)) {
            return $redirect;
        }

        return view('users/index', $this->viewData([
            'pageTitle'  => 'Kelola Pengguna — Web Admin Ormawa TRPL Polmed',
            'activeMenu' => 'users',
            'apiError'   => $usersRes['ok'] ? null : $usersRes['message'],
            'usersList'  => $usersRes['ok'] && is_array($usersRes['data']) ? $usersRes['data'] : [],
            'meta'       => $usersRes['meta'] ?? ['page' => $page, 'per_page' => $perPage, 'total' => 0, 'total_pages' => 1],
            'ukmList'    => $ukmRes['ok'] && is_array($ukmRes['data']) ? $ukmRes['data'] : [],
            'filters'    => [
                'search'   => $search,
                'role'     => $role,
                'id_ukm'   => $idUkm,
                'per_page' => $perPage,
            ],
        ]));
    }

    public function store(): RedirectResponse
    {
        $username = trim((string) $this->request->getPost('username'));
        $password = (string) $this->request->getPost('password');
        $role     = trim((string) $this->request->getPost('role'));
        $idUkmRaw = trim((string) $this->request->getPost('id_ukm'));
        $nim      = trim((string) $this->request->getPost('nim'));
        $nama     = trim((string) $this->request->getPost('nama'));
        $kelas    = trim((string) $this->request->getPost('kelas'));
        $isActive = trim((string) $this->request->getPost('is_active'));

        $payload = [
            'username'  => $username,
            'password'  => $password,
            'role'      => $role,
            'is_active' => $isActive === '0' ? 0 : 1,
        ];

        if ($role === 'pengurus' && $idUkmRaw !== '') {
            $payload['id_ukm'] = (int) $idUkmRaw;
        }
        if ($nim !== '') {
            $payload['nim'] = $nim;
        }
        if ($nama !== '') {
            $payload['nama'] = $nama;
        }
        if ($kelas !== '') {
            $payload['kelas'] = $kelas;
        }

        $res = $this->api->post('/users', $payload);
        if ($redirect = $this->handleUnauthorized($res)) {
            return $redirect;
        }

        if (! $res['ok']) {
            $oldInput = [
                'username'  => $username,
                'role'      => $role,
                'id_ukm'    => $idUkmRaw,
                'nim'       => $nim,
                'nama'      => $nama,
                'kelas'     => $kelas,
                'is_active' => $isActive === '0' ? '0' : '1',
            ];

            $redirect = redirect()->to('/users')
                ->with('old_input', $oldInput)
                ->with('open_modal', 'createUserModal')
                ->with('error', $res['message']);

            if (is_array($res['errors'])) {
                $redirect = $redirect->with('validation_errors', $res['errors']);
            }

            return $redirect;
        }

        return redirect()->to('/users')->with('success', $res['message'] . " ({$username} · role {$role}).");
    }

    /**
     * Memperbarui data akun pengguna / reset password lewat PUT /api/v1/users/{id} (khusus admin).
     */
    public function update($id = null): RedirectResponse
    {
        $id       = (int) $id;
        $username = trim((string) $this->request->getPost('username'));
        $password = (string) $this->request->getPost('password');
        $role     = trim((string) $this->request->getPost('role'));
        $idUkmRaw = trim((string) $this->request->getPost('id_ukm'));
        $isActive = trim((string) $this->request->getPost('is_active'));

        $payload = [
            'username'  => $username,
            'role'      => $role,
            'is_active' => $isActive === '0' ? 0 : 1,
        ];

        if ($password !== '') {
            $payload['password'] = $password;
        }
        if ($role === 'pengurus') {
            $payload['id_ukm'] = $idUkmRaw !== '' ? (int) $idUkmRaw : null;
        }

        $res = $this->api->put("/users/{$id}", $payload);
        if ($redirect = $this->handleUnauthorized($res)) {
            return $redirect;
        }

        if (! $res['ok']) {
            $redirect = redirect()->to('/users')
                ->with('old_input', [
                    'edit_user_id' => $id,
                    'username'     => $username,
                    'role'         => $role,
                    'id_ukm'       => $idUkmRaw,
                    'is_active'    => $isActive === '0' ? '0' : '1',
                ])
                ->with('open_modal', 'editUserModal')
                ->with('error', $res['message']);

            if (is_array($res['errors'])) {
                $redirect = $redirect->with('validation_errors', $res['errors']);
            }

            return $redirect;
        }

        return redirect()->to('/users')->with('success', $res['message'] . " ({$username}).");
    }
}
