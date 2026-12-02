<?= $this->extend('layouts/admin') ?>

<?= $this->section('header') ?>
<div>
    <h1 class="text-base sm:text-lg font-bold text-slate-900 truncate">Data UKM &amp; LPM</h1>
    <p class="text-xs text-slate-500 hidden sm:block">Kelola daftar organisasi mahasiswa melalui <span class="font-mono">/api/v1/ukm</span></p>
</div>
<?= $this->endSection() ?>

<?= $this->section('content') ?>

<?php if (! empty($apiError)): ?>
    <div class="p-4 rounded-xl bg-rose-50 border border-rose-200 text-rose-900 text-sm">
        <strong>Gagal memuat daftar UKM:</strong> <?= esc($apiError) ?>
    </div>
<?php endif; ?>

<!-- Toolbar Pencarian, Filter & Tombol Tambah -->
<div class="bg-white rounded-2xl border border-slate-200/90 p-4 sm:p-5 shadow-2xs space-y-4">
    <div class="flex flex-col sm:flex-row sm:items-center justify-between gap-3">
        <div>
            <h2 class="text-sm font-bold text-slate-900">Filter &amp; Pencarian Organisasi</h2>
            <p class="text-xs text-slate-500">Total ditemukan: <strong class="font-mono text-slate-800"><?= esc((string) ($meta['total'] ?? 0)) ?></strong> organisasi</p>
        </div>
        <?php if (! empty($isAdmin)): ?>
            <button type="button" onclick="openModalById('createUkmModal')"
                    class="inline-flex items-center justify-center gap-2 px-4 py-2.5 rounded-xl bg-brand-700 hover:bg-brand-800 text-white text-xs font-semibold shadow-xs transition-colors">
                <i data-lucide="plus" class="w-4 h-4"></i>
                Tambah UKM / LPM
            </button>
        <?php else: ?>
            <div class="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-xl bg-indigo-50 text-indigo-800 text-xs font-medium border border-indigo-200/70">
                <i data-lucide="info" class="w-3.5 h-3.5"></i>
                Mode Pengurus: Anda dapat mengelola UKM milik Anda
            </div>
        <?php endif; ?>
    </div>

    <form action="<?= site_url('ukm') ?>" method="get" class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-12 gap-3">
        <div class="lg:col-span-5 relative">
            <i data-lucide="search" class="w-4 h-4 text-slate-400 absolute left-3.5 top-1/2 -translate-y-1/2"></i>
            <input type="text" name="q" value="<?= esc((string) ($filters['q'] ?? '')) ?>"
                   placeholder="Cari nama UKM / LPM..."
                   class="w-full pl-10 pr-3.5 py-2 rounded-xl border border-slate-300 text-sm focus:outline-none focus:ring-2 focus:ring-brand-500/30 focus:border-brand-600">
        </div>

        <div class="lg:col-span-2">
            <select name="jenis" class="w-full px-3 py-2 rounded-xl border border-slate-300 text-sm bg-white focus:outline-none focus:ring-2 focus:ring-brand-500/30 focus:border-brand-600">
                <option value="">Semua Jenis</option>
                <?php foreach (['UKM', 'LPM', 'HMPS', 'Eksekutif', 'Legislatif'] as $jOpt): ?>
                    <option value="<?= $jOpt ?>" <?= ($filters['jenis'] ?? '') === $jOpt ? 'selected' : '' ?>><?= $jOpt ?></option>
                <?php endforeach; ?>
            </select>
        </div>

        <div class="lg:col-span-2">
            <select name="status" class="w-full px-3 py-2 rounded-xl border border-slate-300 text-sm bg-white focus:outline-none focus:ring-2 focus:ring-brand-500/30 focus:border-brand-600">
                <option value="">Semua Status</option>
                <option value="aktif" <?= ($filters['status'] ?? '') === 'aktif' ? 'selected' : '' ?>>Aktif</option>
                <option value="nonaktif" <?= ($filters['status'] ?? '') === 'nonaktif' ? 'selected' : '' ?>>Nonaktif</option>
            </select>
        </div>

        <div class="lg:col-span-1">
            <select name="per_page" class="w-full px-2.5 py-2 rounded-xl border border-slate-300 text-sm bg-white focus:outline-none focus:ring-2 focus:ring-brand-500/30" title="Data per halaman">
                <?php foreach ([5, 10, 25, 50] as $pp): ?>
                    <option value="<?= $pp ?>" <?= (int) ($filters['per_page'] ?? 10) === $pp ? 'selected' : '' ?>><?= $pp ?>/hal</option>
                <?php endforeach; ?>
            </select>
        </div>

        <div class="lg:col-span-2 flex items-center gap-2">
            <button type="submit" class="flex-1 px-3.5 py-2 rounded-xl bg-slate-900 hover:bg-slate-800 text-white text-xs font-semibold transition-colors">
                Terapkan
            </button>
            <?php if (($filters['q'] ?? '') !== '' || ($filters['jenis'] ?? '') !== '' || ($filters['status'] ?? '') !== ''): ?>
                <a href="<?= site_url('ukm') ?>" class="px-3 py-2 rounded-xl bg-slate-100 hover:bg-slate-200 text-slate-600 text-xs font-semibold" title="Reset filter">
                    Reset
                </a>
            <?php endif; ?>
        </div>
    </form>
