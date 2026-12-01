<?php

namespace App\Libraries;

use CodeIgniter\Cache\CacheInterface;
use CodeIgniter\HTTP\CURLRequest;
use Config\Services;

/**
 * HTTP Client integrasi ke API Mahasiswa eksternal.
 *
 * - Autentikasi otomatis via POST {MAHASISWA_API_URL}/auth/login
 * - Token JWT disimpan di Cache CI4 selama 50 menit (TTL 3000 detik)
 * - Otomatis refresh token 1x + retry jika endpoint data mengembalikan 401
 * - Timeout minimal 60 detik (mengantisipasi cold-start Render free tier)
 * - Mendukung fallback data lokal jika API eksternal timeout/5xx dan MAHASISWA_API_ALLOW_FALLBACK=true
 */
class MahasiswaApiService
{
    public const TOKEN_CACHE_KEY = 'mahasiswa_api_jwt_token';
    public const TOKEN_CACHE_TTL = 3000; // 50 menit (token eksternal berlaku 60 menit)
    public const MIN_TIMEOUT_SEC = 60;

    private string $baseUrl;
    private string $username;
    private string $password;
    private bool $allowFallback;
    private int $timeout;
    private ?CURLRequest $httpClient;
    private CacheInterface $cache;

    /**
     * @param CURLRequest|null         $httpClient Optional HTTP client (untuk unit testing / DI)
     * @param CacheInterface|null      $cache      Optional cache handler
     * @param array<string,mixed>|null $config     Optional override konfigurasi
     */
    public function __construct(?CURLRequest $httpClient = null, ?CacheInterface $cache = null, ?array $config = null)
    {
        $rawUrl  = $config['url'] ?? $this->readEnv('MAHASISWA_API_URL', '');
        $rawUser = $config['username'] ?? $this->readEnv('MAHASISWA_API_USERNAME', '');
        $rawPass = $config['password'] ?? $this->readEnv('MAHASISWA_API_PASSWORD', '');
        $rawFall = $config['allow_fallback'] ?? $this->readEnv('MAHASISWA_API_ALLOW_FALLBACK', true);
        $rawTime = $config['timeout'] ?? $this->readEnv('MAHASISWA_API_TIMEOUT', self::MIN_TIMEOUT_SEC);

        $this->baseUrl       = rtrim($this->cleanEnvString($rawUrl), '/');
        $this->username      = $this->cleanEnvString($rawUser);
        $this->password      = $this->cleanEnvString($rawPass);
        $this->allowFallback = $this->parseBool($rawFall, true);
        $this->timeout       = max(self::MIN_TIMEOUT_SEC, (int) $rawTime);
        $this->httpClient    = $httpClient;
        $this->cache         = $cache ?? Services::cache();
    }

    public function isFallbackAllowed(): bool
    {
        return $this->allowFallback;
    }

    /**
     * Alias dari findByNim() untuk mengambil & memvalidasi data mahasiswa berdasarkan NIM.
     *
     * @param array<string,mixed> $fallbackInput
     *
     * @return array{
     *   ok: bool,
     *   http_code: int,
     *   source: 'api'|'fallback'|null,
     *   message: string,
     *   data: array<string,mixed>|null,
     *   errors: array<string,string>|null
     * }
     */
    public function getByNim(string $nim, array $fallbackInput = []): array
    {
        return $this->findByNim($nim, $fallbackInput);
    }

