<?= $this->extend('layouts/admin') ?>

<?php
    $idUkm = (int) ($ukm['id_ukm'] ?? 0);
    $ukmVersion = (int) ($ukm['version'] ?? 1);
    $isPengurusFlag = static fn ($val): bool => in_array($val, [1, '1', true, 't', 'true'], true);

    $formatDateTimeDisplay = static function (?string $dt): string {
        if (! $dt) {
            return '-';
        }
        $ts = strtotime($dt);

        return $ts ? date('d M Y, H:i', $ts) : $dt;
    };

    $toInputDateTime = static function (?string $dt): string {
        if (! $dt) {
            return '';
        }
        $ts = strtotime($dt);

        return $ts ? date('Y-m-d\TH:i', $ts) : '';
    };
?>

<?= $this->section('header') ?>
<div class="flex items-center gap-2 text-xs sm:text-sm min-w-0">
    <a href="<?= site_url('ukm') ?>" class="text-slate-400 hover:text-slate-700 font-medium shrink-0">Data UKM</a>
    <i data-lucide="chevron-right" class="w-4 h-4 text-slate-300 shrink-0"></i>
    <span class="font-bold text-slate-900 truncate"><?= esc((string) ($ukm['nama_ukm'] ?? 'Detail UKM')) ?></span>
</div>
<?= $this->endSection() ?>

<?= $this->section('content') ?>

<!-- Header Profil UKM -->
<div class="bg-white rounded-2xl border border-slate-200/90 p-5 sm:p-6 shadow-2xs">
    <div class="flex flex-col lg:flex-row lg:items-start justify-between gap-4">
        <div class="space-y-2.5 min-w-0">
            <?php
                $detailJenisBadge = match ((string) ($ukm['jenis'] ?? 'UKM')) {
                    'LPM'        => 'bg-indigo-100 text-indigo-800',
                    'HMPS'       => 'bg-sky-100 text-sky-800',
                    'Eksekutif'  => 'bg-amber-100 text-amber-800',
                    'Legislatif' => 'bg-violet-100 text-violet-800',
                    default      => 'bg-brand-100 text-brand-800',
                };
            ?>
            <div class="flex flex-wrap items-center gap-2">
                <span class="px-2.5 py-0.5 rounded-md text-xs font-bold <?= $detailJenisBadge ?>">
                    <?= esc((string) ($ukm['jenis'] ?? 'UKM')) ?>
                </span>
                <span class="px-2.5 py-0.5 rounded-md text-xs font-medium bg-slate-100 text-slate-700">
                    <?= esc((string) ($ukm['nama_kategori'] ?? '-')) ?>
                </span>
                <span class="inline-flex items-center gap-1.5 px-2.5 py-0.5 rounded-full text-xs font-semibold <?= ($ukm['status'] ?? '') === 'aktif' ? 'bg-emerald-50 text-emerald-700 ring-1 ring-emerald-200/80' : 'bg-slate-100 text-slate-600 ring-1 ring-slate-200' ?>">
                    <span class="w-1.5 h-1.5 rounded-full <?= ($ukm['status'] ?? '') === 'aktif' ? 'bg-emerald-500' : 'bg-slate-400' ?>"></span>
                    <?= esc(ucfirst((string) ($ukm['status'] ?? '-'))) ?>
                </span>
                <span class="inline-flex items-center gap-1 px-2 py-0.5 rounded-md text-[11px] font-mono font-semibold bg-amber-50 text-amber-800 border border-amber-200/80"
                      title="Versi optimistic locking data UKM saat ini">
                    <i data-lucide="git-commit-horizontal" class="w-3 h-3"></i>
                    v<?= $ukmVersion ?>
                </span>
            </div>

            <h1 class="text-2xl font-extrabold text-slate-900 tracking-tight">
                <?= esc((string) ($ukm['nama_ukm'] ?? '-')) ?>
            </h1>

            <p class="text-sm text-slate-600 max-w-3xl leading-relaxed">
                <?= ! empty($ukm['deskripsi']) ? nl2br(esc((string) $ukm['deskripsi'])) : '<span class="italic text-slate-400">Belum ada deskripsi organisasi.</span>' ?>
            </p>
        </div>

        <div class="flex flex-wrap items-center gap-2 shrink-0">
            <?php if (! empty($canManage)): ?>
                <button type="button" onclick="openModalById('editUkmModal')"
                        class="inline-flex items-center gap-1.5 px-4 py-2 rounded-xl bg-brand-700 hover:bg-brand-800 text-white text-xs font-semibold shadow-xs transition-colors">
                    <i data-lucide="pencil" class="w-3.5 h-3.5"></i>
                    <?= ! empty($isAdmin) ? 'Edit UKM' : 'Edit Deskripsi' ?>
                </button>
            <?php else: ?>
                <span class="inline-flex items-center gap-1.5 px-3 py-2 rounded-xl bg-slate-100 text-slate-500 text-xs font-medium">
                    <i data-lucide="lock" class="w-3.5 h-3.5"></i>
                    Hanya Baca (Bukan UKM Anda)
                </span>
            <?php endif; ?>

            <?php if (! empty($isAdmin)): ?>
                <button type="button" onclick="openModalById('deleteUkmDetailModal')"
                        class="inline-flex items-center gap-1.5 px-3.5 py-2 rounded-xl bg-rose-50 hover:bg-rose-100 text-rose-700 text-xs font-semibold transition-colors">
                    <i data-lucide="trash-2" class="w-3.5 h-3.5"></i>
                    Hapus
                </button>
            <?php endif; ?>
        </div>
    </div>

    <!-- Navigation Tabs -->
    <div class="mt-6 pt-4 border-t border-slate-100 flex items-center gap-1.5 overflow-x-auto">
        <?php
            $tabs = [
                'ringkasan' => ['label' => 'Ringkasan', 'icon' => 'file-text', 'count' => null],
                'anggota'   => ['label' => 'Pengurus & Anggota', 'icon' => 'users', 'count' => (int) ($anggotaMeta['total'] ?? count($anggotaList))],
                'divisi'    => ['label' => 'Divisi', 'icon' => 'layers', 'count' => count($divisiList)],
                'kegiatan'  => ['label' => 'Kegiatan', 'icon' => 'calendar-days', 'count' => (int) ($kegiatanMeta['total'] ?? count($kegiatanList))],
            ];
        ?>
        <?php foreach ($tabs as $key => $metaTab): ?>
            <a href="<?= site_url("ukm/{$idUkm}?tab={$key}") ?>"
               class="inline-flex items-center gap-2 px-4 py-2 rounded-xl text-xs font-semibold whitespace-nowrap transition-colors <?= $tab === $key ? 'bg-slate-900 text-white shadow-xs' : 'text-slate-600 hover:bg-slate-100 hover:text-slate-900' ?>">
                <i data-lucide="<?= $metaTab['icon'] ?>" class="w-3.5 h-3.5"></i>
                <span><?= esc($metaTab['label']) ?></span>
                <?php if ($metaTab['count'] !== null): ?>
                    <span class="px-1.5 py-0.5 rounded-md text-[10px] font-mono <?= $tab === $key ? 'bg-white/20 text-white' : 'bg-slate-200/80 text-slate-700' ?>">
                        <?= $metaTab['count'] ?>
                    </span>
                <?php endif; ?>
            </a>
        <?php endforeach; ?>
    </div>
</div>

