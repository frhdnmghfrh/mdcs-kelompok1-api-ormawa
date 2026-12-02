<!doctype html>
<html lang="id">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title><?= esc($pageTitle ?? 'Web Admin Ormawa — TRPL Polmed') ?></title>
    <link rel="preconnect" href="https://fonts.googleapis.com">
    <link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
    <link href="https://fonts.googleapis.com/css2?family=JetBrains+Mono:wght@400;500;600&family=Plus+Jakarta+Sans:wght@400;500;600;700;800&display=swap" rel="stylesheet">
    <script src="https://cdn.tailwindcss.com"></script>
    <script>
        tailwind.config = {
            theme: {
                extend: {
                    fontFamily: {
                        sans: ['"Plus Jakarta Sans"', 'ui-sans-serif', 'system-ui', 'sans-serif'],
                        mono: ['"JetBrains Mono"', 'ui-monospace', 'SFMono-Regular', 'monospace'],
                    },
                    colors: {
                        brand: {
                            50: '#f0fdfa',
                            100: '#ccfbf1',
                            200: '#99f6e4',
                            500: '#14b8a6',
                            600: '#0d9488',
                            700: '#0f766e',
                            800: '#115e59',
                            900: '#134e4a',
                        }
                    }
                }
            }
        }
    </script>
    <script src="https://unpkg.com/lucide@0.469.0/dist/umd/lucide.min.js"></script>
    <style>
        body { font-family: 'Plus Jakarta Sans', ui-sans-serif, system-ui, sans-serif; }
        .font-mono { font-family: 'JetBrains Mono', ui-monospace, monospace; }
        [x-cloak] { display: none !important; }
    </style>
    <?= $this->renderSection('head') ?>
</head>
<body class="bg-slate-50 text-slate-900 antialiased min-h-screen">
<?php
    $currentPath = '/' . ltrim(uri_string(), '/');
    $currentQuery = $_SERVER['QUERY_STRING'] ?? '';
    $currentFullUrl = $currentPath . ($currentQuery !== '' ? '?' . $currentQuery : '');
    $roleLabel = ($user['role'] ?? '') === 'admin' ? 'Administrator' : 'Pengurus UKM';
?>

<!-- Mobile Sidebar Backdrop -->
<div id="sidebarBackdrop" class="fixed inset-0 bg-slate-900/50 backdrop-blur-xs z-40 hidden lg:hidden" onclick="toggleSidebar(false)"></div>

