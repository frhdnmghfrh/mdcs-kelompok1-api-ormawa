<?php

namespace App\Controllers;

use CodeIgniter\HTTP\RedirectResponse;

class AnggotaController extends BaseController
{
    /**
     * Mendaftarkan anggota baru ke UKM lewat POST /api/v1/ukm/{id}/anggota
     * (mendukung jabatan dinamis nama_jabatan + is_pengurus, API Mahasiswa, & aturan 1 Ormawa aktif).
     */
    public function store($idUkm = null): RedirectResponse
    {
        $idUkm       = (int) $idUkm;
        $nim         = trim((string) $this->request->getPost('nim'));
        $divisiRaw   = trim((string) $this->request->getPost('id_divisi'));
        $jabatanRaw  = trim((string) $this->request->getPost('id_jabatan'));
        $namaJabatan = trim((string) $this->request->getPost('nama_jabatan'));
        $isPengurus  = $this->request->getPost('is_pengurus') ? 1 : 0;
        $nama        = trim((string) $this->request->getPost('nama'));
        $kelas       = trim((string) $this->request->getPost('kelas'));

        $payload = [
            'nim' => $nim,
        ];
        if ($divisiRaw !== '') {
            $payload['id_divisi'] = (int) $divisiRaw;
        }
        if ($jabatanRaw === '__new__' || ($jabatanRaw === '' && $namaJabatan !== '')) {
            $payload['nama_jabatan'] = $namaJabatan;
            $payload['is_pengurus']  = $isPengurus;
        } elseif ($jabatanRaw !== '') {
            $payload['id_jabatan'] = (int) $jabatanRaw;
        }
        if ($nama !== '') {
            $payload['nama'] = $nama;
        }
        if ($kelas !== '') {
            $payload['kelas'] = $kelas;
        }

        $res = $this->api->post("/ukm/{$idUkm}/anggota", $payload);
        if ($redirect = $this->handleUnauthorized($res)) {
            return $redirect;
        }

        if (! $res['ok']) {
            $errMessage = $res['message'];
            // Aturan 1 mahasiswa maksimal aktif di 1 Ormawa (HTTP 409 + nama_ukm_aktif)
            if ($res['code'] === 409 && ! empty($res['errors']['nama_ukm_aktif'])) {
                $ukmAktif   = (string) $res['errors']['nama_ukm_aktif'];
                $errMessage = $res['message'] . " (Status aktif saat ini di: {$ukmAktif}).";

                return redirect()->to("/ukm/{$idUkm}?tab=anggota")->with('error', $errMessage);
            }

            $redirect = redirect()->to("/ukm/{$idUkm}?tab=anggota")
                ->with('old_input', [
                    'nim'          => $nim,
                    'id_divisi'    => $divisiRaw,
                    'id_jabatan'   => $jabatanRaw,
                    'nama_jabatan' => $namaJabatan,
                    'is_pengurus'  => $isPengurus,
                    'nama'         => $nama,
                    'kelas'        => $kelas,
                ])
                ->with('open_modal', 'createAnggotaModal')
                ->with('error', $errMessage);

            if ($res['code'] === 422 && is_array($res['errors'])) {
                $redirect = $redirect->with('validation_errors', $res['errors']);
            }

            return $redirect;
        }

        $namaTerdaftar = $res['data']['nama'] ?? $nim;
        $sumber        = $res['data']['sumber_data'] ?? null;
        $sumberLabel   = $sumber === 'api' ? ' (sinkron API Mahasiswa)' : ($sumber ? " (sumber: {$sumber})" : '');

        return redirect()->to("/ukm/{$idUkm}?tab=anggota")
            ->with('success', $res['message'] . ": {$namaTerdaftar}{$sumberLabel}.");
    }