<!-- ================= TAB 1: RINGKASAN ================= -->
<?php if ($tab === 'ringkasan'): ?>
    <div class="grid grid-cols-1 lg:grid-cols-3 gap-5">
        <!-- Pengurus Inti -->
        <div class="lg:col-span-2 bg-white rounded-2xl border border-slate-200/90 p-5 sm:p-6 shadow-2xs space-y-4">
            <div class="flex items-center justify-between">
                <div>
                    <h2 class="text-base font-bold text-slate-900">Pengurus Aktif</h2>
                    <p class="text-xs text-slate-500">Anggota dengan jabatan berstatus pengurus pada organisasi ini</p>
                </div>
                <a href="<?= site_url("ukm/{$idUkm}?tab=anggota&a_role=pengurus") ?>"
                   class="text-xs font-semibold text-brand-700 hover:text-brand-800">
                    Kelola Anggota →
                </a>
            </div>

            <?php if (empty($pengurusPreview)): ?>
                <div class="p-6 rounded-xl bg-slate-50 border border-dashed border-slate-200 text-center text-xs text-slate-500">
                    Belum ada pengurus aktif yang ditetapkan pada UKM ini.
                </div>
            <?php else: ?>
                <div class="grid grid-cols-1 sm:grid-cols-2 gap-3">
                    <?php foreach ($pengurusPreview as $p): ?>
                        <div class="p-4 rounded-xl border border-slate-200/80 bg-slate-50/50 flex items-start gap-3">
                            <div class="w-10 h-10 rounded-full bg-indigo-100 text-indigo-800 flex items-center justify-center text-xs font-bold uppercase shrink-0">
                                <?= esc(substr((string) ($p['nama'] ?? 'P'), 0, 2)) ?>
                            </div>
                            <div class="min-w-0 flex-1">
                                <div class="text-sm font-bold text-slate-900 truncate"><?= esc((string) ($p['nama'] ?? '-')) ?></div>
                                <div class="text-xs font-semibold text-indigo-700 mt-0.5"><?= esc((string) ($p['nama_jabatan'] ?? '-')) ?></div>
                                <div class="text-[11px] text-slate-500 mt-1">
                                    <?= esc((string) ($p['kelas'] ?? '-')) ?>
                                    <?php if (! empty($p['nama_divisi'])): ?>
                                        · Divisi <?= esc((string) $p['nama_divisi']) ?>
                                    <?php endif; ?>
                                </div>
                            </div>
                        </div>
                    <?php endforeach; ?>
                </div>
            <?php endif; ?>

            <!-- Cuplikan Kegiatan -->
            <div class="pt-4 border-t border-slate-100 space-y-3">
                <div class="flex items-center justify-between">
                    <h3 class="text-sm font-bold text-slate-900">Kegiatan Terbaru</h3>
                    <a href="<?= site_url("ukm/{$idUkm}?tab=kegiatan") ?>" class="text-xs font-semibold text-brand-700 hover:text-brand-800">
                        Lihat Semua Kegiatan →
                    </a>
                </div>
                <?php if (empty($kegiatanList)): ?>
                    <div class="p-5 rounded-xl bg-slate-50 border border-dashed border-slate-200 text-center text-xs text-slate-500">
                        Belum ada agenda kegiatan terdaftar.
                        <?php if (! empty($canManage)): ?>
                            <a href="<?= site_url("ukm/{$idUkm}?tab=kegiatan") ?>" class="text-brand-700 font-semibold underline ml-1">Tambah sekarang</a>
                        <?php endif; ?>
                    </div>
                <?php else: ?>
                    <div class="space-y-2.5">
                        <?php foreach ($kegiatanList as $keg): ?>
                            <div class="p-3.5 rounded-xl border border-slate-200/80 flex flex-col sm:flex-row sm:items-center justify-between gap-2">
                                <div>
                                    <div class="text-sm font-semibold text-slate-900"><?= esc((string) ($keg['nama_kegiatan'] ?? '-')) ?></div>
                                    <div class="text-xs text-slate-500 mt-0.5 flex flex-wrap items-center gap-2">
                                        <span class="inline-flex items-center gap-1">
                                            <i data-lucide="clock" class="w-3 h-3"></i>
                                            <?= esc($formatDateTimeDisplay($keg['tanggal_mulai'] ?? null)) ?>
                                        </span>
                                        <?php if (! empty($keg['lokasi'])): ?>
                                            <span class="inline-flex items-center gap-1">
                                                <i data-lucide="map-pin" class="w-3 h-3"></i>
                                                <?= esc((string) $keg['lokasi']) ?>
                                            </span>
                                        <?php endif; ?>
                                    </div>
                                </div>
                                <span class="text-[11px] font-mono px-2 py-0.5 rounded bg-slate-100 text-slate-600 self-start sm:self-center">
                                    v<?= esc((string) ($keg['version'] ?? 1)) ?>
                                </span>
                            </div>
                        <?php endforeach; ?>
                    </div>
                <?php endif; ?>
            </div>
        </div>

        <!-- Info Statistik & Optimistic Locking -->
        <div class="space-y-4">
            <div class="bg-white rounded-2xl border border-slate-200/90 p-5 shadow-2xs space-y-3">
                <h3 class="text-sm font-bold text-slate-900">Statistik Cepat</h3>
                <div class="grid grid-cols-2 gap-3">
                    <a href="<?= site_url("ukm/{$idUkm}?tab=anggota") ?>" class="p-3.5 rounded-xl bg-slate-50 hover:bg-brand-50/60 border border-slate-200/70 transition-colors">
                        <div class="text-[11px] text-slate-500 font-medium">Total Anggota</div>
                        <div class="text-2xl font-extrabold font-mono text-slate-900 mt-1"><?= esc((string) ($anggotaMeta['total'] ?? count($anggotaList))) ?></div>
                    </a>
                    <a href="<?= site_url("ukm/{$idUkm}?tab=divisi") ?>" class="p-3.5 rounded-xl bg-slate-50 hover:bg-brand-50/60 border border-slate-200/70 transition-colors">
                        <div class="text-[11px] text-slate-500 font-medium">Divisi</div>
                        <div class="text-2xl font-extrabold font-mono text-slate-900 mt-1"><?= count($divisiList) ?></div>
                    </a>
                    <a href="<?= site_url("ukm/{$idUkm}?tab=kegiatan") ?>" class="p-3.5 rounded-xl bg-slate-50 hover:bg-brand-50/60 border border-slate-200/70 transition-colors">
                        <div class="text-[11px] text-slate-500 font-medium">Kegiatan</div>
                        <div class="text-2xl font-extrabold font-mono text-slate-900 mt-1"><?= esc((string) ($kegiatanMeta['total'] ?? count($kegiatanList))) ?></div>
                    </a>
                    <div class="p-3.5 rounded-xl bg-amber-50/70 border border-amber-200/70">
                        <div class="text-[11px] text-amber-800 font-medium">Versi UKM</div>
                        <div class="text-2xl font-extrabold font-mono text-amber-900 mt-1">v<?= $ukmVersion ?></div>
                    </div>
                </div>
            </div>

            <div class="bg-slate-900 text-white rounded-2xl p-5 space-y-2.5 shadow-2xs">
                <div class="flex items-center gap-2 text-xs font-bold text-brand-200">
                    <i data-lucide="shield-alert" class="w-4 h-4"></i>
                    Proteksi Konflik Update (K7)
                </div>
                <p class="text-xs text-slate-300 leading-relaxed">
                    Setiap perubahan data UKM, Kegiatan, dan Keanggotaan mengirim nomor <span class="font-mono text-white">version</span> terakhir. Jika tab lain atau App Mobile mengubah data lebih dulu, server membalas <span class="font-mono text-amber-300">409 Conflict</span> sehingga data tidak saling menimpa.
                </p>
            </div>
        </div>
    </div>
<?php endif; ?>

