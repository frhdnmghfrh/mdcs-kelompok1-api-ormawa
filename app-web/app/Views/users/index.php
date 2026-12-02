<?= $this->extend('layouts/admin') ?>

<?php
    $isActiveFlag = static fn ($val): bool => in_array($val, [1, '1', true, 't', 'true'], true);
    $formatDateTime = static function (?string $dt): string {
        if (! $dt) {
            return 'Belum pernah';
        }
        $ts = strtotime($dt);

        return $ts ? date('d M Y, H:i', $ts) : $dt;
    };
?>

<?= $this->section('header') ?>
<div>
    <h1 class="text-base sm:text-lg font-bold text-slate-900 truncate">Kelola Pengguna</h1>
    <p class="text-xs text-slate-500 hidden sm:block">Manajemen akun Admin, Pengurus UKM, dan Mahasiswa lewat <span class="font-mono">/api/v1/users</span></p>
</div>
<?= $this->endSection() ?>

<?= $this->section('content') ?>

<?php if (! empty($apiError)): ?>
    <div class="p-4 rounded-xl bg-rose-50 border border-rose-200 text-rose-900 text-sm">
        <strong>Gagal memuat daftar pengguna:</strong> <?= esc($apiError) ?>
    </div>
<?php endif; ?>

<!-- Toolbar Filter & Tombol Tambah -->
<div class="bg-white rounded-2xl border border-slate-200/90 p-4 sm:p-5 shadow-2xs space-y-4">
    <div class="flex flex-col sm:flex-row sm:items-center justify-between gap-3">
        <div>
            <h2 class="text-sm font-bold text-slate-900">Daftar Akun Sistem Ormawa</h2>
            <p class="text-xs text-slate-500">Total akun ditemukan: <strong class="font-mono text-slate-800"><?= esc((string) ($meta['total'] ?? 0)) ?></strong> pengguna</p>
        </div>
        <button type="button" onclick="openModalById('createUserModal')"
                class="inline-flex items-center justify-center gap-2 px-4 py-2.5 rounded-xl bg-brand-700 hover:bg-brand-800 text-white text-xs font-semibold shadow-xs transition-colors">
            <i data-lucide="user-plus" class="w-4 h-4"></i>
            Tambah Pengguna
        </button>
    </div>

    <form action="<?= site_url('users') ?>" method="get" class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-12 gap-3">
        <div class="lg:col-span-4 relative">
            <i data-lucide="search" class="w-4 h-4 text-slate-400 absolute left-3.5 top-1/2 -translate-y-1/2"></i>
            <input type="text" name="search" value="<?= esc((string) ($filters['search'] ?? '')) ?>"
                   placeholder="Cari username..."
                   class="w-full pl-10 pr-3.5 py-2 rounded-xl border border-slate-300 text-sm focus:outline-none focus:ring-2 focus:ring-brand-500/30 focus:border-brand-600">
        </div>

        <div class="lg:col-span-2">
            <select name="role" class="w-full px-3 py-2 rounded-xl border border-slate-300 text-sm bg-white">
                <option value="">Semua Role</option>
                <option value="admin" <?= ($filters['role'] ?? '') === 'admin' ? 'selected' : '' ?>>Admin</option>
                <option value="pengurus" <?= ($filters['role'] ?? '') === 'pengurus' ? 'selected' : '' ?>>Pengurus</option>
                <option value="mahasiswa" <?= ($filters['role'] ?? '') === 'mahasiswa' ? 'selected' : '' ?>>Mahasiswa</option>
            </select>
        </div>

        <div class="lg:col-span-3">
            <select name="id_ukm" class="w-full px-3 py-2 rounded-xl border border-slate-300 text-sm bg-white">
                <option value="">Semua UKM (Pengurus)</option>
                <?php foreach ($ukmList as $u): ?>
                    <option value="<?= esc((string) $u['id_ukm']) ?>" <?= (string) ($filters['id_ukm'] ?? '') === (string) $u['id_ukm'] ? 'selected' : '' ?>>
                        <?= esc((string) $u['nama_ukm']) ?>
                    </option>
                <?php endforeach; ?>
            </select>
        </div>

        <div class="lg:col-span-1">
            <select name="per_page" class="w-full px-2.5 py-2 rounded-xl border border-slate-300 text-sm bg-white" title="Data per halaman">
                <?php foreach ([10, 25, 50] as $pp): ?>
                    <option value="<?= $pp ?>" <?= (int) ($filters['per_page'] ?? 10) === $pp ? 'selected' : '' ?>><?= $pp ?>/hal</option>
                <?php endforeach; ?>
            </select>
        </div>

        <div class="lg:col-span-2 flex items-center gap-2">
            <button type="submit" class="flex-1 px-3.5 py-2 rounded-xl bg-slate-900 hover:bg-slate-800 text-white text-xs font-semibold">
                Filter
            </button>
            <?php if (($filters['search'] ?? '') !== '' || ($filters['role'] ?? '') !== '' || ($filters['id_ukm'] ?? '') !== ''): ?>
                <a href="<?= site_url('users') ?>" class="px-3 py-2 rounded-xl bg-slate-100 hover:bg-slate-200 text-slate-600 text-xs font-semibold">
                    Reset
                </a>
            <?php endif; ?>
        </div>
    </form>
