<?php

namespace App\Controllers;

use CodeIgniter\HTTP\RedirectResponse;

class AnggotaController extends BaseController
{
    /**
     * Mendaftarkan anggota baru ke UKM lewat POST /api/v1/ukm/{id}/anggota
     * (mengambil data mahasiswa via API Mahasiswa + memanggil stored procedure sp_daftar_anggota).
     */
    public function store($idUkm = null): RedirectResponse
    {
        $idUkm      = (int) $idUkm;
        $nim        = trim((string) $this->request->getPost('nim'));
        $divisiRaw  = trim((string) $this->request->getPost('id_divisi'));
        $jabatanRaw = trim((string) $this->request->getPost('id_jabatan'));
        $nama       = trim((string) $this->request->getPost('nama'));
        $kelas      = trim((string) $this->request->getPost('kelas'));

        $payload = [
            'nim' => $nim,
        ];
        if ($divisiRaw !== '') {
            $payload['id_divisi'] = (int) $divisiRaw;
        }
        if ($jabatanRaw !== '') {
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
            $redirect = redirect()->to("/ukm/{$idUkm}?tab=anggota")
                ->with('old_input', [
                    'nim'        => $nim,
                    'id_divisi'  => $divisiRaw,
                    'id_jabatan' => $jabatanRaw,
                    'nama'       => $nama,
                    'kelas'      => $kelas,
                ])
                ->with('open_modal', 'createAnggotaModal')
                ->with('error', $res['message']);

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
     * Mengubah divisi, jabatan (pengurus/anggota), atau status keanggotaan
     * melalui PUT /api/v1/anggota/{id} (memanggil sp_update_keanggotaan dengan optimistic locking).
     */
    public function update($idUkm = null, $idKeanggotaan = null): RedirectResponse
    {
        $idUkm         = (int) $idUkm;
        $idKeanggotaan = (int) $idKeanggotaan;
        $version       = (int) $this->request->getPost('version');
        $divisiRaw     = trim((string) $this->request->getPost('id_divisi'));

        $payload = [
            'id_divisi'  => $divisiRaw !== '' ? (int) $divisiRaw : null,
            'id_jabatan' => (int) $this->request->getPost('id_jabatan'),
            'status'     => trim((string) $this->request->getPost('status')),
            'version'    => $version,
        ];

        $res = $this->api->put("/anggota/{$idKeanggotaan}", $payload);
        if ($redirect = $this->handleUnauthorized($res)) {
            return $redirect;
        }

        if (! $res['ok']) {
            // Penanganan Konflik Versi (HTTP 409 dari sp_update_keanggotaan)
            if ($res['code'] === 409) {
                return redirect()->to("/ukm/{$idUkm}?tab=anggota")->with('conflict', [
                    'entity'         => "Keanggotaan #{$idKeanggotaan}",
                    'message'        => $res['message'],
                    'sent_version'   => $version,
                    'server_version' => $res['errors']['version_sekarang'] ?? null,
                    'reload_url'     => site_url("ukm/{$idUkm}?tab=anggota"),
                ]);
            }

            $oldInput = array_merge($payload, [
                'edit_anggota_id'   => $idKeanggotaan,
                'edit_anggota_nama' => (string) $this->request->getPost('anggota_nama'),
            ]);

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
            ->with('success', $res['message'] . " (versi sekarang: v{$newVersion}).");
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
