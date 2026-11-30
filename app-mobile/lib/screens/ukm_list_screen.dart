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
  });

  final AuthService authService;
  final OrmawaRepository repository;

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

    return Scaffold(
      floatingActionButton: isAdmin
          ? FloatingActionButton.extended(
              onPressed: _openCreateUkm,
              icon: const Icon(Icons.add),
              label: const Text('Tambah UKM'),
            )
          : null,
      body: Column(
        children: [
          // Dark Midnight-Teal Brand Header matching App Web
          Container(
            decoration: const BoxDecoration(
              gradient: AppTheme.heroGradient,
            ),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                child: Row(
                  children: [
                    const BrandLogoBadge(size: 38, iconSize: 20),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Ormawa TRPL Polmed',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 16.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.2,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Daftar UKM & LPM · App Mobile',
                            style: TextStyle(
                              color: AppTheme.textMuted,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (user != null) StatusBadge.role(user.role, onDark: true),
                  ],
                ),
              ),
            ),
          ),
          // Search & Filter bar
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: _searchController,
                  onChanged: _onSearchChanged,
                  decoration: InputDecoration(
                    hintText: 'Cari nama UKM atau LPM...',
                    prefixIcon: const Icon(
                      Icons.search,
                      color: AppTheme.textMuted,
                    ),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            onPressed: () {
                              _searchController.clear();
                              _loadData(targetPage: 1);
                            },
                            icon: const Icon(Icons.clear),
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
                      const SizedBox(width: 14),
                      _FilterChipItem(
                        label: 'Aktif',
                        selected: _selectedStatus == 'aktif',
                        onSelected: () {
                          setState(() {
                            _selectedStatus =
                                _selectedStatus == 'aktif' ? null : 'aktif';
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
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: AppTheme.cardBorder),
          Expanded(
            child: _buildBody(user?.idUkm),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(int? managedUkmId) {
    if (_loading && _items.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null && _items.isEmpty) {
      return ApiErrorView(
        message: _error!.message,
        statusCode: _error!.statusCode,
        onRetry: _loadData,
      );
    }

    if (_items.isEmpty) {
      return RefreshIndicator(
        onRefresh: () => _loadData(targetPage: 1),
        child: ListView(
          children: const [
            SizedBox(height: 90),
            Icon(Icons.inbox_outlined, size: 52, color: AppTheme.textMuted),
            SizedBox(height: 12),
            Text(
              'Tidak ada UKM / LPM yang cocok',
              textAlign: TextAlign.center,
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
            ),
            SizedBox(height: 4),
            Text(
              'Coba ubah kata kunci pencarian atau filter.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppTheme.textSecondary, fontSize: 13),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => _loadData(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 92),
        children: [
          if (_loading) const LinearProgressIndicator(),
          ..._items.map((ukm) {
            final isManagedByMe =
                managedUkmId != null && managedUkmId == ukm.idUkm;
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: isManagedByMe
                        ? AppTheme.primary.withValues(alpha: 0.45)
                        : AppTheme.cardBorder,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: AppTheme.textPrimary.withValues(alpha: 0.03),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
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
                            Expanded(
                              child: Text(
                                ukm.namaUkm,
                                style: const TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.textPrimary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            const Icon(
                              Icons.chevron_right,
                              color: AppTheme.textMuted,
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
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
                            if (isManagedByMe)
                              const StatusBadge(
                                label: 'UKM Anda',
                                color: AppTheme.primary,
                                icon: Icons.star_outline,
                              ),
                          ],
                        ),
                        if (ukm.deskripsi != null &&
                            ukm.deskripsi!.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                            ukm.deskripsi!,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              color: Color(0xFF475569),
                            ),
                          ),
                        ],
                        if (ukm.jumlahAnggota != null ||
                            ukm.jumlahDivisi != null ||
                            ukm.jumlahKegiatan != null) ...[
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 14,
                            runSpacing: 6,
                            children: [
                              if (ukm.jumlahAnggota != null)
                                _StatChip(
                                  icon: Icons.people_outline,
                                  label: '${ukm.jumlahAnggota} anggota',
                                ),
                              if (ukm.jumlahDivisi != null)
                                _StatChip(
                                  icon: Icons.account_tree_outlined,
                                  label: '${ukm.jumlahDivisi} divisi',
                                ),
                              if (ukm.jumlahKegiatan != null)
                                _StatChip(
                                  icon: Icons.event_note_outlined,
                                  label: '${ukm.jumlahKegiatan} kegiatan',
                                ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            );
          }),
          const SizedBox(height: 4),
          PaginationBar(
            meta: _meta,
            isLoading: _loading,
            onPageChanged: (newPage) => _loadData(targetPage: newPage),
          ),
        ],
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

class _StatChip extends StatelessWidget {
  const _StatChip({
    required this.icon,
    required this.label,
  });

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: AppTheme.primary),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            color: Color(0xFF475569),
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}