    /**
     * Ambil & validasi data mahasiswa berdasarkan NIM dari API Mahasiswa.
     *
     * @param string              $nim           NIM mahasiswa (6-20 digit angka)
     * @param array<string,mixed> $fallbackInput Input fallback opsional (nama, kelas) dari request body
     *
     * @return array{
     *   ok: bool,
     *   http_code: int,
     *   source: 'api'|'fallback'|null,
     *   message: string,
     *   data: array<string,mixed>|null,
     *   errors: array<string,string>|null
     * }
     */
    public function findByNim(string $nim, array $fallbackInput = []): array
    {
        $nim = trim($nim);

        if (! $this->isConfigured()) {
            $missing = [];
            if ($this->baseUrl === '' || ! preg_match('#^https?://[a-zA-Z0-9.-]+#', $this->baseUrl)) {
                $missing[] = 'MAHASISWA_API_URL';
            }
            if ($this->username === '') {
                $missing[] = 'MAHASISWA_API_USERNAME';
            }
            if ($this->password === '') {
                $missing[] = 'MAHASISWA_API_PASSWORD';
            }

            return $this->handleUnavailable(
                $nim,
                $fallbackInput,
                'Konfigurasi env belum lengkap/valid: ' . implode(', ', $missing)
            );
        }

        $tokenResult = $this->getToken(false);
        if (! $tokenResult['ok']) {
            return $this->handleUnavailable($nim, $fallbackInput, $tokenResult['message']);
        }

        $token    = $tokenResult['token'];
        $response = $this->fetchMahasiswa($nim, $token);

        // Jika 401 (token kedaluwarsa/ditolak), hapus cache lalu login ulang 1 kali dan retry
        if ($response['status'] === 401) {
            $this->logStderr("NIM {$nim}: HTTP 401 dari {$response['url']}, mencoba refresh token 1x.");
            $this->cache->delete(self::TOKEN_CACHE_KEY);

            $refreshResult = $this->getToken(true);
            if (! $refreshResult['ok']) {
                return $this->handleUnavailable($nim, $fallbackInput, 'Gagal refresh token: ' . $refreshResult['message']);
            }

            $response = $this->fetchMahasiswa($nim, $refreshResult['token']);
        }

        if ($response['error'] !== null) {
            return $this->handleUnavailable($nim, $fallbackInput, $response['error']);
        }

        $status = $response['status'];
        $body   = $response['json'];

        if ($status === 404) {
            $msg = is_array($body) && ! empty($body['message']) && is_string($body['message'])
                ? $body['message']
                : 'Mahasiswa dengan NIM tersebut tidak ditemukan di API Mahasiswa.';

            return [
                'ok'        => false,
                'http_code' => 404,
                'source'    => 'api',
                'message'   => $msg,
                'data'      => null,
                'errors'    => ['nim' => 'NIM tidak ditemukan pada API Mahasiswa.'],
            ];
        }

        if ($status === 400 || $status === 422) {
            $msg = is_array($body) && ! empty($body['message']) && is_string($body['message'])
                ? $body['message']
                : 'NIM tidak valid menurut API Mahasiswa.';

            return [
                'ok'        => false,
                'http_code' => 422,
                'source'    => 'api',
                'message'   => $msg,
                'data'      => null,
                'errors'    => ['nim' => $msg],
            ];
        }

        if ($status >= 200 && $status < 300) {
            $rawData = is_array($body) && isset($body['data']) && is_array($body['data'])
                ? $body['data']
                : null;

            if ($rawData === null || empty(trim((string) ($rawData['nama'] ?? '')))) {
                return $this->handleUnavailable(
                    $nim,
                    $fallbackInput,
                    "Format response {$response['url']} tidak sesuai atau field nama kosong (HTTP {$status})."
                );
            }

            return [
                'ok'        => true,
                'http_code' => 200,
                'source'    => 'api',
                'message'   => 'Data mahasiswa berhasil divalidasi dari API Mahasiswa.',
                'data'      => $this->normalizeStudentData($rawData, $nim),
                'errors'    => null,
            ];
        }

        // 5xx, 401 kedua, 403, 408, 429, dsb. -> perlakukan sebagai gangguan server eksternal
        return $this->handleUnavailable(
            $nim,
            $fallbackInput,
            "GET {$response['url']} mengembalikan HTTP {$status}."
        );
    }

    /**
     * Petakan data mahasiswa hasil normalisasi ke kolom aktual tabel `mahasiswa_ref`.
     * Kolom aktual di PostgreSQL: nim (VARCHAR 20), nama (VARCHAR 150), kelas (VARCHAR 20), last_sync_at (TIMESTAMP).
     *
     * @param array<string,mixed> $student
     *
     * @return array<string,mixed>
     */
    public function toMahasiswaRefData(array $student, bool $fromApi = true): array
    {
        $row = [
            'nim'   => trim((string) ($student['nim'] ?? '')),
            'nama'  => $this->truncate(trim((string) ($student['nama'] ?? '')), 150),
            'kelas' => isset($student['kelas']) && trim((string) $student['kelas']) !== ''
                ? $this->truncate(trim((string) $student['kelas']), 20)
                : null,
        ];

        if ($fromApi) {
            $row['last_sync_at'] = date('Y-m-d H:i:s');
        }

        return $row;
    }

