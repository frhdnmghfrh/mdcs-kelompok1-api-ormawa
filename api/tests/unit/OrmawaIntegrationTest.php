<?php

use App\Controllers\Api\V1\Ukm;
use App\Libraries\AuthContext;
use App\Libraries\MahasiswaApiService;
use CodeIgniter\Cache\Handlers\DummyHandler;
use CodeIgniter\Database\BaseBuilder;
use CodeIgniter\Database\BaseConnection;
use CodeIgniter\Database\ResultInterface;
use CodeIgniter\HTTP\CURLRequest;
use CodeIgniter\HTTP\IncomingRequest;
use CodeIgniter\HTTP\Response;
use CodeIgniter\HTTP\URI;
use CodeIgniter\HTTP\UserAgent;
use CodeIgniter\Test\CIUnitTestCase;
use CodeIgniter\Test\FeatureTestTrait;
use Config\App;
use Config\Cache;
use Config\Services;
use Firebase\JWT\JWT;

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
        $resSpec->assertSee('enum: [UKM, LPM, HMPS, Eksekutif, Legislatif]');
    }

    public function testUkmCreateUpdateAndFilterAllowFiveOrmawaCategories(): void
    {
        $this->assertSame(['UKM', 'LPM', 'HMPS', 'Eksekutif', 'Legislatif'], Ukm::ALLOWED_JENIS);

        // Mock BaseConnection + BaseBuilder in-memory agar test portabel (tidak tergantung ekstensi sqlite3 atau DB live)
        $store      = [];
        $nextId     = 1;
        $lastId     = 0;
        $whereState = [];

        $makeResult = function (string $table) use (&$store, &$whereState): ResultInterface {
            $filtered = array_values(array_filter($store, static function (array $row) use ($whereState): bool {
                foreach ($whereState as $col => $val) {
                    $cleanCol = str_contains($col, '.') ? substr($col, strrpos($col, '.') + 1) : $col;
                    if (! array_key_exists($cleanCol, $row) || (string) $row[$cleanCol] !== (string) $val) {
                        return false;
                    }
                }
                return true;
            }));

            $res = $this->createMock(ResultInterface::class);
            $res->method('getResultArray')->willReturn($filtered);
            $res->method('getRowArray')->willReturn($filtered[0] ?? null);

            return $res;
        };

        $mockDb = $this->createMock(BaseConnection::class);
        $mockDb->method('transException')->willReturnSelf();
        $mockDb->method('transStart')->willReturn(true);
        $mockDb->method('transComplete')->willReturn(true);
        $mockDb->method('insertID')->willReturnCallback(static function () use (&$lastId): int {
            return $lastId;
        });
        $mockDb->method('affectedRows')->willReturn(1);

        $mockDb->method('table')->willReturnCallback(function (string $table) use (&$store, &$nextId, &$lastId, &$whereState, $makeResult): BaseBuilder {
            $whereState = [];
            $builder    = $this->createMock(BaseBuilder::class);

            $builder->method('select')->willReturnSelf();
            $builder->method('join')->willReturnSelf();
            $builder->method('like')->willReturnSelf();
            $builder->method('orderBy')->willReturnSelf();
            $builder->method('limit')->willReturnSelf();

            $builder->method('where')->willReturnCallback(static function ($key, $val = null) use (&$whereState, $builder) {
                if (is_array($key)) {
                    foreach ($key as $k => $v) {
                        $whereState[$k] = $v;
                    }
                } else {
                    $whereState[(string) $key] = $val;
                }
                return $builder;
            });

            $builder->method('countAllResults')->willReturnCallback(static function () use (&$store, &$whereState): int {
                return count(array_filter($store, static function (array $row) use ($whereState): bool {
                    foreach ($whereState as $col => $val) {
                        $cleanCol = str_contains($col, '.') ? substr($col, strrpos($col, '.') + 1) : $col;
                        if (! array_key_exists($cleanCol, $row) || (string) $row[$cleanCol] !== (string) $val) {
                            return false;
                        }
                    }
                    return true;
                }));
            });

            $builder->method('insert')->willReturnCallback(static function (array $row) use (&$store, &$nextId, &$lastId): bool {
                $id            = $nextId++;
                $lastId        = $id;
                $store[$id]    = [
                    'id_ukm'        => $id,
                    'id_kategori'   => $row['id_kategori'],
                    'jenis'         => $row['jenis'],
                    'nama_ukm'      => $row['nama_ukm'],
                    'deskripsi'     => $row['deskripsi'] ?? null,
                    'status'        => $row['status'] ?? 'aktif',
                    'version'       => 1,
                    'nama_kategori' => 'Umum',
                ];
                return true;
            });

            $builder->method('update')->willReturnCallback(static function (array $data) use (&$store, &$whereState): bool {
                $id = (int) ($whereState['id_ukm'] ?? 0);
                if (isset($store[$id])) {
                    foreach ($data as $k => $v) {
                        $store[$id][$k] = $v;
                    }
                    $store[$id]['version']++;
                }
                return true;
            });

            $builder->method('get')->willReturnCallback(static function () use ($table, $makeResult): ResultInterface {
                return $makeResult($table);
            });

            return $builder;
        });

        AuthContext::$user = (object) ['sub' => 1, 'role' => 'admin', 'ukm' => null, 'usr' => 'admin'];

        $makeController = static function (IncomingRequest $req) use ($mockDb): Ukm {
            $ctrl = new class ($mockDb) extends Ukm {
                private BaseConnection $testDb;

                public function __construct(BaseConnection $db)
                {
                    $this->testDb = $db;
                }

                protected function db(?string $overrideGroup = null): BaseConnection
                {
                    return $this->testDb;
                }
            };
            $ctrl->initController($req, new Response(new App()), Services::logger());

            return $ctrl;
        };

        try {
            // 1. POST /api/v1/ukm lolos validasi untuk HMPS, Eksekutif, dan Legislatif
            $cases = [
                ['jenis' => 'HMPS', 'nama_ukm' => 'HMPS TRPL'],
                ['jenis' => 'Eksekutif', 'nama_ukm' => 'BEM Polmed'],
                ['jenis' => 'Legislatif', 'nama_ukm' => 'BPM Polmed'],
            ];

            $createdIds = [];
            foreach ($cases as $c) {
                $req = new IncomingRequest(new App(), new URI('http://localhost/api/v1/ukm'), json_encode([
                    'id_kategori' => 1,
                    'jenis'       => $c['jenis'],
                    'nama_ukm'    => $c['nama_ukm'],
                    'deskripsi'   => 'Deskripsi ' . $c['jenis'],
                ]), new UserAgent());
                $req->setHeader('Content-Type', 'application/json');

                $res  = $makeController($req)->create();
                $body = json_decode((string) $res->getBody(), true);

                $this->assertSame(201, $res->getStatusCode(), 'Gagal membuat jenis ' . $c['jenis']);
                $this->assertSame($c['jenis'], $body['data']['jenis']);
                $createdIds[$c['jenis']] = (int) $body['data']['id_ukm'];
            }

            // 2. PUT /api/v1/ukm/{id} lolos validasi untuk perubahan ke kategori Legislatif
            $putReq = new IncomingRequest(new App(), new URI('http://localhost/api/v1/ukm/' . $createdIds['HMPS']), json_encode([
                'id_kategori' => 1,
                'jenis'       => 'Legislatif',
                'nama_ukm'    => 'HMPS TRPL Updated',
                'deskripsi'   => 'Diubah',
                'status'      => 'aktif',
                'version'     => 1,
            ]), new UserAgent());
            $putReq->setHeader('Content-Type', 'application/json');

            $putRes  = $makeController($putReq)->update($createdIds['HMPS']);
            $putBody = json_decode((string) $putRes->getBody(), true);
            $this->assertSame(200, $putRes->getStatusCode());
            $this->assertSame('Legislatif', $putBody['data']['jenis']);

            // 3. GET /api/v1/ukm?jenis=... menerima HMPS, Eksekutif, dan Legislatif tanpa error
            foreach (['HMPS', 'Eksekutif', 'Legislatif'] as $filterJenis) {
                $getReq = new IncomingRequest(new App(), new URI('http://localhost/api/v1/ukm?jenis=' . $filterJenis), null, new UserAgent());
                $getReq->setGlobal('get', ['jenis' => $filterJenis]);

                $getRes  = $makeController($getReq)->index();
                $getBody = json_decode((string) $getRes->getBody(), true);

                $this->assertSame(200, $getRes->getStatusCode(), 'Filter GET ?jenis=' . $filterJenis . ' harus 200');
                $this->assertSame('success', $getBody['status']);
                foreach ($getBody['data'] as $row) {
                    $this->assertSame($filterJenis, $row['jenis']);
                }
            }
        } finally {
            AuthContext::$user = null;
        }
    }

    public function testUkmEndpointsRejectInvalidJenisWith422(): void
    {
        $prevSecret = getenv('JWT_SECRET');
        $testSecret = $prevSecret !== false && $prevSecret !== '' ? $prevSecret : 'test_jwt_secret_key_for_phpunit_1234567890';
        putenv("JWT_SECRET={$testSecret}");
        $_ENV['JWT_SECRET'] = $testSecret;

        $token = JWT::encode([
            'iat'  => time(),
            'exp'  => time() + 3600,
            'sub'  => 1,
            'role' => 'admin',
            'ukm'  => null,
            'usr'  => 'admin',
        ], $testSecret, 'HS256');

        try {
            // 1. GET /api/v1/ukm?jenis=TidakValid -> 422
            $getRes = $this->withHeaders(['Authorization' => 'Bearer ' . $token])
                ->get('/api/v1/ukm?jenis=TidakValid');
            $getRes->assertStatus(422);
            $getJson = json_decode((string) $getRes->getJSON(), true);
            $this->assertSame('error', $getJson['status']);
            $this->assertArrayHasKey('jenis', $getJson['errors']);

            // 2. POST /api/v1/ukm dengan jenis di luar 5 kategori -> 422
            $postRes = $this->withHeaders([
                'Authorization' => 'Bearer ' . $token,
                'Content-Type'  => 'application/json',
            ])->withBody(json_encode([
                'id_kategori' => 1,
                'jenis'       => 'Komunitas',
                'nama_ukm'    => 'Komunitas Liar',
            ]))->post('/api/v1/ukm');
            $postRes->assertStatus(422);
            $postJson = json_decode((string) $postRes->getJSON(), true);
            $this->assertSame('error', $postJson['status']);
            $this->assertArrayHasKey('jenis', $postJson['errors']);
            $this->assertStringContainsString('Legislatif', $postJson['errors']['jenis']);

            // 3. PUT /api/v1/ukm/1 dengan jenis di luar 5 kategori -> 422
            $putRes = $this->withHeaders([
                'Authorization' => 'Bearer ' . $token,
                'Content-Type'  => 'application/json',
            ])->withBody(json_encode([
                'id_kategori' => 1,
                'jenis'       => 'Komunitas',
                'nama_ukm'    => 'Komunitas Edit',
                'status'      => 'aktif',
                'version'     => 1,
            ]))->put('/api/v1/ukm/1');
            $putRes->assertStatus(422);
            $putJson = json_decode((string) $putRes->getJSON(), true);
            $this->assertSame('error', $putJson['status']);
            $this->assertArrayHasKey('jenis', $putJson['errors']);
            $this->assertStringContainsString('Eksekutif', $putJson['errors']['jenis']);
        } finally {
            AuthContext::$user = null;
            if ($prevSecret === false) {
                putenv('JWT_SECRET');
                unset($_ENV['JWT_SECRET']);
            } else {
                putenv("JWT_SECRET={$prevSecret}");
                $_ENV['JWT_SECRET'] = $prevSecret;
            }
        }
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
