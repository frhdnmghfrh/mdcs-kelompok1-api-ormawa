<?php

namespace App\Controllers;

use CodeIgniter\HTTP\ResponseInterface;

class Home extends BaseController
{
    public function index(): ResponseInterface
    {
        return $this->response->setStatusCode(200)->setJSON([
            'status'  => 'success',
            'message' => 'API Ormawa Kelompok 1 aktif',
        ]);
    }
}