</div>

<!-- Tabel Daftar Pengguna -->
<div class="bg-white rounded-2xl border border-slate-200/90 shadow-2xs overflow-hidden">
    <div class="overflow-x-auto">
        <table class="w-full text-left border-collapse">
            <thead>
                <tr class="bg-slate-50/80 border-b border-slate-200/80 text-[11px] font-semibold uppercase tracking-wider text-slate-500">
                    <th class="py-3.5 px-5">Username</th>
                    <th class="py-3.5 px-4">Role</th>
                    <th class="py-3.5 px-4">Relasi UKM / Mahasiswa</th>
                    <th class="py-3.5 px-4">Status</th>
                    <th class="py-3.5 px-4">Login Terakhir</th>
                    <th class="py-3.5 px-5 text-right">Aksi</th>
                </tr>
            </thead>
            <tbody class="divide-y divide-slate-100 text-sm">
                <?php if (empty($usersList)): ?>
                    <tr>
                        <td colspan="6" class="py-12 text-center text-slate-400 text-sm">
                            Belum ada akun pengguna yang sesuai filter.
                        </td>
                    </tr>
                <?php else: ?>
                    <?php foreach ($usersList as $u): ?>
                        <?php
                            $roleVal = (string) ($u['role'] ?? '');
                            $roleBadge = match ($roleVal) {
                                'admin'    => 'bg-brand-100 text-brand-800',
                                'pengurus' => 'bg-indigo-100 text-indigo-800',
                                default    => 'bg-slate-100 text-slate-700',
                            };
                            $active = $isActiveFlag($u['is_active'] ?? 0);
                        ?>
                        <tr class="hover:bg-slate-50/80 transition-colors">
                            <td class="py-3.5 px-5">
                                <div class="font-semibold text-slate-900 font-mono text-xs sm:text-sm"><?= esc((string) ($u['username'] ?? '-')) ?></div>
                                <div class="text-[11px] font-mono text-slate-400">ID #<?= esc((string) ($u['id_user'] ?? '-')) ?></div>
                            </td>
                            <td class="py-3.5 px-4">
                                <span class="inline-flex px-2.5 py-0.5 rounded-md text-[11px] font-bold uppercase <?= $roleBadge ?>">
                                    <?= esc($roleVal) ?>
                                </span>
                            </td>
                            <td class="py-3.5 px-4 text-xs text-slate-600 space-y-0.5">
                                <?php if (! empty($u['nama_ukm'])): ?>
                                    <div class="font-semibold text-indigo-800">
                                        UKM: <?= esc((string) $u['nama_ukm']) ?>
                                    </div>
                                <?php endif; ?>
                                <?php if (! empty($u['nama_mahasiswa']) || ! empty($u['nim'])): ?>
                                    <div>
                                        <span class="font-semibold text-slate-800"><?= esc((string) ($u['nama_mahasiswa'] ?? '-')) ?></span>
                                        <span class="font-mono text-slate-500 ml-1"><?= ! empty($u['nim']) ? '(' . esc((string) $u['nim']) . ')' : '' ?></span>
                                        <?php if (! empty($u['kelas'])): ?>
                                            <span class="text-slate-400">· <?= esc((string) $u['kelas']) ?></span>
                                        <?php endif; ?>
                                    </div>
                                <?php endif; ?>
                                <?php if (empty($u['nama_ukm']) && empty($u['nama_mahasiswa']) && empty($u['nim'])): ?>
                                    <span class="text-slate-400 italic">—</span>
                                <?php endif; ?>
                            </td>
                            <td class="py-3.5 px-4">
                                <span class="inline-flex items-center gap-1.5 px-2.5 py-0.5 rounded-full text-[11px] font-semibold <?= $active ? 'bg-emerald-50 text-emerald-700 ring-1 ring-emerald-200/80' : 'bg-rose-50 text-rose-700 ring-1 ring-rose-200/80' ?>">
                                    <span class="w-1.5 h-1.5 rounded-full <?= $active ? 'bg-emerald-500' : 'bg-rose-500' ?>"></span>
                                    <?= $active ? 'Aktif' : 'Nonaktif' ?>
                                </span>
                            </td>
                            <td class="py-3.5 px-4 text-xs font-mono text-slate-500">
                                <?= esc($formatDateTime($u['last_login_at'] ?? null)) ?>
                            </td>
                            <td class="py-3.5 px-5 text-right">
                                <button type="button"
                                        onclick='openEditUserModal(<?= json_encode([
                                            'id_user'   => (int) $u['id_user'],
                                            'username'  => (string) ($u['username'] ?? ''),
                                            'role'      => $roleVal,
                                            'id_ukm'    => $u['id_ukm'] !== null ? (string) $u['id_ukm'] : '',
                                            'is_active' => $active ? '1' : '0',
                                        ], JSON_HEX_APOS | JSON_HEX_QUOT) ?>)'
                                        class="px-2.5 py-1.5 rounded-lg text-xs font-semibold text-brand-700 bg-brand-50 hover:bg-brand-100 transition-colors">
                                    Edit / Reset PW
                                </button>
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
                'search'   => $filters['search'] ?? '',
                'role'     => $filters['role'] ?? '',
                'id_ukm'   => $filters['id_ukm'] ?? '',
            ], static fn ($v) => $v !== '' && $v !== null);

            return site_url('users') . '?' . http_build_query($params);
        };
    ?>
    <div class="px-5 py-3.5 border-t border-slate-100 bg-slate-50/50 flex flex-wrap items-center justify-between gap-3 text-xs text-slate-600">
        <div>
            Halaman <strong class="font-mono text-slate-900"><?= $curPage ?></strong> dari <strong class="font-mono text-slate-900"><?= $totalPages ?></strong>
            (<span class="font-mono"><?= $totalItems ?></span> pengguna)
        </div>
        <div class="flex items-center gap-1.5">
            <?php if ($curPage > 1): ?>
                <a href="<?= esc($buildPageUrl($curPage - 1)) ?>" class="px-3 py-1.5 rounded-lg bg-white border border-slate-200 hover:bg-slate-100 font-semibold text-slate-700">← Sebelumnya</a>
            <?php else: ?>
                <span class="px-3 py-1.5 rounded-lg bg-slate-100 text-slate-400 font-semibold cursor-not-allowed">← Sebelumnya</span>
            <?php endif; ?>
            <?php if ($curPage < $totalPages): ?>
                <a href="<?= esc($buildPageUrl($curPage + 1)) ?>" class="px-3 py-1.5 rounded-lg bg-white border border-slate-200 hover:bg-slate-100 font-semibold text-slate-700">Berikutnya →</a>
            <?php else: ?>
                <span class="px-3 py-1.5 rounded-lg bg-slate-100 text-slate-400 font-semibold cursor-not-allowed">Berikutnya →</span>
            <?php endif; ?>
        </div>
    </div>
