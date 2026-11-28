<?php

namespace App\Filters;

use CodeIgniter\Filters\FilterInterface;
use CodeIgniter\HTTP\RequestInterface;
use CodeIgniter\HTTP\ResponseInterface;

class ThrottleFilter implements FilterInterface
{
    // Pemakaian: 'throttle:JUMLAH,NAMA' -> kira-kira JUMLAH request per menit per IP
    public function before(RequestInterface $request, $arguments = null)
    {
        $limit = (int) ($arguments[0] ?? 60);
        $name  = (string) ($arguments[1] ?? 'api');

        $throttler = service('throttler');
        $key       = md5($name . '|' . $request->getIPAddress());

        if ($throttler->check($key, $limit, 60) === false) {
            return service('response')
                ->setStatusCode(429)
                ->setHeader('Retry-After', (string) $throttler->getTokenTime())
                ->setJSON([
                    'status'  => 'error',
                    'message' => 'Terlalu banyak permintaan. Coba lagi beberapa saat lagi.',
                    'data'    => null,
                ]);
        }
    }

    public function after(RequestInterface $request, ResponseInterface $response, $arguments = null)
    {
    }
}