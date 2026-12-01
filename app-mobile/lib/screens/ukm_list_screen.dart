import 'dart:async';

import 'package:flutter/material.dart';

import '../core/api_exception.dart';
import '../core/app_theme.dart';
import '../models/pagination_meta.dart';
import '../models/ukm_model.dart';
import '../services/auth_service.dart';
import '../services/ormawa_repository.dart';
import '../widgets/api_error_view.dart';
import '../widgets/pagination_bar.dart';
import '../widgets/status_badge.dart';
import 'dialogs/dialog_result.dart';
import 'dialogs/ukm_form_dialog.dart';
import 'ukm_detail_screen.dart';

class UkmListScreen extends StatefulWidget {
  const UkmListScreen({
    super.key,
    required this.authService,
    required this.repository,
    this.onOpenDrawer,
  });

  final AuthService authService;
  final OrmawaRepository repository;
  final VoidCallback? onOpenDrawer;

  @override
  State<UkmListScreen> createState() => _UkmListScreenState();
}

class _UkmListScreenState extends State<UkmListScreen> {
  final _searchController = TextEditingController();
  Timer? _debounce;

  List<UkmModel> _items = const [];
  PaginationMeta _meta = const PaginationMeta(
    page: 1,
    perPage: 10,
    total: 0,
    totalPages: 0,
  );
  int _page = 1;
  String? _selectedJenis;
  String? _selectedStatus;

  bool _loading = true;
  ApiException? _error;

