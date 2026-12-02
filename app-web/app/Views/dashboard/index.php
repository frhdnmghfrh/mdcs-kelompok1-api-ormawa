<?= $this->extend('layouts/admin') ?>

<?= $this->section('head') ?>
<script src="https://cdn.jsdelivr.net/npm/chart.js@4.4.7/dist/chart.umd.min.js"></script>
<?= $this->endSection() ?>

<?= $this->section('header') ?>
<div>
    <h1 class="text-base sm:text-lg font-bold text-slate-900 truncate">Dashboard Ormawa</h1>
    <p class="text-xs text-slate-500 hidden sm:block">Ringkasan organisasi mahasiswa (UKM &amp; LPM) secara real-time melalui Web API</p>
</div>
<?= $this->endSection() ?>

<?= $this->section('content') ?>

<?php if (! empty($apiError)): ?>
    <div class="p-4 rounded-xl bg-rose-50 border border-rose-200 text-rose-900 flex items-start gap-3">
        <i data-lucide="wifi-off" class="w-5 h-5 text-rose-600 shrink-0 mt-0.5"></i>
        <div class="text-sm">
            <div class="font-bold">Gagal mengambil data dari Web API</div>
            <p class="text-xs text-rose-800 mt-0.5"><?= esc($apiError) ?></p>
        </div>
    </div>
<?php endif; ?>

<!-- Highlight khusus Pengurus UKM -->
<?php if (! empty($isPengurus) && ! empty($managedUkm)): ?>
    <div class="p-5 rounded-2xl bg-gradient-to-r from-brand-800 to-slate-900 text-white shadow-sm flex flex-col sm:flex-row sm:items-center justify-between gap-4">
        <div class="space-y-1">
            <div class="inline-flex items-center gap-1.5 px-2.5 py-0.5 rounded-full bg-white/15 text-[11px] font-semibold text-brand-100">
                <i data-lucide="star" class="w-3 h-3"></i>
                Organisasi yang Anda Kelola
            </div>
            <h2 class="text-xl font-bold tracking-tight">
                <?= esc((string) ($managedUkm['jenis'] ?? 'UKM')) ?> <?= esc((string) ($managedUkm['nama_ukm'] ?? '-')) ?>
            </h2>
            <p class="text-xs text-slate-300">
                Kategori <?= esc((string) ($managedUkm['nama_kategori'] ?? '-')) ?> ·
                <?= esc((string) ($managedUkm['jumlah_anggota_aktif'] ?? 0)) ?> anggota aktif ·
                <?= esc((string) ($managedUkm['jumlah_pengurus'] ?? 0)) ?> pengurus ·
                <?= esc((string) ($managedUkm['jumlah_divisi'] ?? 0)) ?> divisi ·
                <?= esc((string) ($managedUkm['jumlah_kegiatan'] ?? 0)) ?> kegiatan
            </p>
        </div>
        <div class="flex flex-wrap items-center gap-2 shrink-0">
            <a href="<?= site_url('ukm/' . $managedUkm['id_ukm']) ?>"
               class="inline-flex items-center gap-2 px-4 py-2.5 rounded-xl bg-white text-slate-900 text-xs font-bold hover:bg-brand-50 transition-colors shadow-xs">
                <i data-lucide="settings-2" class="w-4 h-4 text-brand-700"></i>
                Kelola UKM Saya
            </a>
            <a href="<?= site_url('ukm/' . $managedUkm['id_ukm'] . '?tab=kegiatan') ?>"
               class="inline-flex items-center gap-1.5 px-3.5 py-2.5 rounded-xl bg-white/10 hover:bg-white/20 text-white text-xs font-semibold transition-colors">
                <i data-lucide="calendar-plus" class="w-4 h-4"></i>
                Kegiatan
            </a>
        </div>
    </div>
<?php endif; ?>