    /**
     * Mengubah divisi, jabatan (id_jabatan atau nama_jabatan dinamis), atau status keanggotaan
     * (pending / aktif / nonaktif / keluar / ditolak) lewat PUT /api/v1/anggota/{id}.
     */
    public function update($idUkm = null, $idKeanggotaan = null): RedirectResponse
    {
        $idUkm         = (int) $idUkm;
        $idKeanggotaan = (int) $idKeanggotaan;
        $version       = (int) $this->request->getPost('version');
        $divisiRaw     = trim((string) $this->request->getPost('id_divisi'));
        $jabatanRaw    = trim((string) $this->request->getPost('id_jabatan'));
        $namaJabatan   = trim((string) $this->request->getPost('nama_jabatan'));
        $isPengurus    = $this->request->getPost('is_pengurus') ? 1 : 0;
        $status        = trim((string) $this->request->getPost('status'));

        $payload = [
            'id_divisi' => $divisiRaw !== '' ? (int) $divisiRaw : null,
            'status'    => $status,
            'version'   => $version,
        ];

        if ($jabatanRaw === '__new__' || ($jabatanRaw === '' && $namaJabatan !== '')) {
            $payload['nama_jabatan'] = $namaJabatan;
            $payload['is_pengurus']  = $isPengurus;
        } else {
            $payload['id_jabatan'] = (int) $jabatanRaw;
        }

        $res = $this->api->put("/anggota/{$idKeanggotaan}", $payload);
        if ($redirect = $this->handleUnauthorized($res)) {
            return $redirect;
        }

        if (! $res['ok']) {
            if ($res['code'] === 409) {
                // Bedakan 409 Aturan 1 Ormawa Aktif vs 409 Konflik Versi (Optimistic Locking)
                if (! empty($res['errors']['nama_ukm_aktif']) || ! empty($res['errors']['id_ukm_aktif'])) {
                    $ukmAktif = (string) ($res['errors']['nama_ukm_aktif'] ?? ('UKM #' . ($res['errors']['id_ukm_aktif'] ?? '')));

                    return redirect()->to("/ukm/{$idUkm}?tab=anggota")->with(
                        'error',
                        'Aturan 1 Mahasiswa 1 Ormawa Aktif (HTTP 409): ' . $res['message'] . " [Aktif di: {$ukmAktif}]"
                    );
                }

                return redirect()->to("/ukm/{$idUkm}?tab=anggota")->with('conflict', [
                    'entity'         => "Keanggotaan #{$idKeanggotaan}",
                    'message'        => $res['message'],
                    'sent_version'   => $version,
                    'server_version' => $res['errors']['version_sekarang'] ?? null,
                    'reload_url'     => site_url("ukm/{$idUkm}?tab=anggota"),
                ]);
            }

            $oldInput = [
                'edit_anggota_id'   => $idKeanggotaan,
                'edit_anggota_nama' => (string) $this->request->getPost('anggota_nama'),
                'id_divisi'         => $divisiRaw,
                'id_jabatan'        => $jabatanRaw,
                'nama_jabatan'      => $namaJabatan,
                'is_pengurus'       => $isPengurus,
                'status'            => $status,
                'version'           => $version,
            ];

            $redirect = redirect()->to("/ukm/{$idUkm}?tab=anggota")
                ->with('old_input', $oldInput)
                ->with('open_modal', 'editAnggotaModal')
                ->with('error', $res['message']);

            if ($res['code'] === 422 && is_array($res['errors'])) {
                $redirect = $redirect->with('validation_errors', $res['errors']);
            }

            return $redirect;
        }

        $newVersion = $res['data']['version'] ?? ($version + 1);

        return redirect()->to("/ukm/{$idUkm}?tab=anggota")
            ->with('success', $res['message'] . " (status: {$status}, versi sekarang: v{$newVersion}).");
    }

    /**
     * Sinkronisasi ulang nama & kelas seluruh anggota ber-NIM pada UKM dari API Mahasiswa
     * lewat POST /api/v1/ukm/{id}/anggota/sync.
     */
    public function sync($idUkm = null): RedirectResponse
    {
        $idUkm = (int) $idUkm;
        $res   = $this->api->post("/ukm/{$idUkm}/anggota/sync");
        if ($redirect = $this->handleUnauthorized($res)) {
            return $redirect;
        }

        if (! $res['ok']) {
            return redirect()->to("/ukm/{$idUkm}?tab=anggota")->with('error', $res['message']);
        }

        $d = is_array($res['data']) ? $res['data'] : [];
        if (($d['failed'] ?? 0) > 0 && ($d['updated'] ?? 0) === 0 && ($d['unchanged'] ?? 0) === 0) {
            return redirect()->to("/ukm/{$idUkm}?tab=anggota")->with('warning', $res['message']);
        }

        return redirect()->to("/ukm/{$idUkm}?tab=anggota")->with('success', $res['message']);
    }

    /**
     * Mengeluarkan anggota dari UKM lewat DELETE /api/v1/anggota/{id}?version=N
     * (memanggil sp_keluar_ukm; riwayat tetap tersimpan dengan status keluar).
     */
    public function leave($idUkm = null, $idKeanggotaan = null): RedirectResponse
    {
        $idUkm         = (int) $idUkm;
        $idKeanggotaan = (int) $idKeanggotaan;
        $version       = (int) $this->request->getPost('version');

        $res = $this->api->delete("/anggota/{$idKeanggotaan}", [
            'version' => $version,
        ]);

        if ($redirect = $this->handleUnauthorized($res)) {
            return $redirect;
        }

        if (! $res['ok']) {
            if ($res['code'] === 409) {
                return redirect()->to("/ukm/{$idUkm}?tab=anggota")->with('conflict', [
                    'entity'         => "Keluarkan Anggota — Keanggotaan #{$idKeanggotaan}",
                    'message'        => $res['message'],
                    'sent_version'   => $version,
                    'server_version' => $res['errors']['version_sekarang'] ?? null,
                    'reload_url'     => site_url("ukm/{$idUkm}?tab=anggota"),
                ]);
            }

            return redirect()->to("/ukm/{$idUkm}?tab=anggota")->with('error', $res['message']);
        }

        return redirect()->to("/ukm/{$idUkm}?tab=anggota")
            ->with('success', $res['message'] . ' (riwayat tetap tersimpan dengan status keluar).');
    }
}