</div>

<!-- Modal Tambah Pengguna Baru (POST /api/v1/users) -->
<div id="createUserModal" class="fixed inset-0 z-50 hidden items-center justify-center p-4 bg-slate-900/50 backdrop-blur-xs">
    <div class="bg-white rounded-2xl border border-slate-200 shadow-xl max-w-lg w-full overflow-hidden max-h-[90vh] flex flex-col">
        <div class="px-6 py-4 border-b border-slate-100 flex items-center justify-between shrink-0">
            <div>
                <h3 class="text-base font-bold text-slate-900">Tambah Akun Pengguna</h3>
                <p class="text-xs text-slate-500 mt-0.5">Mengirim <span class="font-mono">POST /api/v1/users</span> (khusus Admin)</p>
            </div>
            <button type="button" onclick="closeModalById('createUserModal')" class="p-1.5 rounded-lg text-slate-400 hover:bg-slate-100">
                <i data-lucide="x" class="w-5 h-5"></i>
            </button>
        </div>

        <form action="<?= site_url('users') ?>" method="post" class="p-6 space-y-4 overflow-y-auto">
            <?= csrf_field() ?>

            <div class="grid grid-cols-1 sm:grid-cols-2 gap-4">
                <div>
                    <label class="block text-xs font-semibold text-slate-700 mb-1.5">Username <span class="text-rose-500">*</span></label>
                    <input type="text" name="username" value="<?= esc((string) ($oldInput['username'] ?? '')) ?>" required
                           placeholder="contoh: pengurus_basket"
                           class="w-full px-3.5 py-2.5 rounded-xl border <?= isset($validationErrors['username']) ? 'border-rose-400' : 'border-slate-300' ?> text-sm font-mono focus:outline-none focus:ring-2 focus:ring-brand-500/30">
                    <?php if (isset($validationErrors['username'])): ?>
                        <p class="mt-1 text-xs text-rose-600 font-medium"><?= esc((string) $validationErrors['username']) ?></p>
                    <?php endif; ?>
                </div>

                <div>
                    <label class="block text-xs font-semibold text-slate-700 mb-1.5">Password <span class="text-rose-500">*</span></label>
                    <input type="password" name="password" required minlength="6" placeholder="Min. 6 karakter"
                           class="w-full px-3.5 py-2.5 rounded-xl border <?= isset($validationErrors['password']) ? 'border-rose-400' : 'border-slate-300' ?> text-sm focus:outline-none focus:ring-2 focus:ring-brand-500/30">
                    <?php if (isset($validationErrors['password'])): ?>
                        <p class="mt-1 text-xs text-rose-600 font-medium"><?= esc((string) $validationErrors['password']) ?></p>
                    <?php endif; ?>
                </div>
            </div>

            <div class="grid grid-cols-1 sm:grid-cols-2 gap-4">
                <div>
                    <label class="block text-xs font-semibold text-slate-700 mb-1.5">Role <span class="text-rose-500">*</span></label>
                    <?php $selRole = (string) ($oldInput['role'] ?? 'pengurus'); ?>
                    <select name="role" id="userRoleSelect" onchange="toggleUserRoleFields()" required
                            class="w-full px-3.5 py-2.5 rounded-xl border border-slate-300 text-sm bg-white">
                        <option value="pengurus" <?= $selRole === 'pengurus' ? 'selected' : '' ?>>Pengurus UKM</option>
                        <option value="admin" <?= $selRole === 'admin' ? 'selected' : '' ?>>Administrator</option>
                        <option value="mahasiswa" <?= $selRole === 'mahasiswa' ? 'selected' : '' ?>>Mahasiswa</option>
                    </select>
                </div>

                <div>
                    <label class="block text-xs font-semibold text-slate-700 mb-1.5">Status Akun</label>
                    <?php $selActive = (string) ($oldInput['is_active'] ?? '1'); ?>
                    <select name="is_active" class="w-full px-3.5 py-2.5 rounded-xl border border-slate-300 text-sm bg-white">
                        <option value="1" <?= $selActive === '1' ? 'selected' : '' ?>>Aktif</option>
                        <option value="0" <?= $selActive === '0' ? 'selected' : '' ?>>Nonaktif</option>
                    </select>
                </div>
            </div>

            <!-- Field khusus Pengurus -->
            <div id="pengurusUkmField">
                <label class="block text-xs font-semibold text-slate-700 mb-1.5">UKM yang Dikelola <span class="text-rose-500">*</span></label>
                <select name="id_ukm" id="userIdUkmSelect"
                        class="w-full px-3.5 py-2.5 rounded-xl border <?= isset($validationErrors['id_ukm']) ? 'border-rose-400' : 'border-slate-300' ?> text-sm bg-white">
                    <option value="">-- Pilih UKM --</option>
                    <?php foreach ($ukmList as $u): ?>
                        <option value="<?= esc((string) $u['id_ukm']) ?>" <?= (string) ($oldInput['id_ukm'] ?? '') === (string) $u['id_ukm'] ? 'selected' : '' ?>>
                            <?= esc((string) $u['jenis']) ?> <?= esc((string) $u['nama_ukm']) ?>
                        </option>
                    <?php endforeach; ?>
                </select>
                <?php if (isset($validationErrors['id_ukm'])): ?>
                    <p class="mt-1 text-xs text-rose-600 font-medium"><?= esc((string) $validationErrors['id_ukm']) ?></p>
                <?php endif; ?>
            </div>

            <!-- Field opsional relasi Mahasiswa via NIM -->
            <div id="mahasiswaNimField" class="space-y-3">
                <div>
                    <label class="block text-xs font-semibold text-slate-700 mb-1.5">Tautkan NIM Mahasiswa (Opsional)</label>
                    <input type="text" name="nim" value="<?= esc((string) ($oldInput['nim'] ?? '')) ?>"
                           inputmode="numeric" placeholder="Contoh: 2305181001"
                           class="w-full px-3.5 py-2.5 rounded-xl border <?= isset($validationErrors['nim']) ? 'border-rose-400' : 'border-slate-300' ?> font-mono text-sm">
                    <p class="text-[11px] text-slate-500 mt-1">Jika diisi, data nama &amp; kelas ditarik otomatis dari <strong>API Mahasiswa</strong>.</p>
                    <?php if (isset($validationErrors['nim'])): ?>
                        <p class="mt-1 text-xs text-rose-600 font-medium"><?= esc((string) $validationErrors['nim']) ?></p>
                    <?php endif; ?>
                </div>

                <details class="rounded-xl bg-slate-50 border border-slate-200/80 p-3" <?= (! empty($oldInput['nama']) || ! empty($oldInput['kelas'])) ? 'open' : '' ?>>
                    <summary class="text-xs font-semibold text-slate-600 cursor-pointer">
                        Fallback Nama &amp; Kelas (Opsional jika API Mahasiswa offline)
                    </summary>
                    <div class="grid grid-cols-1 sm:grid-cols-2 gap-3 mt-2.5">
                        <input type="text" name="nama" value="<?= esc((string) ($oldInput['nama'] ?? '')) ?>" placeholder="Nama lengkap"
                               class="w-full px-3 py-2 rounded-lg border border-slate-300 bg-white text-xs">
                        <input type="text" name="kelas" value="<?= esc((string) ($oldInput['kelas'] ?? '')) ?>" placeholder="Kelas (mis. TRPL 5C)"
                               class="w-full px-3 py-2 rounded-lg border border-slate-300 bg-white text-xs">
                    </div>
                </details>
            </div>

            <div class="flex items-center justify-end gap-2 pt-3 border-t border-slate-100">
                <button type="button" onclick="closeModalById('createUserModal')" class="px-4 py-2 rounded-xl text-xs font-semibold text-slate-600 bg-slate-100 hover:bg-slate-200">Batal</button>
                <button type="submit" class="px-4 py-2 rounded-xl text-xs font-semibold text-white bg-brand-700 hover:bg-brand-800 shadow-xs">Buat Akun</button>
            </div>
        </form>
    </div>
