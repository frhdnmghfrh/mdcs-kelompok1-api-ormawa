import 'dart:async';

import 'package:flutter/material.dart';

import '../core/api_exception.dart';
import '../core/app_theme.dart';
import '../models/pagination_meta.dart';
import '../models/ukm_model.dart';
import '../models/user_account_model.dart';
import '../services/ormawa_repository.dart';
import '../widgets/api_error_view.dart';
import '../widgets/pagination_bar.dart';
import '../widgets/status_badge.dart';
import 'dialogs/user_account_dialogs.dart';

class UsersScreen extends StatefulWidget {
  const UsersScreen({
    super.key,
    required this.repository,
  });

  final OrmawaRepository repository;

  @override
  State<UsersScreen> createState() => _UsersScreenState();
}

class _UsersScreenState extends State<UsersScreen> {
  final _searchController = TextEditingController();
  Timer? _debounce;

  List<UserAccountModel> _users = const [];
  PaginationMeta _meta = const PaginationMeta(
    page: 1,
    perPage: 10,
    total: 0,
    totalPages: 0,
  );
  int _page = 1;
  String? _roleFilter;
  bool _loading = true;
  ApiException? _error;

  @override
  void initState() {
    super.initState();
    _loadUsers();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadUsers({int? targetPage}) async {
    final page = targetPage ?? _page;
    setState(() {
      _loading = true;
      _error = null;
      _page = page;
    });
    try {
      final result = await widget.repository.getUsersList(
        page: page,
        perPage: 10,
        role: _roleFilter,
        search: _searchController.text.trim(),
      );
      if (!mounted) return;
      setState(() {
        _users = result.items;
        _meta = result.meta;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  Future<void> _openCreateUser() async {
    final created = await showDialog<CreatedCredentialsResult>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _CreateUserDialog(repository: widget.repository),
    );
    if (created != null && mounted) {
      await _loadUsers(targetPage: 1);
      if (!mounted) return;
      await showCreatedCredentialsDialog(context, result: created);
    }
  }

  Future<void> _openUserDetail(UserAccountModel user) {
    return showUserDetailDialog(
      context,
      user: user,
      repository: widget.repository,
      onUpdated: () => _loadUsers(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Kelola Pengguna'),
            Text(
              'Manajemen akun Admin, Pengurus & Mahasiswa (/api/v1/users)',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w400,
                color: AppTheme.textSecondary,
              ),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: OutlinedButton.icon(
              onPressed: _loading ? null : () => _loadUsers(),
              icon: const Icon(Icons.refresh, size: 15),
              label: const Text('Muat Ulang', style: TextStyle(fontSize: 12)),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 34),
                padding: const EdgeInsets.symmetric(horizontal: 10),
              ),
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => _loadUsers(),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(15),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Daftar Akun Pengguna',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.textPrimary,
                                ),
                              ),
                              Text(
                                'Total: ${_meta.total} akun terdaftar',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppTheme.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        FilledButton.icon(
                          onPressed: _openCreateUser,
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 38),
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                          ),
                          icon: const Icon(Icons.person_add_alt_1, size: 16),
                          label: const Text(
                            'Buat Akun',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _searchController,
                      onChanged: (_) {
                        _debounce?.cancel();
                        _debounce = Timer(
                          const Duration(milliseconds: 350),
                          () => _loadUsers(targetPage: 1),
                        );
                      },
                      decoration: InputDecoration(
                        hintText: 'Cari username...',
                        prefixIcon: const Icon(
                          Icons.search,
                          size: 19,
                          color: AppTheme.textMuted,
                        ),
                        isDense: true,
                        suffixIcon: _searchController.text.isNotEmpty
                            ? IconButton(
                                onPressed: () {
                                  _searchController.clear();
                                  _loadUsers(targetPage: 1);
                                },
                                icon: const Icon(Icons.clear, size: 18),
                              )
                            : null,
                      ),
                    ),
                    const SizedBox(height: 10),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final entry in const [
                            (null, 'Semua Role'),
                            ('admin', 'Admin'),
                            ('pengurus', 'Pengurus'),
                            ('mahasiswa', 'Mahasiswa'),
                          ]) ...[
                            FilterChip(
                              label: Text(entry.$2),
                              selected: _roleFilter == entry.$1,
                              visualDensity: VisualDensity.compact,
                              onSelected: (_) {
                                setState(() => _roleFilter = entry.$1);
                                _loadUsers(targetPage: 1);
                              },
                            ),
                            const SizedBox(width: 6),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            if (_loading && _users.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 56),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_error != null && _users.isEmpty)
              ApiErrorView(
                message: _error!.message,
                statusCode: _error!.statusCode,
                onRetry: _loadUsers,
              )
            else if (_users.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: Text(
                    'Belum ada pengguna sesuai filter.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppTheme.textSecondary),
                  ),
                ),
              )
            else ...[
              if (_loading) ...[
                const LinearProgressIndicator(),
                const SizedBox(height: 10),
              ],
              ..._users.map(
                (u) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Card(
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => _openUserDetail(u),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                CircleAvatar(
                                  radius: 18,
                                  backgroundColor: AppTheme.textPrimary,
                                  child: Text(
                                    u.username.length >= 2
                                        ? u.username
                                            .substring(0, 2)
                                            .toUpperCase()
                                        : u.username.toUpperCase(),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        u.namaMahasiswa ?? u.username,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 14.5,
                                          color: AppTheme.textPrimary,
                                        ),
                                      ),
                                      Text(
                                        '@${u.username} · ID #${u.idUser}${u.lastLoginAt != null ? ' · Login: ${u.lastLoginAt}' : ''}',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontFamily: 'monospace',
                                          color: AppTheme.textMuted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                StatusBadge.status(
                                  u.isActive ? 'aktif' : 'nonaktif',
                                ),
                              ],
                            ),
                            const SizedBox(height: 9),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Expanded(
                                  child: Wrap(
                                    spacing: 6,
                                    runSpacing: 6,
                                    children: [
                                      StatusBadge.role(u.role),
                                      if (u.namaUkm != null)
                                        StatusBadge(
                                          label: u.namaUkm!,
                                          color: AppTheme.brand800,
                                          backgroundColor: AppTheme.brand50,
                                          borderColor: AppTheme.brand200,
                                          icon: Icons.apartment_outlined,
                                        ),
                                      if (u.nim != null)
                                        StatusBadge(
                                          label: 'NIM ${u.nim}',
                                          color: AppTheme.slate700,
                                          backgroundColor: AppTheme.slate100,
                                          borderColor: Colors.transparent,
                                          monospace: true,
                                        ),
                                      if (u.kelas != null)
                                        StatusBadge(
                                          label: u.kelas!,
                                          color: AppTheme.sky800,
                                          backgroundColor: AppTheme.sky50,
                                          borderColor: AppTheme.sky200,
                                        ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                OutlinedButton.icon(
                                  onPressed: () => _openUserDetail(u),
                                  style: OutlinedButton.styleFrom(
                                    minimumSize: const Size(0, 32),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                    ),
                                    visualDensity: VisualDensity.compact,
                                  ),
                                  icon: const Icon(
                                    Icons.visibility_outlined,
                                    size: 14,
                                  ),
                                  label: const Text(
                                    'Detail',
                                    style: TextStyle(fontSize: 11.5),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              PaginationBar(
                meta: _meta,
                isLoading: _loading,
                onPageChanged: (p) => _loadUsers(targetPage: p),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _CreateUserDialog extends StatefulWidget {
  const _CreateUserDialog({required this.repository});

  final OrmawaRepository repository;

  @override
  State<_CreateUserDialog> createState() => _CreateUserDialogState();
}

class _CreateUserDialogState extends State<_CreateUserDialog> {
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _nimController = TextEditingController();
  final _namaController = TextEditingController();
  final _kelasController = TextEditingController();

  String _role = 'pengurus';
  int? _selectedUkmId;
  List<UkmModel> _ukmList = const [];
  bool _loadingUkm = true;
  bool _submitting = false;
  bool _obscurePassword = true;
  String? _bannerError;
  Map<String, String> _fieldErrors = const {};

  @override
  void initState() {
    super.initState();
    _loadUkmOptions();
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    _nimController.dispose();
    _namaController.dispose();
    _kelasController.dispose();
    super.dispose();
  }

  Future<void> _loadUkmOptions() async {
    try {
      final res = await widget.repository.getUkmList(page: 1, perPage: 100);
      if (!mounted) return;
      setState(() {
        _ukmList = res.items;
        _selectedUkmId = res.items.isNotEmpty ? res.items.first.idUkm : null;
        _loadingUkm = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _bannerError = e.message;
        _loadingUkm = false;
      });
    }
  }

  Future<void> _submit() async {
    setState(() {
      _submitting = true;
      _bannerError = null;
      _fieldErrors = const {};
    });
    try {
      final plainPassword = _passwordController.text;
      final created = await widget.repository.createUser(
        username: _usernameController.text,
        password: plainPassword,
        role: _role,
        idUkm: _role == 'pengurus' ? _selectedUkmId : null,
        nim: _role == 'mahasiswa' ? _nimController.text : null,
        nama: _role == 'mahasiswa' ? _namaController.text : null,
        kelas: _role == 'mahasiswa' ? _kelasController.text : null,
      );
      if (!mounted) return;
      Navigator.of(context).pop(
        CreatedCredentialsResult(
          account: created,
          plainPassword: plainPassword,
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _bannerError = e.message;
        _fieldErrors = e.fieldErrors;
        _submitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text(
        'Buat Akun Pengguna Baru',
        style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800),
      ),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_bannerError != null) ...[
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppTheme.rose50,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppTheme.rose200),
                  ),
                  child: Text(
                    _bannerError!,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppTheme.rose700,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              DropdownButtonFormField<String>(
                key: ValueKey('role_$_role'),
                initialValue: _role,
                decoration: InputDecoration(
                  labelText: 'Role Akun *',
                  errorText: _fieldErrors['role'],
                ),
                items: const [
                  DropdownMenuItem(
                    value: 'pengurus',
                    child: Text('Pengurus Ormawa'),
                  ),
                  DropdownMenuItem(
                    value: 'mahasiswa',
                    child: Text('Mahasiswa'),
                  ),
                  DropdownMenuItem(
                    value: 'admin',
                    child: Text('Administrator'),
                  ),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _role = value);
                },
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _usernameController,
                decoration: InputDecoration(
                  labelText: 'Username *',
                  hintText: 'Minimal 3 karakter (tanpa spasi)',
                  errorText: _fieldErrors['username'],
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _passwordController,
                obscureText: _obscurePassword,
                decoration: InputDecoration(
                  labelText: 'Password *',
                  hintText: 'Minimal 6 karakter',
                  errorText: _fieldErrors['password'],
                  suffixIcon: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Acak password',
                        onPressed: () {
                          _passwordController.text =
                              generateQuickPassword(prefix: _role);
                          setState(() => _obscurePassword = false);
                        },
                        icon: const Icon(Icons.casino_outlined, size: 19),
                      ),
                      IconButton(
                        onPressed: () => setState(
                          () => _obscurePassword = !_obscurePassword,
                        ),
                        icon: Icon(
                          _obscurePassword
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          size: 19,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (_role == 'pengurus') ...[
                const SizedBox(height: 12),
                if (_loadingUkm)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 10),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else
                  DropdownButtonFormField<int>(
                    key: ValueKey('ukm_${_selectedUkmId}_${_ukmList.length}'),
                    initialValue: _selectedUkmId,
                    decoration: InputDecoration(
                      labelText: 'Organisasi yang Dikelola *',
                      errorText: _fieldErrors['id_ukm'],
                    ),
                    items: _ukmList
                        .map(
                          (u) => DropdownMenuItem<int>(
                            value: u.idUkm,
                            child: Text('${u.jenis} · ${u.namaUkm}'),
                          ),
                        )
                        .toList(),
                    onChanged: (value) =>
                        setState(() => _selectedUkmId = value),
                  ),
              ],
              if (_role == 'mahasiswa') ...[
                const SizedBox(height: 12),
                TextField(
                  controller: _nimController,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: 'NIM (opsional, sinkron API Mahasiswa)',
                    errorText: _fieldErrors['nim'],
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _namaController,
                  decoration: InputDecoration(
                    labelText: 'Nama Fallback (opsional)',
                    errorText: _fieldErrors['nama'],
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _kelasController,
                  decoration: InputDecoration(
                    labelText: 'Kelas Fallback (opsional)',
                    errorText: _fieldErrors['kelas'],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: _submitting ? null : _submit,
          child: _submitting
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Text('Simpan Akun'),
        ),
      ],
    );
  }
}
