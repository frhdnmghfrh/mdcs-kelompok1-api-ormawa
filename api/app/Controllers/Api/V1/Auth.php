<?php

namespace App\Controllers\Api\V1;

use App\Controllers\Api\BaseApi;
use Firebase\JWT\JWT;

class Auth extends BaseApi
{
    public function login()
    {
        $input = $this->request->getJSON(true) ?? [];

        $rules = [
            'username' => 'required|min_length[3]',
            'password' => 'required',
        ];
        if (! $this->validateData($input, $rules)) {
            return $this->fail('Validasi gagal', 422, $this->validator->getErrors());
        }

        // Koneksi 'mobile' dipakai karena boleh membaca users & mengubah last_login_at
        $db = \Config\Database::connect('mobile');

        $u = $db->table('users')
            ->select('id_user, username, password_hash, role, id_mahasiswa, id_ukm, is_active')
            ->where('username', $input['username'])
            ->get()->getRowArray();

        // Pesan sengaja sama untuk semua kasus gagal
        // Kompatibel untuk tipe SMALLINT (0/1) maupun BOOLEAN PostgreSQL ('t'/'f')
        $isActive = in_array($u['is_active'] ?? null, [true, 1, '1', 't', 'true'], true);
        if (! $u || ! $isActive || ! password_verify($input['password'], $u['password_hash'])) {
            return $this->fail('Username atau password salah', 401);
        }

        $db->table('users')->where('id_user', $u['id_user'])
            ->update(['last_login_at' => date('Y-m-d H:i:s')]);

        $now   = time();
        $token = JWT::encode([
            'iat'  => $now,
            'exp'  => $now + (int) env('JWT_TTL', 3600),
            'sub'  => (int) $u['id_user'],
            'role' => $u['role'],
            'ukm'  => $u['id_ukm'],
            'usr'  => $u['username'],
        ], env('JWT_SECRET'), 'HS256');

        return $this->ok([
            'token'      => $token,
            'token_type' => 'Bearer',
            'expires_in' => (int) env('JWT_TTL', 3600),
            'role'       => $u['role'],
        ], 'Login berhasil');
    }

    public function me()
    {
        $u = $this->user();
        return $this->ok(['id_user' => $u->sub, 'username' => $u->usr, 'role' => $u->role, 'id_ukm' => $u->ukm]);
    }
}