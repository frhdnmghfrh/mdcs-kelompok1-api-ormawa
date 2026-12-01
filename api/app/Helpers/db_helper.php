<?php

if (! function_exists('db_group_for_role')) {
    /**
     * Tentukan grup koneksi database least-privilege ('web' atau 'mobile').
     *
     * Aturan prinsip least-privilege:
     * - Role 'mahasiswa' SELALU memakai koneksi 'mobile' (tidak dapat dinaikkan ke 'web' lewat header).
     * - Role 'admin' / 'pengurus' memakai koneksi 'web', namun boleh diturunkan ke 'mobile'
     *   pada operasi read-only (GET) apabila client mengirim header X-Client-Type: mobile.
     * - Request publik tanpa role: operasi tulis (mis. auth/register) memakai 'web';
     *   operasi baca/login memakai 'web' jika X-Client-Type: web, selain itu default 'mobile'.
     */
    function db_group_for_role(?string $role, ?string $clientType = null, bool $isWrite = false): string
    {
        $client = $clientType !== null ? strtolower(trim($clientType)) : null;

        if ($role === 'mahasiswa') {
            return 'mobile';
        }

        if ($role === 'admin' || $role === 'pengurus') {
            if ($client === 'mobile' && ! $isWrite) {
                return 'mobile';
            }

            return 'web';
        }

        if ($isWrite) {
            return 'web';
        }

        return $client === 'web' ? 'web' : 'mobile';
    }
}

if (! function_exists('db_for_role')) {
    function db_for_role(?string $role, ?string $clientType = null, bool $isWrite = false): \CodeIgniter\Database\BaseConnection
    {
        return \Config\Database::connect(db_group_for_role($role, $clientType, $isWrite));
    }
}
