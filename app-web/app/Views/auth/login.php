<!doctype html>
<html lang="id">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title><?= esc($pageTitle ?? 'Masuk — Web Admin Ormawa TRPL Polmed') ?></title>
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
    </style>
</head>
<body class="bg-slate-50 text-slate-900 antialiased min-h-screen flex flex-col lg:flex-row">
    <!-- Left Institutional Showcase Panel -->
    <div class="hidden lg:flex lg:w-[46%] bg-slate-900 text-white p-12 flex-col justify-between relative overflow-hidden">
        <div class="absolute -top-24 -right-24 w-96 h-96 rounded-full bg-brand-700/20 blur-3xl"></div>
        <div class="absolute -bottom-24 -left-24 w-96 h-96 rounded-full bg-emerald-500/10 blur-3xl"></div>

        <div class="relative z-10 flex items-center gap-3.5">
            <div class="w-11 h-11 rounded-xl bg-brand-600 flex items-center justify-center shadow-lg">
                <i data-lucide="shield-check" class="w-6 h-6 text-white"></i>
            </div>
            <div>
                <div class="font-bold text-lg tracking-tight">Ormawa TRPL Polmed</div>
                <div class="text-xs text-slate-400">Politeknik Negeri Medan · Web Admin Panel</div>
            </div>
        </div>

        <div class="relative z-10 space-y-6 max-w-md">
            <div class="inline-flex items-center gap-2 px-3 py-1 rounded-full bg-white/10 border border-white/10 text-xs font-medium text-brand-100">
                <span class="w-2 h-2 rounded-full bg-emerald-400"></span>
                Manajemen Database Client Server (PLMKB502)
            </div>
            <h1 class="text-3xl font-extrabold tracking-tight leading-tight">
                Kelola UKM, Pengurus, Anggota, dan Kegiatan secara Terpusat.
            </h1>
            <p class="text-sm text-slate-300 leading-relaxed">
                Aplikasi Web Admin ini terhubung langsung ke Web API Ormawa menggunakan autentikasi JWT yang sama dengan Aplikasi Mobile, dilengkapi kontrol hak akses role dan <span class="font-mono text-brand-100">optimistic locking (version)</span>.
            </p>

            <div class="grid grid-cols-2 gap-3 pt-2">
                <div class="p-3.5 rounded-xl bg-white/5 border border-white/10">
                    <div class="text-xs font-semibold text-white flex items-center gap-1.5">
                        <i data-lucide="lock" class="w-3.5 h-3.5 text-brand-500"></i>
                        Role Admin &amp; Pengurus
                    </div>
                    <p class="text-[11px] text-slate-400 mt-1">Hak kelola dipisahkan otomatis sesuai token JWT.</p>
                </div>
                <div class="p-3.5 rounded-xl bg-white/5 border border-white/10">
                    <div class="text-xs font-semibold text-white flex items-center gap-1.5">
                        <i data-lucide="git-compare-arrows" class="w-3.5 h-3.5 text-brand-500"></i>
                        Anti Konflik Update
                    </div>
                    <p class="text-[11px] text-slate-400 mt-1">Deteksi bentrok versi HTTP 409 lintas aplikasi.</p>
                </div>
            </div>
        </div>

        <div class="relative z-10 pt-6 border-t border-white/10 flex items-center justify-between text-xs text-slate-400">
            <span>Kelompok 1 · D-4 TRPL</span>
            <span class="font-mono text-slate-300 truncate max-w-[240px]" title="<?= esc($apiBaseUrl) ?>"><?= esc($apiBaseUrl) ?></span>
        </div>
    </div>

    <!-- Right Login Form Panel -->
    <div class="flex-1 flex items-center justify-center p-6 sm:p-10">
        <div class="w-full max-w-md space-y-6">
            <!-- Mobile Brand -->
            <div class="lg:hidden flex items-center gap-3">
                <div class="w-10 h-10 rounded-xl bg-brand-700 text-white flex items-center justify-center">
                    <i data-lucide="shield-check" class="w-5 h-5"></i>
                </div>
                <div>
                    <div class="font-bold text-slate-900">Ormawa TRPL Polmed</div>
                    <div class="text-xs text-slate-500">Web Admin Panel</div>
                </div>
            </div>

            <div class="bg-white rounded-2xl border border-slate-200/90 shadow-sm p-7 sm:p-8 space-y-6">
                <div>
                    <h2 class="text-2xl font-bold text-slate-900 tracking-tight">Masuk ke Web Admin</h2>
                    <p class="text-sm text-slate-500 mt-1">Gunakan akun <span class="font-semibold text-slate-700">Admin</span> atau <span class="font-semibold text-slate-700">Pengurus UKM</span>.</p>
                </div>

                <?php if (! empty($flashSuccess)): ?>
                    <div class="flex items-start gap-2.5 p-3.5 rounded-xl bg-emerald-50 border border-emerald-200 text-emerald-900 text-xs font-medium">
                        <i data-lucide="check-circle-2" class="w-4 h-4 text-emerald-600 shrink-0 mt-0.5"></i>
                        <span><?= esc((string) $flashSuccess) ?></span>
                    </div>
                <?php endif; ?>

                <?php if (! empty($flashWarning)): ?>
                    <div class="flex items-start gap-2.5 p-3.5 rounded-xl bg-amber-50 border border-amber-200 text-amber-900 text-xs font-medium">
                        <i data-lucide="alert-triangle" class="w-4 h-4 text-amber-600 shrink-0 mt-0.5"></i>
                        <span><?= esc((string) $flashWarning) ?></span>
                    </div>
                <?php endif; ?>

                <?php if (! empty($flashError)): ?>
                    <div class="flex items-start gap-2.5 p-3.5 rounded-xl bg-rose-50 border border-rose-200 text-rose-900 text-xs font-medium">
                        <i data-lucide="alert-circle" class="w-4 h-4 text-rose-600 shrink-0 mt-0.5"></i>
                        <span><?= esc((string) $flashError) ?></span>
                    </div>
                <?php endif; ?>

                <form action="<?= site_url('login') ?>" method="post" class="space-y-4">
                    <?= csrf_field() ?>

                    <div>
                        <label for="username" class="block text-xs font-semibold text-slate-700 mb-1.5">Username</label>
                        <div class="relative">
                            <i data-lucide="user" class="w-4 h-4 text-slate-400 absolute left-3.5 top-1/2 -translate-y-1/2"></i>
                            <input type="text" id="username" name="username"
                                   value="<?= esc((string) ($oldInput['username'] ?? '')) ?>"
                                   placeholder="contoh: admin atau pengurus_tes"
                                   autocomplete="username"
                                   class="w-full pl-10 pr-3.5 py-2.5 rounded-xl border <?= isset($validationErrors['username']) ? 'border-rose-400 bg-rose-50/30' : 'border-slate-300' ?> text-sm focus:outline-none focus:ring-2 focus:ring-brand-500/30 focus:border-brand-600">
                        </div>
                        <?php if (isset($validationErrors['username'])): ?>
                            <p class="mt-1 text-xs text-rose-600 font-medium"><?= esc((string) $validationErrors['username']) ?></p>
                        <?php endif; ?>
                    </div>

                    <div>
                        <label for="password" class="block text-xs font-semibold text-slate-700 mb-1.5">Password</label>
                        <div class="relative">
                            <i data-lucide="key-round" class="w-4 h-4 text-slate-400 absolute left-3.5 top-1/2 -translate-y-1/2"></i>
                            <input type="password" id="password" name="password"
                                   placeholder="Masukkan password"
                                   autocomplete="current-password"
                                   class="w-full pl-10 pr-10 py-2.5 rounded-xl border <?= isset($validationErrors['password']) ? 'border-rose-400 bg-rose-50/30' : 'border-slate-300' ?> text-sm focus:outline-none focus:ring-2 focus:ring-brand-500/30 focus:border-brand-600">
                            <button type="button" onclick="togglePassword()" class="absolute right-3 top-1/2 -translate-y-1/2 text-slate-400 hover:text-slate-600" aria-label="Tampilkan password">
                                <i id="eyeIcon" data-lucide="eye" class="w-4 h-4"></i>
                            </button>
                        </div>
                        <?php if (isset($validationErrors['password'])): ?>
                            <p class="mt-1 text-xs text-rose-600 font-medium"><?= esc((string) $validationErrors['password']) ?></p>
                        <?php endif; ?>
                    </div>

                    <button type="submit"
                            class="w-full py-2.5 px-4 rounded-xl bg-brand-700 hover:bg-brand-800 text-white text-sm font-semibold shadow-sm transition-colors flex items-center justify-center gap-2">
                        <span>Masuk</span>
                        <i data-lucide="arrow-right" class="w-4 h-4"></i>
                    </button>
                </form>

                <div class="pt-4 border-t border-slate-100">
                    <details class="group">
                        <summary class="flex items-center justify-between text-xs font-medium text-slate-500 hover:text-slate-800 cursor-pointer list-none">
                            <span class="flex items-center gap-1.5">
                                <i data-lucide="server" class="w-3.5 h-3.5"></i>
                                Server API: <span class="font-mono text-slate-700"><?= esc($apiBaseUrl) ?></span>
                            </span>
                            <span class="text-brand-700 font-semibold group-open:hidden">Ubah</span>
                            <span class="text-slate-500 font-semibold hidden group-open:inline">Tutup</span>
                        </summary>
                        <form action="<?= site_url('api-config') ?>" method="post" class="mt-3 p-3.5 rounded-xl bg-slate-50 border border-slate-200 space-y-2.5">
                            <?= csrf_field() ?>
                            <input type="hidden" name="redirect_to" value="/login">
                            <input type="url" name="api_base_url" id="loginApiUrl" value="<?= esc($apiBaseUrl) ?>" required
                                   class="w-full px-3 py-2 rounded-lg border border-slate-300 bg-white font-mono text-xs focus:outline-none focus:ring-2 focus:ring-brand-500/30">
                            <div class="flex flex-wrap gap-1.5">
                                <button type="button" onclick="document.getElementById('loginApiUrl').value='https://mdcs-kelompok1-api-ormawa.onrender.com/api/v1'"
                                        class="px-2 py-1 rounded text-[11px] font-mono bg-brand-50 text-brand-800 border border-brand-200 hover:bg-brand-100">
                                    Render (Online)
                                </button>
                                <button type="button" onclick="document.getElementById('loginApiUrl').value='http://localhost:8080/api/v1'"
                                        class="px-2 py-1 rounded text-[11px] font-mono bg-white border border-slate-200 hover:bg-slate-100">
                                    localhost:8080
                                </button>
                                <button type="submit" name="action" value="save"
                                        class="ml-auto px-3 py-1 rounded-lg text-[11px] font-semibold bg-brand-700 text-white hover:bg-brand-800">
                                    Terapkan
                                </button>
                            </div>
                        </form>
                    </details>
                </div>
            </div>

            <p class="text-center text-xs text-slate-400">
                Endpoint autentikasi: <span class="font-mono">POST /api/v1/auth/login</span> (bersama App Mobile)
            </p>
        </div>
    </div>

    <script>
        lucide.createIcons();
        function togglePassword() {
            const input = document.getElementById('password');
            const isPass = input.type === 'password';
            input.type = isPass ? 'text' : 'password';
        }
    </script>
</body>
</html>