    /**
     * Ambil token JWT dari cache atau login ke POST /auth/login.
     *
     * @return array{ok: bool, token: ?string, message: string}
     */
    private function getToken(bool $forceRefresh): array
    {
        if (! $forceRefresh) {
            $cached = $this->cache->get(self::TOKEN_CACHE_KEY);
            if (is_string($cached) && trim($cached) !== '') {
                return ['ok' => true, 'token' => $cached, 'message' => 'cached'];
            }
        }

        $url = $this->baseUrl . '/auth/login';

        try {
            $client   = $this->createClient();
            $response = $client->request('POST', $url, [
                'headers' => [
                    'Accept'       => 'application/json',
                    'Content-Type' => 'application/json',
                ],
                'json' => [
                    'username' => $this->username,
                    'password' => $this->password,
                ],
                'http_errors'     => false,
                'timeout'         => $this->timeout,
                'connect_timeout' => $this->timeout,
            ]);
        } catch (\Throwable $e) {
            $msg = "POST {$url} gagal (exception): " . $e->getMessage();
            $this->logStderr($msg);

            return ['ok' => false, 'token' => null, 'message' => $msg];
        }

        $status = $response->getStatusCode();
        $json   = json_decode((string) $response->getBody(), true);

        if ($status < 200 || $status >= 300 || ! is_array($json)) {
            $apiMsg = is_array($json) && isset($json['message']) && is_string($json['message'])
                ? ' (' . $json['message'] . ')'
                : '';
            $msg = "POST {$url} gagal dengan HTTP {$status}{$apiMsg}.";
            $this->logStderr($msg);

            return ['ok' => false, 'token' => null, 'message' => $msg];
        }

        $token = $json['data']['token'] ?? $json['token'] ?? $json['data']['access_token'] ?? $json['access_token'] ?? null;
        if (! is_string($token) || trim($token) === '') {
            $msg = "POST {$url} mengembalikan HTTP {$status} namun tidak memuat field data.token.";
            $this->logStderr($msg);

            return ['ok' => false, 'token' => null, 'message' => $msg];
        }

        $this->cache->save(self::TOKEN_CACHE_KEY, $token, self::TOKEN_CACHE_TTL);

        return ['ok' => true, 'token' => $token, 'message' => 'authenticated'];
    }

    /**
     * Panggil GET {MAHASISWA_API_URL}/integrasi/mahasiswa/{nim}.
     *
     * @return array{url: string, status: int, json: array<string,mixed>|null, error: ?string}
     */
    private function fetchMahasiswa(string $nim, string $token): array
    {
        $url = $this->baseUrl . '/integrasi/mahasiswa/' . rawurlencode($nim);

        try {
            $client   = $this->createClient();
            $response = $client->request('GET', $url, [
                'headers' => [
                    'Accept'        => 'application/json',
                    'Authorization' => 'Bearer ' . $token,
                ],
                'http_errors'     => false,
                'timeout'         => $this->timeout,
                'connect_timeout' => $this->timeout,
            ]);
        } catch (\Throwable $e) {
            $msg = "GET {$url} gagal (exception): " . $e->getMessage();
            $this->logStderr($msg);

            return ['url' => $url, 'status' => 0, 'json' => null, 'error' => $msg];
        }

        $status  = $response->getStatusCode();
        $decoded = json_decode((string) $response->getBody(), true);

        if ($status >= 500 || ($status >= 400 && $status !== 404 && $status !== 401)) {
            $this->logStderr("GET {$url} mengembalikan HTTP {$status}.");
        }

        return [
            'url'    => $url,
            'status' => $status,
            'json'   => is_array($decoded) ? $decoded : null,
            'error'  => null,
        ];
    }

    /**
     * Tangani kondisi API Mahasiswa sedang down/timeout/5xx dengan dukungan fallback lokal opsional.
     *
     * @param array<string,mixed> $fallbackInput
     *
     * @return array{
     *   ok: bool,
     *   http_code: int,
     *   source: 'api'|'fallback'|null,
     *   message: string,
     *   data: array<string,mixed>|null,
     *   errors: array<string,string>|null
     * }
     */
    private function handleUnavailable(string $nim, array $fallbackInput, string $reason): array
    {
        $logMsg = sprintf('[MahasiswaApiService] NIM %s gagal diambil dari API eksternal: %s', $nim, $reason);
        $this->logStderr($logMsg);
        log_message('error', $logMsg);

        if ($this->allowFallback) {
            $source = isset($fallbackInput['fallback']) && is_array($fallbackInput['fallback'])
                ? $fallbackInput['fallback']
                : $fallbackInput;

            $nama = trim((string) ($source['nama'] ?? ''));
            if ($nama !== '' && mb_strlen($nama) >= 2) {
                $normalized = $this->normalizeStudentData([
                    'nim'             => $nim,
                    'nama'            => $nama,
                    'kelas'           => $source['kelas'] ?? null,
                    'jenis_kelamin'   => $source['jenis_kelamin'] ?? null,
                    'email'           => $source['email'] ?? null,
                    'angkatan'        => $source['angkatan'] ?? null,
                    'status_akademik' => $source['status_akademik'] ?? null,
                ], $nim);

                return [
                    'ok'        => true,
                    'http_code' => 200,
                    'source'    => 'fallback',
                    'message'   => 'API Mahasiswa tidak dapat dijangkau; menggunakan data fallback lokal.',
                    'data'      => $normalized,
                    'errors'    => null,
                ];
            }

            return [
                'ok'        => false,
                'http_code' => 503,
                'source'    => null,
                'message'   => 'API Mahasiswa sedang tidak dapat dijangkau (timeout/gangguan server). Coba lagi nanti atau kirim field "nama" (dan opsional "kelas") sebagai data fallback.',
                'data'      => null,
                'errors'    => ['mahasiswa_api' => 'Layanan API Mahasiswa tidak merespons.'],
            ];
        }

        return [
            'ok'        => false,
            'http_code' => 503,
            'source'    => null,
            'message'   => 'API Mahasiswa sedang tidak dapat dijangkau. Silakan coba lagi beberapa saat lagi.',
            'data'      => null,
            'errors'    => ['mahasiswa_api' => 'Layanan API Mahasiswa tidak merespons.'],
        ];
    }

