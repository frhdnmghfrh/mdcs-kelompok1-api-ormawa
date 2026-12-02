import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/api_client.dart';
import '../core/api_config.dart';
import '../core/app_theme.dart';
import '../services/auth_service.dart';
import '../widgets/api_error_view.dart';
import '../widgets/server_settings_dialog.dart';

class _SwaggerEndpointSpec {
  const _SwaggerEndpointSpec({
    required this.method,
    required this.path,
    required this.summary,
    this.requiresAuth = true,
    this.useRootUrl = false,
    this.defaultPathValue,
    this.sampleBody,
  });

  final String method;
  final String path;
  final String summary;
  final bool requiresAuth;
  final bool useRootUrl;
  final String? defaultPathValue;
  final String? sampleBody;
}

class _SwaggerGroupSpec {
  const _SwaggerGroupSpec({
    required this.name,
    required this.endpoints,
  });

  final String name;
  final List<_SwaggerEndpointSpec> endpoints;
}

class SwaggerDocsScreen extends StatefulWidget {
  const SwaggerDocsScreen({
    super.key,
    required this.authService,
  });

  final AuthService authService;

  @override
  State<SwaggerDocsScreen> createState() => _SwaggerDocsScreenState();
}

class _SwaggerDocsScreenState extends State<SwaggerDocsScreen> {
  static const _groups = <_SwaggerGroupSpec>[
    _SwaggerGroupSpec(
      name: 'Health Check',
      endpoints: [
        _SwaggerEndpointSpec(
          method: 'GET',
          path: '/',
          summary: 'Health Check server API',
          requiresAuth: false,
          useRootUrl: true,
        ),
      ],
    ),
    _SwaggerGroupSpec(
      name: 'Autentikasi',
      endpoints: [
        _SwaggerEndpointSpec(
          method: 'POST',
          path: '/auth/login',
          summary: 'Login dan ambil token JWT',
          requiresAuth: false,
          sampleBody: '{\n  "username": "admin",\n  "password": "admin12345"\n}',
        ),
        _SwaggerEndpointSpec(
          method: 'POST',
          path: '/auth/register',
          summary: 'Registrasi akun mahasiswa via NIM (sinkron API Mahasiswa)',
          requiresAuth: false,
          sampleBody:
              '{\n  "nim": "2305181001",\n  "username": "2305181001",\n  "password": "password123"\n}',
        ),
        _SwaggerEndpointSpec(
          method: 'POST',
          path: '/auth/forgot-password',
          summary: 'Reset password mandiri akun mahasiswa (Username + NIM + Kelas)',
          requiresAuth: false,
          sampleBody:
              '{\n  "username": "2405181082",\n  "nim": "2405181082",\n  "kelas": "TRPL 5B",\n  "new_password": "passwordBaru123",\n  "new_password_confirmation": "passwordBaru123"\n}',
        ),
        _SwaggerEndpointSpec(
          method: 'GET',
          path: '/me',
          summary: 'Data pengguna yang sedang login',
        ),
      ],
    ),
    _SwaggerGroupSpec(
      name: 'Pengguna (Admin)',
      endpoints: [
        _SwaggerEndpointSpec(
          method: 'GET',
          path: '/users',
          summary: 'Daftar akun pengguna (admin)',
          defaultPathValue: '/users?page=1&per_page=10',
        ),
        _SwaggerEndpointSpec(
          method: 'POST',
          path: '/users',
          summary: 'Buat akun admin, pengurus (wajib id_ukm), atau mahasiswa',
          sampleBody:
              '{\n  "username": "pengurus_baru",\n  "password": "password123",\n  "role": "pengurus",\n  "id_ukm": 15\n}',
        ),
        _SwaggerEndpointSpec(
          method: 'PUT',
          path: '/users/{id}',
          summary: 'Reset password / ubah username / status aktif akun (admin)',
          defaultPathValue: '/users/10',
          sampleBody:
              '{\n  "password": "PasswordBaru#123",\n  "is_active": 1\n}',
        ),
      ],
    ),
    _SwaggerGroupSpec(
      name: 'Data pendukung',
      endpoints: [
        _SwaggerEndpointSpec(
          method: 'GET',
          path: '/kategori',
          summary: 'Daftar kategori Ormawa',
        ),
        _SwaggerEndpointSpec(
          method: 'GET',
          path: '/jabatan',
          summary: 'Daftar jabatan',
        ),
        _SwaggerEndpointSpec(
          method: 'POST',
          path: '/jabatan',
          summary: 'Tambah jabatan dinamis / find-or-create (admin & pengurus)',
          sampleBody:
              '{\n  "nama_jabatan": "Wakil Ketua Komisi 1",\n  "is_pengurus": 1\n}',
        ),
      ],
    ),
    _SwaggerGroupSpec(
      name: 'Ormawa',
      endpoints: [
        _SwaggerEndpointSpec(
          method: 'GET',
          path: '/ukm',
          summary:
              'Daftar Ormawa (UKM, LPM, HMPS, Eksekutif, Legislatif; pagination & filter)',
          defaultPathValue: '/ukm?page=1&per_page=10',
        ),
        _SwaggerEndpointSpec(
          method: 'POST',
          path: '/ukm',
          summary: 'Tambah Ormawa (admin; 5 jenis: UKM/LPM/HMPS/Eksekutif/Legislatif)',
          sampleBody:
              '{\n  "id_kategori": 1,\n  "jenis": "HMPS",\n  "nama_ukm": "HMPS TRPL",\n  "deskripsi": "Himpunan Mahasiswa Program Studi TRPL",\n  "status": "aktif"\n}',
        ),
        _SwaggerEndpointSpec(
          method: 'GET',
          path: '/ukm/{id}',
          summary: 'Detail Ormawa',
          defaultPathValue: '/ukm/1',
        ),
        _SwaggerEndpointSpec(
          method: 'PUT',
          path: '/ukm/{id}',
          summary: 'Ubah Ormawa (wajib kirim version)',
          defaultPathValue: '/ukm/1',
          sampleBody:
              '{\n  "id_kategori": 1,\n  "jenis": "LPM",\n  "nama_ukm": "Neraca",\n  "deskripsi": "Pembaruan deskripsi",\n  "status": "aktif",\n  "version": 1\n}',
        ),
        _SwaggerEndpointSpec(
          method: 'DELETE',
          path: '/ukm/{id}',
          summary: 'Hapus Ormawa (admin, 409 jika masih punya anggota/divisi)',
          defaultPathValue: '/ukm/99',
        ),
      ],
    ),
    _SwaggerGroupSpec(
      name: 'Divisi',
      endpoints: [
        _SwaggerEndpointSpec(
          method: 'GET',
          path: '/ukm/{id}/divisi',
          summary: 'Daftar divisi pada satu Ormawa',
          defaultPathValue: '/ukm/1/divisi',
        ),
        _SwaggerEndpointSpec(
          method: 'POST',
          path: '/ukm/{id}/divisi',
          summary: 'Tambah divisi (admin / pengurus Ormawa tsb)',
          defaultPathValue: '/ukm/1/divisi',
          sampleBody: '{\n  "nama_divisi": "Humas"\n}',
        ),
        _SwaggerEndpointSpec(
          method: 'DELETE',
          path: '/divisi/{id}',
          summary: 'Hapus divisi (409 jika masih dipakai anggota)',
          defaultPathValue: '/divisi/99',
        ),
      ],
    ),
    _SwaggerGroupSpec(
      name: 'Kegiatan',
      endpoints: [
        _SwaggerEndpointSpec(
          method: 'GET',
          path: '/ukm/{id}/kegiatan',
          summary: 'Daftar kegiatan pada satu Ormawa',
          defaultPathValue: '/ukm/1/kegiatan?page=1&per_page=10',
        ),
        _SwaggerEndpointSpec(
          method: 'POST',
          path: '/ukm/{id}/kegiatan',
          summary: 'Tambah kegiatan',
          defaultPathValue: '/ukm/1/kegiatan',
          sampleBody:
              '{\n  "nama_kegiatan": "Rapat Kerja",\n  "deskripsi": "Rapat awal periode",\n  "lokasi": "Aula",\n  "tanggal_mulai": "2026-12-01 09:00:00",\n  "tanggal_selesai": "2026-12-01 12:00:00"\n}',
        ),
        _SwaggerEndpointSpec(
          method: 'PUT',
          path: '/kegiatan/{id}',
          summary: 'Ubah kegiatan (wajib kirim version)',
          defaultPathValue: '/kegiatan/1',
          sampleBody:
              '{\n  "nama_kegiatan": "Rapat Kerja Update",\n  "deskripsi": "Revisi jadwal",\n  "lokasi": "Aula Gedung N",\n  "tanggal_mulai": "2026-12-01 09:00:00",\n  "tanggal_selesai": "2026-12-01 12:00:00",\n  "version": 1\n}',
        ),
        _SwaggerEndpointSpec(
          method: 'DELETE',
          path: '/kegiatan/{id}',
          summary: 'Hapus kegiatan',
          defaultPathValue: '/kegiatan/99',
        ),
      ],
    ),
    _SwaggerGroupSpec(
      name: 'Anggota',
      endpoints: [
        _SwaggerEndpointSpec(
          method: 'GET',
          path: '/ukm/{id}/anggota',
          summary: 'Daftar anggota pada satu Ormawa',
          defaultPathValue: '/ukm/1/anggota?page=1&per_page=10',
        ),
        _SwaggerEndpointSpec(
          method: 'POST',
          path: '/ukm/{id}/anggota',
          summary:
              'Daftarkan anggota via NIM (status awal pending; dukung id_jabatan / nama_jabatan; 409 jika aktif di Ormawa lain)',
          defaultPathValue: '/ukm/1/anggota',
          sampleBody:
              '{\n  "nim": "2305181001",\n  "id_divisi": 1,\n  "nama_jabatan": "Wakil Ketua Komisi 1",\n  "is_pengurus": 1\n}',
        ),
        _SwaggerEndpointSpec(
          method: 'PUT',
          path: '/anggota/{id}',
          summary:
              'Ubah divisi/jabatan dinamis/status (pending/aktif/nonaktif/keluar/ditolak; 409 versi atau 1 Ormawa aktif)',
          defaultPathValue: '/anggota/1',
          sampleBody:
              '{\n  "id_divisi": 1,\n  "nama_jabatan": "Wakil Ketua Komisi 1",\n  "is_pengurus": 1,\n  "status": "aktif",\n  "version": 1\n}',
        ),
        _SwaggerEndpointSpec(
          method: 'DELETE',
          path: '/anggota/{id}?version=N',
          summary: 'Keluar dari Ormawa (sp_keluar_ukm)',
          defaultPathValue: '/anggota/1?version=1',
        ),
      ],
    ),
  ];

