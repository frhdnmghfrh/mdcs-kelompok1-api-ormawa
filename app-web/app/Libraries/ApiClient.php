<?php

namespace App\Libraries;

use Config\Services;
use Throwable;

/**
 * HTTP Client terpusat untuk berkomunikasi dengan Web API Ormawa (CodeIgniter 4 REST API).
 *
 * Sesuai arsitektur K6 MDCS: App Web TIDAK mengakses database PostgreSQL secara langsung.
 * Seluruh operasi login, baca data, dan CRUD dijalankan lewat Web API dengan token JWT.
 */
class ApiClient
{
    private const SESSION_BASE_URL_KEY = 'custom_api_base_url';

    public function getBaseUrl(): string
    {
        $custom = trim((string) session(self::SESSION_BASE_URL_KEY));
        if ($custom !== '') {
            return rtrim($custom, '/');
        }

        $envUrl = trim((string) env('API_BASE_URL', 'https://mdcs-kelompok1-api-ormawa.onrender.com/api/v1'));

        return rtrim($envUrl, '/');
    }

    public function getDefaultBaseUrl(): string
    {
        return rtrim(trim((string) env('API_BASE_URL', 'https://mdcs-kelompok1-api-ormawa.onrender.com/api/v1')), '/');
    }

    public function hasCustomBaseUrl(): bool
    {
        return trim((string) session(self::SESSION_BASE_URL_KEY)) !== '';
    }

    public function setCustomBaseUrl(?string $url): void
    {
        $clean = trim((string) $url);
        if ($clean === '') {
            session()->remove(self::SESSION_BASE_URL_KEY);

            return;
        }

        session()->set(self::SESSION_BASE_URL_KEY, rtrim($clean, '/'));
    }

    public function getSwaggerUrl(): string
    {
        $base = $this->getBaseUrl();
        $root = preg_replace('#/api/v\d+$#i', '', $base);
        if (is_string($root) && $root !== '' && $root !== $base) {
            return rtrim($root, '/') . '/docs/';
        }

        return (string) env('API_SWAGGER_URL', 'https://mdcs-kelompok1-api-ormawa.onrender.com/docs/');
    }

    public function get(string $path, array $query = [], ?string $overrideToken = null): array
    {
        return $this->request('GET', $path, ['query' => $query], $overrideToken);
    }

    public function post(string $path, array $body = [], ?string $overrideToken = null): array
    {
        return $this->request('POST', $path, ['json' => $body], $overrideToken);
    }

    public function put(string $path, array $body = [], ?string $overrideToken = null): array
    {
        return $this->request('PUT', $path, ['json' => $body], $overrideToken);
    }

    public function delete(string $path, array $query = [], ?string $overrideToken = null): array
    {
        return $this->request('DELETE', $path, ['query' => $query], $overrideToken);
    }

    private function request(string $method, string $path, array $payload = [], ?string $overrideToken = null): array
    {
        $url   = $this->getBaseUrl() . '/' . ltrim($path, '/');
        $token = $overrideToken ?? (string) session('auth_token');

        $headers = [
            'Accept'        => 'application/json',
            'X-Client-Type' => 'web',
        ];
        if ($token !== '') {
            $headers['Authorization'] = 'Bearer ' . $token;
        }

        $options = [
            'headers'         => $headers,
            'http_errors'     => false,
            'timeout'         => 75,
            'connect_timeout' => 15,
        ];

        if (! empty($payload['query'])) {
            $filteredQuery = array_filter(
                $payload['query'],
                static fn ($v) => $v !== null && $v !== ''
            );
            if ($filteredQuery !== []) {
                $options['query'] = $filteredQuery;
            }
        }

        if (array_key_exists('json', $payload)) {
            $options['json'] = $payload['json'];
        }

        try {
            $client   = Services::curlrequest(['http_errors' => false], null, null, false);
            $response = $client->request($method, $url, $options);
            $code     = $response->getStatusCode();
            $rawBody  = (string) $response->getBody();
            $decoded  = json_decode($rawBody, true);

            if (! is_array($decoded)) {
                return [
                    'ok'      => false,
                    'code'    => $code,
                    'status'  => 'error',
                    'message' => $code >= 500
                        ? "Server API mengembalikan kesalahan (HTTP {$code})."
                        : "Respons API tidak valid (HTTP {$code}).",
                    'data'    => null,
                    'meta'    => null,
                    'errors'  => null,
                ];
            }

            $apiStatus = (string) ($decoded['status'] ?? ($code >= 200 && $code < 300 ? 'success' : 'error'));
            $isOk      = $code >= 200 && $code < 300 && $apiStatus === 'success';

            return [
                'ok'      => $isOk,
                'code'    => $code,
                'status'  => $apiStatus,
                'message' => (string) ($decoded['message'] ?? ($isOk ? 'Berhasil' : "Permintaan gagal (HTTP {$code}).")),
                'data'    => $decoded['data'] ?? null,
                'meta'    => isset($decoded['meta']) && is_array($decoded['meta']) ? $decoded['meta'] : null,
                'errors'  => isset($decoded['errors']) && is_array($decoded['errors']) ? $decoded['errors'] : null,
            ];
        } catch (Throwable $e) {
            log_message('error', '[ApiClient] {method} {url} gagal: {msg}', [
                'method' => $method,
                'url'    => $url,
                'msg'    => $e->getMessage(),
            ]);

            $errMsg = $e->getMessage();
            $isTimeout = stripos($errMsg, 'timed out') !== false || stripos($errMsg, 'timeout') !== false;

            return [
                'ok'      => false,
                'code'    => 0,
                'status'  => 'error',
                'message' => $isTimeout
                    ? 'Permintaan ke Web API melebihi batas waktu (timeout). Server Render gratis mungkin baru bangun dari sleep (~50 detik) — silakan coba klik lagi.'
                    : 'Tidak dapat terhubung ke server Web API (' . $this->getBaseUrl() . '). Pastikan koneksi internet aktif dan server API berjalan.',
                'data'    => null,
                'meta'    => null,
                'errors'  => null,
            ];
        }
    }
}