</div>

<!-- Tabel Daftar UKM -->
<div class="bg-white rounded-2xl border border-slate-200/90 shadow-2xs overflow-hidden">
    <div class="overflow-x-auto">
        <table class="w-full text-left border-collapse">
            <thead>
                <tr class="bg-slate-50/80 border-b border-slate-200/80 text-[11px] font-semibold uppercase tracking-wider text-slate-500">
                    <th class="py-3.5 px-5">Organisasi</th>
                    <th class="py-3.5 px-4">Kategori</th>
                    <th class="py-3.5 px-4">Status</th>
                    <th class="py-3.5 px-4 text-right">Anggota</th>
                    <th class="py-3.5 px-4 text-right">Pengurus</th>
                    <th class="py-3.5 px-4 text-right">Divisi</th>
                    <th class="py-3.5 px-4 text-right">Kegiatan</th>
                    <th class="py-3.5 px-5 text-right">Aksi</th>
                </tr>
            </thead>
            <tbody class="divide-y divide-slate-100 text-sm">
                <?php if (empty($ukmList)): ?>
                    <tr>
                        <td colspan="8" class="py-12 text-center">
                            <div class="inline-flex flex-col items-center text-slate-400">
                                <i data-lucide="search-x" class="w-10 h-10 mb-2 opacity-60"></i>
                                <div class="text-sm font-semibold text-slate-600">Tidak ada organisasi ditemukan</div>
                                <p class="text-xs text-slate-400 mt-0.5">Coba ubah kata kunci pencarian atau filter Anda.</p>
                            </div>
                        </td>
                    </tr>
                <?php else: ?>
                    <?php foreach ($ukmList as $row): ?>
                        <?php
                            $isMine = ! empty($managedUkmId) && (int) ($row['id_ukm'] ?? 0) === (int) $managedUkmId;
                            $jenisBadge = match ((string) ($row['jenis'] ?? 'UKM')) {
                                'LPM'        => 'bg-indigo-100 text-indigo-800',
                                'HMPS'       => 'bg-sky-100 text-sky-800',
                                'Eksekutif'  => 'bg-amber-100 text-amber-800',
                                'Legislatif' => 'bg-violet-100 text-violet-800',
                                default      => 'bg-brand-100 text-brand-800',
                            };
                        ?>
                        <tr class="hover:bg-slate-50/80 transition-colors">
                            <td class="py-3.5 px-5">
                                <div class="flex items-center gap-2.5">
                                    <span class="px-2 py-0.5 rounded-md text-[10px] font-bold shrink-0 <?= $jenisBadge ?>">
                                        <?= esc((string) ($row['jenis'] ?? 'UKM')) ?>
                                    </span>
                                    <div>
                                        <div class="flex items-center gap-1.5">
                                            <a href="<?= site_url('ukm/' . $row['id_ukm']) ?>" class="font-semibold text-slate-900 hover:text-brand-700">
                                                <?= esc((string) ($row['nama_ukm'] ?? '-')) ?>
                                            </a>
                                            <?php if ($isMine): ?>
                                                <span class="px-1.5 py-0.5 rounded text-[10px] font-semibold bg-amber-100 text-amber-800">UKM Anda</span>
                                            <?php endif; ?>
                                        </div>
                                        <div class="text-[11px] font-mono text-slate-400">ID #<?= esc((string) ($row['id_ukm'] ?? '-')) ?></div>
                                    </div>
                                </div>
                            </td>
                            <td class="py-3.5 px-4 text-xs font-medium text-slate-700"><?= esc((string) ($row['nama_kategori'] ?? '-')) ?></td>
                            <td class="py-3.5 px-4">
                                <span class="inline-flex items-center gap-1.5 px-2.5 py-0.5 rounded-full text-[11px] font-semibold <?= ($row['status'] ?? '') === 'aktif' ? 'bg-emerald-50 text-emerald-700 ring-1 ring-emerald-200/70' : 'bg-slate-100 text-slate-600 ring-1 ring-slate-200' ?>">
                                    <span class="w-1.5 h-1.5 rounded-full <?= ($row['status'] ?? '') === 'aktif' ? 'bg-emerald-500' : 'bg-slate-400' ?>"></span>
                                    <?= esc(ucfirst((string) ($row['status'] ?? '-'))) ?>
                                </span>
                            </td>
                            <td class="py-3.5 px-4 text-right font-mono text-xs font-semibold text-slate-900"><?= esc((string) ($row['jumlah_anggota_aktif'] ?? 0)) ?></td>
                            <td class="py-3.5 px-4 text-right font-mono text-xs text-slate-600"><?= esc((string) ($row['jumlah_pengurus'] ?? 0)) ?></td>
                            <td class="py-3.5 px-4 text-right font-mono text-xs text-slate-600"><?= esc((string) ($row['jumlah_divisi'] ?? 0)) ?></td>
                            <td class="py-3.5 px-4 text-right font-mono text-xs text-slate-600"><?= esc((string) ($row['jumlah_kegiatan'] ?? 0)) ?></td>
                            <td class="py-3.5 px-5 text-right">
                                <div class="inline-flex items-center justify-end gap-1.5">
                                    <a href="<?= site_url('ukm/' . $row['id_ukm']) ?>"
                                       class="inline-flex items-center gap-1 px-2.5 py-1.5 rounded-lg text-xs font-semibold text-brand-700 bg-brand-50 hover:bg-brand-100 transition-colors">
                                        <i data-lucide="eye" class="w-3.5 h-3.5"></i>
                                        Kelola
                                    </a>
                                    <?php if (! empty($isAdmin)): ?>
                                        <button type="button"
                                                onclick="openDeleteUkmModal(<?= (int) $row['id_ukm'] ?>, <?= esc(json_encode((string) ($row['nama_ukm'] ?? '')), 'attr') ?>)"
                                                class="p-1.5 rounded-lg text-slate-400 hover:text-rose-600 hover:bg-rose-50 transition-colors"
                                                title="Hapus UKM">
                                            <i data-lucide="trash-2" class="w-4 h-4"></i>
                                        </button>
                                    <?php endif; ?>
                                </div>
                            </td>
                        </tr>
                    <?php endforeach; ?>
                <?php endif; ?>
            </tbody>
        </table>
    </div>

    <!-- Pagination Bar -->
    <?php
        $curPage    = (int) ($meta['page'] ?? 1);
        $totalPages = max(1, (int) ($meta['total_pages'] ?? 1));
        $totalItems = (int) ($meta['total'] ?? 0);
        $buildPageUrl = static function (int $p) use ($filters): string {
            $params = array_filter([
                'page'     => $p,
                'per_page' => $filters['per_page'] ?? 10,
                'q'        => $filters['q'] ?? '',
                'jenis'    => $filters['jenis'] ?? '',
                'status'   => $filters['status'] ?? '',
            ], static fn ($v) => $v !== '' && $v !== null);

            return site_url('ukm') . '?' . http_build_query($params);
        };
    ?>
    <div class="px-5 py-3.5 border-t border-slate-100 bg-slate-50/50 flex flex-wrap items-center justify-between gap-3 text-xs text-slate-600">
        <div>
            Halaman <strong class="font-mono text-slate-900"><?= $curPage ?></strong> dari <strong class="font-mono text-slate-900"><?= $totalPages ?></strong>
            (<span class="font-mono"><?= $totalItems ?></span> total organisasi)
        </div>
        <div class="flex items-center gap-1.5">
            <?php if ($curPage > 1): ?>
                <a href="<?= esc($buildPageUrl($curPage - 1)) ?>"
                   class="px-3 py-1.5 rounded-lg bg-white border border-slate-200 hover:bg-slate-100 font-semibold text-slate-700">
                    ← Sebelumnya
                </a>
            <?php else: ?>
                <span class="px-3 py-1.5 rounded-lg bg-slate-100 text-slate-400 font-semibold cursor-not-allowed">← Sebelumnya</span>
            <?php endif; ?>

            <?php if ($curPage < $totalPages): ?>
                <a href="<?= esc($buildPageUrl($curPage + 1)) ?>"
                   class="px-3 py-1.5 rounded-lg bg-white border border-slate-200 hover:bg-slate-100 font-semibold text-slate-700">
                    Berikutnya →
                </a>
            <?php else: ?>
                <span class="px-3 py-1.5 rounded-lg bg-slate-100 text-slate-400 font-semibold cursor-not-allowed">Berikutnya →</span>
            <?php endif; ?>
        </div>
    </div>