<!-- KPI Summary Cards -->
<div class="grid grid-cols-1 sm:grid-cols-2 xl:grid-cols-4 gap-4">
    <div class="bg-white rounded-2xl border border-slate-200/90 p-5 shadow-2xs">
        <div class="flex items-center justify-between">
            <span class="text-xs font-semibold text-slate-500">Total Organisasi (Ormawa)</span>
            <div class="w-9 h-9 rounded-xl bg-brand-50 text-brand-700 flex items-center justify-center">
                <i data-lucide="building-2" class="w-4 h-4"></i>
            </div>
        </div>
        <div class="mt-3 flex items-baseline gap-2">
            <span class="text-3xl font-extrabold text-slate-900 tracking-tight"><?= esc((string) $stats['total_organisasi']) ?></span>
            <span class="text-xs font-medium text-emerald-600"><?= esc((string) $stats['total_aktif']) ?> aktif</span>
        </div>
        <div class="mt-2 text-xs text-slate-500 truncate" title="<?= esc(implode(' · ', array_map(static fn ($k, $v) => "{$v} {$k}", array_keys($stats['by_jenis'] ?? []), $stats['by_jenis'] ?? []))) ?>">
            <?php
                $parts = [];
                foreach (($stats['by_jenis'] ?? []) as $jName => $jCount) {
                    $parts[] = "{$jCount} {$jName}";
                }
                echo esc($parts ? implode(' · ', $parts) : '0 organisasi');
            ?>
        </div>
    </div>

    <div class="bg-white rounded-2xl border border-slate-200/90 p-5 shadow-2xs">
        <div class="flex items-center justify-between">
            <span class="text-xs font-semibold text-slate-500">Anggota Aktif</span>
            <div class="w-9 h-9 rounded-xl bg-emerald-50 text-emerald-700 flex items-center justify-center">
                <i data-lucide="users" class="w-4 h-4"></i>
            </div>
        </div>
        <div class="mt-3 flex items-baseline gap-2">
            <span class="text-3xl font-extrabold text-slate-900 tracking-tight"><?= esc((string) $stats['total_anggota']) ?></span>
            <span class="text-xs font-medium text-slate-500">mahasiswa</span>
        </div>
        <div class="mt-2 text-xs text-slate-500">
            Tersebar di seluruh organisasi aktif
        </div>
    </div>

    <div class="bg-white rounded-2xl border border-slate-200/90 p-5 shadow-2xs">
        <div class="flex items-center justify-between">
            <span class="text-xs font-semibold text-slate-500">Pengurus &amp; Divisi</span>
            <div class="w-9 h-9 rounded-xl bg-indigo-50 text-indigo-700 flex items-center justify-center">
                <i data-lucide="award" class="w-4 h-4"></i>
            </div>
        </div>
        <div class="mt-3 flex items-baseline gap-2">
            <span class="text-3xl font-extrabold text-slate-900 tracking-tight"><?= esc((string) $stats['total_pengurus']) ?></span>
            <span class="text-xs font-medium text-indigo-600">pengurus</span>
        </div>
        <div class="mt-2 text-xs text-slate-500">
            <?= esc((string) $stats['total_divisi']) ?> divisi terdaftar
        </div>
    </div>

    <div class="bg-white rounded-2xl border border-slate-200/90 p-5 shadow-2xs">
        <div class="flex items-center justify-between">
            <span class="text-xs font-semibold text-slate-500">Total Kegiatan</span>
            <div class="w-9 h-9 rounded-xl bg-amber-50 text-amber-700 flex items-center justify-center">
                <i data-lucide="calendar-days" class="w-4 h-4"></i>
            </div>
        </div>
        <div class="mt-3 flex items-baseline gap-2">
            <span class="text-3xl font-extrabold text-slate-900 tracking-tight"><?= esc((string) $stats['total_kegiatan']) ?></span>
            <span class="text-xs font-medium text-slate-500">agenda</span>
        </div>
        <div class="mt-2 text-xs text-slate-500">
            Agenda program kerja &amp; rapat UKM
        </div>
    </div>
</div>