<!-- Sidebar -->
<aside id="appSidebar" class="fixed inset-y-0 left-0 z-50 w-64 bg-white border-r border-slate-200/90 flex flex-col transform -translate-x-full lg:translate-x-0 transition-transform duration-200 ease-out">
    <!-- Brand -->
    <div class="h-16 px-5 flex items-center justify-between border-b border-slate-100">
        <a href="<?= site_url('dashboard') ?>" class="flex items-center gap-3 group">
            <div class="w-9 h-9 rounded-xl bg-brand-700 text-white flex items-center justify-center shadow-sm group-hover:bg-brand-800 transition-colors">
                <i data-lucide="shield-check" class="w-5 h-5"></i>
            </div>
            <div class="leading-tight">
                <div class="font-bold text-slate-900 text-sm tracking-tight">Ormawa Polmed</div>
                <div class="text-[11px] font-medium text-slate-500">Web Admin · TRPL</div>
            </div>
        </a>
        <button type="button" onclick="toggleSidebar(false)" class="lg:hidden p-1.5 rounded-lg text-slate-400 hover:text-slate-600 hover:bg-slate-100" aria-label="Tutup menu">
            <i data-lucide="x" class="w-5 h-5"></i>
        </button>
    </div>

    <!-- Navigation -->
    <nav class="flex-1 px-3 py-4 space-y-1 overflow-y-auto">
        <div class="px-3 pb-1.5 text-[11px] font-semibold uppercase tracking-wider text-slate-400">Menu Utama</div>

        <a href="<?= site_url('dashboard') ?>"
           class="flex items-center gap-3 px-3 py-2.5 rounded-xl text-sm font-medium transition-colors <?= ($activeMenu ?? '') === 'dashboard' ? 'bg-brand-50 text-brand-800 font-semibold ring-1 ring-brand-200/70' : 'text-slate-600 hover:bg-slate-100 hover:text-slate-900' ?>">
            <i data-lucide="layout-dashboard" class="w-4 h-4 <?= ($activeMenu ?? '') === 'dashboard' ? 'text-brand-700' : 'text-slate-400' ?>"></i>
            <span>Dashboard</span>
        </a>

        <a href="<?= site_url('ukm') ?>"
           class="flex items-center gap-3 px-3 py-2.5 rounded-xl text-sm font-medium transition-colors <?= ($activeMenu ?? '') === 'ukm' ? 'bg-brand-50 text-brand-800 font-semibold ring-1 ring-brand-200/70' : 'text-slate-600 hover:bg-slate-100 hover:text-slate-900' ?>">
            <i data-lucide="building-2" class="w-4 h-4 <?= ($activeMenu ?? '') === 'ukm' ? 'text-brand-700' : 'text-slate-400' ?>"></i>
            <span>Data UKM &amp; LPM</span>
        </a>

        <?php if (! empty($isAdmin)): ?>
            <a href="<?= site_url('users') ?>"
               class="flex items-center gap-3 px-3 py-2.5 rounded-xl text-sm font-medium transition-colors <?= ($activeMenu ?? '') === 'users' ? 'bg-brand-50 text-brand-800 font-semibold ring-1 ring-brand-200/70' : 'text-slate-600 hover:bg-slate-100 hover:text-slate-900' ?>">
                <i data-lucide="user-cog" class="w-4 h-4 <?= ($activeMenu ?? '') === 'users' ? 'text-brand-700' : 'text-slate-400' ?>"></i>
                <span>Kelola Pengguna</span>
            </a>
        <?php endif; ?>

        <?php if (! empty($isPengurus) && ! empty($managedUkmId)): ?>
            <a href="<?= site_url('ukm/' . $managedUkmId) ?>"
               class="flex items-center gap-3 px-3 py-2.5 rounded-xl text-sm font-medium transition-colors <?= ($activeMenu ?? '') === 'my_ukm' ? 'bg-brand-50 text-brand-800 font-semibold ring-1 ring-brand-200/70' : 'text-slate-600 hover:bg-slate-100 hover:text-slate-900' ?>">
                <i data-lucide="star" class="w-4 h-4 <?= ($activeMenu ?? '') === 'my_ukm' ? 'text-brand-700' : 'text-slate-400' ?>"></i>
                <span>UKM Saya</span>
                <span class="ml-auto text-[10px] font-mono px-1.5 py-0.5 rounded bg-brand-100 text-brand-800">#<?= esc((string) $managedUkmId) ?></span>
            </a>
        <?php endif; ?>

        <div class="pt-5 px-3 pb-1.5 text-[11px] font-semibold uppercase tracking-wider text-slate-400">Integrasi API</div>

        <button type="button" onclick="openModalById('apiConfigModal')"
                class="w-full flex items-center gap-3 px-3 py-2.5 rounded-xl text-sm font-medium text-slate-600 hover:bg-slate-100 hover:text-slate-900 transition-colors text-left">
            <i data-lucide="server" class="w-4 h-4 text-slate-400"></i>
            <span class="truncate">Server Web API</span>
            <span class="ml-auto w-2 h-2 rounded-full bg-emerald-500 shrink-0" title="Terhubung via REST API"></span>
        </button>

        <a href="<?= esc($apiSwaggerUrl) ?>" target="_blank" rel="noopener noreferrer"
           class="flex items-center gap-3 px-3 py-2.5 rounded-xl text-sm font-medium text-slate-600 hover:bg-slate-100 hover:text-slate-900 transition-colors">
            <i data-lucide="book-open" class="w-4 h-4 text-slate-400"></i>
            <span>Dokumentasi Swagger</span>
            <i data-lucide="external-link" class="w-3.5 h-3.5 ml-auto text-slate-400"></i>
        </a>
    </nav>

    <!-- User Card & API URL Info -->
    <div class="p-3 border-t border-slate-100 space-y-2.5 bg-slate-50/70">
        <div class="px-2.5 py-2 rounded-lg bg-white border border-slate-200/80">
            <div class="text-[10px] font-semibold uppercase tracking-wider text-slate-400">Endpoint Aktif</div>
            <div class="text-[11px] font-mono text-slate-700 truncate mt-0.5" title="<?= esc($apiBaseUrl) ?>"><?= esc($apiBaseUrl) ?></div>
        </div>

        <div class="flex items-center gap-2.5 px-2 py-1">
            <div class="w-9 h-9 rounded-full bg-slate-900 text-white flex items-center justify-center text-xs font-bold uppercase shrink-0">
                <?= esc(substr((string) ($user['username'] ?? 'U'), 0, 2)) ?>
            </div>
            <div class="min-w-0 flex-1">
                <div class="text-sm font-semibold text-slate-900 truncate" title="<?= esc((string) ($user['username'] ?? '-')) ?>">
                    <?= esc((string) (! empty($user['nama']) ? $user['nama'] : ($user['username'] ?? '-'))) ?>
                </div>
                <div class="flex items-center gap-1.5">
                    <span class="inline-flex items-center px-1.5 py-0.5 rounded text-[10px] font-semibold <?= ! empty($isAdmin) ? 'bg-brand-100 text-brand-800' : 'bg-indigo-100 text-indigo-800' ?>">
                        <?= esc($roleLabel) ?>
                    </span>
                </div>
            </div>
            <form action="<?= site_url('logout') ?>" method="post">
                <?= csrf_field() ?>
                <button type="submit" title="Keluar" class="p-2 rounded-lg text-slate-400 hover:text-rose-600 hover:bg-rose-50 transition-colors">
                    <i data-lucide="log-out" class="w-4 h-4"></i>
                </button>
            </form>
        </div>
    </div>
