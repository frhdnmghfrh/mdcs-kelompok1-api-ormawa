import 'dart:async';

import 'package:flutter/material.dart';

import '../core/api_exception.dart';
import '../core/app_theme.dart';
import '../models/anggota_model.dart';
import '../models/divisi_model.dart';
import '../models/kegiatan_model.dart';
import '../models/pagination_meta.dart';
import '../models/ukm_model.dart';
import '../models/user_session.dart';
import '../services/auth_service.dart';
import '../services/ormawa_repository.dart';
import '../widgets/api_error_view.dart';
import '../widgets/pagination_bar.dart';
import '../widgets/status_badge.dart';
import 'dialogs/anggota_form_dialog.dart';
import 'dialogs/dialog_result.dart';
import 'dialogs/divisi_form_dialog.dart';
import 'dialogs/kegiatan_form_dialog.dart';
import 'dialogs/ukm_form_dialog.dart';

class UkmDetailScreen extends StatefulWidget {
  const UkmDetailScreen({
    super.key,
    required this.ukmId,
    required this.authService,
    required this.repository,
    this.initialUkm,
  });

  final int ukmId;
  final UkmModel? initialUkm;
  final AuthService authService;
  final OrmawaRepository repository;

  @override
  State<UkmDetailScreen> createState() => _UkmDetailScreenState();
}

