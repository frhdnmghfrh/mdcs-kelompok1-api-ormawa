<?php

if (! function_exists('db_for_role')) {
    function db_for_role(?string $role): \CodeIgniter\Database\BaseConnection
    {
        return \Config\Database::connect($role === 'mahasiswa' ? 'mobile' : 'web');
    }
}