<?php

use CodeIgniter\Router\RouteCollection;

/** @var RouteCollection $routes */

// Health check publik untuk Render
$routes->get('health', static function () {
    return service('response')->setStatusCode(200)->setJSON([
        'status'  => 'ok',
        'service' => 'ormawa-web-admin',
    ]);
});

// Autentikasi & pengaturan URL Web API (untuk kemudahan demo lokal/LAN/Render)
$routes->get('login', 'AuthController::loginForm');
$routes->post('login', 'AuthController::login');
$routes->post('logout', 'AuthController::logout');
$routes->post('api-config', 'AuthController::updateApiConfig');

// Area Web Admin (wajib login dengan token JWT sebagai admin atau pengurus)
$routes->group('', ['filter' => 'webauth'], static function ($routes) {
    $routes->get('/', 'DashboardController::index');
    $routes->get('dashboard', 'DashboardController::index');

    // Manajemen Akun Pengguna (khusus admin)
    $routes->get('users', 'UsersController::index', ['filter' => 'adminonly']);
    $routes->post('users', 'UsersController::store', ['filter' => 'adminonly']);
    $routes->post('users/(:num)/update', 'UsersController::update/$1', ['filter' => 'adminonly']);

    // UKM & LPM
    $routes->get('ukm', 'UkmController::index');
    $routes->post('ukm', 'UkmController::store', ['filter' => 'adminonly']);
    $routes->get('ukm/(:num)', 'UkmController::show/$1');
    $routes->post('ukm/(:num)/update', 'UkmController::update/$1');
    $routes->post('ukm/(:num)/delete', 'UkmController::delete/$1', ['filter' => 'adminonly']);

    // Divisi per UKM
    $routes->post('ukm/(:num)/divisi', 'DivisiController::store/$1');
    $routes->post('ukm/(:num)/divisi/(:num)/delete', 'DivisiController::delete/$1/$2');

    // Kegiatan per UKM
    $routes->post('ukm/(:num)/kegiatan', 'KegiatanController::store/$1');
    $routes->post('ukm/(:num)/kegiatan/(:num)/update', 'KegiatanController::update/$1/$2');
    $routes->post('ukm/(:num)/kegiatan/(:num)/delete', 'KegiatanController::delete/$1/$2');

    // Anggota & Pengurus per UKM
    $routes->post('ukm/(:num)/anggota', 'AnggotaController::store/$1');
    $routes->post('ukm/(:num)/anggota/sync', 'AnggotaController::sync/$1');
    $routes->post('ukm/(:num)/anggota/(:num)/update', 'AnggotaController::update/$1/$2');
    $routes->post('ukm/(:num)/anggota/(:num)/leave', 'AnggotaController::leave/$1/$2');
});