  Future<void> _changeServer() async {
    final newUrl = await showServerSettingsDialog(
      context,
      currentUrl: widget.authService.baseUrl,
    );
    if (newUrl != null) {
      await widget.authService.updateBaseUrl(newUrl);
      if (mounted) {
        setState(() {});
        showSuccessSnackBar(context, 'Server API diubah ke $newUrl');
      }
    }
  }

  Future<void> _copySwaggerUrl() async {
    final url = ApiConfig.swaggerUrlFrom(widget.authService.baseUrl);
    await Clipboard.setData(ClipboardData(text: url));
    if (mounted) {
      showSuccessSnackBar(context, 'URL Swagger disalin: $url');
    }
  }

  @override
  Widget build(BuildContext context) {
    final swaggerUrl = ApiConfig.swaggerUrlFrom(widget.authService.baseUrl);
    final hasToken =
        widget.authService.token != null && widget.authService.token!.isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Dokumentasi API (Swagger)'),
            Text(
              'Web API Ormawa TRPL Polmed · OpenAPI 3.0',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w400,
                color: AppTheme.textSecondary,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Salin link Swagger browser',
            onPressed: _copySwaggerUrl,
            icon: const Icon(Icons.copy_rounded, size: 19),
          ),
          IconButton(
            tooltip: 'Ganti Server API',
            onPressed: _changeServer,
            icon: const Icon(Icons.dns_outlined, size: 20),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          // Server & Auth info header card (matching Swagger top header)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(15),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Web API Ormawa TRPL Polmed',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.slate100,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Text(
                          'v1.0.0',
                          style: TextStyle(
                            fontSize: 11,
                            fontFamily: 'monospace',
                            fontWeight: FontWeight.w700,
                            color: AppTheme.slate700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(
                        Icons.link,
                        size: 15,
                        color: AppTheme.brand700,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          widget.authService.baseUrl,
                          style: const TextStyle(
                            fontSize: 12,
                            fontFamily: 'monospace',
                            fontWeight: FontWeight.w600,
                            color: AppTheme.brand800,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: _changeServer,
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                        ),
                        child: const Text('Ubah'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Swagger Web: $swaggerUrl',
                    style: const TextStyle(
                      fontSize: 11,
                      fontFamily: 'monospace',
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: hasToken ? AppTheme.emerald50 : AppTheme.amber50,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: hasToken
                            ? AppTheme.emerald200
                            : AppTheme.amber200,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          hasToken ? Icons.lock_outline : Icons.lock_open,
                          size: 15,
                          color: hasToken
                              ? AppTheme.emerald700
                              : AppTheme.amber700,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            hasToken
                                ? 'Authorized: Token JWT aktif (${widget.authService.user?.username} · ${widget.authService.user?.role}) otomatis dikirim.'
                                : 'Belum login: hanya endpoint publik yang bisa dijalankan.',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: hasToken
                                  ? AppTheme.emerald700
                                  : AppTheme.amber800,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          ..._groups.map(
            (group) => Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: _SwaggerGroupCard(
                group: group,
                apiClient: widget.authService.apiClient,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SwaggerGroupCard extends StatelessWidget {
  const _SwaggerGroupCard({
    required this.group,
    required this.apiClient,
  });

  final _SwaggerGroupSpec group;
  final ApiClient apiClient;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 2, 4, 8),
          child: Text(
            group.name,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: AppTheme.textPrimary,
            ),
          ),
        ),
        ...group.endpoints.map(
          (ep) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _SwaggerEndpointTile(
              spec: ep,
              apiClient: apiClient,
            ),
          ),
        ),
      ],
    );
  }
}

class _SwaggerEndpointTile extends StatefulWidget {
  const _SwaggerEndpointTile({
    required this.spec,
    required this.apiClient,
  });

  final _SwaggerEndpointSpec spec;
  final ApiClient apiClient;

  @override
  State<_SwaggerEndpointTile> createState() => _SwaggerEndpointTileState();
}

class _SwaggerEndpointTileState extends State<_SwaggerEndpointTile> {
  late final TextEditingController _pathController;
  late final TextEditingController _bodyController;

  bool _expanded = false;
  bool _executing = false;
  String? _jsonError;
  RawApiResult? _result;

  @override
  void initState() {
    super.initState();
    _pathController = TextEditingController(
      text: widget.spec.defaultPathValue ?? widget.spec.path,
    );
    _bodyController = TextEditingController(
      text: widget.spec.sampleBody ?? '',
    );
  }

  @override
  void dispose() {
    _pathController.dispose();
    _bodyController.dispose();
    super.dispose();
  }

  Color get _methodColor => switch (widget.spec.method) {
        'GET' => const Color(0xFF2563EB),
        'POST' => const Color(0xFF16A34A),
        'PUT' => const Color(0xFFD97706),
        'DELETE' => const Color(0xFFDC2626),
        _ => AppTheme.slate600,
      };

  Color get _methodBg => switch (widget.spec.method) {
        'GET' => const Color(0xFFEFF6FF),
        'POST' => const Color(0xFFF0FDF4),
        'PUT' => const Color(0xFFFFFBEB),
        'DELETE' => const Color(0xFFFEF2F2),
        _ => AppTheme.slate100,
      };

  bool get _hasBody =>
      widget.spec.method == 'POST' || widget.spec.method == 'PUT';

  Future<void> _execute() async {
    dynamic payload;
    if (_hasBody && _bodyController.text.trim().isNotEmpty) {
      try {
        payload = jsonDecode(_bodyController.text);
      } catch (e) {
        setState(() => _jsonError = 'Format JSON tidak valid: $e');
        return;
      }
    }

    setState(() {
      _executing = true;
      _jsonError = null;
    });

    final res = await widget.apiClient.executeRaw(
      method: widget.spec.method,
      path: _pathController.text.trim(),
      useRootUrl: widget.spec.useRootUrl,
      data: payload,
    );

    if (!mounted) return;
    setState(() {
      _result = res;
      _executing = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final accent = _methodColor;

    return Container(
      decoration: BoxDecoration(
        color: _methodBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: accent.withValues(alpha: 0.45)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () => setState(() => _expanded = !_expanded),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              child: Row(
                children: [
                  Container(
                    width: 64,
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: accent,
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: Text(
                      widget.spec.method,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.3,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.spec.path,
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          widget.spec.summary,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: AppTheme.slate600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (widget.spec.requiresAuth)
                    const Padding(
                      padding: EdgeInsets.only(right: 4),
                      child: Icon(
                        Icons.lock_outline,
                        size: 16,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  Icon(
                    _expanded ? Icons.expand_less : Icons.expand_more,
                    color: AppTheme.slate600,
                  ),
                ],
              ),
            ),
          ),
          if (_expanded)
            Container(
              color: Colors.white,
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Endpoint Path / Query',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.slate700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _pathController,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 12.5,
                    ),
                    decoration: const InputDecoration(isDense: true),
                  ),
                  if (_hasBody) ...[
                    const SizedBox(height: 12),
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Request body (application/json)',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.slate700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _bodyController,
                      maxLines: 7,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 12,
                      ),
                      decoration: InputDecoration(
                        isDense: true,
                        errorText: _jsonError,
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  // Swagger Blue Execute Button (matching screenshot!)
                  FilledButton(
                    onPressed: _executing ? null : _execute,
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF4990E2),
                      foregroundColor: Colors.white,
                      minimumSize: const Size(0, 40),
                    ),
                    child: _executing
                        ? const SizedBox(
                            width: 17,
                            height: 17,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text('Execute'),
                  ),
                  if (_result != null) ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: (_result!.statusCode ?? 0) >= 200 &&
                                    (_result!.statusCode ?? 0) < 300
                                ? AppTheme.emerald50
                                : AppTheme.rose50,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: (_result!.statusCode ?? 0) >= 200 &&
                                      (_result!.statusCode ?? 0) < 300
                                  ? AppTheme.emerald200
                                  : AppTheme.rose200,
                            ),
                          ),
                          child: Text(
                            'HTTP ${_result!.statusCode ?? 'ERR'}',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontFamily: 'monospace',
                              fontWeight: FontWeight.w800,
                              color: (_result!.statusCode ?? 0) >= 200 &&
                                      (_result!.statusCode ?? 0) < 300
                                  ? AppTheme.emerald700
                                  : AppTheme.rose700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${_result!.elapsedMs} ms',
                          style: const TextStyle(
                            fontSize: 11,
                            fontFamily: 'monospace',
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppTheme.darkBg,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: SelectableText(
                        _result!.bodyText,
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 11.5,
                          color: Color(0xFFE2E8F0),
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}
