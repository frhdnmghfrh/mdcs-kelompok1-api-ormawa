<?php

namespace App\Controllers;

use CodeIgniter\HTTP\RedirectResponse;

class DivisiController extends BaseController
{
    public function store($idUkm = null): RedirectResponse
    {
        $idUkm      = (int) $idUkm;
        $namaDivisi = trim((string) $this->request->getPost('nama_divisi'));

        $res = $this->api->post("/ukm/{$idUkm}/divisi", [
            'nama_divisi' => $namaDivisi,
        ]);

        if ($redirect = $this->handleUnauthorized($res)) {
            return $redirect;
        }

        if (! $res['ok']) {
            $redirect = redirect()->to("/ukm/{$idUkm}?tab=divisi")
                ->with('old_input', ['nama_divisi' => $namaDivisi])
                ->with('error', $res['message']);

            if ($res['code'] === 422 && is_array($res['errors'])) {
                $redirect = $redirect->with('validation_errors', $res['errors']);
            }

            return $redirect;
        }

        return redirect()->to("/ukm/{$idUkm}?tab=divisi")
            ->with('success', $res['message'] . ' (' . $namaDivisi . ').');
    }

    public function delete($idUkm = null, $idDivisi = null): RedirectResponse
    {
        $idUkm    = (int) $idUkm;
        $idDivisi = (int) $idDivisi;

        $res = $this->api->delete("/divisi/{$idDivisi}");
        if ($redirect = $this->handleUnauthorized($res)) {
            return $redirect;
        }

        if (! $res['ok']) {
            // 409 jika divisi masih dipakai anggota
            return redirect()->to("/ukm/{$idUkm}?tab=divisi")->with('error', $res['message']);
        }

        return redirect()->to("/ukm/{$idUkm}?tab=divisi")->with('success', $res['message']);
    }
}