</div>

<!-- Modal Tambah UKM (Khusus Admin) -->
<?php if (! empty($isAdmin)): ?>
<div id="createUkmModal" class="fixed inset-0 z-50 hidden items-center justify-center p-4 bg-slate-900/50 backdrop-blur-xs">
    <div class="bg-white rounded-2xl border border-slate-200 shadow-xl max-w-lg w-full overflow-hidden">
        <div class="px-6 py-4 border-b border-slate-100 flex items-center justify-between">
            <div>
                <h3 class="text-base font-bold text-slate-900">Tambah UKM / LPM Baru</h3>
                <p class="text-xs text-slate-500 mt-0.5">Mengirim <span class="font-mono">POST /api/v1/ukm</span> (khusus Admin)</p>
            </div>
            <button type="button" onclick="closeModalById('createUkmModal')" class="p-1.5 rounded-lg text-slate-400 hover:bg-slate-100">
                <i data-lucide="x" class="w-5 h-5"></i>
            </button>
        </div>

        <form action="<?= site_url('ukm') ?>" method="post" class="p-6 space-y-4">
            <?= csrf_field() ?>

            <div>
                <label class="block text-xs font-semibold text-slate-700 mb-1.5">Nama Organisasi <span class="text-rose-500">*</span></label>
                <input type="text" name="nama_ukm" value="<?= esc((string) ($oldInput['nama_ukm'] ?? '')) ?>" required
                       placeholder="Contoh: UKM Robotika"
                       class="w-full px-3.5 py-2.5 rounded-xl border <?= isset($validationErrors['nama_ukm']) ? 'border-rose-400' : 'border-slate-300' ?> text-sm focus:outline-none focus:ring-2 focus:ring-brand-500/30 focus:border-brand-600">
                <?php if (isset($validationErrors['nama_ukm'])): ?>
                    <p class="mt-1 text-xs text-rose-600 font-medium"><?= esc((string) $validationErrors['nama_ukm']) ?></p>
                <?php endif; ?>
            </div>

            <div class="grid grid-cols-1 sm:grid-cols-2 gap-4">
                <div>
                    <label class="block text-xs font-semibold text-slate-700 mb-1.5">Kategori <span class="text-rose-500">*</span></label>
                    <select name="id_kategori" required
                            class="w-full px-3.5 py-2.5 rounded-xl border <?= isset($validationErrors['id_kategori']) ? 'border-rose-400' : 'border-slate-300' ?> text-sm bg-white focus:outline-none focus:ring-2 focus:ring-brand-500/30">
                        <option value="">-- Pilih Kategori --</option>
                        <?php foreach ($kategoriList as $kat): ?>
                            <option value="<?= esc((string) $kat['id_kategori']) ?>" <?= (string) ($oldInput['id_kategori'] ?? '') === (string) $kat['id_kategori'] ? 'selected' : '' ?>>
                                <?= esc((string) $kat['nama_kategori']) ?>
                            </option>
                        <?php endforeach; ?>
                    </select>
                    <?php if (isset($validationErrors['id_kategori'])): ?>
                        <p class="mt-1 text-xs text-rose-600 font-medium"><?= esc((string) $validationErrors['id_kategori']) ?></p>
                    <?php endif; ?>
                </div>

                <div>
                    <label class="block text-xs font-semibold text-slate-700 mb-1.5">Jenis <span class="text-rose-500">*</span></label>
                    <select name="jenis" required
                            class="w-full px-3.5 py-2.5 rounded-xl border <?= isset($validationErrors['jenis']) ? 'border-rose-400' : 'border-slate-300' ?> text-sm bg-white focus:outline-none focus:ring-2 focus:ring-brand-500/30">
                        <?php foreach (['UKM', 'LPM', 'HMPS', 'Eksekutif', 'Legislatif'] as $jOpt): ?>
                            <option value="<?= $jOpt ?>" <?= ($oldInput['jenis'] ?? 'UKM') === $jOpt ? 'selected' : '' ?>><?= $jOpt ?></option>
                        <?php endforeach; ?>
                    </select>
                </div>
            </div>

            <div>
                <label class="block text-xs font-semibold text-slate-700 mb-1.5">Status</label>
                <select name="status" class="w-full px-3.5 py-2.5 rounded-xl border border-slate-300 text-sm bg-white focus:outline-none focus:ring-2 focus:ring-brand-500/30">
                    <option value="aktif" <?= ($oldInput['status'] ?? 'aktif') === 'aktif' ? 'selected' : '' ?>>Aktif</option>
                    <option value="nonaktif" <?= ($oldInput['status'] ?? '') === 'nonaktif' ? 'selected' : '' ?>>Nonaktif</option>
                </select>
            </div>

            <div>
                <label class="block text-xs font-semibold text-slate-700 mb-1.5">Deskripsi</label>
                <textarea name="deskripsi" rows="3" placeholder="Profil singkat kegiatan dan tujuan organisasi..."
                          class="w-full px-3.5 py-2.5 rounded-xl border border-slate-300 text-sm focus:outline-none focus:ring-2 focus:ring-brand-500/30"><?= esc((string) ($oldInput['deskripsi'] ?? '')) ?></textarea>
            </div>

            <div class="flex items-center justify-end gap-2 pt-3 border-t border-slate-100">
                <button type="button" onclick="closeModalById('createUkmModal')"
                        class="px-4 py-2 rounded-xl text-xs font-semibold text-slate-600 bg-slate-100 hover:bg-slate-200">
                    Batal
                </button>
                <button type="submit"
                        class="px-4 py-2 rounded-xl text-xs font-semibold text-white bg-brand-700 hover:bg-brand-800 shadow-xs">
                    Simpan UKM
                </button>
            </div>
        </form>
    </div>