<!-- ================= TAB 2: PENGURUS & ANGGOTA ================= -->
<?php if ($tab === 'anggota'): ?>
    <div class="space-y-4">
        <!-- Header & Tombol Daftarkan Anggota Baru -->
        <div class="bg-white rounded-2xl border border-slate-200/90 p-4 sm:p-5 shadow-2xs space-y-4">
            <div class="flex flex-col sm:flex-row sm:items-center justify-between gap-3">
                <div>
                    <h2 class="text-sm font-bold text-slate-900">Pengurus &amp; Anggota Organisasi</h2>
                    <p class="text-xs text-slate-500">
                        Pendaftaran via NIM tersambung ke <strong>API Mahasiswa</strong> (<span class="font-mono">sp_daftar_anggota</span>); ubah &amp; keluar memakai <em>optimistic locking</em>.
                    </p>
                </div>
                <?php if (! empty($canManage)): ?>
                    <div class="flex flex-wrap items-center gap-2 shrink-0">
                        <form action="<?= site_url("ukm/{$idUkm}/anggota/sync") ?>" method="post" class="inline">
                            <?= csrf_field() ?>
                            <button type="submit"
                                    title="Tarik ulang nama &amp; kelas terbaru dari API Kelompok Mahasiswa"
                                    class="inline-flex items-center justify-center gap-1.5 px-3.5 py-2.5 rounded-xl bg-slate-100 hover:bg-slate-200 text-slate-700 text-xs font-semibold transition-colors">
                                <i data-lucide="refresh-cw" class="w-3.5 h-3.5"></i>
                                Sinkron API Mahasiswa
                            </button>
                        </form>
                        <?php if (($ukm['status'] ?? '') === 'aktif'): ?>
                            <button type="button" onclick="openModalById('createAnggotaModal')"
                                    class="inline-flex items-center justify-center gap-2 px-4 py-2.5 rounded-xl bg-brand-700 hover:bg-brand-800 text-white text-xs font-semibold shadow-xs transition-colors">
                                <i data-lucide="user-plus" class="w-4 h-4"></i>
                                Daftarkan Anggota (NIM)
                            </button>
                        <?php else: ?>
                            <span class="inline-flex items-center gap-1.5 px-3 py-2 rounded-xl bg-amber-50 text-amber-800 border border-amber-200 text-xs font-medium">
                                <i data-lucide="alert-circle" class="w-3.5 h-3.5"></i>
                                UKM Nonaktif — pendaftaran ditutup
                            </span>
                        <?php endif; ?>
                    </div>
                <?php endif; ?>
            </div>

            <!-- Filter Anggota -->
            <form action="<?= site_url("ukm/{$idUkm}") ?>" method="get" class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-12 gap-3 pt-3 border-t border-slate-100">
                <input type="hidden" name="tab" value="anggota">

                <div class="lg:col-span-4 relative">
                    <i data-lucide="search" class="w-4 h-4 text-slate-400 absolute left-3.5 top-1/2 -translate-y-1/2"></i>
                    <input type="text" name="a_q" value="<?= esc((string) ($anggotaFilters['q'] ?? '')) ?>"
                           placeholder="Cari nama anggota..."
                           class="w-full pl-10 pr-3 py-2 rounded-xl border border-slate-300 text-sm focus:outline-none focus:ring-2 focus:ring-brand-500/30">
                </div>

                <div class="lg:col-span-2">
                    <select name="a_status" class="w-full px-3 py-2 rounded-xl border border-slate-300 text-sm bg-white">
                        <option value="">Semua Status</option>
                        <option value="pending" <?= ($anggotaFilters['status'] ?? '') === 'pending' ? 'selected' : '' ?>>Pending (Menunggu)</option>
                        <option value="aktif" <?= ($anggotaFilters['status'] ?? '') === 'aktif' ? 'selected' : '' ?>>Aktif</option>
                        <option value="nonaktif" <?= ($anggotaFilters['status'] ?? '') === 'nonaktif' ? 'selected' : '' ?>>Nonaktif</option>
                        <option value="keluar" <?= ($anggotaFilters['status'] ?? '') === 'keluar' ? 'selected' : '' ?>>Keluar</option>
                        <option value="ditolak" <?= ($anggotaFilters['status'] ?? '') === 'ditolak' ? 'selected' : '' ?>>Ditolak</option>
                    </select>
                </div>

                <div class="lg:col-span-2">
                    <select name="a_divisi" class="w-full px-3 py-2 rounded-xl border border-slate-300 text-sm bg-white">
                        <option value="">Semua Divisi</option>
                        <?php foreach ($divisiList as $div): ?>
                            <option value="<?= esc((string) $div['id_divisi']) ?>" <?= (string) ($anggotaFilters['divisi'] ?? '') === (string) $div['id_divisi'] ? 'selected' : '' ?>>
                                <?= esc((string) $div['nama_divisi']) ?>
                            </option>
                        <?php endforeach; ?>
                    </select>
                </div>

                <div class="lg:col-span-2">
                    <select name="a_role" class="w-full px-3 py-2 rounded-xl border border-slate-300 text-sm bg-white">
                        <option value="">Semua Peran</option>
                        <option value="pengurus" <?= ($anggotaFilters['role_filter'] ?? '') === 'pengurus' ? 'selected' : '' ?>>Hanya Pengurus</option>
                    </select>
                </div>

                <div class="lg:col-span-2 flex items-center gap-2">
                    <button type="submit" class="flex-1 px-3 py-2 rounded-xl bg-slate-900 hover:bg-slate-800 text-white text-xs font-semibold">
                        Filter
                    </button>
                    <a href="<?= site_url("ukm/{$idUkm}?tab=anggota") ?>" class="px-3 py-2 rounded-xl bg-slate-100 hover:bg-slate-200 text-slate-600 text-xs font-semibold">
                        Reset
                    </a>
                </div>
            </form>
        </div>

        <!-- Tabel Anggota -->
        <div class="bg-white rounded-2xl border border-slate-200/90 shadow-2xs overflow-hidden">
            <div class="overflow-x-auto">
                <table class="w-full text-left border-collapse">
                    <thead>
                        <tr class="bg-slate-50/80 border-b border-slate-200/80 text-[11px] font-semibold uppercase tracking-wider text-slate-500">
                            <th class="py-3.5 px-5">Mahasiswa</th>
                            <th class="py-3.5 px-4">Jabatan</th>
                            <th class="py-3.5 px-4">Divisi</th>
                            <th class="py-3.5 px-4">Status</th>
                            <th class="py-3.5 px-4">Bergabung</th>
                            <th class="py-3.5 px-3 text-center">Versi</th>
                            <?php if (! empty($canManage)): ?>
                                <th class="py-3.5 px-5 text-right">Aksi</th>
                            <?php endif; ?>
                        </tr>
                    </thead>
                    <tbody class="divide-y divide-slate-100 text-sm">
                        <?php if (empty($anggotaList)): ?>
                            <tr>
                                <td colspan="<?= ! empty($canManage) ? 7 : 6 ?>" class="py-12 text-center text-slate-400 text-sm">
                                    Belum ada data anggota yang sesuai filter.
                                </td>
                            </tr>
                        <?php else: ?>
                            <?php foreach ($anggotaList as $ag): ?>
                                <?php
                                    $isPengurusRow = $isPengurusFlag($ag['is_pengurus'] ?? 0);
                                    $st = (string) ($ag['status'] ?? '');
                                    $stClass = match ($st) {
                                        'aktif'    => 'bg-emerald-50 text-emerald-700 ring-1 ring-emerald-200/80',
                                        'pending'  => 'bg-sky-50 text-sky-700 ring-1 ring-sky-200/80',
                                        'nonaktif' => 'bg-amber-50 text-amber-700 ring-1 ring-amber-200/80',
                                        'ditolak'  => 'bg-slate-100 text-slate-600 ring-1 ring-slate-200',
                                        default    => 'bg-rose-50 text-rose-700 ring-1 ring-rose-200/80',
                                    };
                                    $stLabel = $st === 'pending' ? 'Pending' : ucfirst($st);
                                ?>
                                <tr class="hover:bg-slate-50/80 transition-colors">
                                    <td class="py-3.5 px-5">
                                        <div class="font-semibold text-slate-900"><?= esc((string) ($ag['nama'] ?? '-')) ?></div>
                                        <div class="text-xs text-slate-500 flex items-center gap-2 mt-0.5">
                                            <span class="font-mono"><?= ! empty($ag['nim']) ? esc((string) $ag['nim']) : 'NIM —' ?></span>
                                            <span>·</span>
                                            <span><?= esc((string) ($ag['kelas'] ?? '-')) ?></span>
                                        </div>
                                    </td>
                                    <td class="py-3.5 px-4">
                                        <div class="flex items-center gap-1.5">
                                            <span class="text-xs font-semibold <?= $isPengurusRow ? 'text-indigo-800' : 'text-slate-700' ?>">
                                                <?= esc((string) ($ag['nama_jabatan'] ?? '-')) ?>
                                            </span>
                                            <?php if ($isPengurusRow): ?>
                                                <span class="px-1.5 py-0.5 rounded text-[10px] font-bold bg-indigo-100 text-indigo-800">Pengurus</span>
                                            <?php endif; ?>
                                        </div>
                                    </td>
                                    <td class="py-3.5 px-4 text-xs text-slate-600">
                                        <?= ! empty($ag['nama_divisi']) ? esc((string) $ag['nama_divisi']) : '<span class="text-slate-400 italic">Tanpa divisi</span>' ?>
                                    </td>
                                    <td class="py-3.5 px-4">
                                        <span class="inline-flex px-2.5 py-0.5 rounded-full text-[11px] font-semibold <?= $stClass ?>">
                                            <?= esc($stLabel) ?>
                                        </span>
                                        <?php if (! empty($ag['tanggal_keluar'])): ?>
                                            <div class="text-[10px] text-slate-400 mt-0.5">Keluar: <?= esc((string) $ag['tanggal_keluar']) ?></div>
                                        <?php endif; ?>
                                    </td>
                                    <td class="py-3.5 px-4 text-xs font-mono text-slate-500"><?= esc((string) ($ag['tanggal_bergabung'] ?? '-')) ?></td>
                                    <td class="py-3.5 px-3 text-center">
                                        <span class="px-2 py-0.5 rounded bg-slate-100 font-mono text-[11px] font-semibold text-slate-700">
                                            v<?= esc((string) ($ag['version'] ?? 1)) ?>
                                        </span>
                                    </td>
                                    <?php if (! empty($canManage)): ?>
                                        <td class="py-3.5 px-5 text-right">
                                            <div class="inline-flex items-center justify-end gap-1.5 flex-wrap">
                                                <?php if ($st === 'pending'): ?>
                                                    <form action="<?= site_url("ukm/{$idUkm}/anggota/" . (int) $ag['id_keanggotaan'] . '/update') ?>" method="post" class="inline">
                                                        <?= csrf_field() ?>
                                                        <input type="hidden" name="id_divisi" value="<?= esc((string) ($ag['id_divisi'] ?? '')) ?>">
                                                        <input type="hidden" name="id_jabatan" value="<?= esc((string) ($ag['id_jabatan'] ?? '5')) ?>">
                                                        <input type="hidden" name="status" value="aktif">
                                                        <input type="hidden" name="version" value="<?= (int) ($ag['version'] ?? 1) ?>">
                                                        <button type="submit" class="px-2.5 py-1.5 rounded-lg text-xs font-semibold text-emerald-700 bg-emerald-50 hover:bg-emerald-100 transition-colors" title="Setujui pendaftaran menjadi Aktif">
                                                            ✓ Terima
                                                        </button>
                                                    </form>
                                                    <form action="<?= site_url("ukm/{$idUkm}/anggota/" . (int) $ag['id_keanggotaan'] . '/update') ?>" method="post" class="inline"
                                                          onsubmit="return confirm('Tolak pendaftaran <?= esc((string) ($ag['nama'] ?? ''), 'js') ?>?');">
                                                        <?= csrf_field() ?>
                                                        <input type="hidden" name="id_divisi" value="<?= esc((string) ($ag['id_divisi'] ?? '')) ?>">
                                                        <input type="hidden" name="id_jabatan" value="<?= esc((string) ($ag['id_jabatan'] ?? '5')) ?>">
                                                        <input type="hidden" name="status" value="ditolak">
                                                        <input type="hidden" name="version" value="<?= (int) ($ag['version'] ?? 1) ?>">
                                                        <button type="submit" class="px-2.5 py-1.5 rounded-lg text-xs font-semibold text-rose-700 bg-rose-50 hover:bg-rose-100 transition-colors" title="Tolak pendaftaran">
                                                            ✕ Tolak
                                                        </button>
                                                    </form>
                                                <?php endif; ?>
                                                <button type="button"
                                                        onclick='openEditAnggotaModal(<?= json_encode([
                                                            'id_keanggotaan' => (int) $ag['id_keanggotaan'],
                                                            'nama'           => (string) ($ag['nama'] ?? ''),
                                                            'id_divisi'      => $ag['id_divisi'] !== null ? (string) $ag['id_divisi'] : '',
                                                            'id_jabatan'     => (string) ($ag['id_jabatan'] ?? ''),
                                                            'status'         => $st,
                                                            'version'        => (int) ($ag['version'] ?? 1),
                                                        ], JSON_HEX_APOS | JSON_HEX_QUOT) ?>)'
                                                        class="px-2.5 py-1.5 rounded-lg text-xs font-semibold text-brand-700 bg-brand-50 hover:bg-brand-100 transition-colors">
                                                    Ubah
                                                </button>
                                                <?php if ($st !== 'keluar' && $st !== 'ditolak'): ?>
                                                    <button type="button"
                                                            onclick='openLeaveAnggotaModal(<?= (int) $ag['id_keanggotaan'] ?>, <?= json_encode((string) ($ag['nama'] ?? ''), JSON_HEX_APOS | JSON_HEX_QUOT) ?>, <?= (int) ($ag['version'] ?? 1) ?>)'
                                                            class="px-2.5 py-1.5 rounded-lg text-xs font-semibold text-rose-700 bg-rose-50 hover:bg-rose-100 transition-colors"
                                                            title="Keluarkan dari UKM (riwayat tetap tersimpan)">
                                                        Keluar
                                                    </button>
                                                <?php endif; ?>
                                            </div>
                                        </td>
                                    <?php endif; ?>
                                </tr>
                            <?php endforeach; ?>
                        <?php endif; ?>
                    </tbody>
                </table>
            </div>

            <!-- Pagination Anggota -->
            <?php if (($anggotaFilters['role_filter'] ?? '') !== 'pengurus'): ?>
                <?php
                    $aPage  = (int) ($anggotaMeta['page'] ?? 1);
                    $aTotal = max(1, (int) ($anggotaMeta['total_pages'] ?? 1));
                    $buildAnggotaPage = static function (int $p) use ($idUkm, $anggotaFilters): string {
                        $params = array_filter([
                            'tab'      => 'anggota',
                            'a_page'   => $p,
                            'a_q'      => $anggotaFilters['q'] ?? '',
                            'a_status' => $anggotaFilters['status'] ?? '',
                            'a_divisi' => $anggotaFilters['divisi'] ?? '',
                        ], static fn ($v) => $v !== '' && $v !== null);

                        return site_url("ukm/{$idUkm}") . '?' . http_build_query($params);
                    };
                ?>
                <div class="px-5 py-3.5 border-t border-slate-100 bg-slate-50/50 flex items-center justify-between text-xs text-slate-600">
                    <div>Halaman <strong class="font-mono"><?= $aPage ?></strong> / <strong class="font-mono"><?= $aTotal ?></strong> (<?= esc((string) ($anggotaMeta['total'] ?? 0)) ?> anggota)</div>
                    <div class="flex items-center gap-1.5">
                        <?php if ($aPage > 1): ?>
                            <a href="<?= esc($buildAnggotaPage($aPage - 1)) ?>" class="px-3 py-1.5 rounded-lg bg-white border border-slate-200 hover:bg-slate-100 font-semibold">← Sebelumnya</a>
                        <?php endif; ?>
                        <?php if ($aPage < $aTotal): ?>
                            <a href="<?= esc($buildAnggotaPage($aPage + 1)) ?>" class="px-3 py-1.5 rounded-lg bg-white border border-slate-200 hover:bg-slate-100 font-semibold">Berikutnya →</a>
                        <?php endif; ?>
                    </div>
                </div>
            <?php endif; ?>
        </div>
    </div>
