<?php

namespace App\Controllers;

use CodeIgniter\HTTP\RedirectResponse;

class UkmController extends BaseController
{
    public function index()
    {
        $page    = max(1, (int) ($this->request->getGet('page') ?? 1));
        $perPage = min(50, max(5, (int) ($this->request->getGet('per_page') ?? 10)));
        $q       = trim((string) ($this->request->getGet('q') ?? ''));
        $jenis   = trim((string) ($this->request->getGet('jenis') ?? ''));
        $status  = trim((string) ($this->request->getGet('status') ?? ''));

        $ukmRes = $this->api->get('/ukm', [
            'page'     => $page,
            'per_page' => $perPage,
            'q'        => $q,
            'jenis'    => $jenis,
            'status'   => $status,
        ]);

        if ($redirect = $this->handleUnauthorized($ukmRes)) {
            return $redirect;
        }

        $kategoriRes = $this->api->get('/kategori');
        if ($redirect = $this->handleUnauthorized($kategoriRes)) {
            return $redirect;
        }

        return view('ukm/index', $this->viewData([
            'pageTitle'    => 'Data UKM & LPM — Web Admin Ormawa TRPL Polmed',
            'activeMenu'   => 'ukm',
            'apiError'     => $ukmRes['ok'] ? null : $ukmRes['message'],
            'ukmList'      => $ukmRes['ok'] && is_array($ukmRes['data']) ? $ukmRes['data'] : [],
            'meta'         => $ukmRes['meta'] ?? ['page' => $page, 'per_page' => $perPage, 'total' => 0, 'total_pages' => 1],
            'kategoriList' => $kategoriRes['ok'] && is_array($kategoriRes['data']) ? $kategoriRes['data'] : [],
            'filters'      => [
                'q'        => $q,
                'jenis'    => $jenis,
                'status'   => $status,
                'per_page' => $perPage,
            ],
        ]));
    }

    public function store(): RedirectResponse
    {
        $payload = [
            'id_kategori' => (int) $this->request->getPost('id_kategori'),
            'jenis'       => trim((string) $this->request->getPost('jenis')),
            'nama_ukm'    => trim((string) $this->request->getPost('nama_ukm')),
            'deskripsi'   => trim((string) $this->request->getPost('deskripsi')),
            'status'      => trim((string) $this->request->getPost('status')) ?: 'aktif',
        ];

        $res = $this->api->post('/ukm', $payload);
        if ($redirect = $this->handleUnauthorized($res)) {
            return $redirect;
        }

        if (! $res['ok']) {
            $redirect = redirect()->to('/ukm')
                ->with('old_input', $payload)
                ->with('open_modal', 'createUkmModal')
                ->with('error', $res['message']);

            if ($res['code'] === 422 && is_array($res['errors'])) {
                $redirect = $redirect->with('validation_errors', $res['errors']);
            }

            return $redirect;
        }

        $newId = $res['data']['id_ukm'] ?? null;

        return redirect()->to($newId ? "/ukm/{$newId}" : '/ukm')
            ->with('success', $res['message'] . ' (' . ($payload['nama_ukm'] ?: 'UKM baru') . ')');
    }