</div>

<!-- Modal Konfirmasi Hapus UKM -->
<div id="deleteUkmModal" class="fixed inset-0 z-50 hidden items-center justify-center p-4 bg-slate-900/50 backdrop-blur-xs">
    <div class="bg-white rounded-2xl border border-slate-200 shadow-xl max-w-md w-full overflow-hidden">
        <div class="p-6 space-y-3">
            <div class="w-11 h-11 rounded-xl bg-rose-50 text-rose-600 flex items-center justify-center">
                <i data-lucide="trash-2" class="w-5 h-5"></i>
            </div>
            <h3 class="text-base font-bold text-slate-900">Hapus Organisasi?</h3>
            <p class="text-sm text-slate-600">
                Anda akan menghapus <strong id="deleteUkmName" class="text-slate-900">-</strong>.
                Jika organisasi ini masih memiliki anggota atau divisi aktif, API akan menolak penghapusan dengan kode <span class="font-mono text-rose-700">409 Conflict</span> demi menjaga integritas data.
            </p>
        </div>
        <form id="deleteUkmForm" action="" method="post" class="px-6 py-4 bg-slate-50 border-t border-slate-100 flex items-center justify-end gap-2">
            <?= csrf_field() ?>
            <button type="button" onclick="closeModalById('deleteUkmModal')"
                    class="px-4 py-2 rounded-xl text-xs font-semibold text-slate-600 bg-white border border-slate-200 hover:bg-slate-100">
                Batal
            </button>
            <button type="submit"
                    class="px-4 py-2 rounded-xl text-xs font-semibold text-white bg-rose-600 hover:bg-rose-700 shadow-xs">
                Ya, Hapus UKM
            </button>
        </form>
    </div>
</div>
<?php endif; ?>

<?= $this->endSection() ?>

<?= $this->section('scripts') ?>
<script>
    function openDeleteUkmModal(id, nama) {
        document.getElementById('deleteUkmName').textContent = nama;
        document.getElementById('deleteUkmForm').action = '<?= site_url('ukm') ?>/' + id + '/delete';
        openModalById('deleteUkmModal');
    }

    <?php if (($openModal ?? '') === 'createUkmModal'): ?>
        openModalById('createUkmModal');
    <?php endif; ?>
</script>
<?= $this->endSection() ?>