</div>

<!-- Modal Edit Pengguna & Reset Password (PUT /api/v1/users/{id}) -->
<div id="editUserModal" class="fixed inset-0 z-50 hidden items-center justify-center p-4 bg-slate-900/50 backdrop-blur-xs">
    <div class="bg-white rounded-2xl border border-slate-200 shadow-xl max-w-lg w-full overflow-hidden">
        <div class="px-6 py-4 border-b border-slate-100 flex items-center justify-between">
            <div>
                <h3 class="text-base font-bold text-slate-900">Edit Pengguna &amp; Reset Password</h3>
                <p class="text-xs text-slate-500 mt-0.5">Mengirim <span class="font-mono">PUT /api/v1/users/{id}</span> (khusus Admin)</p>
            </div>
            <button type="button" onclick="closeModalById('editUserModal')" class="p-1.5 rounded-lg text-slate-400 hover:bg-slate-100">
                <i data-lucide="x" class="w-5 h-5"></i>
            </button>
        </div>

        <form id="editUserForm" action="" method="post" class="p-6 space-y-4">
            <?= csrf_field() ?>

            <div class="grid grid-cols-1 sm:grid-cols-2 gap-4">
                <div>
                    <label class="block text-xs font-semibold text-slate-700 mb-1.5">Username <span class="text-rose-500">*</span></label>
                    <input type="text" name="username" id="editUserUsername" required
                           class="w-full px-3.5 py-2.5 rounded-xl border border-slate-300 text-sm font-mono">
                </div>
                <div>
                    <label class="block text-xs font-semibold text-slate-700 mb-1.5">Password Baru (Opsional)</label>
                    <input type="password" name="password" id="editUserPassword" minlength="6" placeholder="Kosongkan jika tidak ganti"
                           class="w-full px-3.5 py-2.5 rounded-xl border border-slate-300 text-sm">
                </div>
            </div>

            <div class="grid grid-cols-1 sm:grid-cols-2 gap-4">
                <div>
                    <label class="block text-xs font-semibold text-slate-700 mb-1.5">Role <span class="text-rose-500">*</span></label>
                    <select name="role" id="editUserRole" onchange="toggleEditUserUkm()" required class="w-full px-3.5 py-2.5 rounded-xl border border-slate-300 text-sm bg-white">
                        <option value="admin">Administrator</option>
                        <option value="pengurus">Pengurus UKM</option>
                        <option value="mahasiswa">Mahasiswa</option>
                    </select>
                </div>
                <div>
                    <label class="block text-xs font-semibold text-slate-700 mb-1.5">Status Akun</label>
                    <select name="is_active" id="editUserActive" class="w-full px-3.5 py-2.5 rounded-xl border border-slate-300 text-sm bg-white">
                        <option value="1">Aktif</option>
                        <option value="0">Nonaktif</option>
                    </select>
                </div>
            </div>

            <div id="editUserUkmWrap">
                <label class="block text-xs font-semibold text-slate-700 mb-1.5">UKM yang Dikelola (Pengurus)</label>
                <select name="id_ukm" id="editUserIdUkm" class="w-full px-3.5 py-2.5 rounded-xl border border-slate-300 text-sm bg-white">
                    <option value="">-- Pilih UKM --</option>
                    <?php foreach ($ukmList as $u): ?>
                        <option value="<?= esc((string) $u['id_ukm']) ?>">
                            <?= esc((string) $u['jenis']) ?> <?= esc((string) $u['nama_ukm']) ?>
                        </option>
                    <?php endforeach; ?>
                </select>
            </div>

            <div class="flex items-center justify-end gap-2 pt-3 border-t border-slate-100">
                <button type="button" onclick="closeModalById('editUserModal')" class="px-4 py-2 rounded-xl text-xs font-semibold text-slate-600 bg-slate-100 hover:bg-slate-200">Batal</button>
                <button type="submit" class="px-4 py-2 rounded-xl text-xs font-semibold text-white bg-brand-700 hover:bg-brand-800 shadow-xs">Simpan Perubahan</button>
            </div>
        </form>
    </div>