    public function show($id = null)
    {
        $id  = (int) $id;
        $tab = trim((string) ($this->request->getGet('tab') ?? 'ringkasan'));
        if (! in_array($tab, ['ringkasan', 'anggota', 'divisi', 'kegiatan'], true)) {
            $tab = 'ringkasan';
        }

        // 1. Detail UKM (mengambil version terbaru untuk optimistic locking)
        $ukmRes = $this->api->get("/ukm/{$id}");
        if ($redirect = $this->handleUnauthorized($ukmRes)) {
            return $redirect;
        }
        if (! $ukmRes['ok'] || ! is_array($ukmRes['data'])) {
            return redirect()->to('/ukm')->with('error', $ukmRes['message'] ?: 'UKM tidak ditemukan.');
        }
        $ukm = $ukmRes['data'];

        // 2. Data pendukung: kategori, jabatan, divisi UKM
        $kategoriRes = $this->api->get('/kategori');
        if ($redirect = $this->handleUnauthorized($kategoriRes)) {
            return $redirect;
        }
        $kategoriList = $kategoriRes['ok'] && is_array($kategoriRes['data']) ? $kategoriRes['data'] : [];

        // Cocokkan id_kategori karena GET /ukm/{id} mengembalikan nama_kategori
        $matchedKategoriId = null;
        foreach ($kategoriList as $kat) {
            if (($kat['nama_kategori'] ?? '') === ($ukm['nama_kategori'] ?? '')) {
                $matchedKategoriId = (int) ($kat['id_kategori'] ?? 0);
                break;
            }
        }

        $jabatanRes = $this->api->get('/jabatan');
        if ($redirect = $this->handleUnauthorized($jabatanRes)) {
            return $redirect;
        }
        $jabatanList = $jabatanRes['ok'] && is_array($jabatanRes['data']) ? $jabatanRes['data'] : [];

        $divisiRes = $this->api->get("/ukm/{$id}/divisi");
        if ($redirect = $this->handleUnauthorized($divisiRes)) {
            return $redirect;
        }
        $divisiList = $divisiRes['ok'] && is_array($divisiRes['data']) ? $divisiRes['data'] : [];

        // 3. Anggota UKM (filter & pagination aktif saat tab=anggota)
        $anggotaFilters = [
            'page'     => max(1, (int) ($this->request->getGet('a_page') ?? 1)),
            'per_page' => min(50, max(5, (int) ($this->request->getGet('a_per_page') ?? 10))),
            'q'        => trim((string) ($this->request->getGet('a_q') ?? '')),
            'status'   => trim((string) ($this->request->getGet('a_status') ?? '')),
            'divisi'   => trim((string) ($this->request->getGet('a_divisi') ?? '')),
            'role_filter' => trim((string) ($this->request->getGet('a_role') ?? '')),
        ];

        $anggotaQuery = ($tab === 'anggota')
            ? [
                'page'     => $anggotaFilters['page'],
                'per_page' => $anggotaFilters['role_filter'] === 'pengurus' ? 100 : $anggotaFilters['per_page'],
                'q'        => $anggotaFilters['q'],
                'status'   => $anggotaFilters['status'],
                'divisi'   => $anggotaFilters['divisi'],
            ]
            : ['page' => 1, 'per_page' => 100];

        $anggotaRes = $this->api->get("/ukm/{$id}/anggota", $anggotaQuery);
        if ($redirect = $this->handleUnauthorized($anggotaRes)) {
            return $redirect;
        }
        $anggotaList = $anggotaRes['ok'] && is_array($anggotaRes['data']) ? $anggotaRes['data'] : [];
        $anggotaMeta = $anggotaRes['meta'] ?? ['page' => 1, 'per_page' => 10, 'total' => count($anggotaList), 'total_pages' => 1];

        // Hitung pengurus untuk ringkasan atau filter cepat tab anggota
        $pengurusPreview = array_values(array_filter(
            $anggotaList,
            static fn (array $a): bool => in_array($a['is_pengurus'] ?? null, [1, '1', true, 't', 'true'], true)
                && ($a['status'] ?? '') === 'aktif'
        ));

        if ($tab === 'anggota' && $anggotaFilters['role_filter'] === 'pengurus') {
            $anggotaList = array_values(array_filter(
                $anggotaList,
                static fn (array $a): bool => in_array($a['is_pengurus'] ?? null, [1, '1', true, 't', 'true'], true)
            ));
        }

        // 4. Kegiatan UKM (filter & pagination aktif saat tab=kegiatan)
        $kegiatanFilters = [
            'page'     => max(1, (int) ($this->request->getGet('k_page') ?? 1)),
            'per_page' => min(50, max(5, (int) ($this->request->getGet('k_per_page') ?? 10))),
            'q'        => trim((string) ($this->request->getGet('k_q') ?? '')),
        ];

        $kegiatanQuery = ($tab === 'kegiatan')
            ? [
                'page'     => $kegiatanFilters['page'],
                'per_page' => $kegiatanFilters['per_page'],
                'q'        => $kegiatanFilters['q'],
            ]
            : ['page' => 1, 'per_page' => 5];

        $kegiatanRes = $this->api->get("/ukm/{$id}/kegiatan", $kegiatanQuery);
        if ($redirect = $this->handleUnauthorized($kegiatanRes)) {
            return $redirect;
        }
        $kegiatanList = $kegiatanRes['ok'] && is_array($kegiatanRes['data']) ? $kegiatanRes['data'] : [];
        $kegiatanMeta = $kegiatanRes['meta'] ?? ['page' => 1, 'per_page' => 10, 'total' => count($kegiatanList), 'total_pages' => 1];

        $canManage  = $this->canManageUkm($id);
        $isMyUkm    = $this->isPengurus() && $this->managedUkmId() === $id;

        return view('ukm/detail', $this->viewData([
            'pageTitle'         => ($ukm['nama_ukm'] ?? 'Detail UKM') . ' — Web Admin Ormawa',
            'activeMenu'        => $isMyUkm ? 'my_ukm' : 'ukm',
            'tab'               => $tab,
            'ukm'               => $ukm,
            'matchedKategoriId' => $matchedKategoriId,
            'canManage'         => $canManage,
            'kategoriList'      => $kategoriList,
            'jabatanList'       => $jabatanList,
            'divisiList'        => $divisiList,
            'anggotaList'       => $anggotaList,
            'anggotaMeta'       => $anggotaMeta,
            'anggotaFilters'    => $anggotaFilters,
            'pengurusPreview'   => $pengurusPreview,
            'kegiatanList'      => $kegiatanList,
            'kegiatanMeta'      => $kegiatanMeta,
            'kegiatanFilters'   => $kegiatanFilters,
        ]));
    }