class _UkmDetailScreenState extends State<UkmDetailScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  // Detail UKM state
  UkmModel? _ukm;
  bool _loadingDetail = true;
  ApiException? _detailError;
  bool _dirty = false;

  // Divisi state
  List<DivisiModel> _divisiList = const [];
  bool _loadingDivisi = true;
  ApiException? _divisiError;

  // Kegiatan state
  final _kegiatanSearchController = TextEditingController();
  Timer? _kegiatanDebounce;
  List<KegiatanModel> _kegiatanList = const [];
  PaginationMeta _kegiatanMeta = const PaginationMeta(
    page: 1,
    perPage: 10,
    total: 0,
    totalPages: 0,
  );
  int _kegiatanPage = 1;
  bool _loadingKegiatan = true;
  ApiException? _kegiatanError;

  // Anggota state
  final _anggotaSearchController = TextEditingController();
  Timer? _anggotaDebounce;
  List<AnggotaModel> _anggotaList = const [];
  PaginationMeta _anggotaMeta = const PaginationMeta(
    page: 1,
    perPage: 10,
    total: 0,
    totalPages: 0,
  );
  int _anggotaPage = 1;
  String? _anggotaStatusFilter;
  int? _anggotaDivisiFilter;
  bool _loadingAnggota = true;
  ApiException? _anggotaError;

  UserProfile? get _user => widget.authService.user;
  bool get _canManage => _user?.canManageUkm(widget.ukmId) ?? false;
  bool get _isAdmin => _user?.isAdmin ?? false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _ukm = widget.initialUkm;
    _loadAll();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _kegiatanDebounce?.cancel();
    _anggotaDebounce?.cancel();
    _kegiatanSearchController.dispose();
    _anggotaSearchController.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    await Future.wait([
      _loadDetail(),
      _loadDivisi(),
      _loadKegiatan(targetPage: 1),
      _loadAnggota(targetPage: 1),
    ]);
  }

  Future<void> _loadDetail() async {
    setState(() {
      _loadingDetail = true;
      _detailError = null;
    });
    try {
      final detail = await widget.repository.getUkmDetail(widget.ukmId);
      if (!mounted) return;
      setState(() {
        _ukm = detail;
        _loadingDetail = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _detailError = e;
        _loadingDetail = false;
      });
    }
  }

  Future<void> _loadDivisi() async {
    setState(() {
      _loadingDivisi = true;
      _divisiError = null;
    });
    try {
      final list = await widget.repository.getDivisiList(widget.ukmId);
      if (!mounted) return;
      final validIds = list.map((e) => e.idDivisi).toSet();
      setState(() {
        _divisiList = list;
        if (_anggotaDivisiFilter != null &&
            !validIds.contains(_anggotaDivisiFilter)) {
          _anggotaDivisiFilter = null;
        }
        _loadingDivisi = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _divisiError = e;
        _loadingDivisi = false;
      });
    }
  }

  Future<void> _loadKegiatan({int? targetPage}) async {
    final page = targetPage ?? _kegiatanPage;
    setState(() {
      _loadingKegiatan = true;
      _kegiatanError = null;
      _kegiatanPage = page;
    });
    try {
      final result = await widget.repository.getKegiatanList(
        idUkm: widget.ukmId,
        page: page,
        perPage: 10,
        query: _kegiatanSearchController.text.trim(),
      );
      if (!mounted) return;
      setState(() {
        _kegiatanList = result.items;
        _kegiatanMeta = result.meta;
        _loadingKegiatan = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _kegiatanError = e;
        _loadingKegiatan = false;
      });
    }
  }

  Future<void> _loadAnggota({int? targetPage}) async {
    final page = targetPage ?? _anggotaPage;
    setState(() {
      _loadingAnggota = true;
      _anggotaError = null;
      _anggotaPage = page;
    });
    try {
      final result = await widget.repository.getAnggotaList(
        idUkm: widget.ukmId,
        page: page,
        perPage: 10,
        status: _anggotaStatusFilter,
        idDivisi: _anggotaDivisiFilter,
        query: _anggotaSearchController.text.trim(),
      );
      if (!mounted) return;
      setState(() {
        _anggotaList = result.items;
        _anggotaMeta = result.meta;
        _loadingAnggota = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _anggotaError = e;
        _loadingAnggota = false;
      });
    }
  }

  // --- UKM Actions ---

  Future<void> _editUkm() async {
    final ukm = _ukm;
    if (ukm == null) return;
    final outcome = await showUkmFormDialog(
      context,
      repository: widget.repository,
      isAdmin: _isAdmin,
      existing: ukm,
    );
    if (!mounted) return;
    if (outcome == FormDialogResult.saved) {
      _dirty = true;
      showSuccessSnackBar(context, 'Data UKM berhasil diperbarui.');
      await _loadDetail();
    } else if (outcome == FormDialogResult.reloadNeeded) {
      await _loadDetail();
    }
  }

  Future<void> _deleteUkm() async {
    final ukm = _ukm;
    if (ukm == null) return;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus UKM / LPM?'),
        content: Text(
          'Hapus "${ukm.namaUkm}"? Penghapusan akan ditolak (409) oleh API jika masih memiliki divisi atau anggota.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFB91C1C),
            ),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;

    try {
      final msg = await widget.repository.deleteUkm(ukm.idUkm);
      if (!mounted) return;
      showSuccessSnackBar(context, msg);
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      showErrorSnackBar(context, e);
    }
  }

  // --- Divisi Actions ---

  Future<void> _createDivisi() async {
    final outcome = await showDivisiFormDialog(
      context,
      repository: widget.repository,
      idUkm: widget.ukmId,
    );
    if (outcome == FormDialogResult.saved && mounted) {
      _dirty = true;
      showSuccessSnackBar(context, 'Divisi berhasil ditambahkan.');
      await _loadDivisi();
    }
  }

  Future<void> _deleteDivisi(DivisiModel divisi) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus Divisi?'),
        content: Text(
          'Hapus divisi "${divisi.namaDivisi}"? Akan ditolak (409) jika masih dipakai oleh anggota.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFB91C1C),
            ),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;

    try {
      final msg = await widget.repository.deleteDivisi(divisi.idDivisi);
      if (!mounted) return;
      _dirty = true;
      showSuccessSnackBar(context, msg);
      await _loadDivisi();
    } on ApiException catch (e) {
      if (!mounted) return;
      showErrorSnackBar(context, e);
    }
  }

  // --- Kegiatan Actions ---

  Future<void> _openKegiatanForm({KegiatanModel? existing}) async {
    final outcome = await showKegiatanFormDialog(
      context,
      repository: widget.repository,
      idUkm: widget.ukmId,
      existing: existing,
    );
    if (!mounted) return;
    if (outcome == FormDialogResult.saved) {
      _dirty = true;
      showSuccessSnackBar(
        context,
        existing == null
            ? 'Kegiatan berhasil ditambahkan.'
            : 'Kegiatan berhasil diperbarui.',
      );
      await _loadKegiatan();
    } else if (outcome == FormDialogResult.reloadNeeded) {
      await _loadKegiatan();
    }
  }

  Future<void> _deleteKegiatan(KegiatanModel item) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus Kegiatan?'),
        content: Text('Yakin ingin menghapus kegiatan "${item.namaKegiatan}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFB91C1C),
            ),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;

    try {
      final msg = await widget.repository.deleteKegiatan(item.idKegiatan);
      if (!mounted) return;
      _dirty = true;
      showSuccessSnackBar(context, msg);
      await _loadKegiatan();
    } on ApiException catch (e) {
      if (!mounted) return;
      showErrorSnackBar(context, e);
    }
  }

  // --- Anggota Actions ---

  Future<void> _editAnggota(AnggotaModel anggota) async {
    final outcome = await showAnggotaFormDialog(
      context,
      repository: widget.repository,
      anggota: anggota,
      divisiList: _divisiList,
    );
    if (!mounted) return;
    if (outcome == FormDialogResult.saved) {
      _dirty = true;
      showSuccessSnackBar(context, 'Data keanggotaan berhasil diperbarui.');
      await _loadAnggota();
    } else if (outcome == FormDialogResult.reloadNeeded) {
      await _loadAnggota();
    }
  }

  Future<void> _leaveUkm(AnggotaModel anggota, {required bool isSelf}) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(isSelf ? 'Keluar dari UKM?' : 'Keluarkan Anggota?'),
        content: Text(
          isSelf
              ? 'Status keanggotaan Anda di "${_ukm?.namaUkm ?? 'UKM ini'}" akan berubah menjadi keluar. Riwayat keanggotaan tetap tersimpan.'
              : 'Status keanggotaan "${anggota.nama}" (${anggota.nim}) akan diubah menjadi keluar (version v${anggota.version}).',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFB91C1C),
            ),
            child: Text(isSelf ? 'Ya, Keluar' : 'Keluarkan'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;

    try {
      final msg = await widget.repository.leaveUkm(
        idKeanggotaan: anggota.idKeanggotaan,
        version: anggota.version,
      );
      if (!mounted) return;
      _dirty = true;
      showSuccessSnackBar(context, msg);
      await _loadAnggota();
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.isConflict) {
        final reload = await showConflictReloadDialog(context, error: e);
        if (reload && mounted) {
          await _loadAnggota();
        }
      } else {
        showErrorSnackBar(context, e);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = _ukm?.namaUkm ?? 'Detail UKM #${widget.ukmId}';

    return PopScope<bool>(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          Navigator.of(context).pop(_dirty);
        }
      },
      child: Scaffold(
        appBar: AppBar(
          flexibleSpace: Container(
            decoration: const BoxDecoration(gradient: AppTheme.heroGradient),
          ),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => Navigator.of(context).pop(_dirty),
          ),
          title: Text(title, overflow: TextOverflow.ellipsis),
          actions: [
            IconButton(
              tooltip: 'Muat ulang semua tab',
              onPressed: _loadAll,
              icon: const Icon(Icons.refresh),
            ),
          ],
          bottom: TabBar(
            controller: _tabController,
            isScrollable: false,
            tabs: const [
              Tab(text: 'Ringkasan'),
              Tab(text: 'Divisi'),
              Tab(text: 'Kegiatan'),
              Tab(text: 'Anggota'),
            ],
          ),
        ),
        body: TabBarView(
          controller: _tabController,
          children: [
            _buildRingkasanTab(),
            _buildDivisiTab(),
            _buildKegiatanTab(),
            _buildAnggotaTab(),
          ],
        ),
      ),
    );
  }

  // ==================== TAB 1: RINGKASAN ====================
  Widget _buildRingkasanTab() {
    if (_loadingDetail && _ukm == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_detailError != null && _ukm == null) {
      return ApiErrorView(
        message: _detailError!.message,
        statusCode: _detailError!.statusCode,
        onRetry: _loadDetail,
      );
    }
    final ukm = _ukm!;
    return RefreshIndicator(
      onRefresh: _loadDetail,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_loadingDetail) const LinearProgressIndicator(),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          ukm.namaUkm,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                      ),
                      StatusBadge.version(ukm.version),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      StatusBadge.jenis(ukm.jenis),
                      StatusBadge.status(ukm.status),
                      if (ukm.namaKategori != null)
                        StatusBadge(
                          label: ukm.namaKategori!,
                          color: const Color(0xFF334155),
                          icon: Icons.category_outlined,
                        ),
                    ],
                  ),
                  const Divider(height: 28),
                  const Text(
                    'Deskripsi',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF334155),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    (ukm.deskripsi == null || ukm.deskripsi!.isEmpty)
                        ? 'Belum ada deskripsi untuk organisasi ini.'
                        : ukm.deskripsi!,
                    style: const TextStyle(
                      fontSize: 14,
                      height: 1.5,
                      color: Color(0xFF334155),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          if (_canManage)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Pengelolaan UKM',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14.5,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _isAdmin
                          ? 'Anda login sebagai Admin (dapat mengubah seluruh data dan menghapus UKM).'
                          : 'Anda login sebagai Pengurus UKM ini (dapat mengubah deskripsi dengan optimistic locking).',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: Colors.black54,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        FilledButton.icon(
                          onPressed: _editUkm,
                          icon: const Icon(Icons.edit_outlined),
                          label: Text(
                            _isAdmin ? 'Edit UKM' : 'Edit Deskripsi',
                          ),
                        ),
                        if (_isAdmin)
                          OutlinedButton.icon(
                            onPressed: _deleteUkm,
                            icon: const Icon(
                              Icons.delete_outline,
                              color: Color(0xFFB91C1C),
                            ),
                            label: const Text(
                              'Hapus UKM',
                              style: TextStyle(color: Color(0xFFB91C1C)),
                            ),
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(color: Color(0xFFFCA5A5)),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ==================== TAB 2: DIVISI ====================
  Widget _buildDivisiTab() {
    if (_loadingDivisi && _divisiList.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_divisiError != null && _divisiList.isEmpty) {
      return ApiErrorView(
        message: _divisiError!.message,
        statusCode: _divisiError!.statusCode,
        onRetry: _loadDivisi,
      );
    }

    return RefreshIndicator(
      onRefresh: _loadDivisi,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_canManage) ...[
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.icon(
                onPressed: _createDivisi,
                icon: const Icon(Icons.add),
                label: const Text('Tambah Divisi'),
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (_divisiList.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 64),
              child: Column(
                children: [
                  Icon(
                    Icons.account_tree_outlined,
                    size: 48,
                    color: Color(0xFF94A3B8),
                  ),
                  SizedBox(height: 10),
                  Text(
                    'Belum ada divisi pada UKM ini',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            )
          else
            ..._divisiList.map(
              (divisi) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Card(
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: Theme.of(context)
                          .colorScheme
                          .primary
                          .withValues(alpha: 0.1),
                      child: Icon(
                        Icons.account_tree_outlined,
                        color: Theme.of(context).colorScheme.primary,
                        size: 20,
                      ),
                    ),
                    title: Text(
                      divisi.namaDivisi,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text('ID Divisi #${divisi.idDivisi}'),
                    trailing: _canManage
                        ? IconButton(
                            tooltip: 'Hapus divisi',
                            onPressed: () => _deleteDivisi(divisi),
                            icon: const Icon(
                              Icons.delete_outline,
                              color: Color(0xFFB91C1C),
                            ),
                          )
                        : null,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ==================== TAB 3: KEGIATAN ====================
  Widget _buildKegiatanTab() {
    return Column(
      children: [
        Container(
          color: Colors.white,
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _kegiatanSearchController,
                  onChanged: (_) {
                    _kegiatanDebounce?.cancel();
                    _kegiatanDebounce = Timer(
                      const Duration(milliseconds: 350),
                      () => _loadKegiatan(targetPage: 1),
                    );
                  },
                  decoration: InputDecoration(
                    hintText: 'Cari nama kegiatan...',
                    prefixIcon: const Icon(Icons.search),
                    isDense: true,
                    suffixIcon: _kegiatanSearchController.text.isNotEmpty
                        ? IconButton(
                            onPressed: () {
                              _kegiatanSearchController.clear();
                              _loadKegiatan(targetPage: 1);
                            },
                            icon: const Icon(Icons.clear),
                          )
                        : null,
                  ),
                ),
              ),
              if (_canManage) ...[
                const SizedBox(width: 8),
                FilledButton.icon(
                  onPressed: () => _openKegiatanForm(),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Tambah'),
                ),
              ],
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(child: _buildKegiatanBody()),
      ],
    );
  }

  Widget _buildKegiatanBody() {
    if (_loadingKegiatan && _kegiatanList.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_kegiatanError != null && _kegiatanList.isEmpty) {
      return ApiErrorView(
        message: _kegiatanError!.message,
        statusCode: _kegiatanError!.statusCode,
        onRetry: _loadKegiatan,
      );
    }
    if (_kegiatanList.isEmpty) {
      return RefreshIndicator(
        onRefresh: () => _loadKegiatan(targetPage: 1),
        child: ListView(
          children: const [
            SizedBox(height: 70),
            Icon(Icons.event_busy_outlined, size: 48, color: Color(0xFF94A3B8)),
            SizedBox(height: 10),
            Text(
              'Belum ada kegiatan',
              textAlign: TextAlign.center,
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => _loadKegiatan(),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_loadingKegiatan) const LinearProgressIndicator(),
          ..._kegiatanList.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(15),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              item.namaKegiatan,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 15.5,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          StatusBadge.version(item.version),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          const Icon(
                            Icons.schedule,
                            size: 15,
                            color: Color(0xFF64748B),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              '${item.tanggalMulai}  →  ${item.tanggalSelesai}',
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: Color(0xFF475569),
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (item.lokasi != null && item.lokasi!.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            const Icon(
                              Icons.place_outlined,
                              size: 15,
                              color: Color(0xFF64748B),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                item.lokasi!,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: Color(0xFF475569),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                      if (item.deskripsi != null &&
                          item.deskripsi!.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          item.deskripsi!,
                          style: const TextStyle(
                            fontSize: 13,
                            color: Color(0xFF334155),
                          ),
                        ),
                      ],
                      if (_canManage) ...[
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            TextButton.icon(
                              onPressed: () =>
                                  _openKegiatanForm(existing: item),
                              icon: const Icon(Icons.edit_outlined, size: 17),
                              label: const Text('Edit'),
                            ),
                            const SizedBox(width: 6),
                            TextButton.icon(
                              onPressed: () => _deleteKegiatan(item),
                              icon: const Icon(
                                Icons.delete_outline,
                                size: 17,
                                color: Color(0xFFB91C1C),
                              ),
                              label: const Text(
                                'Hapus',
                                style: TextStyle(color: Color(0xFFB91C1C)),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
          PaginationBar(
            meta: _kegiatanMeta,
            isLoading: _loadingKegiatan,
            onPageChanged: (page) => _loadKegiatan(targetPage: page),
          ),
        ],
      ),
    );
  }

  // ==================== TAB 4: ANGGOTA ====================
  Widget _buildAnggotaTab() {
    return Column(
      children: [
        Container(
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          child: Column(
            children: [
              TextField(
                controller: _anggotaSearchController,
                onChanged: (_) {
                  _anggotaDebounce?.cancel();
                  _anggotaDebounce = Timer(
                    const Duration(milliseconds: 350),
                    () => _loadAnggota(targetPage: 1),
                  );
                },
                decoration: InputDecoration(
                  hintText: 'Cari nama anggota...',
                  prefixIcon: const Icon(Icons.search),
                  isDense: true,
                  suffixIcon: _anggotaSearchController.text.isNotEmpty
                      ? IconButton(
                          onPressed: () {
                            _anggotaSearchController.clear();
                            _loadAnggota(targetPage: 1);
                          },
                          icon: const Icon(Icons.clear),
                        )
                      : null,
                ),
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final entry in const [
                      (null, 'Semua Status'),
                      ('aktif', 'Aktif'),
                      ('nonaktif', 'Nonaktif'),
                      ('keluar', 'Keluar'),
                    ]) ...[
                      FilterChip(
                        label: Text(entry.$2),
                        selected: _anggotaStatusFilter == entry.$1,
                        visualDensity: VisualDensity.compact,
                        onSelected: (_) {
                          setState(() => _anggotaStatusFilter = entry.$1);
                          _loadAnggota(targetPage: 1);
                        },
                      ),
                      const SizedBox(width: 6),
                    ],
                    if (_divisiList.isNotEmpty) ...[
                      const SizedBox(width: 6),
                      DropdownButtonHideUnderline(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFFDCE3EE)),
                          ),
                          child: DropdownButton<int?>(
                            value: _anggotaDivisiFilter,
                            isDense: true,
                            hint: const Text(
                              'Semua Divisi',
                              style: TextStyle(fontSize: 12.5),
                            ),
                            items: [
                              const DropdownMenuItem<int?>(
                                value: null,
                                child: Text(
                                  'Semua Divisi',
                                  style: TextStyle(fontSize: 12.5),
                                ),
                              ),
                              ..._divisiList.map(
                                (d) => DropdownMenuItem<int?>(
                                  value: d.idDivisi,
                                  child: Text(
                                    d.namaDivisi,
                                    style: const TextStyle(fontSize: 12.5),
                                  ),
                                ),
                              ),
                            ],
                            onChanged: (value) {
                              setState(() => _anggotaDivisiFilter = value);
                              _loadAnggota(targetPage: 1);
                            },
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(child: _buildAnggotaBody()),
      ],
    );
  }

  Widget _buildAnggotaBody() {
    if (_loadingAnggota && _anggotaList.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_anggotaError != null && _anggotaList.isEmpty) {
      return ApiErrorView(
        message: _anggotaError!.message,
        statusCode: _anggotaError!.statusCode,
        onRetry: _loadAnggota,
      );
    }
    if (_anggotaList.isEmpty) {
      return RefreshIndicator(
        onRefresh: () => _loadAnggota(targetPage: 1),
        child: ListView(
          children: const [
            SizedBox(height: 70),
            Icon(Icons.people_outline, size: 48, color: Color(0xFF94A3B8)),
            SizedBox(height: 10),
            Text(
              'Tidak ada anggota yang cocok',
              textAlign: TextAlign.center,
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
          ],
        ),
      );
    }

    final currentUsername = _user?.username ?? '';
    final isMahasiswa = _user?.isMahasiswa ?? false;

    return RefreshIndicator(
      onRefresh: () => _loadAnggota(),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_loadingAnggota) const LinearProgressIndicator(),
          ..._anggotaList.map((anggota) {
            final isSelf = currentUsername.isNotEmpty &&
                anggota.nim == currentUsername;
            final canSelfLeave = isMahasiswa && isSelf && !anggota.isKeluar;

            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Card(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(
                    color: isSelf
                        ? Theme.of(context).colorScheme.primary
                        : const Color(0xFFE3E8F2),
                    width: isSelf ? 1.5 : 1,
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  anggota.nama,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 15,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${anggota.nim.isNotEmpty ? 'NIM: ${anggota.nim}' : 'NIM: -'}${anggota.prodi != null ? ' • ${anggota.prodi}' : ''}',
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          StatusBadge.version(anggota.version),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          StatusBadge.status(anggota.status),
                          if (anggota.namaJabatan != null)
                            StatusBadge(
                              label: anggota.namaJabatan!,
                              color: AppTheme.primary,
                              icon: Icons.badge_outlined,
                            ),
                          if (anggota.namaDivisi != null)
                            StatusBadge(
                              label: anggota.namaDivisi!,
                              color: const Color(0xFF0369A1),
                              icon: Icons.account_tree_outlined,
                            ),
                          if (isSelf)
                            const StatusBadge(
                              label: 'Anda',
                              color: Color(0xFFB45309),
                              icon: Icons.person_outline,
                            ),
                        ],
                      ),
                      if (_canManage || canSelfLeave) ...[
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            if (_canManage)
                              TextButton.icon(
                                onPressed: () => _editAnggota(anggota),
                                icon: const Icon(Icons.edit_outlined, size: 17),
                                label: const Text('Ubah'),
                              ),
                            if (_canManage && !anggota.isKeluar) ...[
                              const SizedBox(width: 6),
                              TextButton.icon(
                                onPressed: () =>
                                    _leaveUkm(anggota, isSelf: isSelf),
                                icon: const Icon(
                                  Icons.exit_to_app,
                                  size: 17,
                                  color: Color(0xFFB91C1C),
                                ),
                                label: const Text(
                                  'Keluarkan',
                                  style: TextStyle(color: Color(0xFFB91C1C)),
                                ),
                              ),
                            ],
                            if (canSelfLeave && !_canManage)
                              OutlinedButton.icon(
                                onPressed: () =>
                                    _leaveUkm(anggota, isSelf: true),
                                icon: const Icon(
                                  Icons.exit_to_app,
                                  size: 17,
                                  color: Color(0xFFB91C1C),
                                ),
                                label: const Text(
                                  'Keluar dari UKM',
                                  style: TextStyle(color: Color(0xFFB91C1C)),
                                ),
                                style: OutlinedButton.styleFrom(
                                  side: const BorderSide(
                                    color: Color(0xFFFCA5A5),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            );
          }),
          PaginationBar(
            meta: _anggotaMeta,
            isLoading: _loadingAnggota,
            onPageChanged: (page) => _loadAnggota(targetPage: page),
          ),
        ],
      ),
    );
  }
}