<?php endif; ?>

<!-- ================= TAB 3: DIVISI ================= -->
<?php if ($tab === 'divisi'): ?>
    <div class="grid grid-cols-1 lg:grid-cols-3 gap-5">
        <?php if (! empty($canManage)): ?>
            <div class="bg-white rounded-2xl border border-slate-200/90 p-5 shadow-2xs h-fit space-y-4">
                <div>
                    <h2 class="text-base font-bold text-slate-900">Tambah Divisi Baru</h2>
                    <p class="text-xs text-slate-500 mt-0.5">Endpoint <span class="font-mono">POST /ukm/<?= $idUkm ?>/divisi</span></p>
                </div>
                <form action="<?= site_url("ukm/{$idUkm}/divisi") ?>" method="post" class="space-y-3">
                    <?= csrf_field() ?>
                    <div>
                        <label class="block text-xs font-semibold text-slate-700 mb-1.5">Nama Divisi <span class="text-rose-500">*</span></label>
                        <input type="text" name="nama_divisi" value="<?= esc((string) ($oldInput['nama_divisi'] ?? '')) ?>" required
                               placeholder="Contoh: Humas, PDD, Litbang"
                               class="w-full px-3.5 py-2.5 rounded-xl border <?= isset($validationErrors['nama_divisi']) ? 'border-rose-400' : 'border-slate-300' ?> text-sm focus:outline-none focus:ring-2 focus:ring-brand-500/30">
                        <?php if (isset($validationErrors['nama_divisi'])): ?>
                            <p class="mt-1 text-xs text-rose-600 font-medium"><?= esc((string) $validationErrors['nama_divisi']) ?></p>
                        <?php endif; ?>
                    </div>
                    <button type="submit" class="w-full py-2.5 px-4 rounded-xl bg-brand-700 hover:bg-brand-800 text-white text-xs font-semibold shadow-xs transition-colors flex items-center justify-center gap-1.5">
                        <i data-lucide="plus" class="w-4 h-4"></i>
                        Simpan Divisi
                    </button>
                </form>
            </div>
        <?php endif; ?>

        <div class="<?= ! empty($canManage) ? 'lg:col-span-2' : 'lg:col-span-3' ?> bg-white rounded-2xl border border-slate-200/90 p-5 sm:p-6 shadow-2xs space-y-4">
            <div class="flex items-center justify-between">
                <div>
                    <h2 class="text-base font-bold text-slate-900">Daftar Divisi (<?= count($divisiList) ?>)</h2>
                    <p class="text-xs text-slate-500">Divisi yang masih digunakan anggota akan ditolak hapus (HTTP 409).</p>
                </div>
            </div>

            <?php if (empty($divisiList)): ?>
                <div class="py-10 text-center rounded-xl bg-slate-50 border border-dashed border-slate-200 text-slate-400 text-sm">
                    Belum ada divisi pada UKM ini.
                </div>
            <?php else: ?>
                <div class="grid grid-cols-1 sm:grid-cols-2 gap-3">
                    <?php foreach ($divisiList as $div): ?>
                        <div class="p-4 rounded-xl border border-slate-200/90 bg-slate-50/50 flex items-center justify-between gap-3">
                            <div class="flex items-center gap-3 min-w-0">
                                <div class="w-9 h-9 rounded-lg bg-brand-50 text-brand-700 flex items-center justify-center shrink-0">
                                    <i data-lucide="layers" class="w-4 h-4"></i>
                                </div>
                                <div class="min-w-0">
                                    <div class="text-sm font-bold text-slate-900 truncate"><?= esc((string) ($div['nama_divisi'] ?? '-')) ?></div>
                                    <div class="text-[11px] font-mono text-slate-400">ID #<?= esc((string) ($div['id_divisi'] ?? '-')) ?></div>
                                </div>
                            </div>

                            <?php if (! empty($canManage)): ?>
                                <form action="<?= site_url("ukm/{$idUkm}/divisi/" . (int) $div['id_divisi'] . '/delete') ?>" method="post"
                                      onsubmit="return confirm('Hapus divisi <?= esc((string) ($div['nama_divisi'] ?? ''), 'js') ?>? (Ditolak 409 jika masih dipakai anggota)');">
                                    <?= csrf_field() ?>
                                    <button type="submit" class="p-2 rounded-lg text-slate-400 hover:text-rose-600 hover:bg-rose-50 transition-colors" title="Hapus divisi">
                                        <i data-lucide="trash-2" class="w-4 h-4"></i>
                                    </button>
                                </form>
                            <?php endif; ?>
                        </div>
                    <?php endforeach; ?>
                </div>
            <?php endif; ?>
        </div>
    </div>
<?php endif; ?>