    public function update($id = null): RedirectResponse
    {
        $id      = (int) $id;
        $version = (int) $this->request->getPost('version');

        // Admin mengirim seluruh field wajib; Pengurus hanya mengirim deskripsi & version sesuai kontrak PUT /ukm/{id}
        if ($this->isAdmin()) {
            $payload = [
                'id_kategori' => (int) $this->request->getPost('id_kategori'),
                'jenis'       => trim((string) $this->request->getPost('jenis')),
                'nama_ukm'    => trim((string) $this->request->getPost('nama_ukm')),
                'status'      => trim((string) $this->request->getPost('status')),
                'deskripsi'   => (string) $this->request->getPost('deskripsi'),
                'version'     => $version,
            ];
        } else {
            $payload = [
                'deskripsi' => (string) $this->request->getPost('deskripsi'),
                'version'   => $version,
            ];
        }

        $res = $this->api->put("/ukm/{$id}", $payload);
        if ($redirect = $this->handleUnauthorized($res)) {
            return $redirect;
        }

        if (! $res['ok']) {
            // Penanganan khusus Konflik Versi (HTTP 409 Optimistic Locking)
            if ($res['code'] === 409 && (isset($res['errors']['version_sekarang']) || str_contains(strtolower($res['message']), 'konflik update'))) {
                return redirect()->to("/ukm/{$id}?tab=ringkasan")->with('conflict', [
                    'entity'         => "UKM #{$id}",
                    'message'        => $res['message'],
                    'sent_version'   => $version,
                    'server_version' => $res['errors']['version_sekarang'] ?? null,
                    'reload_url'     => site_url("ukm/{$id}?tab=ringkasan"),
                ]);
            }

            $redirect = redirect()->to("/ukm/{$id}?tab=ringkasan")
                ->with('old_input', $payload)
                ->with('open_modal', 'editUkmModal')
                ->with('error', $res['message']);

            if ($res['code'] === 422 && is_array($res['errors'])) {
                $redirect = $redirect->with('validation_errors', $res['errors']);
            }

            return $redirect;
        }

        $newVersion = $res['data']['version'] ?? ($version + 1);

        return redirect()->to("/ukm/{$id}?tab=ringkasan")
            ->with('success', $res['message'] . " (versi data sekarang: v{$newVersion}).");
    }

    public function delete($id = null): RedirectResponse
    {
        $id  = (int) $id;
        $res = $this->api->delete("/ukm/{$id}");
        if ($redirect = $this->handleUnauthorized($res)) {
            return $redirect;
        }

        if (! $res['ok']) {
            // Misal 409 jika UKM masih memiliki anggota atau divisi
            return redirect()->back()->with('error', $res['message']);
        }

        return redirect()->to('/ukm')->with('success', $res['message']);
    }
}
