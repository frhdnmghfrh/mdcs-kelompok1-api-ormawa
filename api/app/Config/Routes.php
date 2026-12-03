<?php

use CodeIgniter\Router\RouteCollection;

/** @var RouteCollection $routes */
$routes->get('/', 'Home::index');

// Dokumentasi Swagger UI & OpenAPI spec (agar /docs dan /docs/ tetap jalan di Apache/Render maupun php spark serve)
$routes->get('docs', 'Docs::index');
$routes->get('docs/', 'Docs::index');
$routes->get('docs/openapi.yaml', 'Docs::spec');

$routes->set404Override(static function () {
    service('response')->setStatusCode(404)->setContentType('application/json');
    echo json_encode([
        'status'  => 'error',
        'message' => 'Endpoint tidak ditemukan',
        'data'    => null,
    ]);
});

$routes->group('api/v1', ['namespace' => 'App\Controllers\Api\V1', 'filter' => 'throttle:300,api'], function ($routes) {
    $routes->options('(:any)', static function () {});
    $routes->post('auth/login', 'Auth::login', ['filter' => 'throttle:10,login']);
    $routes->post('auth/register', 'Auth::register', ['filter' => 'throttle:10,register']);
    $routes->post('auth/forgot-password', 'Auth::forgotPassword', ['filter' => 'throttle:5,forgot']);

    $routes->group('', ['filter' => 'auth'], function ($routes) {
        $routes->get('me', 'Auth::me');

        // Pengelolaan Akun (khusus admin)
        $routes->get('users', 'Users::index', ['filter' => 'role:admin']);
        $routes->post('users', 'Users::create', ['filter' => 'role:admin']);
        $routes->put('users/(:num)', 'Users::update/$1', ['filter' => 'role:admin']);

        // Data pendukung
        $routes->get('kategori', 'Master::kategori');
        $routes->get('jabatan', 'Master::jabatan');
        $routes->post('jabatan', 'Jabatan::create', ['filter' => 'role:admin,pengurus']);

        // UKM
        $routes->get('ukm', 'Ukm::index');
        $routes->get('ukm/(:num)', 'Ukm::show/$1');
        $routes->post('ukm', 'Ukm::create', ['filter' => 'role:admin']);
        $routes->put('ukm/(:num)', 'Ukm::update/$1', ['filter' => 'role:admin,pengurus']);
        $routes->delete('ukm/(:num)', 'Ukm::delete/$1', ['filter' => 'role:admin']);

        // Divisi
        $routes->get('ukm/(:num)/divisi', 'Divisi::index/$1');
        $routes->post('ukm/(:num)/divisi', 'Divisi::create/$1', ['filter' => 'role:admin,pengurus']);
        $routes->delete('divisi/(:num)', 'Divisi::delete/$1', ['filter' => 'role:admin,pengurus']);

        // Kegiatan
        $routes->get('ukm/(:num)/kegiatan', 'Kegiatan::index/$1');
        $routes->post('ukm/(:num)/kegiatan', 'Kegiatan::create/$1', ['filter' => 'role:admin,pengurus']);
        $routes->put('kegiatan/(:num)', 'Kegiatan::update/$1', ['filter' => 'role:admin,pengurus']);
        $routes->delete('kegiatan/(:num)', 'Kegiatan::delete/$1', ['filter' => 'role:admin,pengurus']);

        // Anggota
        $routes->get('ukm/(:num)/anggota', 'Anggota::index/$1');
        $routes->post('ukm/(:num)/anggota', 'Anggota::create/$1');
        $routes->post('ukm/(:num)/anggota/sync', 'Anggota::sync/$1', ['filter' => 'role:admin,pengurus']);
        $routes->put('anggota/(:num)', 'Anggota::update/$1', ['filter' => 'role:admin,pengurus']);
        $routes->delete('anggota/(:num)', 'Anggota::leave/$1');
    });
});
