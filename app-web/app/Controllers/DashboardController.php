<?php

namespace App\Controllers;

class DashboardController extends BaseController
{
    public function index()
    {
        // Ambil ringkasan seluruh Ormawa (UKM, LPM, HMPS, Eksekutif, Legislatif) dari view v_ringkasan_ukm
        $ukmRes = $this->api->get('/ukm', ['per_page' => 100, 'page' => 1]);
        if ($redirect = $this->handleUnauthorized($ukmRes)) {
            return $redirect;
        }

        $apiError = null;
        $ukmList  = [];
        if ($ukmRes['ok'] && is_array($ukmRes['data'])) {
            $ukmList = $ukmRes['data'];
        } else {
            $apiError = $ukmRes['message'];
        }

        // Hitung statistik ringkas
        $stats = [
            'total_organisasi' => count($ukmList),
            'by_jenis'         => [],
            'total_aktif'      => 0,
            'total_nonaktif'   => 0,
            'total_anggota'    => 0,
            'total_pengurus'   => 0,
            'total_divisi'     => 0,
            'total_kegiatan'   => 0,
        ];

        $managedUkm = null;
        $managedId  = $this->managedUkmId();

        foreach ($ukmList as $item) {
            $jenis = (string) ($item['jenis'] ?? 'UKM');
            $stats['by_jenis'][$jenis] = ($stats['by_jenis'][$jenis] ?? 0) + 1;

            if (($item['status'] ?? '') === 'aktif') {
                $stats['total_aktif']++;
            } else {
                $stats['total_nonaktif']++;
            }

            $stats['total_anggota']  += (int) ($item['jumlah_anggota_aktif'] ?? 0);
            $stats['total_pengurus'] += (int) ($item['jumlah_pengurus'] ?? 0);
            $stats['total_divisi']   += (int) ($item['jumlah_divisi'] ?? 0);
            $stats['total_kegiatan'] += (int) ($item['jumlah_kegiatan'] ?? 0);

            if ($managedId !== null && (int) ($item['id_ukm'] ?? 0) === $managedId) {
                $managedUkm = $item;
            }
        }

        // Urutkan copy untuk grafik berdasarkan jumlah anggota terbanyak
        $chartItems = $ukmList;
        usort($chartItems, static function (array $a, array $b): int {
            $diff = ((int) ($b['jumlah_anggota_aktif'] ?? 0)) <=> ((int) ($a['jumlah_anggota_aktif'] ?? 0));

            return $diff !== 0 ? $diff : strcmp((string) ($a['nama_ukm'] ?? ''), (string) ($b['nama_ukm'] ?? ''));
        });

        return view('dashboard/index', $this->viewData([
            'pageTitle'  => 'Dashboard — Web Admin Ormawa TRPL Polmed',
            'activeMenu' => 'dashboard',
            'apiError'   => $apiError,
            'stats'      => $stats,
            'ukmList'    => $ukmList,
            'chartItems' => $chartItems,
            'managedUkm' => $managedUkm,
        ]));
    }
}