<!-- ================= TAB 4: KEGIATAN ================= -->
<?php if ($tab === 'kegiatan'): ?>
    <div class="space-y-4">
        <div class="bg-white rounded-2xl border border-slate-200/90 p-4 sm:p-5 shadow-2xs flex flex-col sm:flex-row sm:items-center justify-between gap-3">
            <form action="<?= site_url("ukm/{$idUkm}") ?>" method="get" class="flex-1 flex items-center gap-2 max-w-md">
                <input type="hidden" name="tab" value="kegiatan">
                <div class="relative flex-1">
                    <i data-lucide="search" class="w-4 h-4 text-slate-400 absolute left-3.5 top-1/2 -translate-y-1/2"></i>
                    <input type="text" name="k_q" value="<?= esc((string) ($kegiatanFilters['q'] ?? '')) ?>"
                           placeholder="Cari nama kegiatan..."
                           class="w-full pl-10 pr-3 py-2 rounded-xl border border-slate-300 text-sm focus:outline-none focus:ring-2 focus:ring-brand-500/30">
                </div>
                <button type="submit" class="px-3.5 py-2 rounded-xl bg-slate-900 text-white text-xs font-semibold hover:bg-slate-800">Cari</button>
                <?php if (($kegiatanFilters['q'] ?? '') !== ''): ?>
                    <a href="<?= site_url("ukm/{$idUkm}?tab=kegiatan") ?>" class="px-3 py-2 rounded-xl bg-slate-100 text-slate-600 text-xs font-semibold">Reset</a>
                <?php endif; ?>
            </form>

            <?php if (! empty($canManage)): ?>
                <button type="button" onclick="openModalById('createKegiatanModal')"
                        class="inline-flex items-center justify-center gap-1.5 px-4 py-2.5 rounded-xl bg-brand-700 hover:bg-brand-800 text-white text-xs font-semibold shadow-xs transition-colors">
                    <i data-lucide="calendar-plus" class="w-4 h-4"></i>
                    Tambah Kegiatan
                </button>
            <?php endif; ?>
        </div>

        <div class="bg-white rounded-2xl border border-slate-200/90 shadow-2xs overflow-hidden">
            <?php if (empty($kegiatanList)): ?>
                <div class="py-12 text-center text-slate-400">
                    <i data-lucide="calendar-x" class="w-10 h-10 mx-auto mb-2 opacity-50"></i>
                    <div class="text-sm font-semibold text-slate-600">Belum ada kegiatan</div>
                    <p class="text-xs text-slate-400 mt-0.5">Tambahkan agenda kegiatan UKM agar langsung tampil juga di App Mobile.</p>
                </div>
            <?php else: ?>
                <div class="divide-y divide-slate-100">
                    <?php foreach ($kegiatanList as $keg): ?>
                        <div class="p-5 hover:bg-slate-50/70 transition-colors flex flex-col sm:flex-row sm:items-start justify-between gap-4">
                            <div class="space-y-1.5 min-w-0">
                                <div class="flex flex-wrap items-center gap-2">
                                    <h3 class="text-base font-bold text-slate-900"><?= esc((string) ($keg['nama_kegiatan'] ?? '-')) ?></h3>
                                    <span class="px-2 py-0.5 rounded bg-amber-50 border border-amber-200/80 font-mono text-[11px] font-semibold text-amber-800">
                                        v<?= esc((string) ($keg['version'] ?? 1)) ?>
                                    </span>
                                </div>
                                <div class="flex flex-wrap items-center gap-x-4 gap-y-1 text-xs text-slate-600">
                                    <span class="inline-flex items-center gap-1.5">
                                        <i data-lucide="clock" class="w-3.5 h-3.5 text-brand-700"></i>
                                        <?= esc($formatDateTimeDisplay($keg['tanggal_mulai'] ?? null)) ?> — <?= esc($formatDateTimeDisplay($keg['tanggal_selesai'] ?? null)) ?>
                                    </span>
                                    <?php if (! empty($keg['lokasi'])): ?>
                                        <span class="inline-flex items-center gap-1.5">
                                            <i data-lucide="map-pin" class="w-3.5 h-3.5 text-slate-400"></i>
                                            <?= esc((string) $keg['lokasi']) ?>
                                        </span>
                                    <?php endif; ?>
                                </div>
                                <?php if (! empty($keg['deskripsi'])): ?>
                                    <p class="text-xs text-slate-500 pt-1 leading-relaxed"><?= nl2br(esc((string) $keg['deskripsi'])) ?></p>
                                <?php endif; ?>
                            </div>

                            <?php if (! empty($canManage)): ?>
                                <div class="flex items-center gap-1.5 shrink-0">
                                    <button type="button"
                                            onclick='openEditKegiatanModal(<?= json_encode([
                                                'id_kegiatan'     => (int) $keg['id_kegiatan'],
                                                'nama_kegiatan'   => (string) ($keg['nama_kegiatan'] ?? ''),
                                                'lokasi'          => (string) ($keg['lokasi'] ?? ''),
                                                'deskripsi'       => (string) ($keg['deskripsi'] ?? ''),
                                                'tanggal_mulai'   => $toInputDateTime($keg['tanggal_mulai'] ?? null),
                                                'tanggal_selesai' => $toInputDateTime($keg['tanggal_selesai'] ?? null),
                                                'version'         => (int) ($keg['version'] ?? 1),
                                            ], JSON_HEX_APOS | JSON_HEX_QUOT) ?>)'
                                            class="px-3 py-1.5 rounded-lg text-xs font-semibold text-brand-700 bg-brand-50 hover:bg-brand-100 transition-colors">
                                        Edit
                                    </button>
                                    <form action="<?= site_url("ukm/{$idUkm}/kegiatan/" . (int) $keg['id_kegiatan'] . '/delete') ?>" method="post"
                                          onsubmit="return confirm('Hapus kegiatan <?= esc((string) ($keg['nama_kegiatan'] ?? ''), 'js') ?>?');">
                                        <?= csrf_field() ?>
                                        <button type="submit" class="px-3 py-1.5 rounded-lg text-xs font-semibold text-rose-700 bg-rose-50 hover:bg-rose-100 transition-colors">
                                            Hapus
                                        </button>
                                    </form>
                                </div>
                            <?php endif; ?>
                        </div>
                    <?php endforeach; ?>
                </div>

                <!-- Pagination Kegiatan -->
                <?php
                    $kPage  = (int) ($kegiatanMeta['page'] ?? 1);
                    $kTotal = max(1, (int) ($kegiatanMeta['total_pages'] ?? 1));
                ?>
                <div class="px-5 py-3.5 border-t border-slate-100 bg-slate-50/50 flex items-center justify-between text-xs text-slate-600">
                    <div>Halaman <strong class="font-mono"><?= $kPage ?></strong> / <strong class="font-mono"><?= $kTotal ?></strong> (<?= esc((string) ($kegiatanMeta['total'] ?? 0)) ?> kegiatan)</div>
                    <div class="flex items-center gap-1.5">
                        <?php if ($kPage > 1): ?>
                            <a href="<?= site_url("ukm/{$idUkm}?tab=kegiatan&k_page=" . ($kPage - 1) . '&k_q=' . urlencode((string) ($kegiatanFilters['q'] ?? ''))) ?>"
                               class="px-3 py-1.5 rounded-lg bg-white border border-slate-200 hover:bg-slate-100 font-semibold">← Sebelumnya</a>
                        <?php endif; ?>
                        <?php if ($kPage < $kTotal): ?>
                            <a href="<?= site_url("ukm/{$idUkm}?tab=kegiatan&k_page=" . ($kPage + 1) . '&k_q=' . urlencode((string) ($kegiatanFilters['q'] ?? ''))) ?>"
                               class="px-3 py-1.5 rounded-lg bg-white border border-slate-200 hover:bg-slate-100 font-semibold">Berikutnya →</a>
                        <?php endif; ?>
                    </div>
                </div>
            <?php endif; ?>
        </div>
    </div>
<?php endif; ?>

<!-- ================= MODALS ================= -->

<!-- Modal Edit UKM (Optimistic Locking) -->
<?php if (! empty($canManage)): ?>
<div id="editUkmModal" class="fixed inset-0 z-50 hidden items-center justify-center p-4 bg-slate-900/50 backdrop-blur-xs">
    <div class="bg-white rounded-2xl border border-slate-200 shadow-xl max-w-lg w-full overflow-hidden">
        <div class="px-6 py-4 border-b border-slate-100 flex items-center justify-between">
            <div>
                <div class="flex items-center gap-2">
                    <h3 class="text-base font-bold text-slate-900"><?= ! empty($isAdmin) ? 'Edit Profil UKM' : 'Edit Deskripsi UKM' ?></h3>
                    <span class="px-2 py-0.5 rounded bg-amber-50 border border-amber-200 font-mono text-[11px] font-semibold text-amber-800">v<?= $ukmVersion ?></span>
                </div>
                <p class="text-xs text-slate-500 mt-0.5">Mengirim <span class="font-mono">PUT /api/v1/ukm/<?= $idUkm ?></span> beserta <span class="font-mono">version=<?= $ukmVersion ?></span></p>
            </div>
            <button type="button" onclick="closeModalById('editUkmModal')" class="p-1.5 rounded-lg text-slate-400 hover:bg-slate-100">
                <i data-lucide="x" class="w-5 h-5"></i>
            </button>
        </div>

        <form action="<?= site_url("ukm/{$idUkm}/update") ?>" method="post" class="p-6 space-y-4">
            <?= csrf_field() ?>
            <input type="hidden" name="version" value="<?= $ukmVersion ?>">

            <?php if (! empty($isAdmin)): ?>
                <div>
                    <label class="block text-xs font-semibold text-slate-700 mb-1.5">Nama Organisasi <span class="text-rose-500">*</span></label>
                    <input type="text" name="nama_ukm"
                           value="<?= esc((string) ($oldInput['nama_ukm'] ?? $ukm['nama_ukm'] ?? '')) ?>" required
                           class="w-full px-3.5 py-2.5 rounded-xl border border-slate-300 text-sm focus:outline-none focus:ring-2 focus:ring-brand-500/30">
                </div>

                <div class="grid grid-cols-1 sm:grid-cols-2 gap-4">
                    <div>
                        <label class="block text-xs font-semibold text-slate-700 mb-1.5">Kategori <span class="text-rose-500">*</span></label>
                        <?php $selectedKat = (string) ($oldInput['id_kategori'] ?? $matchedKategoriId ?? ''); ?>
                        <select name="id_kategori" required class="w-full px-3.5 py-2.5 rounded-xl border border-slate-300 text-sm bg-white">
                            <?php foreach ($kategoriList as $kat): ?>
                                <option value="<?= esc((string) $kat['id_kategori']) ?>" <?= $selectedKat === (string) $kat['id_kategori'] ? 'selected' : '' ?>>
                                    <?= esc((string) $kat['nama_kategori']) ?>
                                </option>
                            <?php endforeach; ?>
                        </select>
                    </div>
                    <div>
                        <label class="block text-xs font-semibold text-slate-700 mb-1.5">Jenis <span class="text-rose-500">*</span></label>
                        <?php $selectedJenis = (string) ($oldInput['jenis'] ?? $ukm['jenis'] ?? 'UKM'); ?>
                        <select name="jenis" required class="w-full px-3.5 py-2.5 rounded-xl border border-slate-300 text-sm bg-white">
                            <?php foreach (['UKM', 'LPM', 'HMPS', 'Eksekutif', 'Legislatif'] as $jOpt): ?>
                                <option value="<?= $jOpt ?>" <?= $selectedJenis === $jOpt ? 'selected' : '' ?>><?= $jOpt ?></option>
                            <?php endforeach; ?>
                        </select>
                    </div>
                </div>

                <div>
                    <label class="block text-xs font-semibold text-slate-700 mb-1.5">Status <span class="text-rose-500">*</span></label>
                    <?php $selectedStatus = (string) ($oldInput['status'] ?? $ukm['status'] ?? 'aktif'); ?>
                    <select name="status" required class="w-full px-3.5 py-2.5 rounded-xl border border-slate-300 text-sm bg-white">
                        <option value="aktif" <?= $selectedStatus === 'aktif' ? 'selected' : '' ?>>Aktif</option>
                        <option value="nonaktif" <?= $selectedStatus === 'nonaktif' ? 'selected' : '' ?>>Nonaktif</option>
                    </select>
                </div>
            <?php else: ?>
                <div class="p-3 rounded-xl bg-indigo-50 border border-indigo-200/70 text-xs text-indigo-900">
                    Sesuai hak akses <strong>Pengurus</strong> pada Web API, Anda hanya dapat memperbarui <strong>deskripsi</strong> UKM yang Anda kelola.
                </div>
            <?php endif; ?>

            <div>
                <label class="block text-xs font-semibold text-slate-700 mb-1.5">Deskripsi</label>
                <textarea name="deskripsi" rows="4"
                          class="w-full px-3.5 py-2.5 rounded-xl border border-slate-300 text-sm focus:outline-none focus:ring-2 focus:ring-brand-500/30"><?= esc((string) ($oldInput['deskripsi'] ?? $ukm['deskripsi'] ?? '')) ?></textarea>
            </div>

            <div class="flex items-center justify-end gap-2 pt-3 border-t border-slate-100">
                <button type="button" onclick="closeModalById('editUkmModal')" class="px-4 py-2 rounded-xl text-xs font-semibold text-slate-600 bg-slate-100 hover:bg-slate-200">
                    Batal
                </button>
                <button type="submit" class="px-4 py-2 rounded-xl text-xs font-semibold text-white bg-brand-700 hover:bg-brand-800 shadow-xs">
                    Simpan Perubahan
                </button>
            </div>
        </form>
    </div>
