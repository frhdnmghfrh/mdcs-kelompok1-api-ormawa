<?php

use App\Controllers\Api\V1\Anggota;
use App\Controllers\Api\V1\Auth;
use App\Controllers\Api\V1\Jabatan;
use App\Controllers\Api\V1\Ukm;
use App\Controllers\Api\V1\Users;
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
        Services::resetSingle('validation');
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
        $resSpec->assertSee('enum: [pending, aktif, nonaktif, keluar, ditolak]');
        $resSpec->assertSee('MeData:');
        $resSpec->assertSee('JabatanInput:');
        $resSpec->assertSee('id_ukm_aktif');
    }

    public function testSingleActiveOrmawaConflict409AndAllowedAfterNonaktif(): void
    {
        $ukmRows = [
            ['id_ukm' => 1, 'nama_ukm' => 'Neraca', 'status' => 'aktif'],
            ['id_ukm' => 2, 'nama_ukm' => 'HMPS', 'status' => 'aktif'],
            ['id_ukm' => 3, 'nama_ukm' => 'DPM', 'status' => 'aktif'],
        ];
        $jabatanRows = [
            ['id_jabatan' => 5, 'nama_jabatan' => 'Anggota', 'is_pengurus' => 0],
        ];
        $anggotaStore = [
            10 => [
                'id_keanggotaan' => 10,
                'id_mahasiswa'   => 21,
                'nim'            => '2405181127',
                'nama'           => 'PUTRI MASHITA NURIYADI',
                'kelas'          => 'TRPL 5B',
                'id_ukm'         => 1,
                'nama_ukm'       => 'Neraca',
                'id_divisi'      => null,
                'id_jabatan'     => 5,
                'nama_jabatan'   => 'Anggota',
                'is_pengurus'    => 0,
                'status'         => 'aktif',
                'version'        => 1,
            ],
            11 => [
                'id_keanggotaan' => 11,
                'id_mahasiswa'   => 21,
                'nim'            => '2405181127',
                'nama'           => 'PUTRI MASHITA NURIYADI',
                'kelas'          => 'TRPL 5B',
                'id_ukm'         => 2,
                'nama_ukm'       => 'HMPS',
                'id_divisi'      => null,
                'id_jabatan'     => 5,
                'nama_jabatan'   => 'Anggota',
                'is_pengurus'    => 0,
                'status'         => 'pending',
                'version'        => 1,
            ],
        ];
        $nextId = 100;

        $mockDb = $this->createMock(BaseConnection::class);
        $mockDb->method('query')->willReturnCallback(function (string $sql, array $binds = []) use (&$anggotaStore, &$nextId, $ukmRows): ResultInterface {
            $res = $this->createMock(ResultInterface::class);
            if (stripos($sql, 'sp_daftar_anggota') !== false) {
                $id      = $nextId++;
                $idUkm   = (int) $binds[3];
                $namaUkm = 'Ormawa ' . $idUkm;
                foreach ($ukmRows as $u) {
                    if ($u['id_ukm'] === $idUkm) {
                        $namaUkm = $u['nama_ukm'];
                    }
                }
                $anggotaStore[$id] = [
                    'id_keanggotaan' => $id,
                    'id_mahasiswa'   => 21,
                    'nim'            => $binds[0],
                    'nama'           => $binds[1],
                    'kelas'          => $binds[2],
                    'id_ukm'         => $idUkm,
                    'nama_ukm'       => $namaUkm,
                    'id_divisi'      => $binds[4],
                    'id_jabatan'     => (int) $binds[5],
                    'nama_jabatan'   => 'Anggota',
                    'is_pengurus'    => 0,
                    'status'         => 'pending',
                    'version'        => 1,
                ];
                $res->method('getRowArray')->willReturn(['p_id_keanggotaan' => $id]);
                return $res;
            }
            if (stripos($sql, 'sp_update_keanggotaan') !== false) {
                $id = (int) $binds[0];
                $anggotaStore[$id]['id_divisi']  = $binds[1];
                $anggotaStore[$id]['id_jabatan'] = (int) $binds[2];
                $anggotaStore[$id]['status']     = (string) $binds[3];
                $anggotaStore[$id]['version']    = (int) $binds[4] + 1;
            }
            $res->method('getRowArray')->willReturn(null);
            return $res;
        });

        $mockDb->method('table')->willReturnCallback(function (string $table) use ($ukmRows, $jabatanRows, &$anggotaStore): BaseBuilder {
            $conditions = [];
            $builder    = $this->createMock(BaseBuilder::class);

            $getDataset = static fn (): array => match ($table) {
                'ukm'                          => $ukmRows,
                'jabatan'                      => $jabatanRows,
                'v_anggota_ukm', 'keanggotaan' => array_values($anggotaStore),
                default                        => [],
            };

            $filterRows = static function () use ($getDataset, &$conditions): array {
                return array_values(array_filter($getDataset(), static function (array $row) use ($conditions): bool {
                    foreach ($conditions as [$col, $val]) {
                        if (str_ends_with(trim($col), '!=')) {
                            $field = trim(substr(trim($col), 0, -2));
                            if (array_key_exists($field, $row) && (string) $row[$field] === (string) $val) {
                                return false;
                            }
                            continue;
                        }
                        if (stripos($col, 'LOWER(') !== false) {
                            $field = trim(str_ireplace(['LOWER(', 'TRIM(', ')'], '', $col));
                            if (! array_key_exists($field, $row) || strtolower(trim((string) $row[$field])) !== strtolower(trim((string) $val))) {
                                return false;
                            }
                            continue;
                        }
                        if (! array_key_exists($col, $row) || (string) $row[$col] !== (string) $val) {
                            return false;
                        }
                    }
                    return true;
                }));
            };

            $builder->method('select')->willReturnSelf();
            $builder->method('orderBy')->willReturnSelf();
            $builder->method('where')->willReturnCallback(static function ($key, $val = null) use (&$conditions, $builder) {
                if (is_array($key)) {
                    foreach ($key as $k => $v) {
                        $conditions[] = [(string) $k, $v];
                    }
                } else {
                    $conditions[] = [(string) $key, $val];
                }
                return $builder;
            });
            $builder->method('countAllResults')->willReturnCallback(static fn (): int => count($filterRows()));
            $builder->method('get')->willReturnCallback(function () use ($filterRows): ResultInterface {
                $rows = $filterRows();
                $res  = $this->createMock(ResultInterface::class);
                $res->method('getResultArray')->willReturn($rows);
                $res->method('getRowArray')->willReturn($rows[0] ?? null);
                return $res;
            });

            return $builder;
        });

        $mockMhsSvc = $this->createMock(MahasiswaApiService::class);
        $mockMhsSvc->method('findByNim')->willReturn([
            'ok'        => true,
            'http_code' => 200,
            'source'    => 'api',
            'message'   => 'OK',
            'data'      => ['nim' => '2405181127', 'nama' => 'PUTRI MASHITA NURIYADI', 'kelas' => 'TRPL 5B'],
            'errors'    => null,
        ]);

        $makeCtrl = static function (IncomingRequest $req) use ($mockDb, $mockMhsSvc): Anggota {
            $ctrl = new class ($mockDb, $mockMhsSvc) extends Anggota {
                private BaseConnection $testDb;
                private MahasiswaApiService $testMhsSvc;

                public function __construct(BaseConnection $db, MahasiswaApiService $mhsSvc)
                {
                    $this->testDb     = $db;
                    $this->testMhsSvc = $mhsSvc;
                }

                protected function db(?string $overrideGroup = null): BaseConnection
                {
                    return $this->testDb;
                }

                protected function mahasiswaApiService(): MahasiswaApiService
                {
                    return $this->testMhsSvc;
                }
            };
            $ctrl->initController($req, new Response(new App()), Services::logger());

            return $ctrl;
        };

        try {
            AuthContext::$user = (object) ['sub' => 1, 'role' => 'admin', 'ukm' => null, 'usr' => 'admin'];

            // 1. POST daftar ke Ormawa 3 saat masih aktif di Ormawa 1 (Neraca) -> 409 Conflict
            $postReq = new IncomingRequest(new App(), new URI('http://localhost/api/v1/ukm/3/anggota'), json_encode([
                'nim' => '2405181127',
            ]), new UserAgent());
            $postReq->setHeader('Content-Type', 'application/json');

            $postRes  = $makeCtrl($postReq)->create(3);
            $postBody = json_decode((string) $postRes->getBody(), true);
            $this->assertSame(409, $postRes->getStatusCode());
            $this->assertSame(1, $postBody['errors']['id_ukm_aktif']);
            $this->assertSame('Neraca', $postBody['errors']['nama_ukm_aktif']);

            // 2. PUT ubah keanggotaan pending di Ormawa 2 (id=11) ke 'aktif' saat masih aktif di Ormawa 1 -> 409 Conflict
            $putReq = new IncomingRequest(new App(), new URI('http://localhost/api/v1/anggota/11'), json_encode([
                'id_jabatan' => 5,
                'status'     => 'aktif',
                'version'    => 1,
            ]), new UserAgent());
            $putReq->setHeader('Content-Type', 'application/json');

            $putRes  = $makeCtrl($putReq)->update(11);
            $putBody = json_decode((string) $putRes->getBody(), true);
            $this->assertSame(409, $putRes->getStatusCode());
            $this->assertSame(1, $putBody['errors']['id_ukm_aktif']);
            $this->assertSame('Neraca', $putBody['errors']['nama_ukm_aktif']);

            // 3. Setelah status di Ormawa lama (id=10) menjadi 'nonaktif', aktivasi di Ormawa 2 (id=11) LOLOS (200)
            $anggotaStore[10]['status'] = 'nonaktif';

            $putOkReq = new IncomingRequest(new App(), new URI('http://localhost/api/v1/anggota/11'), json_encode([
                'id_jabatan' => 5,
                'status'     => 'aktif',
                'version'    => 1,
            ]), new UserAgent());
            $putOkReq->setHeader('Content-Type', 'application/json');

            $putOkRes  = $makeCtrl($putOkReq)->update(11);
            $putOkBody = json_decode((string) $putOkRes->getBody(), true);
            $this->assertSame(200, $putOkRes->getStatusCode());
            $this->assertSame('aktif', $putOkBody['data']['status']);

            // 4. Setelah semua Ormawa lama berstatus 'keluar', POST daftar baru ke Ormawa 3 LOLOS (201 pending)
            $anggotaStore[11]['status'] = 'keluar';

            $postOkReq = new IncomingRequest(new App(), new URI('http://localhost/api/v1/ukm/3/anggota'), json_encode([
                'nim' => '2405181127',
            ]), new UserAgent());
            $postOkReq->setHeader('Content-Type', 'application/json');

            $postOkRes  = $makeCtrl($postOkReq)->create(3);
            $postOkBody = json_decode((string) $postOkRes->getBody(), true);
            $this->assertSame(201, $postOkRes->getStatusCode());
            $this->assertSame('pending', $postOkBody['data']['status']);
        } finally {
            AuthContext::$user = null;
        }
    }

    public function testDynamicJabatanFindOrCreateAndPostJabatanEndpoint(): void
    {
        $jabatanStore = [
            1 => ['id_jabatan' => 1, 'nama_jabatan' => 'Ketua', 'is_pengurus' => 1],
            5 => ['id_jabatan' => 5, 'nama_jabatan' => 'Anggota', 'is_pengurus' => 0],
        ];
        $nextJabId    = 24;
        $lastInsertId = 0;
        $ukmRows      = [['id_ukm' => 1, 'nama_ukm' => 'Neraca', 'status' => 'aktif']];
        $anggotaStore = [
            50 => [
                'id_keanggotaan' => 50,
                'id_mahasiswa'   => 21,
                'nim'            => '2405181127',
                'nama'           => 'PUTRI MASHITA NURIYADI',
                'kelas'          => 'TRPL 5B',
                'id_ukm'         => 1,
                'nama_ukm'       => 'Neraca',
                'id_divisi'      => null,
                'id_jabatan'     => 5,
                'nama_jabatan'   => 'Anggota',
                'is_pengurus'    => 0,
                'status'         => 'pending',
                'version'        => 1,
            ],
        ];

        $mockDb = $this->createMock(BaseConnection::class);
        $mockDb->method('insertID')->willReturnCallback(static function () use (&$lastInsertId): int {
            return $lastInsertId;
        });
        $mockDb->method('query')->willReturnCallback(function (string $sql, array $binds = []) use (&$anggotaStore, &$jabatanStore): ResultInterface {
            $res = $this->createMock(ResultInterface::class);
            if (stripos($sql, 'sp_update_keanggotaan') !== false) {
                $id    = (int) $binds[0];
                $jabId = (int) $binds[2];
                $anggotaStore[$id]['id_divisi']    = $binds[1];
                $anggotaStore[$id]['id_jabatan']   = $jabId;
                $anggotaStore[$id]['nama_jabatan'] = $jabatanStore[$jabId]['nama_jabatan'] ?? '';
                $anggotaStore[$id]['is_pengurus']  = $jabatanStore[$jabId]['is_pengurus'] ?? 0;
                $anggotaStore[$id]['status']       = (string) $binds[3];
                $anggotaStore[$id]['version']      = (int) $binds[4] + 1;
            }
            $res->method('getRowArray')->willReturn(null);
            return $res;
        });

        $mockDb->method('table')->willReturnCallback(function (string $table) use (&$jabatanStore, &$nextJabId, &$lastInsertId, $ukmRows, &$anggotaStore): BaseBuilder {
            $conditions = [];
            $builder    = $this->createMock(BaseBuilder::class);

            $getDataset = static fn (): array => match ($table) {
                'jabatan'                      => array_values($jabatanStore),
                'ukm'                          => $ukmRows,
                'v_anggota_ukm', 'keanggotaan' => array_values($anggotaStore),
                default                        => [],
            };

            $filterRows = static function () use ($getDataset, &$conditions): array {
                return array_values(array_filter($getDataset(), static function (array $row) use ($conditions): bool {
                    foreach ($conditions as [$col, $val]) {
                        if (str_ends_with(trim($col), '!=')) {
                            $field = trim(substr(trim($col), 0, -2));
                            if (array_key_exists($field, $row) && (string) $row[$field] === (string) $val) {
                                return false;
                            }
                            continue;
                        }
                        if (stripos($col, 'LOWER(') !== false) {
                            $field = trim(str_ireplace(['LOWER(', 'TRIM(', ')'], '', $col));
                            if (! array_key_exists($field, $row) || strtolower(trim((string) $row[$field])) !== strtolower(trim((string) $val))) {
                                return false;
                            }
                            continue;
                        }
                        if (! array_key_exists($col, $row) || (string) $row[$col] !== (string) $val) {
                            return false;
                        }
                    }
                    return true;
                }));
            };

            $builder->method('select')->willReturnSelf();
            $builder->method('orderBy')->willReturnSelf();
            $builder->method('where')->willReturnCallback(static function ($key, $val = null) use (&$conditions, $builder) {
                if (is_array($key)) {
                    foreach ($key as $k => $v) {
                        $conditions[] = [(string) $k, $v];
                    }
                } else {
                    $conditions[] = [(string) $key, $val];
                }
                return $builder;
            });
            $builder->method('countAllResults')->willReturnCallback(static fn (): int => count($filterRows()));
            $builder->method('insert')->willReturnCallback(static function (array $row) use ($table, &$jabatanStore, &$nextJabId, &$lastInsertId): bool {
                if ($table === 'jabatan') {
                    $id                = $nextJabId++;
                    $lastInsertId      = $id;
                    $jabatanStore[$id] = [
                        'id_jabatan'   => $id,
                        'nama_jabatan' => $row['nama_jabatan'],
                        'is_pengurus'  => (int) $row['is_pengurus'],
                    ];
                }
                return true;
            });
            $builder->method('get')->willReturnCallback(function () use ($filterRows): ResultInterface {
                $rows = $filterRows();
                $res  = $this->createMock(ResultInterface::class);
                $res->method('getResultArray')->willReturn($rows);
                $res->method('getRowArray')->willReturn($rows[0] ?? null);
                return $res;
            });

            return $builder;
        });

        $makeJabatanCtrl = static function (IncomingRequest $req) use ($mockDb): Jabatan {
            $ctrl = new class ($mockDb) extends Jabatan {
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

        $makeAnggotaCtrl = static function (IncomingRequest $req) use ($mockDb): Anggota {
            $ctrl = new class ($mockDb) extends Anggota {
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

        $prevSecret = getenv('JWT_SECRET');
        $testSecret = $prevSecret !== false && $prevSecret !== '' ? $prevSecret : 'test_jwt_secret_key_for_phpunit_1234567890';
        putenv("JWT_SECRET={$testSecret}");
        $_ENV['JWT_SECRET'] = $testSecret;

        try {
            AuthContext::$user = (object) ['sub' => 1, 'role' => 'admin', 'ukm' => null, 'usr' => 'admin'];

            // 1. POST /api/v1/jabatan dengan nama baru -> 201 Created + tersimpan dengan is_pengurus = 1
            $reqNew = new IncomingRequest(new App(), new URI('http://localhost/api/v1/jabatan'), json_encode([
                'nama_jabatan' => 'Koordinator Riset',
                'is_pengurus'  => true,
            ]), new UserAgent());
            $reqNew->setHeader('Content-Type', 'application/json');

            $resNew  = $makeJabatanCtrl($reqNew)->create();
            $bodyNew = json_decode((string) $resNew->getBody(), true);
            $this->assertSame(201, $resNew->getStatusCode());
            $this->assertSame(24, $bodyNew['data']['id_jabatan']);
            $this->assertSame('Koordinator Riset', $bodyNew['data']['nama_jabatan']);
            $this->assertSame(1, $bodyNew['data']['is_pengurus']);

            // 2. POST /api/v1/jabatan dengan nama sama (case-insensitive + spasi) -> 200 OK, reuse id_jabatan = 24
            $reqDup = new IncomingRequest(new App(), new URI('http://localhost/api/v1/jabatan'), json_encode([
                'nama_jabatan' => '  koordinator riset  ',
                'is_pengurus'  => 0,
            ]), new UserAgent());
            $reqDup->setHeader('Content-Type', 'application/json');

            $resDup  = $makeJabatanCtrl($reqDup)->create();
            $bodyDup = json_decode((string) $resDup->getBody(), true);
            $this->assertSame(200, $resDup->getStatusCode());
            $this->assertSame(24, $bodyDup['data']['id_jabatan']);

            // 3. PUT /api/v1/anggota/50 memakai nama_jabatan baru (auto-create id_jabatan = 25, is_pengurus = 1)
            $reqPutDyn = new IncomingRequest(new App(), new URI('http://localhost/api/v1/anggota/50'), json_encode([
                'nama_jabatan' => 'Koordinator Acara',
                'is_pengurus'  => 1,
                'status'       => 'aktif',
                'version'      => 1,
            ]), new UserAgent());
            $reqPutDyn->setHeader('Content-Type', 'application/json');

            $resPutDyn  = $makeAnggotaCtrl($reqPutDyn)->update(50);
            $bodyPutDyn = json_decode((string) $resPutDyn->getBody(), true);
            $this->assertSame(200, $resPutDyn->getStatusCode());
            $this->assertSame(25, $bodyPutDyn['data']['id_jabatan']);
            $this->assertSame('Koordinator Acara', $bodyPutDyn['data']['nama_jabatan']);
            $this->assertSame(1, $bodyPutDyn['data']['is_pengurus']);

            // 4. PUT /api/v1/anggota/50 tanpa id_jabatan maupun nama_jabatan -> 422
            $reqPutEmpty = new IncomingRequest(new App(), new URI('http://localhost/api/v1/anggota/50'), json_encode([
                'status'  => 'aktif',
                'version' => 2,
            ]), new UserAgent());
            $reqPutEmpty->setHeader('Content-Type', 'application/json');

            $resPutEmpty = $makeAnggotaCtrl($reqPutEmpty)->update(50);
            $this->assertSame(422, $resPutEmpty->getStatusCode());

            // 5. POST /api/v1/jabatan oleh role mahasiswa lewat HTTP route -> 403 Forbidden
            $mhsToken = JWT::encode([
                'iat'  => time(),
                'exp'  => time() + 3600,
                'sub'  => 4,
                'role' => 'mahasiswa',
                'ukm'  => null,
                'usr'  => 'putri_mashita',
            ], $testSecret, 'HS256');

            $resForbidden = $this->withHeaders([
                'Authorization' => 'Bearer ' . $mhsToken,
                'Content-Type'  => 'application/json',
            ])->withBody(json_encode([
                'nama_jabatan' => 'Jabatan Ilegal',
                'is_pengurus'  => 1,
            ]))->post('/api/v1/jabatan');

            $resForbidden->assertStatus(403);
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

    public function testAnggotaPendingRegistrationFilterAndApprovalToAktif(): void
    {
        $this->assertSame(['pending', 'aktif', 'nonaktif', 'keluar', 'ditolak'], Anggota::ALLOWED_STATUS);

        $ukmRows      = [['id_ukm' => 1, 'status' => 'aktif']];
        $jabatanRows  = [['id_jabatan' => 5, 'nama_jabatan' => 'Anggota', 'is_pengurus' => 0]];
        $anggotaStore = [];
        $nextId       = 100;

        $mockDb = $this->createMock(BaseConnection::class);
        $mockDb->method('query')->willReturnCallback(function (string $sql, array $binds = []) use (&$anggotaStore, &$nextId): ResultInterface {
            $res = $this->createMock(ResultInterface::class);

            if (stripos($sql, 'sp_daftar_anggota') !== false) {
                $id = $nextId++;
                $anggotaStore[$id] = [
                    'id_keanggotaan'    => $id,
                    'id_mahasiswa'      => 5,
                    'nim'               => $binds[0],
                    'nama'              => $binds[1],
                    'kelas'             => $binds[2],
                    'id_ukm'            => (int) $binds[3],
                    'jenis'             => 'LPM',
                    'nama_ukm'          => 'Neraca',
                    'id_divisi'         => $binds[4],
                    'nama_divisi'       => null,
                    'id_jabatan'        => (int) $binds[5],
                    'nama_jabatan'      => 'Anggota',
                    'is_pengurus'       => 0,
                    'status'            => 'pending',
                    'tanggal_bergabung' => '2026-12-02',
                    'tanggal_keluar'    => null,
                    'version'           => 1,
                ];
                $res->method('getRowArray')->willReturn(['p_id_keanggotaan' => $id]);
                return $res;
            }

            if (stripos($sql, 'sp_update_keanggotaan') !== false) {
                $id     = (int) $binds[0];
                $divisi = $binds[1];
                $jab    = (int) $binds[2];
                $status = (string) $binds[3];
                $ver    = (int) $binds[4];

                if (! isset($anggotaStore[$id]) || $anggotaStore[$id]['version'] !== $ver) {
                    throw new \RuntimeException('[45001] Konflik update: data sudah diubah pengguna lain.');
                }

                $anggotaStore[$id]['id_divisi']  = $divisi;
                $anggotaStore[$id]['id_jabatan'] = $jab;
                $anggotaStore[$id]['status']     = $status;
                $anggotaStore[$id]['version']    = $ver + 1;

                $res->method('getRowArray')->willReturn(null);
                return $res;
            }

            $res->method('getRowArray')->willReturn(null);
            return $res;
        });

        $mockDb->method('table')->willReturnCallback(function (string $table) use ($ukmRows, $jabatanRows, &$anggotaStore): BaseBuilder {
            $whereState = [];
            $builder    = $this->createMock(BaseBuilder::class);

            $getDataset = static function () use ($table, $ukmRows, $jabatanRows, &$anggotaStore): array {
                return match ($table) {
                    'ukm'                       => $ukmRows,
                    'jabatan'                   => $jabatanRows,
                    'v_anggota_ukm', 'keanggotaan' => array_values($anggotaStore),
                    default                     => [],
                };
            };

            $filterRows = static function () use ($getDataset, &$whereState): array {
                return array_values(array_filter($getDataset(), static function (array $row) use ($whereState): bool {
                    foreach ($whereState as $col => $val) {
                        if (stripos($col, 'LOWER(') !== false) {
                            $field = trim(str_ireplace(['LOWER(', ')'], '', $col));
                            if (! array_key_exists($field, $row) || strtolower((string) $row[$field]) !== strtolower((string) $val)) {
                                return false;
                            }
                            continue;
                        }
                        if (! array_key_exists($col, $row) || (string) $row[$col] !== (string) $val) {
                            return false;
                        }
                    }
                    return true;
                }));
            };

            $builder->method('select')->willReturnSelf();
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
            $builder->method('countAllResults')->willReturnCallback(static fn (): int => count($filterRows()));
            $builder->method('get')->willReturnCallback(function () use ($filterRows): ResultInterface {
                $rows = $filterRows();
                $res  = $this->createMock(ResultInterface::class);
                $res->method('getResultArray')->willReturn($rows);
                $res->method('getRowArray')->willReturn($rows[0] ?? null);
                return $res;
            });

            return $builder;
        });

        $mockMhsSvc = $this->createMock(MahasiswaApiService::class);
        $mockMhsSvc->method('findByNim')->willReturn([
            'ok'        => true,
            'http_code' => 200,
            'source'    => 'api',
            'message'   => 'OK',
            'data'      => [
                'nim'   => '2405181127',
                'nama'  => 'PUTRI MASHITA NURIYADI',
                'kelas' => 'TRPL 5B',
            ],
            'errors'    => null,
        ]);

        $makeCtrl = static function (IncomingRequest $req) use ($mockDb, $mockMhsSvc): Anggota {
            $ctrl = new class ($mockDb, $mockMhsSvc) extends Anggota {
                private BaseConnection $testDb;
                private MahasiswaApiService $testMhsSvc;

                public function __construct(BaseConnection $db, MahasiswaApiService $mhsSvc)
                {
                    $this->testDb     = $db;
                    $this->testMhsSvc = $mhsSvc;
                }

                protected function db(?string $overrideGroup = null): BaseConnection
                {
                    return $this->testDb;
                }

                protected function mahasiswaApiService(): MahasiswaApiService
                {
                    return $this->testMhsSvc;
                }
            };
            $ctrl->initController($req, new Response(new App()), Services::logger());

            return $ctrl;
        };

        try {
            // 1. Mahasiswa mendaftar ke UKM 1 -> status awal wajib 'pending', version 1
            AuthContext::$user = (object) [
                'sub'  => 4,
                'role' => 'mahasiswa',
                'ukm'  => null,
                'mhs'  => 5,
                'nim'  => '2405181127',
                'usr'  => 'putri_mashita',
            ];

            $postReq = new IncomingRequest(new App(), new URI('http://localhost/api/v1/ukm/1/anggota'), json_encode([
                'nim' => '2405181127',
            ]), new UserAgent());
            $postReq->setHeader('Content-Type', 'application/json');

            $postRes  = $makeCtrl($postReq)->create(1);
            $postBody = json_decode((string) $postRes->getBody(), true);

            $this->assertSame(201, $postRes->getStatusCode());
            $this->assertSame('success', $postBody['status']);
            $this->assertSame('pending', $postBody['data']['status']);
            $this->assertSame(1, $postBody['data']['version']);
            $idKeanggotaan = (int) $postBody['data']['id_keanggotaan'];

            // 2. GET /api/v1/ukm/1/anggota?status=pending menampilkan pendaftar pending
            $getPendingReq = new IncomingRequest(new App(), new URI('http://localhost/api/v1/ukm/1/anggota?status=pending'), null, new UserAgent());
            $getPendingReq->setGlobal('get', ['status' => 'pending']);

            $getPendingRes  = $makeCtrl($getPendingReq)->index(1);
            $getPendingBody = json_decode((string) $getPendingRes->getBody(), true);

            $this->assertSame(200, $getPendingRes->getStatusCode());
            $this->assertCount(1, $getPendingBody['data']);
            $this->assertSame('pending', $getPendingBody['data'][0]['status']);

            // 3. GET /api/v1/ukm/1/anggota?status=tidak_valid mengembalikan 422
            $getInvalidReq = new IncomingRequest(new App(), new URI('http://localhost/api/v1/ukm/1/anggota?status=tidak_valid'), null, new UserAgent());
            $getInvalidReq->setGlobal('get', ['status' => 'tidak_valid']);

            $getInvalidRes = $makeCtrl($getInvalidReq)->index(1);
            $this->assertSame(422, $getInvalidRes->getStatusCode());

            // 4. Pengurus UKM 1 menyetujui (pending -> aktif) lewat PUT /api/v1/anggota/{id}
            AuthContext::$user = (object) [
                'sub'  => 2,
                'role' => 'pengurus',
                'ukm'  => 1,
                'usr'  => 'pengurus_tes',
            ];

            $approveReq = new IncomingRequest(new App(), new URI('http://localhost/api/v1/anggota/' . $idKeanggotaan), json_encode([
                'id_divisi'  => null,
                'id_jabatan' => 5,
                'status'     => 'aktif',
                'version'    => 1,
            ]), new UserAgent());
            $approveReq->setHeader('Content-Type', 'application/json');

            $approveRes  = $makeCtrl($approveReq)->update($idKeanggotaan);
            $approveBody = json_decode((string) $approveRes->getBody(), true);

            $this->assertSame(200, $approveRes->getStatusCode());
            $this->assertSame('aktif', $approveBody['data']['status']);
            $this->assertSame(2, $approveBody['data']['version']);

            // 5. Pengurus mengubah ke 'ditolak' (status valid baru) -> 200 OK
            $rejectReq = new IncomingRequest(new App(), new URI('http://localhost/api/v1/anggota/' . $idKeanggotaan), json_encode([
                'id_divisi'  => null,
                'id_jabatan' => 5,
                'status'     => 'ditolak',
                'version'    => 2,
            ]), new UserAgent());
            $rejectReq->setHeader('Content-Type', 'application/json');

            $rejectRes  = $makeCtrl($rejectReq)->update($idKeanggotaan);
            $rejectBody = json_decode((string) $rejectRes->getBody(), true);
            $this->assertSame(200, $rejectRes->getStatusCode());
            $this->assertSame('ditolak', $rejectBody['data']['status']);

            // 6. Status tidak valid pada PUT /api/v1/anggota/{id} -> 422
            $badPutReq = new IncomingRequest(new App(), new URI('http://localhost/api/v1/anggota/' . $idKeanggotaan), json_encode([
                'id_divisi'  => null,
                'id_jabatan' => 5,
                'status'     => 'diblokir',
                'version'    => 3,
            ]), new UserAgent());
            $badPutReq->setHeader('Content-Type', 'application/json');

            $badPutRes = $makeCtrl($badPutReq)->update($idKeanggotaan);
            $this->assertSame(422, $badPutRes->getStatusCode());
        } finally {
            AuthContext::$user = null;
        }
    }

    public function testAuthMeReturnsNamaAndKelasWhenMahasiswaRefExistsAndNullWhenAbsent(): void
    {
        $mahasiswaStore = [
            [
                'id_mahasiswa' => 5,
                'nim'          => '2405181127',
                'nama'         => 'PUTRI MASHITA NURIYADI',
                'kelas'        => 'TRPL 5B',
            ],
        ];

        $makeMockDb = function (array $rows): BaseConnection {
            $whereState = [];

            $mockDb = $this->createMock(BaseConnection::class);
            $mockDb->method('table')->willReturnCallback(function (string $table) use ($rows, &$whereState): BaseBuilder {
                $whereState = [];
                $builder    = $this->createMock(BaseBuilder::class);
                $builder->method('select')->willReturnSelf();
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
                $builder->method('get')->willReturnCallback(function () use ($rows, &$whereState): ResultInterface {
                    $matched = array_values(array_filter($rows, static function (array $r) use ($whereState): bool {
                        foreach ($whereState as $col => $val) {
                            if (! array_key_exists($col, $r) || (string) $r[$col] !== (string) $val) {
                                return false;
                            }
                        }
                        return true;
                    }));

                    $res = $this->createMock(ResultInterface::class);
                    $res->method('getRowArray')->willReturn($matched[0] ?? null);

                    return $res;
                });

                return $builder;
            });

            return $mockDb;
        };

        $makeAuthCtrl = static function (BaseConnection $db): Auth {
            $req  = new IncomingRequest(new App(), new URI('http://localhost/api/v1/me'), null, new UserAgent());
            $ctrl = new class ($db) extends Auth {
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
            // 1. Mahasiswa dengan id_mahasiswa ada di mahasiswa_ref -> mengembalikan nama & kelas
            AuthContext::$user = (object) [
                'sub'  => 4,
                'role' => 'mahasiswa',
                'ukm'  => null,
                'mhs'  => 5,
                'nim'  => '2405181127',
                'usr'  => 'putri_mashita',
            ];

            $resMhs  = $makeAuthCtrl($makeMockDb($mahasiswaStore))->me();
            $bodyMhs = json_decode((string) $resMhs->getBody(), true);

            $this->assertSame(200, $resMhs->getStatusCode());
            $this->assertSame('success', $bodyMhs['status']);
            $this->assertSame(4, $bodyMhs['data']['id_user']);
            $this->assertSame('putri_mashita', $bodyMhs['data']['username']);
            $this->assertSame('mahasiswa', $bodyMhs['data']['role']);
            $this->assertNull($bodyMhs['data']['id_ukm']);
            $this->assertSame(5, $bodyMhs['data']['id_mahasiswa']);
            $this->assertSame('2405181127', $bodyMhs['data']['nim']);
            $this->assertSame('PUTRI MASHITA NURIYADI', $bodyMhs['data']['nama']);
            $this->assertSame('TRPL 5B', $bodyMhs['data']['kelas']);

            // 2. Mahasiswa dengan relasi NIM (id_mahasiswa null di JWT) -> tetap menemukan nama & kelas
            AuthContext::$user = (object) [
                'sub'  => 6,
                'role' => 'mahasiswa',
                'ukm'  => null,
                'mhs'  => null,
                'nim'  => '2405181127',
                'usr'  => '2405181127',
            ];

            $resNim  = $makeAuthCtrl($makeMockDb($mahasiswaStore))->me();
            $bodyNim = json_decode((string) $resNim->getBody(), true);

            $this->assertSame(200, $resNim->getStatusCode());
            $this->assertSame(5, $bodyNim['data']['id_mahasiswa']);
            $this->assertSame('PUTRI MASHITA NURIYADI', $bodyNim['data']['nama']);
            $this->assertSame('TRPL 5B', $bodyNim['data']['kelas']);

            // 3. Admin tanpa id_mahasiswa / nim -> tetap 200 OK dengan nama: null dan kelas: null
            AuthContext::$user = (object) [
                'sub'  => 1,
                'role' => 'admin',
                'ukm'  => null,
                'mhs'  => null,
                'nim'  => null,
                'usr'  => 'admin',
            ];

            $resAdmin  = $makeAuthCtrl($makeMockDb($mahasiswaStore))->me();
            $bodyAdmin = json_decode((string) $resAdmin->getBody(), true);

            $this->assertSame(200, $resAdmin->getStatusCode());
            $this->assertSame('success', $bodyAdmin['status']);
            $this->assertArrayHasKey('nama', $bodyAdmin['data']);
            $this->assertArrayHasKey('kelas', $bodyAdmin['data']);
            $this->assertNull($bodyAdmin['data']['nama']);
            $this->assertNull($bodyAdmin['data']['kelas']);

            // 4. User dengan id_mahasiswa yang tidak ada di mahasiswa_ref -> tetap 200 OK dengan nama & kelas null
            AuthContext::$user = (object) [
                'sub'  => 99,
                'role' => 'mahasiswa',
                'ukm'  => null,
                'mhs'  => 9999,
                'nim'  => null,
                'usr'  => 'mhs_hilang',
            ];

            $resMissing  = $makeAuthCtrl($makeMockDb($mahasiswaStore))->me();
            $bodyMissing = json_decode((string) $resMissing->getBody(), true);

            $this->assertSame(200, $resMissing->getStatusCode());
            $this->assertNull($bodyMissing['data']['nama']);
            $this->assertNull($bodyMissing['data']['kelas']);
        } finally {
            AuthContext::$user = null;
        }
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

    public function testAuthForgotPasswordVerifiesMahasiswaAndBlocksNonMahasiswaOrMismatch(): void
    {
        $usersStore = [
            6 => [
                'id_user'       => 6,
                'username'      => '2405181082',
                'role'          => 'mahasiswa',
                'is_active'     => 1,
                'nim'           => '2405181082',
                'kelas'         => 'TRPL 5B',
                'password_hash' => password_hash('lama12345', PASSWORD_BCRYPT),
            ],
            2 => [
                'id_user'       => 2,
                'username'      => 'pengurus_dpm',
                'role'          => 'pengurus',
                'is_active'     => 1,
                'nim'           => '2405181062',
                'kelas'         => 'TRPL 5B',
                'password_hash' => password_hash('pengurus123', PASSWORD_BCRYPT),
            ],
        ];

        $mockDb = $this->createMock(BaseConnection::class);
        $mockDb->method('table')->willReturnCallback(function (string $table) use (&$usersStore): BaseBuilder {
            $whereState = [];
            $builder    = $this->createMock(BaseBuilder::class);
            $builder->method('select')->willReturnSelf();
            $builder->method('join')->willReturnSelf();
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
            $builder->method('get')->willReturnCallback(function () use (&$usersStore, &$whereState): ResultInterface {
                $matched = null;
                foreach ($usersStore as $row) {
                    $ok = true;
                    foreach ($whereState as $col => $val) {
                        $plain = str_contains($col, '.') ? substr($col, strpos($col, '.') + 1) : $col;
                        if (! array_key_exists($plain, $row) || (string) $row[$plain] !== (string) $val) {
                            $ok = false;
                            break;
                        }
                    }
                    if ($ok) {
                        $matched = $row;
                        break;
                    }
                }

                $res = $this->createMock(ResultInterface::class);
                $res->method('getRowArray')->willReturn($matched);
                return $res;
            });
            $builder->method('update')->willReturnCallback(static function (array $data) use (&$usersStore, &$whereState): bool {
                $id = (int) ($whereState['id_user'] ?? 0);
                if (isset($usersStore[$id])) {
                    $usersStore[$id] = array_merge($usersStore[$id], $data);
                    return true;
                }
                return false;
            });
            return $builder;
        });

        $makeCtrl = static function (array $payload) use ($mockDb): Auth {
            Services::resetSingle('validation');
            $req = new IncomingRequest(
                new App(),
                new URI('http://localhost/api/v1/auth/forgot-password'),
                json_encode($payload),
                new UserAgent()
            );
            $req->setHeader('Content-Type', 'application/json');

            $ctrl = new class ($mockDb) extends Auth {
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

        // 1. Validasi gagal jika konfirmasi password tidak cocok -> 422
        $badConf = $makeCtrl([
            'username'                  => '2405181082',
            'nim'                       => '2405181082',
            'kelas'                     => 'TRPL 5B',
            'new_password'              => 'baru12345',
            'new_password_confirmation' => 'beda12345',
        ])->forgotPassword();
        $this->assertSame(422, $badConf->getStatusCode());

        // 2. Kelas tidak cocok -> 400 dan hash lama tidak berubah
        $badKelas = $makeCtrl([
            'username'                  => '2405181082',
            'nim'                       => '2405181082',
            'kelas'                     => 'TRPL 5A',
            'new_password'              => 'baru12345',
            'new_password_confirmation' => 'baru12345',
        ])->forgotPassword();
        $this->assertSame(400, $badKelas->getStatusCode());
        $this->assertTrue(password_verify('lama12345', $usersStore[6]['password_hash']));

        // 3. Akun pengurus ditolak reset publik -> 400
        $nonMhs = $makeCtrl([
            'username'                  => 'pengurus_dpm',
            'nim'                       => '2405181062',
            'kelas'                     => 'TRPL 5B',
            'new_password'              => 'hacked123',
            'new_password_confirmation' => 'hacked123',
        ])->forgotPassword();
        $this->assertSame(400, $nonMhs->getStatusCode());
        $this->assertTrue(password_verify('pengurus123', $usersStore[2]['password_hash']));

        // 4. Mahasiswa valid (case-insensitive kelas) -> 200 OK & hash diperbarui Bcrypt
        $okRes  = $makeCtrl([
            'username'                  => '2405181082',
            'nim'                       => '2405181082',
            'kelas'                     => '  trpl   5b ',
            'new_password'              => 'baru12345',
            'new_password_confirmation' => 'baru12345',
        ])->forgotPassword();
        $okBody = json_decode((string) $okRes->getBody(), true);
        $this->assertSame(200, $okRes->getStatusCode());
        $this->assertSame('success', $okBody['status']);
        $this->assertSame('2405181082', $okBody['data']['username']);
        $this->assertTrue(password_verify('baru12345', $usersStore[6]['password_hash']));
        $this->assertFalse(password_verify('lama12345', $usersStore[6]['password_hash']));
    }

    public function testUsersUpdateResetsPasswordAndTogglesActiveStatusForAdmin(): void
    {
        $usersStore = [
            1 => [
                'id_user'        => 1,
                'username'       => 'admin',
                'role'           => 'admin',
                'id_mahasiswa'   => null,
                'id_ukm'         => null,
                'is_active'      => 1,
                'last_login_at'  => null,
                'created_at'     => '2026-12-01 00:00:00',
                'nim'            => null,
                'nama_mahasiswa' => null,
                'kelas'          => null,
                'nama_ukm'       => null,
                'password_hash'  => password_hash('admin12345', PASSWORD_BCRYPT),
            ],
            10 => [
                'id_user'        => 10,
                'username'       => 'pengurus_dpm',
                'role'           => 'pengurus',
                'id_mahasiswa'   => null,
                'id_ukm'         => 15,
                'is_active'      => 1,
                'last_login_at'  => null,
                'created_at'     => '2026-12-02 09:49:56',
                'nim'            => null,
                'nama_mahasiswa' => null,
                'kelas'          => null,
                'nama_ukm'       => 'DPM',
                'password_hash'  => password_hash('lama_dpm123', PASSWORD_BCRYPT),
            ],
        ];

        $mockDb = $this->createMock(BaseConnection::class);
        $mockDb->method('table')->willReturnCallback(function (string $table) use (&$usersStore): BaseBuilder {
            $whereState = [];
            $notEqState = [];
            $builder    = $this->createMock(BaseBuilder::class);
            $builder->method('select')->willReturnSelf();
            $builder->method('join')->willReturnSelf();
            $builder->method('where')->willReturnCallback(static function ($key, $val = null) use (&$whereState, &$notEqState, $builder) {
                $k = (string) $key;
                if (str_ends_with($k, ' !=')) {
                    $col = trim(substr($k, 0, -3));
                    $notEqState[$col] = $val;
                } else {
                    $whereState[$k] = $val;
                }
                return $builder;
            });

            $filterFn = static function () use (&$usersStore, &$whereState, &$notEqState): array {
                $out = [];
                foreach ($usersStore as $row) {
                    $ok = true;
                    foreach ($whereState as $col => $val) {
                        $plain = str_contains($col, '.') ? substr($col, strpos($col, '.') + 1) : $col;
                        if (! array_key_exists($plain, $row) || (string) $row[$plain] !== (string) $val) {
                            $ok = false;
                            break;
                        }
                    }
                    foreach ($notEqState as $col => $val) {
                        $plain = str_contains($col, '.') ? substr($col, strpos($col, '.') + 1) : $col;
                        if (array_key_exists($plain, $row) && (string) $row[$plain] === (string) $val) {
                            $ok = false;
                            break;
                        }
                    }
                    if ($ok) {
                        $out[] = $row;
                    }
                }
                return $out;
            };

            $builder->method('get')->willReturnCallback(function () use ($filterFn): ResultInterface {
                $rows = $filterFn();
                $res  = $this->createMock(ResultInterface::class);
                $res->method('getRowArray')->willReturn($rows[0] ?? null);
                return $res;
            });
            $builder->method('countAllResults')->willReturnCallback(static fn (): int => count($filterFn()));
            $builder->method('update')->willReturnCallback(static function (array $data) use (&$usersStore, &$whereState): bool {
                $id = (int) ($whereState['id_user'] ?? 0);
                if (isset($usersStore[$id])) {
                    $usersStore[$id] = array_merge($usersStore[$id], $data);
                    return true;
                }
                return false;
            });
            return $builder;
        });

        $makeCtrl = static function (array $payload) use ($mockDb): Users {
            Services::resetSingle('validation');
            $req = new IncomingRequest(
                new App(),
                new URI('http://localhost/api/v1/users/10'),
                json_encode($payload),
                new UserAgent()
            );
            $req->setHeader('Content-Type', 'application/json');

            $ctrl = new class ($mockDb) extends Users {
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

        AuthContext::$user = (object) ['sub' => 1, 'role' => 'admin', 'ukm' => null, 'usr' => 'admin'];
        try {
            // 1. User tidak ditemukan -> 404
            $this->assertSame(404, $makeCtrl(['password' => 'baru12345'])->update(999)->getStatusCode());

            // 2. Admin tidak boleh menonaktifkan akunnya sendiri -> 422
            $this->assertSame(422, $makeCtrl(['is_active' => 0])->update(1)->getStatusCode());

            // 3. Username bentrok -> 409
            $this->assertSame(409, $makeCtrl(['username' => 'admin'])->update(10)->getStatusCode());

            // 4. Reset password & ubah username & nonaktifkan pengurus_dpm -> 200 OK
            $res  = $makeCtrl([
                'username'  => 'pengurus_dpm_new',
                'password'  => 'Dpm#Baru99',
                'is_active' => 0,
            ])->update(10);
            $body = json_decode((string) $res->getBody(), true);

            $this->assertSame(200, $res->getStatusCode());
            $this->assertSame('pengurus_dpm_new', $body['data']['username']);
            $this->assertSame(0, (int) $body['data']['is_active']);
            $this->assertTrue(password_verify('Dpm#Baru99', $usersStore[10]['password_hash']));
            $this->assertFalse(password_verify('lama_dpm123', $usersStore[10]['password_hash']));
        } finally {
            AuthContext::$user = null;
        }
    }
}
