<?php

use App\Libraries\MahasiswaApiService;
use CodeIgniter\Cache\Handlers\DummyHandler;
use CodeIgniter\HTTP\CURLRequest;
use CodeIgniter\HTTP\Response;
use CodeIgniter\Test\CIUnitTestCase;
use CodeIgniter\Test\FeatureTestTrait;
use Config\App;
use Config\Cache;

/**
 * @internal
 */
final class OrmawaIntegrationTest extends CIUnitTestCase
{
    use FeatureTestTrait;

    protected function setUp(): void
    {
        parent::setUp();
        helper('db');
    }

    public function testDbGroupLeastPrivilegeSelection(): void
    {
        // Mahasiswa SELALU dipaksa ke koneksi 'mobile', meski mencoba mengirim X-Client-Type: web
        $this->assertSame('mobile', db_group_for_role('mahasiswa', null, false));
        $this->assertSame('mobile', db_group_for_role('mahasiswa', 'web', true));

        // Admin & pengurus default 'web', dan hanya boleh diturunkan ke 'mobile' pada operasi baca (GET)
        $this->assertSame('web', db_group_for_role('admin', null, false));
        $this->assertSame('web', db_group_for_role('admin', 'mobile', true));
        $this->assertSame('mobile', db_group_for_role('admin', 'mobile', false));
        $this->assertSame('web', db_group_for_role('pengurus', 'web', true));
        $this->assertSame('mobile', db_group_for_role('pengurus', 'mobile', false));

        // Publik (tanpa role): login default 'mobile' (atau 'web' jika header web), write (register) ke 'web'
        $this->assertSame('mobile', db_group_for_role(null, null, false));
        $this->assertSame('web', db_group_for_role(null, 'web', false));
        $this->assertSame('web', db_group_for_role(null, 'mobile', true));
    }

    public function testMahasiswaApiServiceCachesTokenAndRetries401(): void
    {
        $cache = new class () extends DummyHandler {
            private array $store = [];

            public function get(string $key): mixed
            {
                return $this->store[$key] ?? null;
            }

            public function save(string $key, $value, int $ttl = 60): bool
            {
                $this->store[$key] = $value;
                return true;
            }

            public function delete(string $key): bool
            {
                unset($this->store[$key]);
                return true;
            }
        };

        $calls = [];
        $mockClient = $this->createMock(CURLRequest::class);
        $mockClient->method('request')->willReturnCallback(function (string $method, string $url, array $options) use (&$calls) {
            $calls[] = [$method, $url, $options['headers']['Authorization'] ?? null];
            $res = new Response(new App());

            // 1. Login pertama
            if (count($calls) === 1) {
                return $res->setStatusCode(200)->setBody(json_encode([
                    'status' => 'success',
                    'data'   => ['token' => 'tok_expired'],
                ]));
            }
            // 2. GET mahasiswa -> 401 (memicu refresh token)
            if (count($calls) === 2) {
                return $res->setStatusCode(401)->setBody(json_encode([
                    'status'  => 'error',
                    'message' => 'Token expired',
                ]));
            }
            // 3. Re-login otomatis
            if (count($calls) === 3) {
                return $res->setStatusCode(200)->setBody(json_encode([
                    'status' => 'success',
                    'data'   => ['token' => 'tok_fresh'],
                ]));
            }
            // 4. Retry GET mahasiswa -> 200 OK
            return $res->setStatusCode(200)->setBody(json_encode([
                'status'  => 'success',
                'message' => 'OK',
                'data'    => [
                    'nim'             => '2405181127',
                    'nama'            => 'PUTRI MASHITA NURIYADI',
                    'jenis_kelamin'   => 'P',
                    'email'           => 'putrimashita@students.polmed.ac.id',
                    'kelas'           => 'TRPL 5B',
                    'angkatan'        => '2024',
                    'status_akademik' => 'Aktif',
                ],
            ]));
        });

        $svc = new MahasiswaApiService($mockClient, $cache, [
            'url'            => 'https://mahasiswa.onrender.com/api/v1',
            'username'       => 'svc_ormawa',
            'password'       => 'secret',
            'allow_fallback' => true,
            'timeout'        => 60,
        ]);

        $result = $svc->findByNim('2405181127');

        $this->assertTrue($result['ok']);
        $this->assertSame(200, $result['http_code']);
        $this->assertSame('api', $result['source']);
        $this->assertSame('2405181127', $result['data']['nim']);
        $this->assertSame('PUTRI MASHITA NURIYADI', $result['data']['nama']);
        $this->assertSame('TRPL 5B', $result['data']['kelas']);
        $this->assertSame(2024, $result['data']['angkatan']);
        $this->assertCount(4, $calls);
        $this->assertSame('Bearer tok_fresh', $calls[3][2]);
        $this->assertSame('tok_fresh', $cache->get(MahasiswaApiService::TOKEN_CACHE_KEY));

        $refRow = $svc->toMahasiswaRefData($result['data'], true);
        $this->assertArrayHasKey('nim', $refRow);
        $this->assertArrayHasKey('nama', $refRow);
        $this->assertArrayHasKey('kelas', $refRow);
        $this->assertArrayHasKey('last_sync_at', $refRow);
        $this->assertArrayNotHasKey('angkatan', $refRow);
    }