</div>

<!-- Modal Tambah Kegiatan -->
<div id="createKegiatanModal" class="fixed inset-0 z-50 hidden items-center justify-center p-4 bg-slate-900/50 backdrop-blur-xs">
    <div class="bg-white rounded-2xl border border-slate-200 shadow-xl max-w-lg w-full overflow-hidden">
        <div class="px-6 py-4 border-b border-slate-100 flex items-center justify-between">
            <div>
                <h3 class="text-base font-bold text-slate-900">Tambah Kegiatan Baru</h3>
                <p class="text-xs text-slate-500 mt-0.5">Mengirim <span class="font-mono">POST /api/v1/ukm/<?= $idUkm ?>/kegiatan</span></p>
            </div>
            <button type="button" onclick="closeModalById('createKegiatanModal')" class="p-1.5 rounded-lg text-slate-400 hover:bg-slate-100">
                <i data-lucide="x" class="w-5 h-5"></i>
            </button>
        </div>

        <form action="<?= site_url("ukm/{$idUkm}/kegiatan") ?>" method="post" class="p-6 space-y-4">
            <?= csrf_field() ?>
            <div>
                <label class="block text-xs font-semibold text-slate-700 mb-1.5">Nama Kegiatan <span class="text-rose-500">*</span></label>
                <input type="text" name="nama_kegiatan" value="<?= esc((string) ($oldInput['nama_kegiatan'] ?? '')) ?>" required
                       placeholder="Contoh: Rapat Kerja Tahunan"
                       class="w-full px-3.5 py-2.5 rounded-xl border border-slate-300 text-sm focus:outline-none focus:ring-2 focus:ring-brand-500/30">
            </div>

            <div>
                <label class="block text-xs font-semibold text-slate-700 mb-1.5">Lokasi</label>
                <input type="text" name="lokasi" value="<?= esc((string) ($oldInput['lokasi'] ?? '')) ?>"
                       placeholder="Contoh: Aula Gedung N Polmed"
                       class="w-full px-3.5 py-2.5 rounded-xl border border-slate-300 text-sm focus:outline-none focus:ring-2 focus:ring-brand-500/30">
            </div>

            <div class="grid grid-cols-1 sm:grid-cols-2 gap-4">
                <div>
                    <label class="block text-xs font-semibold text-slate-700 mb-1.5">Waktu Mulai <span class="text-rose-500">*</span></label>
                    <input type="datetime-local" name="tanggal_mulai" value="<?= esc((string) ($oldInput['tanggal_mulai'] ?? '')) ?>" required
                           class="w-full px-3 py-2.5 rounded-xl border border-slate-300 text-sm">
                </div>
                <div>
                    <label class="block text-xs font-semibold text-slate-700 mb-1.5">Waktu Selesai <span class="text-rose-500">*</span></label>
                    <input type="datetime-local" name="tanggal_selesai" value="<?= esc((string) ($oldInput['tanggal_selesai'] ?? '')) ?>" required
                           class="w-full px-3 py-2.5 rounded-xl border border-slate-300 text-sm">
                </div>
            </div>

            <div>
                <label class="block text-xs font-semibold text-slate-700 mb-1.5">Deskripsi</label>
                <textarea name="deskripsi" rows="3" placeholder="Rincian agenda kegiatan..."
                          class="w-full px-3.5 py-2.5 rounded-xl border border-slate-300 text-sm"><?= esc((string) ($oldInput['deskripsi'] ?? '')) ?></textarea>
            </div>

            <div class="flex items-center justify-end gap-2 pt-3 border-t border-slate-100">
                <button type="button" onclick="closeModalById('createKegiatanModal')" class="px-4 py-2 rounded-xl text-xs font-semibold text-slate-600 bg-slate-100 hover:bg-slate-200">Batal</button>
                <button type="submit" class="px-4 py-2 rounded-xl text-xs font-semibold text-white bg-brand-700 hover:bg-brand-800 shadow-xs">Simpan Kegiatan</button>
            </div>
        </form>
    </div>
</div>

<!-- Modal Edit Kegiatan (Optimistic Locking) -->
<div id="editKegiatanModal" class="fixed inset-0 z-50 hidden items-center justify-center p-4 bg-slate-900/50 backdrop-blur-xs">
    <div class="bg-white rounded-2xl border border-slate-200 shadow-xl max-w-lg w-full overflow-hidden">
        <div class="px-6 py-4 border-b border-slate-100 flex items-center justify-between">
            <div>
                <div class="flex items-center gap-2">
                    <h3 class="text-base font-bold text-slate-900">Edit Kegiatan</h3>
                    <span id="editKegiatanVersionBadge" class="px-2 py-0.5 rounded bg-amber-50 border border-amber-200 font-mono text-[11px] font-semibold text-amber-800">v1</span>
                </div>
                <p class="text-xs text-slate-500 mt-0.5">Mengirim <span class="font-mono">PUT /api/v1/kegiatan/{id}</span> dengan <span class="font-mono">version</span></p>
            </div>
            <button type="button" onclick="closeModalById('editKegiatanModal')" class="p-1.5 rounded-lg text-slate-400 hover:bg-slate-100">
                <i data-lucide="x" class="w-5 h-5"></i>
            </button>
        </div>

        <form id="editKegiatanForm" action="" method="post" class="p-6 space-y-4">
            <?= csrf_field() ?>
            <input type="hidden" name="version" id="editKegiatanVersion" value="1">

            <div>
                <label class="block text-xs font-semibold text-slate-700 mb-1.5">Nama Kegiatan <span class="text-rose-500">*</span></label>
                <input type="text" name="nama_kegiatan" id="editKegiatanNama" required
                       class="w-full px-3.5 py-2.5 rounded-xl border border-slate-300 text-sm">
            </div>

            <div>
                <label class="block text-xs font-semibold text-slate-700 mb-1.5">Lokasi</label>
                <input type="text" name="lokasi" id="editKegiatanLokasi"
                       class="w-full px-3.5 py-2.5 rounded-xl border border-slate-300 text-sm">
            </div>

            <div class="grid grid-cols-1 sm:grid-cols-2 gap-4">
                <div>
                    <label class="block text-xs font-semibold text-slate-700 mb-1.5">Waktu Mulai <span class="text-rose-500">*</span></label>
                    <input type="datetime-local" name="tanggal_mulai" id="editKegiatanMulai" required
                           class="w-full px-3 py-2.5 rounded-xl border border-slate-300 text-sm">
                </div>
                <div>
                    <label class="block text-xs font-semibold text-slate-700 mb-1.5">Waktu Selesai <span class="text-rose-500">*</span></label>
                    <input type="datetime-local" name="tanggal_selesai" id="editKegiatanSelesai" required
                           class="w-full px-3 py-2.5 rounded-xl border border-slate-300 text-sm">
                </div>
            </div>

            <div>
                <label class="block text-xs font-semibold text-slate-700 mb-1.5">Deskripsi</label>
                <textarea name="deskripsi" id="editKegiatanDeskripsi" rows="3"
                          class="w-full px-3.5 py-2.5 rounded-xl border border-slate-300 text-sm"></textarea>
            </div>

            <div class="flex items-center justify-end gap-2 pt-3 border-t border-slate-100">
                <button type="button" onclick="closeModalById('editKegiatanModal')" class="px-4 py-2 rounded-xl text-xs font-semibold text-slate-600 bg-slate-100 hover:bg-slate-200">Batal</button>
                <button type="submit" class="px-4 py-2 rounded-xl text-xs font-semibold text-white bg-brand-700 hover:bg-brand-800 shadow-xs">Simpan Perubahan</button>
            </div>
        </form>
    </div>
</div>