</div>

<?= $this->endSection() ?>

<?= $this->section('scripts') ?>
<script>
    function toggleUserRoleFields() {
        const role = document.getElementById('userRoleSelect').value;
        const ukmWrap = document.getElementById('pengurusUkmField');
        const ukmSelect = document.getElementById('userIdUkmSelect');
        const nimWrap = document.getElementById('mahasiswaNimField');

        if (role === 'pengurus') {
            ukmWrap.classList.remove('hidden');
            ukmSelect.required = true;
            nimWrap.classList.remove('hidden');
        } else if (role === 'mahasiswa') {
            ukmWrap.classList.add('hidden');
            ukmSelect.required = false;
            ukmSelect.value = '';
            nimWrap.classList.remove('hidden');
        } else {
            ukmWrap.classList.add('hidden');
            ukmSelect.required = false;
            ukmSelect.value = '';
            nimWrap.classList.add('hidden');
        }
    }

    function toggleEditUserUkm() {
        const role = document.getElementById('editUserRole').value;
        const wrap = document.getElementById('editUserUkmWrap');
        const sel = document.getElementById('editUserIdUkm');
        const isPeng = role === 'pengurus';
        wrap.classList.toggle('hidden', !isPeng);
        sel.required = isPeng;
        if (!isPeng) sel.value = '';
    }

    function openEditUserModal(data) {
        document.getElementById('editUserForm').action = '<?= site_url('users') ?>/' + data.id_user + '/update';
        document.getElementById('editUserUsername').value = data.username || '';
        document.getElementById('editUserPassword').value = '';
        document.getElementById('editUserRole').value = data.role || 'mahasiswa';
        document.getElementById('editUserActive').value = data.is_active || '1';
        document.getElementById('editUserIdUkm').value = data.id_ukm || '';
        toggleEditUserUkm();
        openModalById('editUserModal');
    }

    toggleUserRoleFields();

    <?php if (($openModal ?? '') === 'createUserModal'): ?>
        openModalById('createUserModal');
    <?php elseif (($openModal ?? '') === 'editUserModal' && ! empty($oldInput['edit_user_id'])): ?>
        openEditUserModal(<?= json_encode([
            'id_user'   => (int) $oldInput['edit_user_id'],
            'username'  => (string) ($oldInput['username'] ?? ''),
            'role'      => (string) ($oldInput['role'] ?? 'mahasiswa'),
            'id_ukm'    => (string) ($oldInput['id_ukm'] ?? ''),
            'is_active' => (string) ($oldInput['is_active'] ?? '1'),
        ]) ?>);
    <?php endif; ?>
</script>
<?= $this->endSection() ?>