<!-- Chart & Quick Distribution -->
<div class="grid grid-cols-1 lg:grid-cols-3 gap-5">
    <!-- Bar Chart: Jumlah Anggota per UKM -->
    <div class="lg:col-span-2 bg-white rounded-2xl border border-slate-200/90 p-5 sm:p-6 shadow-2xs">
        <div class="flex flex-wrap items-center justify-between gap-2 mb-5">
            <div>
                <h2 class="text-base font-bold text-slate-900">Jumlah Anggota Aktif &amp; Pengurus per UKM</h2>
                <p class="text-xs text-slate-500 mt-0.5">Sumber data: <span class="font-mono">GET /api/v1/ukm</span> (database view <span class="font-mono">v_ringkasan_ukm</span>)</p>
            </div>
            <a href="<?= site_url('ukm') ?>" class="text-xs font-semibold text-brand-700 hover:text-brand-800 inline-flex items-center gap-1">
                Lihat Semua UKM
                <i data-lucide="arrow-right" class="w-3.5 h-3.5"></i>
            </a>
        </div>

        <?php if (empty($chartItems)): ?>
            <div class="h-64 flex flex-col items-center justify-center text-slate-400 text-sm">
                <i data-lucide="bar-chart-3" class="w-10 h-10 mb-2 opacity-50"></i>
                Belum ada data UKM untuk ditampilkan.
            </div>
        <?php else: ?>
            <div class="relative h-72 sm:h-80">
                <canvas id="anggotaPerUkmChart"></canvas>
            </div>
        <?php endif; ?>
    </div>

    <!-- Top Organisasi Ringkas -->
    <div class="bg-white rounded-2xl border border-slate-200/90 p-5 sm:p-6 shadow-2xs flex flex-col">
        <div class="mb-4">
            <h2 class="text-base font-bold text-slate-900">Peringkat Keanggotaan</h2>
            <p class="text-xs text-slate-500 mt-0.5">Klik organisasi untuk kelola detail</p>
        </div>

        <div class="space-y-2.5 flex-1 overflow-y-auto max-h-80 pr-1">
            <?php foreach (array_slice($chartItems, 0, 8) as $idx => $item): ?>
                <?php
                    $isMine = ! empty($managedUkmId) && (int) ($item['id_ukm'] ?? 0) === (int) $managedUkmId;
                    $cntAnggota = (int) ($item['jumlah_anggota_aktif'] ?? 0);
                    $maxAnggota = max(1, (int) ($chartItems[0]['jumlah_anggota_aktif'] ?? 1));
                    $pct = min(100, (int) round(($cntAnggota / $maxAnggota) * 100));
                ?>
                <a href="<?= site_url('ukm/' . $item['id_ukm']) ?>"
                   class="block p-3 rounded-xl border <?= $isMine ? 'border-brand-300 bg-brand-50/40' : 'border-slate-100 hover:border-slate-200 hover:bg-slate-50' ?> transition-colors">
                    <div class="flex items-center justify-between gap-2">
                        <div class="flex items-center gap-2 min-w-0">
                            <span class="w-5 h-5 rounded-md bg-slate-100 text-slate-600 text-[11px] font-bold flex items-center justify-center shrink-0"><?= $idx + 1 ?></span>
                            <span class="text-xs font-semibold text-slate-800 truncate"><?= esc((string) ($item['nama_ukm'] ?? '-')) ?></span>
                            <?php if (($item['jenis'] ?? '') === 'LPM'): ?>
                                <span class="px-1.5 py-0.5 rounded text-[10px] font-semibold bg-indigo-50 text-indigo-700 shrink-0">LPM</span>
                            <?php endif; ?>
                        </div>
                        <span class="text-xs font-bold font-mono text-slate-900 shrink-0"><?= $cntAnggota ?> org</span>
                    </div>
                    <div class="mt-2 h-1.5 w-full rounded-full bg-slate-100 overflow-hidden">
                        <div class="h-full rounded-full bg-brand-600" style="width: <?= $pct ?>%"></div>
                    </div>
                </a>
            <?php endforeach; ?>
        </div>
    </div>
</div>

