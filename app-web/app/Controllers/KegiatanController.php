<?php

namespace App\Controllers;

use CodeIgniter\HTTP\RedirectResponse;

class KegiatanController extends BaseController
{
    /**
     * Mengubah format input HTML5 datetime-local ("2026-12-01T09:00")
     * ke format wajib API Farah ("2026-12-01 09:00:00").
     */
    private function normalizeDateTime(string $value): string
    {
        $value = trim($value);
        if ($value === '') {
            return '';
        }

        $value = str_replace('T', ' ', $value);
        if (preg_match('/^\d{4}-\d{2}-\d{2} \d{2}:\d{2}$/', $value)) {
            return $value . ':00';
        }

        return $value;
    }

    public function store($idUkm = null): RedirectResponse
    {
        $idUkm = (int) $idUkm;

        $rawMulai   = (string) $this->request->getPost('tanggal_mulai');
        $rawSelesai = (string) $this->request->getPost('tanggal_selesai');

        $payload = [
            'nama_kegiatan'   => trim((string) $this->request->getPost('nama_kegiatan')),
            'lokasi'          => trim((string) $this->request->getPost('lokasi')),
            'deskripsi'       => trim((string) $this->request->getPost('deskripsi')),
            'tanggal_mulai'   => $this->normalizeDateTime($rawMulai),
            'tanggal_selesai' => $this->normalizeDateTime($rawSelesai),
        ];

        $res = $this->api->post("/ukm/{$idUkm}/kegiatan", $payload);
        if ($redirect = $this->handleUnauthorized($res)) {
            return $redirect;
        }

        if (! $res['ok']) {
            $oldInput = array_merge($payload, [
                'tanggal_mulai'   => $rawMulai,
                'tanggal_selesai' => $rawSelesai,
            ]);

            $redirect = redirect()->to("/ukm/{$idUkm}?tab=kegiatan")
                ->with('old_input', $oldInput)
                ->with('open_modal', 'createKegiatanModal')
                ->with('error', $res['message']);

            if ($res['code'] === 422 && is_array($res['errors'])) {
                $redirect = $redirect->with('validation_errors', $res['errors']);
            }

            return $redirect;
        }

        return redirect()->to("/ukm/{$idUkm}?tab=kegiatan")
            ->with('success', $res['message'] . ' (' . $payload['nama_kegiatan'] . ').');
    }

    public function update($idUkm = null, $idKegiatan = null): RedirectResponse
    {
        $idUkm      = (int) $idUkm;
        $idKegiatan = (int) $idKegiatan;
        $version    = (int) $this->request->getPost('version');

        $rawMulai   = (string) $this->request->getPost('tanggal_mulai');
        $rawSelesai = (string) $this->request->getPost('tanggal_selesai');

        $payload = [
            'nama_kegiatan'   => trim((string) $this->request->getPost('nama_kegiatan')),
            'lokasi'          => trim((string) $this->request->getPost('lokasi')),
            'deskripsi'       => trim((string) $this->request->getPost('deskripsi')),
            'tanggal_mulai'   => $this->normalizeDateTime($rawMulai),
            'tanggal_selesai' => $this->normalizeDateTime($rawSelesai),
            'version'         => $version,
        ];

        $res = $this->api->put("/kegiatan/{$idKegiatan}", $payload);
        if ($redirect = $this->handleUnauthorized($res)) {
            return $redirect;
        }

        if (! $res['ok']) {
            // Penanganan Konflik Versi (HTTP 409 Optimistic Locking)
            if ($res['code'] === 409) {
                return redirect()->to("/ukm/{$idUkm}?tab=kegiatan")->with('conflict', [
                    'entity'         => "Kegiatan #{$idKegiatan}",
                    'message'        => $res['message'],
                    'sent_version'   => $version,
                    'server_version' => $res['errors']['version_sekarang'] ?? null,
                    'reload_url'     => site_url("ukm/{$idUkm}?tab=kegiatan"),
                ]);
            }

            $oldInput = array_merge($payload, [
                'edit_kegiatan_id' => $idKegiatan,
                'tanggal_mulai'    => $rawMulai,
                'tanggal_selesai'  => $rawSelesai,
            ]);

            $redirect = redirect()->to("/ukm/{$idUkm}?tab=kegiatan")
                ->with('old_input', $oldInput)
                ->with('open_modal', 'editKegiatanModal')
                ->with('error', $res['message']);

            if ($res['code'] === 422 && is_array($res['errors'])) {
                $redirect = $redirect->with('validation_errors', $res['errors']);
            }

            return $redirect;
        }

        $newVersion = $res['data']['version'] ?? ($version + 1);

        return redirect()->to("/ukm/{$idUkm}?tab=kegiatan")
            ->with('success', $res['message'] . " (versi sekarang: v{$newVersion}).");
    }

    public function delete($idUkm = null, $idKegiatan = null): RedirectResponse
    {
        $idUkm      = (int) $idUkm;
        $idKegiatan = (int) $idKegiatan;

        $res = $this->api->delete("/kegiatan/{$idKegiatan}");
        if ($redirect = $this->handleUnauthorized($res)) {
            return $redirect;
        }

        if (! $res['ok']) {
            return redirect()->to("/ukm/{$idUkm}?tab=kegiatan")->with('error', $res['message']);
        }

        return redirect()->to("/ukm/{$idUkm}?tab=kegiatan")->with('success', $res['message']);
    }
}