</aside>

<!-- Main Workspace -->
<div class="lg:pl-64 flex flex-col min-h-screen">
    <!-- Top Header -->
    <header class="sticky top-0 z-30 h-16 bg-white/90 backdrop-blur border-b border-slate-200/80 px-4 sm:px-6 lg:px-8 flex items-center justify-between gap-4">
        <div class="flex items-center gap-3 min-w-0">
            <button type="button" onclick="toggleSidebar(true)" class="lg:hidden p-2 -ml-2 rounded-lg text-slate-600 hover:bg-slate-100" aria-label="Buka menu">
                <i data-lucide="menu" class="w-5 h-5"></i>
            </button>
            <div class="min-w-0">
                <?= $this->renderSection('header') ?>
            </div>
        </div>
        <div class="flex items-center gap-2 shrink-0">
            <a href="<?= esc($currentFullUrl) ?>" title="Muat ulang data terbaru dari API"
               class="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-lg text-xs font-medium text-slate-600 bg-white border border-slate-200 hover:bg-slate-50 hover:text-slate-900 transition-colors">
                <i data-lucide="refresh-cw" class="w-3.5 h-3.5"></i>
                <span class="hidden sm:inline">Muat Ulang</span>
            </a>
        </div>
    </header>

    <!-- Content -->
    <main class="flex-1 px-4 sm:px-6 lg:px-8 py-6 max-w-7xl w-full mx-auto space-y-5">
        <!-- Global Flash Alerts -->
        <?php if (! empty($flashSuccess)): ?>
            <div class="flex items-start gap-3 p-4 rounded-xl bg-emerald-50 border border-emerald-200 text-emerald-900 shadow-xs">
                <i data-lucide="check-circle-2" class="w-5 h-5 text-emerald-600 shrink-0 mt-0.5"></i>
                <div class="text-sm font-medium flex-1"><?= esc((string) $flashSuccess) ?></div>
                <button type="button" onclick="this.parentElement.remove()" class="text-emerald-600/70 hover:text-emerald-900">
                    <i data-lucide="x" class="w-4 h-4"></i>
                </button>
            </div>
        <?php endif; ?>

        <?php if (! empty($flashConflict) && is_array($flashConflict)): ?>
            <div class="p-4 sm:p-5 rounded-xl bg-amber-50 border-2 border-amber-400 text-amber-950 shadow-sm">
                <div class="flex items-start gap-3.5">
                    <div class="w-10 h-10 rounded-xl bg-amber-100 text-amber-700 flex items-center justify-center shrink-0">
                        <i data-lucide="git-compare-arrows" class="w-5 h-5"></i>
                    </div>
                    <div class="flex-1 min-w-0">
                        <div class="flex flex-wrap items-center gap-2">
                            <h3 class="text-sm font-bold text-amber-950">Konflik Update Terdeteksi (HTTP 409 Conflict)</h3>
                            <span class="px-2 py-0.5 rounded-md text-[11px] font-mono font-semibold bg-amber-200/80 text-amber-900">Optimistic Locking</span>
                        </div>
                        <p class="text-sm text-amber-900 mt-1"><?= esc((string) ($flashConflict['message'] ?? 'Data sudah diubah oleh pengguna lain sebelum Anda menyimpan.')) ?></p>

                        <div class="mt-3 flex flex-wrap items-center gap-2 text-xs font-mono">
                            <?php if (! empty($flashConflict['entity'])): ?>
                                <span class="px-2.5 py-1 rounded-lg bg-white border border-amber-300 text-amber-900">
                                    Objek: <strong><?= esc((string) $flashConflict['entity']) ?></strong>
                                </span>
                            <?php endif; ?>
                            <?php if (isset($flashConflict['sent_version'])): ?>
                                <span class="px-2.5 py-1 rounded-lg bg-rose-50 border border-rose-200 text-rose-800">
                                    Versi Anda: <strong>v<?= esc((string) $flashConflict['sent_version']) ?></strong>
                                </span>
                            <?php endif; ?>
                            <?php if (! empty($flashConflict['server_version'])): ?>
                                <span class="px-2.5 py-1 rounded-lg bg-emerald-50 border border-emerald-200 text-emerald-800">
                                    Versi Server Terbaru: <strong>v<?= esc((string) $flashConflict['server_version']) ?></strong>
                                </span>
                            <?php endif; ?>
                        </div>

                        <p class="text-xs text-amber-800 mt-2.5">
                            Perubahan Anda <strong>tidak ditimpa secara paksa</strong> demi menjaga konsistensi data lintas aplikasi. Halaman ini sudah menampilkan data versi terbaru dari server — silakan periksa kembali lalu simpan ulang.
                        </p>

                        <div class="mt-3 flex flex-wrap items-center gap-2">
                            <a href="<?= esc($flashConflict['reload_url'] ?? $currentFullUrl) ?>"
                               class="inline-flex items-center gap-1.5 px-3.5 py-1.5 rounded-lg text-xs font-semibold bg-amber-600 text-white hover:bg-amber-700 transition-colors">
                                <i data-lucide="refresh-cw" class="w-3.5 h-3.5"></i>
                                Muat Ulang Data Terbaru
                            </a>
                            <button type="button" onclick="this.closest('.border-amber-400').remove()"
                                    class="px-3 py-1.5 rounded-lg text-xs font-medium text-amber-900 hover:bg-amber-100 transition-colors">
                                Tutup Peringatan
                            </button>
                        </div>
                    </div>
                </div>
            </div>
        <?php endif; ?>

        <?php if (! empty($flashWarning)): ?>
            <div class="flex items-start gap-3 p-4 rounded-xl bg-amber-50 border border-amber-200 text-amber-900 shadow-xs">
                <i data-lucide="alert-triangle" class="w-5 h-5 text-amber-600 shrink-0 mt-0.5"></i>
                <div class="text-sm font-medium flex-1"><?= esc((string) $flashWarning) ?></div>
                <button type="button" onclick="this.parentElement.remove()" class="text-amber-600/70 hover:text-amber-900">
                    <i data-lucide="x" class="w-4 h-4"></i>
                </button>
            </div>
        <?php endif; ?>

        <?php if (! empty($flashError)): ?>
            <div class="flex items-start gap-3 p-4 rounded-xl bg-rose-50 border border-rose-200 text-rose-900 shadow-xs">
                <i data-lucide="alert-circle" class="w-5 h-5 text-rose-600 shrink-0 mt-0.5"></i>
                <div class="text-sm flex-1">
                    <div class="font-semibold"><?= esc((string) $flashError) ?></div>
                    <?php if (! empty($validationErrors) && is_array($validationErrors)): ?>
                        <ul class="mt-1.5 list-disc list-inside text-xs text-rose-800 space-y-0.5">
                            <?php foreach ($validationErrors as $field => $msg): ?>
                                <li><span class="font-mono font-semibold"><?= esc((string) $field) ?></span>: <?= esc((string) $msg) ?></li>
                            <?php endforeach; ?>
                        </ul>
                    <?php endif; ?>
                </div>
                <button type="button" onclick="this.parentElement.remove()" class="text-rose-600/70 hover:text-rose-900">
                    <i data-lucide="x" class="w-4 h-4"></i>
                </button>
            </div>
        <?php endif; ?>

        <?= $this->renderSection('content') ?>
    </main>

    <!-- Footer -->
    <footer class="px-4 sm:px-6 lg:px-8 py-4 border-t border-slate-200/70 text-xs text-slate-400 flex flex-wrap items-center justify-between gap-2">
        <div>Web Admin Ormawa TRPL Polmed · Proyek Akhir MDCS (PLMKB502) Kelompok 1</div>
        <div class="font-mono">Arsitektur: App Web (CI4) → REST API JWT → Neon PostgreSQL</div>
    </footer>