<!-- Modal Daftarkan Anggota Baru (POST /ukm/{id}/anggota + API Mahasiswa) -->
<div id="createAnggotaModal" class="fixed inset-0 z-50 hidden items-center justify-center p-4 bg-slate-900/50 backdrop-blur-xs">
    <div class="bg-white rounded-2xl border border-slate-200 shadow-xl max-w-lg w-full overflow-hidden">
        <div class="px-6 py-4 border-b border-slate-100 flex items-center justify-between">
            <div>
                <h3 class="text-base font-bold text-slate-900">Daftarkan Anggota Baru</h3>
                <p class="text-xs text-slate-500 mt-0.5">Mengirim <span class="font-mono">POST /api/v1/ukm/<?= $idUkm ?>/anggota</span> (<span class="font-mono">sp_daftar_anggota</span>)</p>
            </div>
            <button type="button" onclick="closeModalById('createAnggotaModal')" class="p-1.5 rounded-lg text-slate-400 hover:bg-slate-100">
                <i data-lucide="x" class="w-5 h-5"></i>
            </button>
        </div>

        <form action="<?= site_url("ukm/{$idUkm}/anggota") ?>" method="post" class="p-6 space-y-4">
            <?= csrf_field() ?>

            <div>
                <label class="block text-xs font-semibold text-slate-700 mb-1.5">NIM Mahasiswa <span class="text-rose-500">*</span></label>
                <input type="text" name="nim" value="<?= esc((string) ($oldInput['nim'] ?? '')) ?>" required
                       inputmode="numeric" pattern="[0-9]{6,20}" placeholder="Contoh: 2305181001"
                       class="w-full px-3.5 py-2.5 rounded-xl border <?= isset($validationErrors['nim']) ? 'border-rose-400' : 'border-slate-300' ?> font-mono text-sm focus:outline-none focus:ring-2 focus:ring-brand-500/30 focus:border-brand-600">
                <p class="text-[11px] text-slate-500 mt-1">Nama dan kelas mahasiswa akan diverifikasi otomatis melalui <strong>API Mahasiswa</strong> oleh Web API.</p>
                <?php if (isset($validationErrors['nim'])): ?>
                    <p class="mt-1 text-xs text-rose-600 font-medium"><?= esc((string) $validationErrors['nim']) ?></p>
                <?php endif; ?>
            </div>

            <div class="grid grid-cols-1 sm:grid-cols-2 gap-4">
                <div>
                    <label class="block text-xs font-semibold text-slate-700 mb-1.5">Jabatan</label>
                    <select name="id_jabatan" id="createAnggotaJabatan" onchange="toggleCustomJabatan('create')" class="w-full px-3.5 py-2.5 rounded-xl border border-slate-300 text-sm bg-white">
                        <option value="">Default (Anggota)</option>
                        <?php foreach ($jabatanList as $jab): ?>
                            <?php $isP = $isPengurusFlag($jab['is_pengurus'] ?? 0); ?>
                            <option value="<?= esc((string) $jab['id_jabatan']) ?>" <?= (string) ($oldInput['id_jabatan'] ?? '') === (string) $jab['id_jabatan'] ? 'selected' : '' ?>>
                                <?= esc((string) $jab['nama_jabatan']) ?><?= $isP ? ' (Pengurus)' : '' ?>
                            </option>
                        <?php endforeach; ?>
                        <option value="__new__" <?= ($oldInput['id_jabatan'] ?? '') === '__new__' ? 'selected' : '' ?>>+ Buat Jabatan Baru...</option>
                    </select>
                </div>

                <div>
                    <label class="block text-xs font-semibold text-slate-700 mb-1.5">Divisi (Opsional)</label>
                    <select name="id_divisi" class="w-full px-3.5 py-2.5 rounded-xl border border-slate-300 text-sm bg-white">
                        <option value="">-- Tanpa Divisi --</option>
                        <?php foreach ($divisiList as $div): ?>
                            <option value="<?= esc((string) $div['id_divisi']) ?>" <?= (string) ($oldInput['id_divisi'] ?? '') === (string) $div['id_divisi'] ? 'selected' : '' ?>>
                                <?= esc((string) $div['nama_divisi']) ?>
                            </option>
                        <?php endforeach; ?>
                    </select>
                </div>
            </div>

            <div id="createCustomJabatanWrap" class="hidden p-3.5 rounded-xl bg-brand-50/60 border border-brand-200 space-y-2.5">
                <div>
                    <label class="block text-xs font-semibold text-slate-700 mb-1">Nama Jabatan Baru <span class="text-rose-500">*</span></label>
                    <input type="text" name="nama_jabatan" id="createCustomJabatanInput" value="<?= esc((string) ($oldInput['nama_jabatan'] ?? '')) ?>"
                           placeholder="Contoh: Koordinator Acara"
                           class="w-full px-3 py-2 rounded-lg border border-slate-300 bg-white text-sm">
                </div>
                <label class="inline-flex items-center gap-2 text-xs font-medium text-slate-700 cursor-pointer">
                    <input type="checkbox" name="is_pengurus" value="1" <?= ! empty($oldInput['is_pengurus']) ? 'checked' : '' ?> class="rounded border-slate-300 text-brand-700">
                    <span>Tandai jabatan ini sebagai <strong>Pengurus</strong></span>
                </label>
            </div>

            <details class="rounded-xl bg-slate-50 border border-slate-200/80 p-3.5" <?= (! empty($oldInput['nama']) || ! empty($oldInput['kelas'])) ? 'open' : '' ?>>
                <summary class="text-xs font-semibold text-slate-600 cursor-pointer">
                    Data Cadangan / Fallback (Opsional jika API Mahasiswa sedang tidak aktif)
                </summary>
                <div class="grid grid-cols-1 sm:grid-cols-2 gap-3 mt-3">
                    <div>
                        <label class="block text-[11px] font-semibold text-slate-600 mb-1">Nama Lengkap</label>
                        <input type="text" name="nama" value="<?= esc((string) ($oldInput['nama'] ?? '')) ?>"
                               placeholder="Otomatis dari API jika kosong"
                               class="w-full px-3 py-2 rounded-lg border border-slate-300 bg-white text-xs">
                    </div>
                    <div>
                        <label class="block text-[11px] font-semibold text-slate-600 mb-1">Kelas</label>
                        <input type="text" name="kelas" value="<?= esc((string) ($oldInput['kelas'] ?? '')) ?>"
                               placeholder="Contoh: TRPL 5C"
                               class="w-full px-3 py-2 rounded-lg border border-slate-300 bg-white text-xs">
                    </div>
                </div>
            </details>

            <div class="flex items-center justify-end gap-2 pt-3 border-t border-slate-100">
                <button type="button" onclick="closeModalById('createAnggotaModal')" class="px-4 py-2 rounded-xl text-xs font-semibold text-slate-600 bg-slate-100 hover:bg-slate-200">Batal</button>
                <button type="submit" class="px-4 py-2 rounded-xl text-xs font-semibold text-white bg-brand-700 hover:bg-brand-800 shadow-xs">Daftarkan Anggota</button>
            </div>
        </form>
    </div>
</div>

<!-- Modal Edit Anggota & Jabatan (Optimistic Locking via sp_update_keanggotaan) -->
<div id="editAnggotaModal" class="fixed inset-0 z-50 hidden items-center justify-center p-4 bg-slate-900/50 backdrop-blur-xs">
    <div class="bg-white rounded-2xl border border-slate-200 shadow-xl max-w-lg w-full overflow-hidden">
        <div class="px-6 py-4 border-b border-slate-100 flex items-center justify-between">
            <div>
                <div class="flex items-center gap-2">
                    <h3 class="text-base font-bold text-slate-900">Ubah Keanggotaan</h3>
                    <span id="editAnggotaVersionBadge" class="px-2 py-0.5 rounded bg-amber-50 border border-amber-200 font-mono text-[11px] font-semibold text-amber-800">v1</span>
                </div>
                <p class="text-xs text-slate-500 mt-0.5">Mahasiswa: <strong id="editAnggotaNamaLabel" class="text-slate-700">-</strong> · <span class="font-mono">sp_update_keanggotaan</span></p>
            </div>
            <button type="button" onclick="closeModalById('editAnggotaModal')" class="p-1.5 rounded-lg text-slate-400 hover:bg-slate-100">
                <i data-lucide="x" class="w-5 h-5"></i>
            </button>
        </div>

        <form id="editAnggotaForm" action="" method="post" class="p-6 space-y-4">
            <?= csrf_field() ?>
            <input type="hidden" name="version" id="editAnggotaVersion" value="1">
            <input type="hidden" name="anggota_nama" id="editAnggotaNamaInput" value="">

            <div>
                <label class="block text-xs font-semibold text-slate-700 mb-1.5">Jabatan <span class="text-rose-500">*</span></label>
                <select name="id_jabatan" id="editAnggotaJabatan" onchange="toggleCustomJabatan('edit')" required class="w-full px-3.5 py-2.5 rounded-xl border border-slate-300 text-sm bg-white">
                    <?php foreach ($jabatanList as $jab): ?>
                        <?php $isP = $isPengurusFlag($jab['is_pengurus'] ?? 0); ?>
                        <option value="<?= esc((string) $jab['id_jabatan']) ?>">
                            <?= esc((string) $jab['nama_jabatan']) ?><?= $isP ? ' (Pengurus)' : ' (Anggota)' ?>
                        </option>
                    <?php endforeach; ?>
                    <option value="__new__">+ Buat Jabatan Baru...</option>
                </select>
                <p class="text-[11px] text-slate-400 mt-1">Pilih jabatan yang tersedia atau pilih <strong>+ Buat Jabatan Baru</strong>.</p>
            </div>

            <div id="editCustomJabatanWrap" class="hidden p-3.5 rounded-xl bg-brand-50/60 border border-brand-200 space-y-2.5">
                <div>
                    <label class="block text-xs font-semibold text-slate-700 mb-1">Nama Jabatan Baru <span class="text-rose-500">*</span></label>
                    <input type="text" name="nama_jabatan" id="editCustomJabatanInput" placeholder="Contoh: Ketua Komisi 4"
                           class="w-full px-3 py-2 rounded-lg border border-slate-300 bg-white text-sm">
                </div>
                <label class="inline-flex items-center gap-2 text-xs font-medium text-slate-700 cursor-pointer">
                    <input type="checkbox" name="is_pengurus" id="editCustomJabatanPengurus" value="1" class="rounded border-slate-300 text-brand-700">
                    <span>Tandai jabatan ini sebagai <strong>Pengurus</strong></span>
                </label>
            </div>

            <div>
                <label class="block text-xs font-semibold text-slate-700 mb-1.5">Divisi (Opsional)</label>
                <select name="id_divisi" id="editAnggotaDivisi" class="w-full px-3.5 py-2.5 rounded-xl border border-slate-300 text-sm bg-white">
                    <option value="">-- Tanpa Divisi --</option>
                    <?php foreach ($divisiList as $div): ?>
                        <option value="<?= esc((string) $div['id_divisi']) ?>"><?= esc((string) $div['nama_divisi']) ?></option>
                    <?php endforeach; ?>
                </select>
            </div>

            <div>
                <label class="block text-xs font-semibold text-slate-700 mb-1.5">Status Keanggotaan <span class="text-rose-500">*</span></label>
                <select name="status" id="editAnggotaStatus" required class="w-full px-3.5 py-2.5 rounded-xl border border-slate-300 text-sm bg-white">
                    <option value="pending">Pending (Menunggu Persetujuan)</option>
                    <option value="aktif">Aktif</option>
                    <option value="nonaktif">Nonaktif</option>
                    <option value="keluar">Keluar</option>
                    <option value="ditolak">Ditolak</option>
                </select>
            </div>

            <div class="flex items-center justify-end gap-2 pt-3 border-t border-slate-100">
                <button type="button" onclick="closeModalById('editAnggotaModal')" class="px-4 py-2 rounded-xl text-xs font-semibold text-slate-600 bg-slate-100 hover:bg-slate-200">Batal</button>
                <button type="submit" class="px-4 py-2 rounded-xl text-xs font-semibold text-white bg-brand-700 hover:bg-brand-800 shadow-xs">Simpan Perubahan</button>
            </div>
        </form>
    </div>