<!-- Ringkasan Tabel Seluruh UKM -->
<div class="bg-white rounded-2xl border border-slate-200/90 shadow-2xs overflow-hidden">
    <div class="px-5 sm:px-6 py-4 border-b border-slate-100 flex flex-wrap items-center justify-between gap-3">
        <div>
            <h2 class="text-base font-bold text-slate-900">Ringkasan Seluruh UKM &amp; LPM</h2>
            <p class="text-xs text-slate-500">Akses cepat ke detail profil, anggota, divisi, dan kegiatan</p>
        </div>
        <a href="<?= site_url('ukm') ?>"
           class="inline-flex items-center gap-1.5 px-3.5 py-2 rounded-xl bg-brand-700 hover:bg-brand-800 text-white text-xs font-semibold transition-colors">
            <i data-lucide="folder-kanban" class="w-3.5 h-3.5"></i>
            Kelola Data UKM
        </a>
    </div>

    <div class="overflow-x-auto">
        <table class="w-full text-left border-collapse">
            <thead>
                <tr class="bg-slate-50/80 border-b border-slate-200/80 text-[11px] font-semibold uppercase tracking-wider text-slate-500">
                    <th class="py-3 px-5">Nama Organisasi</th>
                    <th class="py-3 px-4">Kategori</th>
                    <th class="py-3 px-4">Status</th>
                    <th class="py-3 px-4 text-right">Anggota</th>
                    <th class="py-3 px-4 text-right">Pengurus</th>
                    <th class="py-3 px-4 text-right">Divisi</th>
                    <th class="py-3 px-4 text-right">Kegiatan</th>
                    <th class="py-3 px-5 text-right">Aksi</th>
                </tr>
            </thead>
            <tbody class="divide-y divide-slate-100 text-sm">
                <?php if (empty($ukmList)): ?>
                    <tr>
                        <td colspan="8" class="py-10 text-center text-slate-400 text-sm">Belum ada data UKM.</td>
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
                                <div class="flex items-center gap-2">
                                    <span class="px-1.5 py-0.5 rounded text-[10px] font-bold <?= $jenisBadge ?>">
                                        <?= esc((string) ($row['jenis'] ?? 'UKM')) ?>
                                    </span>
                                    <a href="<?= site_url('ukm/' . $row['id_ukm']) ?>" class="font-semibold text-slate-900 hover:text-brand-700">
                                        <?= esc((string) ($row['nama_ukm'] ?? '-')) ?>
                                    </a>
                                    <?php if ($isMine): ?>
                                        <span class="px-1.5 py-0.5 rounded text-[10px] font-semibold bg-amber-100 text-amber-800">Milik Anda</span>
                                    <?php endif; ?>
                                </div>
                            </td>
                            <td class="py-3.5 px-4 text-xs text-slate-600"><?= esc((string) ($row['nama_kategori'] ?? '-')) ?></td>
                            <td class="py-3.5 px-4">
                                <span class="inline-flex items-center gap-1 px-2 py-0.5 rounded-full text-[11px] font-semibold <?= ($row['status'] ?? '') === 'aktif' ? 'bg-emerald-50 text-emerald-700 ring-1 ring-emerald-200/70' : 'bg-slate-100 text-slate-600 ring-1 ring-slate-200' ?>">
                                    <span class="w-1.5 h-1.5 rounded-full <?= ($row['status'] ?? '') === 'aktif' ? 'bg-emerald-500' : 'bg-slate-400' ?>"></span>
                                    <?= esc(ucfirst((string) ($row['status'] ?? '-'))) ?>
                                </span>
                            </td>
                            <td class="py-3.5 px-4 text-right font-mono text-xs font-semibold text-slate-900"><?= esc((string) ($row['jumlah_anggota_aktif'] ?? 0)) ?></td>
                            <td class="py-3.5 px-4 text-right font-mono text-xs text-slate-600"><?= esc((string) ($row['jumlah_pengurus'] ?? 0)) ?></td>
                            <td class="py-3.5 px-4 text-right font-mono text-xs text-slate-600"><?= esc((string) ($row['jumlah_divisi'] ?? 0)) ?></td>
                            <td class="py-3.5 px-4 text-right font-mono text-xs text-slate-600"><?= esc((string) ($row['jumlah_kegiatan'] ?? 0)) ?></td>
                            <td class="py-3.5 px-5 text-right">
                                <a href="<?= site_url('ukm/' . $row['id_ukm']) ?>"
                                   class="inline-flex items-center gap-1 px-2.5 py-1.5 rounded-lg text-xs font-semibold text-brand-700 bg-brand-50 hover:bg-brand-100 transition-colors">
                                    Detail
                                    <i data-lucide="chevron-right" class="w-3.5 h-3.5"></i>
                                </a>
                            </td>
                        </tr>
                    <?php endforeach; ?>
                <?php endif; ?>
            </tbody>
        </table>
    </div>
</div>

<?= $this->endSection() ?>

<?= $this->section('scripts') ?>
<?php if (! empty($chartItems)): ?>
<script>
    const chartData = <?= json_encode(array_map(static fn ($row) => [
        'label'    => (string) ($row['nama_ukm'] ?? '-'),
        'anggota'  => (int) ($row['jumlah_anggota_aktif'] ?? 0),
        'pengurus' => (int) ($row['jumlah_pengurus'] ?? 0),
    ], $chartItems), JSON_UNESCAPED_UNICODE) ?>;

    const ctx = document.getElementById('anggotaPerUkmChart');
    if (ctx) {
        new Chart(ctx, {
            type: 'bar',
            data: {
                labels: chartData.map(d => d.label),
                datasets: [
                    {
                        label: 'Anggota Aktif',
                        data: chartData.map(d => d.anggota),
                        backgroundColor: '#0f766e',
                        borderRadius: 6,
                        maxBarThickness: 28,
                    },
                    {
                        label: 'Pengurus',
                        data: chartData.map(d => d.pengurus),
                        backgroundColor: '#6366f1',
                        borderRadius: 6,
                        maxBarThickness: 28,
                    }
                ]
            },
            options: {
                responsive: true,
                maintainAspectRatio: false,
                plugins: {
                    legend: {
                        position: 'top',
                        align: 'end',
                        labels: {
                            usePointStyle: true,
                            boxWidth: 8,
                            font: { family: "'Plus Jakarta Sans', sans-serif", size: 12, weight: 600 }
                        }
                    }
                },
                scales: {
                    x: {
                        grid: { display: false },
                        ticks: { font: { family: "'Plus Jakarta Sans', sans-serif", size: 11 } }
                    },
                    y: {
                        beginAtZero: true,
                        ticks: {
                            stepSize: 1,
                            precision: 0,
                            font: { family: "'JetBrains Mono', monospace", size: 11 }
                        },
                        grid: { color: '#f1f5f9' }
                    }
                }
            }
        });
    }
</script>
<?php endif; ?>
<?= $this->endSection() ?>