    public function testMahasiswaApiServiceHandles404And5xxFallback(): void
    {
        $cache = new DummyHandler(new Cache());

        // Kasus 404: tidak boleh fallback meskipun allow_fallback=true
        $client404 = $this->createMock(CURLRequest::class);
        $client404->method('request')->willReturnCallback(function (string $method) {
            $res = new Response(new App());
            if ($method === 'POST') {
                return $res->setStatusCode(200)->setBody(json_encode(['data' => ['token' => 'tok1']]));
            }
            return $res->setStatusCode(404)->setBody(json_encode(['status' => 'error', 'message' => 'NIM tidak ditemukan']));
        });

        $svc404 = new MahasiswaApiService($client404, $cache, [
            'url'            => 'https://mahasiswa.onrender.com/api/v1',
            'username'       => 'svc_ormawa',
            'password'       => 'secret',
            'allow_fallback' => true,
        ]);

        $res404 = $svc404->findByNim('9999999999', ['nama' => 'Fallback Nama', 'kelas' => 'TRPL 5B']);
        $this->assertFalse($res404['ok']);
        $this->assertSame(404, $res404['http_code']);

        // Kasus 503/timeout dengan fallback aktif + data fallback dikirim
        $client500 = $this->createMock(CURLRequest::class);
        $client500->method('request')->willThrowException(new \RuntimeException('cURL timeout'));

        $svcFallback = new MahasiswaApiService($client500, $cache, [
            'url'            => 'https://mahasiswa.onrender.com/api/v1',
            'username'       => 'svc_ormawa',
            'password'       => 'secret',
            'allow_fallback' => true,
        ]);

        $resFb = $svcFallback->findByNim('2405181127', ['nama' => 'Putri Fallback', 'kelas' => 'TRPL 5B']);
        $this->assertTrue($resFb['ok']);
        $this->assertSame('fallback', $resFb['source']);
        $this->assertSame('Putri Fallback', $resFb['data']['nama']);

        // Kasus timeout tanpa data fallback -> 503
        $resNoFb = $svcFallback->findByNim('2405181127');
        $this->assertFalse($resNoFb['ok']);
        $this->assertSame(503, $resNoFb['http_code']);
    }

    public function testMahasiswaApiServiceCreatesDefaultCurlRequestWithoutTypeError(): void
    {
        // Memastikan Services::curlrequest() dipanggil dengan urutan argumen CI4 yang benar
        $svc = new MahasiswaApiService(null, new DummyHandler(new Cache()), [
            'url'            => 'https://mahasiswa.onrender.com/api/v1',
            'username'       => 'svc_ormawa',
            'password'       => 'secret',
            'allow_fallback' => false,
            'timeout'        => 60,
        ]);

        $ref = new \ReflectionMethod($svc, 'createClient');
        $ref->setAccessible(true);
        $client = $ref->invoke($svc);

        $this->assertInstanceOf(CURLRequest::class, $client);
    }

    public function testDocsEndpointsServeSwaggerUiAndOpenApiSpec(): void
    {
        $resHtml = $this->get('/docs');
        $resHtml->assertStatus(200);
        $resHtml->assertSee('swagger-ui');

        $resSpec = $this->get('/docs/openapi.yaml');
        $resSpec->assertStatus(200);
        $resSpec->assertSee('/auth/register');
        $resSpec->assertSee('/ukm/{id}/anggota');
        $resSpec->assertSee('/users');
    }

    public function testDatabaseConfigReadsUnderscoreEnvVarsForWebAndMobile(): void
    {
        putenv('database_web_username=ormawa_api_web_test');
        putenv('database_mobile_username=ormawa_api_mobile_test');
        $_ENV['database_web_username']    = 'ormawa_api_web_test';
        $_ENV['database_mobile_username'] = 'ormawa_api_mobile_test';

        try {
            // Hapus dotted env sementara jika ada agar underscore yang diuji
            $prevWeb    = getenv('database.web.username');
            $prevMobile = getenv('database.mobile.username');
            putenv('database.web.username');
            putenv('database.mobile.username');
            unset($_ENV['database.web.username'], $_ENV['database.mobile.username'], $_SERVER['database.web.username'], $_SERVER['database.mobile.username']);

            $cfg = new \Config\Database();
            $this->assertSame('ormawa_api_web_test', $cfg->web['username']);
            $this->assertSame('ormawa_api_mobile_test', $cfg->mobile['username']);

            if ($prevWeb !== false) {
                putenv("database.web.username={$prevWeb}");
            }
            if ($prevMobile !== false) {
                putenv("database.mobile.username={$prevMobile}");
            }
        } finally {
            putenv('database_web_username');
            putenv('database_mobile_username');
            unset($_ENV['database_web_username'], $_ENV['database_mobile_username']);
        }
    }
}