</div>

<!-- Modal Konfirmasi Keluarkan Anggota (DELETE /anggota/{id}?version=N) -->
<div id="leaveAnggotaModal" class="fixed inset-0 z-50 hidden items-center justify-center p-4 bg-slate-900/50 backdrop-blur-xs">
    <div class="bg-white rounded-2xl border border-slate-200 shadow-xl max-w-md w-full overflow-hidden">
        <div class="p-6 space-y-3">
            <div class="w-11 h-11 rounded-xl bg-rose-50 text-rose-600 flex items-center justify-center">
                <i data-lucide="user-minus" class="w-5 h-5"></i>
            </div>
            <h3 class="text-base font-bold text-slate-900">Keluarkan Anggota dari UKM?</h3>
            <p class="text-sm text-slate-600">
                <strong id="leaveAnggotaNama" class="text-slate-900">-</strong> akan diubah statusnya menjadi <span class="font-semibold text-rose-700">keluar</span> melalui <span class="font-mono text-xs">sp_keluar_ukm</span> (riwayat keanggotaan tetap tersimpan).
            </p>
            <div class="text-xs font-mono px-3 py-2 rounded-lg bg-slate-50 border border-slate-200 text-slate-600">
                Versi dikirim: <strong id="leaveAnggotaVersionLabel">v1</strong>
            </div>
        </div>
        <form id="leaveAnggotaForm" action="" method="post" class="px-6 py-4 bg-slate-50 border-t border-slate-100 flex items-center justify-end gap-2">
            <?= csrf_field() ?>
            <input type="hidden" name="version" id="leaveAnggotaVersion" value="1">
            <button type="button" onclick="closeModalById('leaveAnggotaModal')" class="px-4 py-2 rounded-xl text-xs font-semibold text-slate-600 bg-white border border-slate-200 hover:bg-slate-100">Batal</button>
            <button type="submit" class="px-4 py-2 rounded-xl text-xs font-semibold text-white bg-rose-600 hover:bg-rose-700 shadow-xs">Ya, Keluarkan</button>
        </form>
    </div>
</div>
<?php endif; ?>

<!-- Modal Hapus UKM (Admin) -->
<?php if (! empty($isAdmin)): ?>
<div id="deleteUkmDetailModal" class="fixed inset-0 z-50 hidden items-center justify-center p-4 bg-slate-900/50 backdrop-blur-xs">
    <div class="bg-white rounded-2xl border border-slate-200 shadow-xl max-w-md w-full overflow-hidden">
        <div class="p-6 space-y-3">
            <div class="w-11 h-11 rounded-xl bg-rose-50 text-rose-600 flex items-center justify-center">
                <i data-lucide="trash-2" class="w-5 h-5"></i>
            </div>
            <h3 class="text-base font-bold text-slate-900">Hapus <?= esc((string) ($ukm['nama_ukm'] ?? 'UKM')) ?>?</h3>
            <p class="text-sm text-slate-600">
                Organisasi yang masih memiliki anggota atau divisi akan ditolak oleh API (<span class="font-mono text-rose-700">409 Conflict</span>).
            </p>
        </div>
        <form action="<?= site_url("ukm/{$idUkm}/delete") ?>" method="post" class="px-6 py-4 bg-slate-50 border-t border-slate-100 flex items-center justify-end gap-2">
            <?= csrf_field() ?>
            <button type="button" onclick="closeModalById('deleteUkmDetailModal')" class="px-4 py-2 rounded-xl text-xs font-semibold text-slate-600 bg-white border border-slate-200 hover:bg-slate-100">Batal</button>
            <button type="submit" class="px-4 py-2 rounded-xl text-xs font-semibold text-white bg-rose-600 hover:bg-rose-700 shadow-xs">Ya, Hapus</button>
        </form>
    </div>
</div>
<?php endif; ?>

<?= $this->endSection() ?>

<?= $this->section('scripts') ?>
<script>
    function openEditKegiatanModal(data) {
        document.getElementById('editKegiatanForm').action = '<?= site_url("ukm/{$idUkm}/kegiatan") ?>/' + data.id_kegiatan + '/update';
        document.getElementById('editKegiatanVersion').value = data.version;
        document.getElementById('editKegiatanVersionBadge').textContent = 'v' + data.version;
        document.getElementById('editKegiatanNama').value = data.nama_kegiatan || '';
        document.getElementById('editKegiatanLokasi').value = data.lokasi || '';
        document.getElementById('editKegiatanDeskripsi').value = data.deskripsi || '';
        document.getElementById('editKegiatanMulai').value = data.tanggal_mulai || '';
        document.getElementById('editKegiatanSelesai').value = data.tanggal_selesai || '';
        openModalById('editKegiatanModal');
    }

    function toggleCustomJabatan(mode) {
        const select = document.getElementById(mode === 'create' ? 'createAnggotaJabatan' : 'editAnggotaJabatan');
        const wrap = document.getElementById(mode === 'create' ? 'createCustomJabatanWrap' : 'editCustomJabatanWrap');
        const input = document.getElementById(mode === 'create' ? 'createCustomJabatanInput' : 'editCustomJabatanInput');
        if (!select || !wrap || !input) return;
        const isNew = select.value === '__new__';
        wrap.classList.toggle('hidden', !isNew);
        input.required = isNew;
    }

    function openEditAnggotaModal(data) {
        document.getElementById('editAnggotaForm').action = '<?= site_url("ukm/{$idUkm}/anggota") ?>/' + data.id_keanggotaan + '/update';
        document.getElementById('editAnggotaVersion').value = data.version;
        document.getElementById('editAnggotaVersionBadge').textContent = 'v' + data.version;
        document.getElementById('editAnggotaNamaLabel').textContent = data.nama || '-';
        document.getElementById('editAnggotaNamaInput').value = data.nama || '';
        document.getElementById('editAnggotaDivisi').value = data.id_divisi || '';
        document.getElementById('editAnggotaJabatan').value = data.id_jabatan || '';
        document.getElementById('editCustomJabatanInput').value = data.nama_jabatan || '';
        document.getElementById('editCustomJabatanPengurus').checked = !!data.is_pengurus;
        document.getElementById('editAnggotaStatus').value = data.status || 'aktif';
        toggleCustomJabatan('edit');
        openModalById('editAnggotaModal');
    }

    toggleCustomJabatan('create');

    function openLeaveAnggotaModal(idKeanggotaan, nama, version) {
        document.getElementById('leaveAnggotaForm').action = '<?= site_url("ukm/{$idUkm}/anggota") ?>/' + idKeanggotaan + '/leave';
        document.getElementById('leaveAnggotaNama').textContent = nama;
        document.getElementById('leaveAnggotaVersion').value = version;
        document.getElementById('leaveAnggotaVersionLabel').textContent = 'v' + version;
        openModalById('leaveAnggotaModal');
    }

    <?php if (($openModal ?? '') === 'editUkmModal'): ?>
        openModalById('editUkmModal');
    <?php elseif (($openModal ?? '') === 'createAnggotaModal'): ?>
        openModalById('createAnggotaModal');
    <?php elseif (($openModal ?? '') === 'createKegiatanModal'): ?>
        openModalById('createKegiatanModal');
    <?php elseif (($openModal ?? '') === 'editKegiatanModal' && ! empty($oldInput['edit_kegiatan_id'])): ?>
        openEditKegiatanModal(<?= json_encode([
            'id_kegiatan'     => (int) $oldInput['edit_kegiatan_id'],
            'nama_kegiatan'   => (string) ($oldInput['nama_kegiatan'] ?? ''),
            'lokasi'          => (string) ($oldInput['lokasi'] ?? ''),
            'deskripsi'       => (string) ($oldInput['deskripsi'] ?? ''),
            'tanggal_mulai'   => (string) ($oldInput['tanggal_mulai'] ?? ''),
            'tanggal_selesai' => (string) ($oldInput['tanggal_selesai'] ?? ''),
            'version'         => (int) ($oldInput['version'] ?? 1),
        ]) ?>);
    <?php elseif (($openModal ?? '') === 'editAnggotaModal' && ! empty($oldInput['edit_anggota_id'])): ?>
        openEditAnggotaModal(<?= json_encode([
            'id_keanggotaan' => (int) $oldInput['edit_anggota_id'],
            'nama'           => (string) ($oldInput['edit_anggota_nama'] ?? ''),
            'id_divisi'      => (string) ($oldInput['id_divisi'] ?? ''),
            'id_jabatan'     => (string) ($oldInput['id_jabatan'] ?? ''),
            'nama_jabatan'   => (string) ($oldInput['nama_jabatan'] ?? ''),
            'is_pengurus'    => ! empty($oldInput['is_pengurus']),
            'status'         => (string) ($oldInput['status'] ?? 'aktif'),
            'version'        => (int) ($oldInput['version'] ?? 1),
        ]) ?>);
    <?php endif; ?>
</script>
<?= $this->endSection() ?>
