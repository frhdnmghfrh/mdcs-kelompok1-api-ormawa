<?php

namespace App\Controllers;

use CodeIgniter\HTTP\ResponseInterface;

class Docs extends BaseController
{
    public function index(): ResponseInterface
    {
        $path = FCPATH . 'docs' . DIRECTORY_SEPARATOR . 'index.html';
        if (! is_file($path)) {
            return $this->response->setStatusCode(404)->setJSON([
                'status'  => 'error',
                'message' => 'Halaman dokumentasi Swagger tidak ditemukan',
                'data'    => null,
            ]);
        }

        return $this->response
            ->setStatusCode(200)
            ->setContentType('text/html; charset=utf-8')
            ->setBody((string) file_get_contents($path));
    }

    public function spec(): ResponseInterface
    {
        $path = FCPATH . 'docs' . DIRECTORY_SEPARATOR . 'openapi.yaml';
        if (! is_file($path)) {
            return $this->response->setStatusCode(404)->setJSON([
                'status'  => 'error',
                'message' => 'File spesifikasi OpenAPI tidak ditemukan',
                'data'    => null,
            ]);
        }

        return $this->response
            ->setStatusCode(200)
            ->setContentType('application/yaml; charset=utf-8')
            ->setBody((string) file_get_contents($path));
    }
}
