import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/api_exception.dart';
import '../core/app_theme.dart';
import '../models/ukm_model.dart';
import '../services/auth_service.dart';
import '../services/ormawa_repository.dart';
import '../widgets/api_error_view.dart';
import '../widgets/status_badge.dart';
import 'ukm_detail_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({
    super.key,
    required this.authService,
    required this.repository,
    required this.onOpenDrawer,
    required this.onNavigateToUkmList,
  });

  final AuthService authService;
  final OrmawaRepository repository;
  final VoidCallback onOpenDrawer;
  final VoidCallback onNavigateToUkmList;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  List<UkmModel> _ukmList = const [];
  bool _loading = true;
  ApiException? _error;

  @override
  void initState() {
    super.initState();
    _loadDashboard();
  }

  Future<void> _loadDashboard() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await widget.repository.getUkmList(
        page: 1,
        perPage: 100,
      );
      if (!mounted) return;
      setState(() {
        _ukmList = result.items;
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

  Future<void> _openUkmDetail(UkmModel ukm, {int initialTab = 0}) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => UkmDetailScreen(
          ukmId: ukm.idUkm,
          initialUkm: ukm,
          initialTab: initialTab,
          authService: widget.authService,
          repository: widget.repository,
        ),
      ),
    );
    if (changed == true && mounted) {
      _loadDashboard();
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.authService.user;
    final managedId = user?.idUkm;

    final byJenis = <String, int>{};
    int totalAktif = 0;
    int totalAnggota = 0;
    int totalPengurus = 0;
    int totalDivisi = 0;
    int totalKegiatan = 0;
    UkmModel? managedUkm;

    for (final item in _ukmList) {
      final j = item.jenis.trim().isEmpty ? 'UKM' : item.jenis.trim();
      byJenis[j] = (byJenis[j] ?? 0) + 1;
      if (item.status.toLowerCase() == 'aktif') {
        totalAktif++;
      }
      totalAnggota += item.jumlahAnggota ?? 0;
      totalPengurus += item.jumlahPengurus ?? 0;
      totalDivisi += item.jumlahDivisi ?? 0;
      totalKegiatan += item.jumlahKegiatan ?? 0;

      if (managedId != null && item.idUkm == managedId) {
        managedUkm = item;
      }
    }

    final jenisSummary = byJenis.isEmpty
        ? '0 organisasi'
        : byJenis.entries.map((e) => '${e.value} ${e.key}').join(' · ');

    final sortedByAnggota = [..._ukmList]..sort((a, b) {
        final diff = (b.jumlahAnggota ?? 0).compareTo(a.jumlahAnggota ?? 0);
        return diff != 0 ? diff : a.namaUkm.compareTo(b.namaUkm);
      });

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Buka menu',
          onPressed: widget.onOpenDrawer,
          icon: const Icon(Icons.menu),
        ),
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Dashboard Ormawa'),
            Text(
              'Ringkasan Ormawa real-time melalui Web API',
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
              onPressed: _loading ? null : _loadDashboard,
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
      body: _buildBody(
        userIsPengurus: user?.isPengurus ?? false,
        managedUkm: managedUkm,
        managedId: managedId,
        totalOrganisasi: _ukmList.length,
        jenisSummary: jenisSummary,
        totalAktif: totalAktif,
        totalAnggota: totalAnggota,
        totalPengurus: totalPengurus,
        totalDivisi: totalDivisi,
        totalKegiatan: totalKegiatan,
        sortedByAnggota: sortedByAnggota,
      ),
    );
  }

  Widget _buildBody({
    required bool userIsPengurus,
    required UkmModel? managedUkm,
    required int? managedId,
    required int totalOrganisasi,
    required String jenisSummary,
    required int totalAktif,
    required int totalAnggota,
    required int totalPengurus,
    required int totalDivisi,
    required int totalKegiatan,
    required List<UkmModel> sortedByAnggota,
  }) {
    if (_loading && _ukmList.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null && _ukmList.isEmpty) {
      return ApiErrorView(
        message: _error!.message,
        statusCode: _error!.statusCode,
        onRetry: _loadDashboard,
      );
    }

    return RefreshIndicator(
      onRefresh: _loadDashboard,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          if (_loading) ...[
            const LinearProgressIndicator(),
            const SizedBox(height: 12),
          ],

          // Highlight Banner khusus Pengurus UKM (matching dashboard/index.php)
          if (userIsPengurus && managedUkm != null) ...[
            Container(
              decoration: BoxDecoration(
                gradient: AppTheme.pengurusBannerGradient,
                borderRadius: BorderRadius.circular(16),
              ),
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.star, size: 13, color: AppTheme.brand100),
                        SizedBox(width: 5),
                        Text(
                          'Organisasi yang Anda Kelola',
                          style: TextStyle(
                            color: AppTheme.brand100,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '${managedUkm.jenis} ${managedUkm.namaUkm}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.2,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Kategori ${managedUkm.namaKategori ?? '-'} · ${managedUkm.jumlahAnggota ?? 0} anggota aktif · ${managedUkm.jumlahPengurus ?? 0} pengurus · ${managedUkm.jumlahDivisi ?? 0} divisi · ${managedUkm.jumlahKegiatan ?? 0} kegiatan',
                    style: const TextStyle(
                      color: Color(0xFFCBD5E1),
                      fontSize: 12,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.icon(
                        onPressed: () => _openUkmDetail(managedUkm),
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: AppTheme.textPrimary,
                          minimumSize: const Size(0, 40),
                        ),
                        icon: const Icon(
                          Icons.tune,
                          size: 16,
                          color: AppTheme.brand700,
                        ),
                        label: const Text('Kelola Ormawa Saya'),
                      ),
                      FilledButton.icon(
                        onPressed: () =>
                            _openUkmDetail(managedUkm, initialTab: 3),
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.white.withValues(alpha: 0.14),
                          foregroundColor: Colors.white,
                          minimumSize: const Size(0, 40),
                        ),
                        icon: const Icon(Icons.event_note_outlined, size: 16),
                        label: const Text('Kegiatan'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],

          // 4 KPI Summary Cards (2x2 Grid on mobile, 4-col on wide)
          LayoutBuilder(
            builder: (context, constraints) {
              final cols = constraints.maxWidth >= 780 ? 4 : 2;
              return GridView.count(
                crossAxisCount: cols,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                childAspectRatio: cols == 4 ? 1.45 : 1.25,
                children: [
                  _KpiCard(
                    title: 'Total Ormawa',
                    value: '$totalOrganisasi',
                    badgeText: '$totalAktif aktif',
                    badgeColor: AppTheme.emerald600,
                    footer: jenisSummary,
                    icon: Icons.apartment_outlined,
                    iconBg: AppTheme.brand50,
                    iconColor: AppTheme.brand700,
                  ),
                  _KpiCard(
                    title: 'Anggota Aktif',
                    value: '$totalAnggota',
                    badgeText: 'mahasiswa',
                    badgeColor: AppTheme.textSecondary,
                    footer: 'Seluruh organisasi aktif',
                    icon: Icons.people_outline,
                    iconBg: AppTheme.emerald50,
                    iconColor: AppTheme.emerald700,
                  ),
                  _KpiCard(
                    title: 'Pengurus & Divisi',
                    value: '$totalPengurus',
                    badgeText: 'pengurus',
                    badgeColor: AppTheme.indigo700,
                    footer: '$totalDivisi divisi terdaftar',
                    icon: Icons.workspace_premium_outlined,
                    iconBg: AppTheme.indigo50,
                    iconColor: AppTheme.indigo700,
                  ),
                  _KpiCard(
                    title: 'Total Kegiatan',
                    value: '$totalKegiatan',
                    badgeText: 'agenda',
                    badgeColor: AppTheme.textSecondary,
                    footer: 'Program kerja & rapat',
                    icon: Icons.calendar_month_outlined,
                    iconBg: AppTheme.amber50,
                    iconColor: AppTheme.amber700,
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 16),

          // Grouped Bar Chart Card (matching dashboard/index.php Chart.js)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Anggota Aktif & Pengurus per Ormawa',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Sumber: GET /api/v1/ukm (v_ringkasan_ukm)',
                              style: TextStyle(
                                fontSize: 11,
                                fontFamily: 'monospace',
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: widget.onNavigateToUkmList,
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          visualDensity: VisualDensity.compact,
                        ),
                        child: const Text('Semua →'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  const Row(
                    children: [
                      _LegendDot(
                        color: AppTheme.brand700,
                        label: 'Anggota Aktif',
                      ),
                      SizedBox(width: 14),
                      _LegendDot(
                        color: AppTheme.indigo500,
                        label: 'Pengurus',
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  if (sortedByAnggota.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 28),
                      child: Center(
                        child: Text(
                          'Belum ada data Ormawa untuk ditampilkan.',
                          style: TextStyle(
                            color: AppTheme.textMuted,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    )
                  else
                    _AnggotaPengurusChart(
                      items: sortedByAnggota.take(8).toList(),
                      onTapItem: _openUkmDetail,
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Peringkat Keanggotaan Card (matching dashboard/index.php)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Peringkat Keanggotaan',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    'Ketuk organisasi untuk membuka detail',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (sortedByAnggota.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 20),
                      child: Center(
                        child: Text(
                          'Belum ada data organisasi.',
                          style: TextStyle(color: AppTheme.textMuted),
                        ),
                      ),
                    )
                  else
                    ...List.generate(
                      math.min(8, sortedByAnggota.length),
                      (idx) {
                        final item = sortedByAnggota[idx];
                        final isMine =
                            managedId != null && item.idUkm == managedId;
                        final count = item.jumlahAnggota ?? 0;
                        final maxCount = math.max(
                          1,
                          sortedByAnggota.first.jumlahAnggota ?? 1,
                        );
                        final ratio = (count / maxCount).clamp(0.0, 1.0);

                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () => _openUkmDetail(item),
                            child: Container(
                              padding: const EdgeInsets.all(11),
                              decoration: BoxDecoration(
                                color: isMine
                                    ? AppTheme.brand50.withValues(alpha: 0.6)
                                    : Colors.white,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: isMine
                                      ? AppTheme.brand200
                                      : AppTheme.slate100,
                                ),
                              ),
                              child: Column(
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        width: 22,
                                        height: 22,
                                        alignment: Alignment.center,
                                        decoration: BoxDecoration(
                                          color: AppTheme.slate100,
                                          borderRadius:
                                              BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          '${idx + 1}',
                                          style: const TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: AppTheme.slate600,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          item.namaUkm,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                            color: AppTheme.textPrimary,
                                          ),
                                        ),
                                      ),
                                      if (item.jenis.toUpperCase() != 'UKM') ...[
                                        const SizedBox(width: 6),
                                        StatusBadge.jenis(item.jenis),
                                      ],
                                      const SizedBox(width: 8),
                                      Text(
                                        '$count org',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontFamily: 'monospace',
                                          fontWeight: FontWeight.w700,
                                          color: AppTheme.textPrimary,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 7),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(99),
                                    child: LinearProgressIndicator(
                                      value: ratio,
                                      minHeight: 6,
                                      backgroundColor: AppTheme.slate100,
                                      valueColor: const AlwaysStoppedAnimation(
                                        AppTheme.brand600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Ringkasan Seluruh UKM & LPM (matching dashboard/index.php bottom table)
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Ringkasan Seluruh Ormawa',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Akses cepat ke profil, anggota, divisi & kegiatan',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      FilledButton.icon(
                        onPressed: widget.onNavigateToUkmList,
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 36),
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                        ),
                        icon: const Icon(Icons.folder_outlined, size: 15),
                        label: const Text(
                          'Kelola',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1, color: AppTheme.slate100),
                if (_ukmList.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'Belum ada data Ormawa.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppTheme.textMuted),
                    ),
                  )
                else
                  ..._ukmList.asMap().entries.map((entry) {
                    final row = entry.value;
                    final isMine =
                        managedId != null && row.idUkm == managedId;
                    return Column(
                      children: [
                        InkWell(
                          onTap: () => _openUkmDetail(row),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    StatusBadge.jenis(row.jenis),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        row.namaUkm,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 14,
                                          color: AppTheme.textPrimary,
                                        ),
                                      ),
                                    ),
                                    if (isMine) ...[
                                      const StatusBadge(
                                        label: 'Milik Anda',
                                        color: AppTheme.amber800,
                                        backgroundColor: AppTheme.amber100,
                                        borderColor: Colors.transparent,
                                      ),
                                      const SizedBox(width: 6),
                                    ],
                                    StatusBadge.status(row.status),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    Expanded(
                                      child: Wrap(
                                        spacing: 10,
                                        runSpacing: 4,
                                        children: [
                                          if (row.namaKategori != null)
                                            Text(
                                              row.namaKategori!,
                                              style: const TextStyle(
                                                fontSize: 11.5,
                                                color: AppTheme.textSecondary,
                                                fontWeight: FontWeight.w500,
                                              ),
                                            ),
                                          Text(
                                            '${row.jumlahAnggota ?? 0} ang · ${row.jumlahPengurus ?? 0} png · ${row.jumlahDivisi ?? 0} div · ${row.jumlahKegiatan ?? 0} keg',
                                            style: const TextStyle(
                                              fontSize: 11.5,
                                              fontFamily: 'monospace',
                                              color: AppTheme.slate600,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 9,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppTheme.brand50,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: const Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            'Detail',
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w700,
                                              color: AppTheme.brand700,
                                            ),
                                          ),
                                          Icon(
                                            Icons.chevron_right,
                                            size: 15,
                                            color: AppTheme.brand700,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (entry.key < _ukmList.length - 1)
                          const Divider(height: 1, color: AppTheme.slate100),
                      ],
                    );
                  }),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    required this.title,
    required this.value,
    required this.badgeText,
    required this.badgeColor,
    required this.footer,
    required this.icon,
    required this.iconBg,
    required this.iconColor,
  });

  final String title;
  final String value;
  final String badgeText;
  final Color badgeColor;
  final String footer;
  final IconData icon;
  final Color iconBg;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: iconBg,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, size: 17, color: iconColor),
                ),
              ],
            ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.textPrimary,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    badgeText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: badgeColor,
                    ),
                  ),
                ),
              ],
            ),
            Text(
              footer,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11,
                color: AppTheme.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: AppTheme.slate600,
          ),
        ),
      ],
    );
  }
}

class _AnggotaPengurusChart extends StatelessWidget {
  const _AnggotaPengurusChart({
    required this.items,
    required this.onTapItem,
  });

  final List<UkmModel> items;
  final ValueChanged<UkmModel> onTapItem;

  @override
  Widget build(BuildContext context) {
    int maxValue = 1;
    for (final item in items) {
      maxValue = math.max(maxValue, item.jumlahAnggota ?? 0);
      maxValue = math.max(maxValue, item.jumlahPengurus ?? 0);
    }

    return SizedBox(
      height: 185,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: items.map((item) {
            final anggota = item.jumlahAnggota ?? 0;
            final pengurus = item.jumlahPengurus ?? 0;
            final anggotaH = (anggota / maxValue) * 116;
            final pengurusH = (pengurus / maxValue) * 116;

            return Padding(
              padding: const EdgeInsets.only(right: 14),
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => onTapItem(item),
                child: SizedBox(
                  width: 68,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          _BarColumn(
                            value: anggota,
                            height: math.max(4, anggotaH),
                            color: AppTheme.brand700,
                          ),
                          const SizedBox(width: 5),
                          _BarColumn(
                            value: pengurus,
                            height: math.max(4, pengurusH),
                            color: AppTheme.indigo500,
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        item.namaUkm,
                        maxLines: 2,
                        textAlign: TextAlign.center,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 10.5,
                          height: 1.2,
                          color: AppTheme.slate600,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }
}

class _BarColumn extends StatelessWidget {
  const _BarColumn({
    required this.value,
    required this.height,
    required this.color,
  });

  final int value;
  final double height;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Text(
          '$value',
          style: const TextStyle(
            fontSize: 10,
            fontFamily: 'monospace',
            fontWeight: FontWeight.w600,
            color: AppTheme.slate600,
          ),
        ),
        const SizedBox(height: 3),
        Container(
          width: 18,
          height: height,
          decoration: BoxDecoration(
            color: color,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(5)),
          ),
        ),
      ],
    );
  }
}