  bool get _hasActiveFilters =>
      _searchController.text.trim().isNotEmpty ||
      _selectedJenis != null ||
      _selectedStatus != null;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadData({int? targetPage}) async {
    final nextPage = targetPage ?? _page;
    setState(() {
      _loading = true;
      _error = null;
      _page = nextPage;
    });

    try {
      final result = await widget.repository.getUkmList(
        page: nextPage,
        perPage: 10,
        query: _searchController.text.trim(),
        jenis: _selectedJenis,
        status: _selectedStatus,
      );
      if (!mounted) return;
      setState(() {
        _items = result.items;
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

  void _onSearchChanged(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      _loadData(targetPage: 1);
    });
  }

  void _resetFilters() {
    _searchController.clear();
    setState(() {
      _selectedJenis = null;
      _selectedStatus = null;
    });
    _loadData(targetPage: 1);
  }

  Future<void> _openCreateUkm() async {
    final outcome = await showUkmFormDialog(
      context,
      repository: widget.repository,
      isAdmin: true,
    );
    if (outcome == FormDialogResult.saved && mounted) {
      showSuccessSnackBar(context, 'UKM / LPM berhasil ditambahkan.');
      _loadData(targetPage: 1);
    }
  }

  Future<void> _deleteUkm(UkmModel ukm) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus Organisasi?'),
        content: Text(
          'Anda akan menghapus "${ukm.namaUkm}". Jika masih memiliki anggota atau divisi aktif, API akan menolak penghapusan dengan kode 409 Conflict.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(backgroundColor: AppTheme.rose600),
            child: const Text('Ya, Hapus UKM'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;

    try {
      final msg = await widget.repository.deleteUkm(ukm.idUkm);
      if (!mounted) return;
      showSuccessSnackBar(context, msg);
      _loadData();
    } on ApiException catch (e) {
      if (!mounted) return;
      showErrorSnackBar(context, e);
    }
  }

  Future<void> _openDetail(UkmModel ukm) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => UkmDetailScreen(
          ukmId: ukm.idUkm,
          initialUkm: ukm,
          authService: widget.authService,
          repository: widget.repository,
        ),
      ),
    );
    if (changed == true && mounted) {
      _loadData();
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.authService.user;
    final isAdmin = user?.isAdmin ?? false;
    final isPengurus = user?.isPengurus ?? false;

    return Scaffold(
      appBar: AppBar(
        leading: widget.onOpenDrawer != null
            ? IconButton(
                tooltip: 'Buka menu',
                onPressed: widget.onOpenDrawer,
                icon: const Icon(Icons.menu),
              )
            : null,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Data UKM & LPM'),
            Text(
              'Kelola daftar organisasi melalui /api/v1/ukm',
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
              onPressed: _loading ? null : () => _loadData(),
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
        onRefresh: () => _loadData(),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          children: [
            // Toolbar Pencarian, Filter & Tombol Tambah (matching ukm/index.php)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(15),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Filter & Pencarian Organisasi',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Total ditemukan: ${_meta.total} organisasi',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppTheme.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (isAdmin)
                          FilledButton.icon(
                            onPressed: _openCreateUkm,
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(0, 38),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 12),
                            ),
                            icon: const Icon(Icons.add, size: 16),
                            label: const Text(
                              'Tambah UKM',
                              style: TextStyle(fontSize: 12),
                            ),
                          ),
                      ],
                    ),
                    if (!isAdmin) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: isPengurus ? AppTheme.indigo50 : AppTheme.sky50,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isPengurus
                                ? AppTheme.indigo100
                                : AppTheme.sky200,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.info_outline,
                              size: 15,
                              color: isPengurus
                                  ? AppTheme.indigo700
                                  : AppTheme.sky600,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                isPengurus
                                    ? 'Mode Pengurus: Anda dapat mengelola UKM milik Anda.'
                                    : 'Mode Mahasiswa: Jelajah UKM, kegiatan & kelola keanggotaan Anda.',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  color: isPengurus
                                      ? AppTheme.indigo800
                                      : AppTheme.sky900,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    TextField(
                      controller: _searchController,
                      onChanged: _onSearchChanged,
                      decoration: InputDecoration(
                        hintText: 'Cari nama UKM / LPM...',
                        prefixIcon: const Icon(
                          Icons.search,
                          size: 20,
                          color: AppTheme.textMuted,
                        ),
                        suffixIcon: _searchController.text.isNotEmpty
                            ? IconButton(
                                onPressed: () {
                                  _searchController.clear();
                                  _loadData(targetPage: 1);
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
                          _FilterChipItem(
                            label: 'Semua Jenis',
                            selected: _selectedJenis == null,
                            onSelected: () {
                              setState(() => _selectedJenis = null);
                              _loadData(targetPage: 1);
                            },
                          ),
                          const SizedBox(width: 6),
                          _FilterChipItem(
                            label: 'UKM',
                            selected: _selectedJenis == 'UKM',
                            onSelected: () {
                              setState(() => _selectedJenis = 'UKM');
                              _loadData(targetPage: 1);
                            },
                          ),
                          const SizedBox(width: 6),
                          _FilterChipItem(
                            label: 'LPM',
                            selected: _selectedJenis == 'LPM',
                            onSelected: () {
                              setState(() => _selectedJenis = 'LPM');
                              _loadData(targetPage: 1);
                            },
                          ),
                          const SizedBox(width: 12),
                          _FilterChipItem(
                            label: 'Aktif',
                            selected: _selectedStatus == 'aktif',
                            onSelected: () {
                              setState(() {
                                _selectedStatus = _selectedStatus == 'aktif'
                                    ? null
                                    : 'aktif';
                              });
                              _loadData(targetPage: 1);
                            },
                          ),
                          const SizedBox(width: 6),
                          _FilterChipItem(
                            label: 'Nonaktif',
                            selected: _selectedStatus == 'nonaktif',
                            onSelected: () {
                              setState(() {
                                _selectedStatus = _selectedStatus == 'nonaktif'
                                    ? null
                                    : 'nonaktif';
                              });
                              _loadData(targetPage: 1);
                            },
                          ),
                          if (_hasActiveFilters) ...[
                            const SizedBox(width: 10),
                            TextButton(
                              onPressed: _resetFilters,
                              style: TextButton.styleFrom(
                                foregroundColor: AppTheme.slate600,
                                visualDensity: VisualDensity.compact,
                              ),
                              child: const Text('Reset'),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            if (_loading && _items.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 64),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_error != null && _items.isEmpty)
              ApiErrorView(
                message: _error!.message,
                statusCode: _error!.statusCode,
                onRetry: _loadData,
              )
            else if (_items.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 42,
                    horizontal: 20,
                  ),
                  child: Column(
                    children: const [
                      Icon(
                        Icons.search_off_rounded,
                        size: 42,
                        color: AppTheme.textMuted,
                      ),
                      SizedBox(height: 10),
                      Text(
                        'Tidak ada organisasi ditemukan',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppTheme.slate700,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Coba ubah kata kunci pencarian atau filter Anda.',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else ...[
              if (_loading) ...[
                const LinearProgressIndicator(),
                const SizedBox(height: 10),
              ],
              ..._items.map((ukm) {
                final isMine =
                    user?.idUkm != null && user!.idUkm == ukm.idUkm;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Card(
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => _openDetail(ukm),
                      child: Padding(
                        padding: const EdgeInsets.all(15),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                StatusBadge.jenis(ukm.jenis),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 4,
                                        crossAxisAlignment:
                                            WrapCrossAlignment.center,
                                        children: [
                                          Text(
                                            ukm.namaUkm,
                                            style: const TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w700,
                                              color: AppTheme.textPrimary,
                                            ),
                                          ),
                                          if (isMine)
                                            const StatusBadge(
                                              label: 'UKM Anda',
                                              color: AppTheme.amber800,
                                              backgroundColor:
                                                  AppTheme.amber100,
                                              borderColor: Colors.transparent,
                                            ),
                                        ],
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        'ID #${ukm.idUkm}${ukm.namaKategori != null ? ' · ${ukm.namaKategori}' : ''}',
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          fontFamily: 'monospace',
                                          color: AppTheme.textMuted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                StatusBadge.status(ukm.status),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: AppTheme.surface,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: AppTheme.slate100),
                              ),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceAround,
                                children: [
                                  _MetricCell(
                                    label: 'Anggota',
                                    value: '${ukm.jumlahAnggota ?? 0}',
                                    highlight: true,
                                  ),
                                  _MetricCell(
                                    label: 'Pengurus',
                                    value: '${ukm.jumlahPengurus ?? 0}',
                                  ),
                                  _MetricCell(
                                    label: 'Divisi',
                                    value: '${ukm.jumlahDivisi ?? 0}',
                                  ),
                                  _MetricCell(
                                    label: 'Kegiatan',
                                    value: '${ukm.jumlahKegiatan ?? 0}',
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                InkWell(
                                  borderRadius: BorderRadius.circular(8),
                                  onTap: () => _openDetail(ukm),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 7,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppTheme.brand50,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: const Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.visibility_outlined,
                                          size: 15,
                                          color: AppTheme.brand700,
                                        ),
                                        SizedBox(width: 6),
                                        Text(
                                          'Kelola / Detail',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                            color: AppTheme.brand700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                if (isAdmin) ...[
                                  const SizedBox(width: 6),
                                  IconButton(
                                    tooltip: 'Hapus UKM',
                                    onPressed: () => _deleteUkm(ukm),
                                    icon: const Icon(
                                      Icons.delete_outline,
                                      size: 19,
                                      color: AppTheme.rose600,
                                    ),
                                    visualDensity: VisualDensity.compact,
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }),
              PaginationBar(
                meta: _meta,
                isLoading: _loading,
                onPageChanged: (newPage) => _loadData(targetPage: newPage),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _FilterChipItem extends StatelessWidget {
  const _FilterChipItem({
    required this.label,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final bool selected;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    return FilterChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onSelected(),
      visualDensity: VisualDensity.compact,
    );
  }
}

class _MetricCell extends StatelessWidget {
  const _MetricCell({
    required this.label,
    required this.value,
    this.highlight = false,
  });

  final String label;
  final String value;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 13.5,
            fontFamily: 'monospace',
            fontWeight: FontWeight.w800,
            color: highlight ? AppTheme.textPrimary : AppTheme.slate600,
          ),
        ),
        Text(
          label,
          style: const TextStyle(
            fontSize: 10.5,
            color: AppTheme.textSecondary,
          ),
        ),
      ],
    );
  }
}