    /**
     * Normalisasi field JSON API Mahasiswa & casting tipe data aman.
     *
     * @param array<string,mixed> $raw
     *
     * @return array<string,mixed>
     */
    private function normalizeStudentData(array $raw, string $fallbackNim): array
    {
        $kelas = isset($raw['kelas']) ? trim((string) $raw['kelas']) : '';
        $jk    = isset($raw['jenis_kelamin']) ? trim((string) $raw['jenis_kelamin']) : '';
        $email = isset($raw['email']) ? trim((string) $raw['email']) : '';
        $stat  = isset($raw['status_akademik']) ? trim((string) $raw['status_akademik']) : '';

        $angkatan = null;
        if (isset($raw['angkatan']) && $raw['angkatan'] !== '' && is_numeric($raw['angkatan'])) {
            $angkatan = (int) $raw['angkatan'];
        }

        return [
            'nim'             => trim((string) ($raw['nim'] ?? $fallbackNim)),
            'nama'            => $this->truncate(trim((string) ($raw['nama'] ?? '')), 150),
            'kelas'           => $kelas !== '' ? $this->truncate($kelas, 20) : null,
            'jenis_kelamin'   => $jk !== '' ? $jk : null,
            'email'           => $email !== '' ? $email : null,
            'angkatan'        => $angkatan,
            'status_akademik' => $stat !== '' ? $stat : null,
        ];
    }

    private function createClient(): CURLRequest
    {
        if ($this->httpClient !== null) {
            return $this->httpClient;
        }

        // Signature CI4: Services::curlrequest(array $options = [], ?ResponseInterface $response = null, ?App $config = null, bool $getShared = true)
        return Services::curlrequest([
            'timeout'         => $this->timeout,
            'connect_timeout' => $this->timeout,
            'http_errors'     => false,
        ], null, null, false);
    }

    private function isConfigured(): bool
    {
        if ($this->baseUrl === '' || $this->username === '' || $this->password === '') {
            return false;
        }

        return (bool) preg_match('#^https?://[a-zA-Z0-9.-]+#', $this->baseUrl);
    }

    /**
     * Baca environment variable secara menyeluruh dari getenv(), $_ENV, $_SERVER, dan helper env() CI4.
     *
     * @param mixed $default
     *
     * @return mixed
     */
    private function readEnv(string $key, $default = null)
    {
        $val = getenv($key);
        if ($val !== false && $val !== '') {
            return $val;
        }

        if (isset($_ENV[$key]) && $_ENV[$key] !== '') {
            return $_ENV[$key];
        }

        if (isset($_SERVER[$key]) && $_SERVER[$key] !== '') {
            return $_SERVER[$key];
        }

        $ciVal = env($key);
        if ($ciVal !== null && $ciVal !== '') {
            return $ciVal;
        }

        return $default;
    }

    /**
     * Tulis log ke stderr / Apache ErrorLog (terlihat langsung di Render Logs)
     * tanpa pernah mencatat password maupun token.
     */
    private function logStderr(string $message): void
    {
        if (ENVIRONMENT !== 'testing') {
            error_log('[MahasiswaApiService] ' . $message);
        }
    }

    private function cleanEnvString($value): string
    {
        if (! is_string($value) && ! is_numeric($value)) {
            return '';
        }

        return trim((string) $value, " \t\n\r\0\x0B'\"");
    }

    private function parseBool($value, bool $default): bool
    {
        if (is_bool($value)) {
            return $value;
        }
        if ($value === null || $value === '') {
            return $default;
        }

        $parsed = filter_var($value, FILTER_VALIDATE_BOOLEAN, FILTER_NULL_ON_FAILURE);
        return $parsed ?? $default;
    }

    private function truncate(string $value, int $maxLength): string
    {
        if (function_exists('mb_substr')) {
            return mb_substr($value, 0, $maxLength);
        }

        return substr($value, 0, $maxLength);
    }
}