</div>

<!-- Modal Pengaturan URL Server API -->
<div id="apiConfigModal" class="fixed inset-0 z-50 hidden items-center justify-center p-4 bg-slate-900/50 backdrop-blur-xs">
    <div class="bg-white rounded-2xl border border-slate-200 shadow-xl max-w-lg w-full overflow-hidden">
        <div class="px-6 py-4 border-b border-slate-100 flex items-center justify-between">
            <div>
                <h3 class="text-base font-bold text-slate-900">Konfigurasi Server Web API</h3>
                <p class="text-xs text-slate-500 mt-0.5">Ubah target API tanpa mengedit file .env (berguna saat demo LAN/WiFi).</p>
            </div>
            <button type="button" onclick="closeModalById('apiConfigModal')" class="p-1.5 rounded-lg text-slate-400 hover:bg-slate-100 hover:text-slate-600">
                <i data-lucide="x" class="w-5 h-5"></i>
            </button>
        </div>
        <form action="<?= site_url('api-config') ?>" method="post" class="p-6 space-y-4">
            <?= csrf_field() ?>
            <input type="hidden" name="redirect_to" value="<?= esc($currentFullUrl) ?>">
            <div>
                <label class="block text-xs font-semibold text-slate-700 mb-1.5">Base URL Web API</label>
                <input type="url" name="api_base_url" id="apiBaseUrlInput" value="<?= esc($apiBaseUrl) ?>" required
                       placeholder="https://mdcs-kelompok1-api-ormawa.onrender.com/api/v1"
                       class="w-full px-3.5 py-2.5 rounded-xl border border-slate-300 font-mono text-sm focus:outline-none focus:ring-2 focus:ring-brand-500/30 focus:border-brand-600">
                <div class="mt-2 flex flex-wrap gap-1.5">
                    <button type="button" onclick="document.getElementById('apiBaseUrlInput').value='https://mdcs-kelompok1-api-ormawa.onrender.com/api/v1'"
                            class="px-2.5 py-1 rounded-lg text-[11px] font-mono bg-brand-50 text-brand-800 border border-brand-200 hover:bg-brand-100">
                        Online: Render API
                    </button>
                    <button type="button" onclick="document.getElementById('apiBaseUrlInput').value='http://localhost:8080/api/v1'"
                            class="px-2.5 py-1 rounded-lg text-[11px] font-mono bg-slate-100 text-slate-700 hover:bg-slate-200">
                        Lokal: localhost:8080
                    </button>
                </div>
            </div>
            <div class="flex items-center justify-between pt-2 border-t border-slate-100">
                <button type="submit" name="action" value="reset"
                        class="px-3.5 py-2 rounded-xl text-xs font-semibold text-slate-600 hover:bg-slate-100 transition-colors">
                    Reset ke Default (.env)
                </button>
                <div class="flex items-center gap-2">
                    <button type="button" onclick="closeModalById('apiConfigModal')"
                            class="px-4 py-2 rounded-xl text-xs font-semibold text-slate-600 bg-slate-100 hover:bg-slate-200">
                        Batal
                    </button>
                    <button type="submit" name="action" value="save"
                            class="px-4 py-2 rounded-xl text-xs font-semibold text-white bg-brand-700 hover:bg-brand-800 shadow-xs">
                        Simpan URL
                    </button>
                </div>
            </div>
        </form>
    </div>
</div>

<script>
    lucide.createIcons();

    function toggleSidebar(open) {
        const sidebar = document.getElementById('appSidebar');
        const backdrop = document.getElementById('sidebarBackdrop');
        if (open) {
            sidebar.classList.remove('-translate-x-full');
            backdrop.classList.remove('hidden');
        } else {
            sidebar.classList.add('-translate-x-full');
            backdrop.classList.add('hidden');
        }
    }

    function openModalById(id) {
        const el = document.getElementById(id);
        if (!el) return;
        el.classList.remove('hidden');
        el.classList.add('flex');
        document.body.classList.add('overflow-hidden');
        lucide.createIcons();
    }

    function closeModalById(id) {
        const el = document.getElementById(id);
        if (!el) return;
        el.classList.add('hidden');
        el.classList.remove('flex');
        document.body.classList.remove('overflow-hidden');
    }

    document.addEventListener('keydown', function (e) {
        if (e.key === 'Escape') {
            document.querySelectorAll('[id$="Modal"].flex').forEach(function (m) {
                closeModalById(m.id);
            });
        }
    });
</script>
<?= $this->renderSection('scripts') ?>
</body>
</html>
