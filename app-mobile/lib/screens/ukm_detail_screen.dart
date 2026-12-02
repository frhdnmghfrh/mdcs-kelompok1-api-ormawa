import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/api_exception.dart';
import '../core/app_theme.dart';
import '../models/anggota_model.dart';
import '../models/divisi_model.dart';
import '../models/kegiatan_model.dart';
import '../models/pagination_meta.dart';
import '../models/ukm_model.dart';
import '../models/user_account_model.dart';
import '../models/user_session.dart';
import '../services/auth_service.dart';
import '../services/ormawa_repository.dart';
import '../widgets/api_error_view.dart';
import '../widgets/pagination_bar.dart';
import '../widgets/status_badge.dart';
import 'dialogs/anggota_create_dialog.dart';
import 'dialogs/anggota_form_dialog.dart';
import 'dialogs/dialog_result.dart';
import 'dialogs/divisi_form_dialog.dart';
import 'dialogs/kegiatan_form_dialog.dart';
import 'dialogs/ukm_form_dialog.dart';
import 'dialogs/user_account_dialogs.dart';

class UkmDetailScreen extends StatefulWidget {
  const UkmDetailScreen({
    super.key,
    required this.ukmId,
    required this.authService,
    required this.repository,
    this.initialUkm,
    this.initialTab = 0,
  });

  final int ukmId;
  final UkmModel? initialUkm;
  final int initialTab; // 0: Ringkasan, 1: Pengurus & Anggota, 2: Divisi, 3: Kegiatan
  final AuthService authService;
  final OrmawaRepository repository;

  @override
  State<UkmDetailScreen> createState() => _UkmDetailScreenState();
}

class _UkmDetailScreenState extends State<UkmDetailScreen> {
  static final _displayDateFormat = DateFormat('dd MMM yyyy, HH:mm');

  late int _activeTab;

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
  List<AnggotaModel> _pengurusPreview = const [];
  List<UserAccountModel> _pengurusAccounts = const [];
  int _pendingCount = 0;
  PaginationMeta _anggotaMeta = const PaginationMeta(
    page: 1,
    perPage: 10,
    total: 0,
    totalPages: 0,
  );
  int _anggotaPage = 1;
  String? _anggotaStatusFilter;
  int? _anggotaDivisiFilter;
  bool _onlyPengurusFilter = false;
  bool _loadingAnggota = true;
  ApiException? _anggotaError;

  UserProfile? get _user => widget.authService.user;
  bool get _canManage => _user?.canManageUkm(widget.ukmId) ?? false;
  bool get _isAdmin => _user?.isAdmin ?? false;

  @override
  void initState() {
    super.initState();
    _activeTab = widget.initialTab.clamp(0, 3);
    _ukm = widget.initialUkm;
    _loadAll();
  }

  @override
  void dispose() {
    _kegiatanDebounce?.cancel();
    _anggotaDebounce?.cancel();
    _kegiatanSearchController.dispose();
    _anggotaSearchController.dispose();
    super.dispose();
  }

  String _formatDateTime(String raw) {
    final dt = DateTime.tryParse(raw.replaceFirst(' ', 'T'));
    if (dt == null) return raw;
    return _displayDateFormat.format(dt);
  }

  Future<void> _loadAll() async {
    await Future.wait([
      _loadDetail(),
      _loadDivisi(),
      _loadKegiatan(targetPage: 1),
      _loadAnggota(targetPage: 1),
      _loadPengurusPreview(),
      if (_canManage) _loadPendingCount(),
      if (_isAdmin) _loadPengurusAccounts(),
    ]);
  }

  Future<void> _loadPendingCount() async {
    if (!_canManage) return;
    try {
      final result = await widget.repository.getAnggotaList(
        idUkm: widget.ukmId,
        page: 1,
        perPage: 1,
        status: 'pending',
      );
      if (!mounted) return;
      setState(() => _pendingCount = result.meta.total);
    } catch (_) {
      // Non-blocking badge count
    }
  }

  Future<void> _loadPengurusAccounts() async {
    if (!_isAdmin) return;
    try {
      final result = await widget.repository.getUsersList(
        page: 1,
        perPage: 50,
        role: 'pengurus',
        idUkm: widget.ukmId,
      );
      if (!mounted) return;
      setState(() => _pengurusAccounts = result.items);
    } catch (_) {
      // Non-blocking untuk daftar akun pengurus
    }
  }

  UserAccountModel? _findPengurusAccountFor(AnggotaModel anggota) {
    final nimClean = anggota.nim.replaceAll(RegExp(r'[^0-9]'), '');
    final tail4 =
        nimClean.length >= 4 ? nimClean.substring(nimClean.length - 4) : null;
    for (final acc in _pengurusAccounts) {
      if (nimClean.isNotEmpty &&
          (acc.nim == nimClean || acc.username == nimClean)) {
        return acc;
      }
      if (tail4 != null && acc.username.endsWith('_$tail4')) {
        return acc;
      }
    }
    return null;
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

  Future<void> _loadPengurusPreview() async {
    try {
      final result = await widget.repository.getAnggotaList(
        idUkm: widget.ukmId,
        page: 1,
        perPage: 100,
        status: 'aktif',
      );
      if (!mounted) return;
      setState(() {
        _pengurusPreview =
            result.items.where((a) => a.isPengurus).toList();
      });
    } catch (_) {
      // Non-blocking preview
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
        page: _onlyPengurusFilter ? 1 : page,
        perPage: _onlyPengurusFilter ? 100 : 10,
        status: _anggotaStatusFilter,
        idDivisi: _anggotaDivisiFilter,
        query: _anggotaSearchController.text.trim(),
      );
      if (!mounted) return;
      final currentUser = _user;
      if (currentUser != null &&
          currentUser.isMahasiswa &&
          currentUser.nama == null) {
        for (final item in result.items) {
          final isOwnRow = (currentUser.idMahasiswa != null &&
                  item.idMahasiswa == currentUser.idMahasiswa) ||
              (currentUser.effectiveNim != null &&
                  item.nim == currentUser.effectiveNim) ||
              (item.nim.isNotEmpty && item.nim == currentUser.username);
          if (isOwnRow && item.nama.isNotEmpty) {
            widget.authService.cacheStudentIdentity(
              nama: item.nama,
              kelas: item.prodi,
            );
            break;
          }
        }
      }
      final filtered = _onlyPengurusFilter
          ? result.items.where((a) => a.isPengurus).toList()
          : result.items;
      setState(() {
        _anggotaList = filtered;
        _anggotaMeta = _onlyPengurusFilter
            ? PaginationMeta(
                page: 1,
                perPage: filtered.length,
                total: filtered.length,
                totalPages: 1,
              )
            : result.meta;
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
      showSuccessSnackBar(context, 'Data Ormawa berhasil diperbarui.');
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
        title: const Text('Hapus Organisasi?'),
        content: Text(
          'Hapus "${ukm.namaUkm}"? Penghapusan akan ditolak (409 Conflict) oleh API jika masih memiliki divisi atau anggota aktif.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(backgroundColor: AppTheme.rose600),
            child: const Text('Ya, Hapus Ormawa'),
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
          'Hapus divisi "${divisi.namaDivisi}"? Akan ditolak (HTTP 409) jika masih dipakai oleh anggota.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(backgroundColor: AppTheme.rose600),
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
            style: FilledButton.styleFrom(backgroundColor: AppTheme.rose600),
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

  Future<void> _createAnggota() async {
    final user = _user;
    if (user == null) return;
    final outcome = await showAnggotaCreateDialog(
      context,
      repository: widget.repository,
      idUkm: widget.ukmId,
      namaUkm: _ukm?.namaUkm ?? 'Organisasi',
      user: user,
      divisiList: _divisiList,
    );
    if (!mounted) return;
    if (outcome == FormDialogResult.saved) {
      _dirty = true;
      showSuccessSnackBar(
        context,
        user.isMahasiswa
            ? 'Pendaftaran dikirim ke ${_ukm?.namaUkm ?? 'Ormawa'}! Menunggu persetujuan pengurus (pending).'
            : 'Anggota berhasil didaftarkan dengan status pending (menunggu ACC pengurus).',
      );
      await Future.wait([
        _loadAnggota(targetPage: 1),
        _loadPengurusPreview(),
        if (_canManage) _loadPendingCount(),
      ]);
    }
  }

  Future<void> _approvePendingAnggota(AnggotaModel anggota) async {
    final jabatanId = anggota.idJabatan;
    if (jabatanId == null) {
      await _editAnggota(anggota);
      return;
    }
    try {
      await widget.repository.updateAnggota(
        idKeanggotaan: anggota.idKeanggotaan,
        idDivisi: anggota.idDivisi,
        idJabatan: jabatanId,
        status: 'aktif',
        version: anggota.version,
      );
      if (!mounted) return;
      _dirty = true;
      showSuccessSnackBar(
        context,
        'Pendaftaran "${anggota.nama}" disetujui dan sekarang Aktif.',
      );
      await Future.wait([
        _loadAnggota(),
        _loadPengurusPreview(),
        _loadPendingCount(),
        _loadDetail(),
      ]);
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.isActiveOrmawaConflict) {
        await showActiveOrmawaConflictDialog(context, error: e);
      } else if (e.isConflict) {
        final reload = await showConflictReloadDialog(
          context,
          error: e,
          sentVersion: anggota.version,
        );
        if (reload && mounted) {
          await Future.wait([
            _loadAnggota(),
            _loadPengurusPreview(),
            _loadPendingCount(),
          ]);
        }
      } else {
        showErrorSnackBar(context, e);
      }
    }
  }

  Future<void> _rejectPendingAnggota(AnggotaModel anggota) async {
    final jabatanId = anggota.idJabatan;
    if (jabatanId == null) {
      await _editAnggota(anggota);
      return;
    }
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Tolak Pendaftaran?'),
        content: Text(
          'Pendaftaran "${anggota.nama}" akan diubah statusnya menjadi ditolak (version v${anggota.version}).',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(backgroundColor: AppTheme.rose600),
            child: const Text('Ya, Tolak'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;

    try {
      await widget.repository.updateAnggota(
        idKeanggotaan: anggota.idKeanggotaan,
        idDivisi: anggota.idDivisi,
        idJabatan: jabatanId,
        status: 'ditolak',
        version: anggota.version,
      );
      if (!mounted) return;
      _dirty = true;
      showSuccessSnackBar(
        context,
        'Pendaftaran "${anggota.nama}" ditolak.',
      );
      await Future.wait([
        _loadAnggota(),
        _loadPengurusPreview(),
        _loadPendingCount(),
      ]);
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.isActiveOrmawaConflict) {
        await showActiveOrmawaConflictDialog(context, error: e);
      } else if (e.isConflict) {
        final reload = await showConflictReloadDialog(
          context,
          error: e,
          sentVersion: anggota.version,
        );
        if (reload && mounted) {
          await Future.wait([
            _loadAnggota(),
            _loadPengurusPreview(),
            _loadPendingCount(),
          ]);
        }
      } else {
        showErrorSnackBar(context, e);
      }
    }
  }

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
      await Future.wait([
        _loadAnggota(),
        _loadPengurusPreview(),
        if (_canManage) _loadPendingCount(),
        _loadDetail(),
      ]);
    } else if (outcome == FormDialogResult.reloadNeeded) {
      await Future.wait([
        _loadAnggota(),
        _loadPengurusPreview(),
        if (_canManage) _loadPendingCount(),
      ]);
    }
  }

  Future<void> _quickAssignPengurus({AnggotaModel? anggota}) async {
    final ukm = _ukm;
    if (ukm == null || !_isAdmin) return;
    final result = await showQuickAssignPengurusDialog(
      context,
      repository: widget.repository,
      ukm: ukm,
      targetAnggota: anggota,
    );
    if (result == null || !mounted) return;
    await Future.wait([
      _loadPengurusAccounts(),
      if (result.anggotaUpdated) _loadAnggota(),
      if (result.anggotaUpdated) _loadPengurusPreview(),
    ]);
    if (result.anggotaUpdated) {
      _dirty = true;
    }
    if (!mounted) return;
    await showCreatedCredentialsDialog(context, result: result);
  }

  Future<void> _leaveUkm(AnggotaModel anggota, {required bool isSelf}) async {
    final isCancelPending = isSelf && anggota.isPending;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          isCancelPending
              ? 'Batalkan Pendaftaran?'
              : (isSelf ? 'Keluar dari Ormawa?' : 'Keluarkan Anggota?'),
        ),
        content: Text(
          isCancelPending
              ? 'Pendaftaran Anda yang sedang menunggu persetujuan di "${_ukm?.namaUkm ?? 'Ormawa ini'}" akan dibatalkan (status berubah menjadi keluar).'
              : (isSelf
                  ? 'Status keanggotaan Anda di "${_ukm?.namaUkm ?? 'Ormawa ini'}" akan berubah menjadi keluar. Riwayat keanggotaan tetap tersimpan.'
                  : 'Status keanggotaan "${anggota.nama}" akan diubah menjadi keluar (version v${anggota.version}). Riwayat tetap tersimpan.'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(backgroundColor: AppTheme.rose600),
            child: Text(
              isCancelPending
                  ? 'Ya, Batalkan'
                  : (isSelf ? 'Ya, Keluar' : 'Keluarkan'),
            ),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;

    try {
      await widget.repository.leaveUkm(
        idKeanggotaan: anggota.idKeanggotaan,
        version: anggota.version,
      );
      if (!mounted) return;
      _dirty = true;
      final namaOrmawa = _ukm?.namaUkm ?? 'Ormawa';
      final feedback = isCancelPending
          ? 'Pendaftaran di $namaOrmawa berhasil dibatalkan.'
          : (isSelf
              ? 'Berhasil keluar dari $namaOrmawa.'
              : '${anggota.nama} telah dikeluarkan dari $namaOrmawa.');
      showSuccessSnackBar(context, feedback);
      await Future.wait([
        _loadAnggota(),
        _loadPengurusPreview(),
        if (_canManage) _loadPendingCount(),
      ]);
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.isConflict) {
        final reload = await showConflictReloadDialog(
          context,
          error: e,
          sentVersion: anggota.version,
        );
        if (reload && mounted) {
          await Future.wait([
            _loadAnggota(),
            _loadPengurusPreview(),
            if (_canManage) _loadPendingCount(),
          ]);
        }
      } else {
        showErrorSnackBar(context, e);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = _ukm?.namaUkm ?? 'Detail Ormawa #${widget.ukmId}';

    return PopScope<bool>(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          Navigator.of(context).pop(_dirty);
        }
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => Navigator.of(context).pop(_dirty),
          ),
          title: Row(
            children: [
              const Text(
                'Data Ormawa',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                  color: AppTheme.textMuted,
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 4),
                child: Icon(
                  Icons.chevron_right,
                  size: 16,
                  color: AppTheme.inputBorder,
                ),
              ),
              Expanded(
                child: Text(
                  title,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: OutlinedButton.icon(
                onPressed: _loadAll,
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
        body: _buildScrollBody(),
      ),
    );
  }

  Widget _buildScrollBody() {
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
    final totalAnggota = _anggotaMeta.total > 0
        ? _anggotaMeta.total
        : (_ukm?.jumlahAnggota ?? _anggotaList.length);
    final totalKegiatan = _kegiatanMeta.total > 0
        ? _kegiatanMeta.total
        : (_ukm?.jumlahKegiatan ?? _kegiatanList.length);

    return RefreshIndicator(
      onRefresh: _loadAll,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          // Header Profil UKM Card (matching ukm/detail.php)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      StatusBadge.jenis(ukm.jenis),
                      if (ukm.namaKategori != null)
                        StatusBadge(
                          label: ukm.namaKategori!,
                          color: AppTheme.slate700,
                          backgroundColor: AppTheme.slate100,
                          borderColor: Colors.transparent,
                        ),
                      StatusBadge.status(ukm.status),
                      StatusBadge.version(ukm.version),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    ukm.namaUkm,
                    style: const TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.textPrimary,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    (ukm.deskripsi == null || ukm.deskripsi!.isEmpty)
                        ? 'Belum ada deskripsi organisasi.'
                        : ukm.deskripsi!,
                    style: TextStyle(
                      fontSize: 13.5,
                      height: 1.5,
                      fontStyle:
                          (ukm.deskripsi == null || ukm.deskripsi!.isEmpty)
                              ? FontStyle.italic
                              : FontStyle.normal,
                      color: (ukm.deskripsi == null || ukm.deskripsi!.isEmpty)
                          ? AppTheme.textMuted
                          : AppTheme.slate600,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (_canManage)
                        FilledButton.icon(
                          onPressed: _editUkm,
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 38),
                            padding:
                                const EdgeInsets.symmetric(horizontal: 14),
                          ),
                          icon: const Icon(Icons.edit_outlined, size: 15),
                          label: Text(
                            _isAdmin ? 'Edit Ormawa' : 'Edit Deskripsi',
                            style: const TextStyle(fontSize: 12.5),
                          ),
                        )
                      else
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.slate100,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.lock_outline,
                                size: 14,
                                color: AppTheme.textSecondary,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                (_user?.isMahasiswa ?? false)
                                    ? 'Mode Mahasiswa (Baca & Keluar Mandiri)'
                                    : 'Hanya Baca (Bukan Ormawa Anda)',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  color: AppTheme.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      if (_isAdmin)
                        FilledButton.icon(
                          onPressed: _deleteUkm,
                          style: FilledButton.styleFrom(
                            backgroundColor: AppTheme.rose50,
                            foregroundColor: AppTheme.rose700,
                            minimumSize: const Size(0, 38),
                            padding:
                                const EdgeInsets.symmetric(horizontal: 12),
                          ),
                          icon: const Icon(Icons.delete_outline, size: 15),
                          label: const Text(
                            'Hapus',
                            style: TextStyle(fontSize: 12.5),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const Divider(height: 1, color: AppTheme.slate100),
                  const SizedBox(height: 12),
                  // Dark-pill Navigation Tabs matching ukm/detail.php
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _DetailTabPill(
                          icon: Icons.description_outlined,
                          label: 'Ringkasan',
                          selected: _activeTab == 0,
                          onTap: () => setState(() => _activeTab = 0),
                        ),
                        const SizedBox(width: 6),
                        _DetailTabPill(
                          icon: Icons.people_outline,
                          label: 'Pengurus & Anggota',
                          count: totalAnggota,
                          selected: _activeTab == 1,
                          onTap: () => setState(() => _activeTab = 1),
                        ),
                        const SizedBox(width: 6),
                        _DetailTabPill(
                          icon: Icons.layers_outlined,
                          label: 'Divisi',
                          count: _divisiList.length,
                          selected: _activeTab == 2,
                          onTap: () => setState(() => _activeTab = 2),
                        ),
                        const SizedBox(width: 6),
                        _DetailTabPill(
                          icon: Icons.calendar_month_outlined,
                          label: 'Kegiatan',
                          count: totalKegiatan,
                          selected: _activeTab == 3,
                          onTap: () => setState(() => _activeTab = 3),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          // Active tab body
          switch (_activeTab) {
            0 => _buildRingkasanSection(ukm, totalAnggota, totalKegiatan),
            1 => _buildAnggotaSection(),
            2 => _buildDivisiSection(),
            _ => _buildKegiatanSection(),
          },
        ],
      ),
    );
  }

  // ==================== TAB 0: RINGKASAN ====================
  Widget _buildPendingQueueBanner() {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: AppTheme.amber50,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.amber200),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppTheme.amber100,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.hourglass_top_rounded,
              size: 18,
              color: AppTheme.amber800,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$_pendingCount Pendaftaran Menunggu ACC',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.amber800,
                  ),
                ),
                const SizedBox(height: 1),
                const Text(
                  'Setujui atau tolak pendaftar baru di tab Pengurus & Anggota.',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: AppTheme.amber800,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(
            onPressed: () {
              setState(() {
                _activeTab = 1;
                _onlyPengurusFilter = false;
                _anggotaStatusFilter = 'pending';
              });
              _loadAnggota(targetPage: 1);
            },
            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.amber800,
              foregroundColor: Colors.white,
              minimumSize: const Size(0, 34),
              padding: const EdgeInsets.symmetric(horizontal: 11),
            ),
            child: const Text(
              'Tinjau',
              style: TextStyle(fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRingkasanSection(
    UkmModel ukm,
    int totalAnggota,
    int totalKegiatan,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_canManage && _pendingCount > 0) ...[
          _buildPendingQueueBanner(),
          const SizedBox(height: 14),
        ],
        // Statistik Cepat (2x2 Grid matching ukm/detail.php)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Statistik Cepat',
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                GridView.count(
                  crossAxisCount: 2,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  childAspectRatio: 2.0,
                  children: [
                    _QuickStatTile(
                      label: 'Total Anggota',
                      value: '$totalAnggota',
                      onTap: () => setState(() => _activeTab = 1),
                    ),
                    _QuickStatTile(
                      label: 'Divisi',
                      value: '${_divisiList.length}',
                      onTap: () => setState(() => _activeTab = 2),
                    ),
                    _QuickStatTile(
                      label: 'Kegiatan',
                      value: '$totalKegiatan',
                      onTap: () => setState(() => _activeTab = 3),
                    ),
                    _QuickStatTile(
                      label: 'Versi Ormawa',
                      value: 'v${ukm.version}',
                      isAmber: true,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        // Pengurus Aktif Card (matching ukm/detail.php)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Pengurus Aktif',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Anggota dengan jabatan pengurus pada organisasi ini',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: () {
                        setState(() {
                          _activeTab = 1;
                          _onlyPengurusFilter = true;
                        });
                        _loadAnggota(targetPage: 1);
                      },
                      child: const Text('Kelola →'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (_pengurusPreview.isEmpty)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: AppTheme.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppTheme.cardBorder),
                    ),
                    child: const Text(
                      'Belum ada pengurus aktif yang ditetapkan pada Ormawa ini.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  )
                else
                  ..._pengurusPreview.take(6).map((p) {
                    final initials = p.nama.trim().length >= 2
                        ? p.nama.trim().substring(0, 2).toUpperCase()
                        : p.nama.trim().toUpperCase();
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppTheme.surface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppTheme.cardBorder),
                        ),
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 19,
                              backgroundColor: AppTheme.indigo100,
                              child: Text(
                                initials,
                                style: const TextStyle(
                                  color: AppTheme.indigo800,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    p.nama,
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.textPrimary,
                                    ),
                                  ),
                                  if (p.namaJabatan != null)
                                    Text(
                                      p.namaJabatan!,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: AppTheme.indigo700,
                                      ),
                                    ),
                                  Text(
                                    '${p.prodi ?? '-'}${p.namaDivisi != null ? ' · Divisi ${p.namaDivisi}' : ''}',
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      color: AppTheme.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                const SizedBox(height: 12),
                const Divider(height: 1, color: AppTheme.slate100),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Kegiatan Terbaru',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => setState(() => _activeTab = 3),
                      child: const Text('Lihat Semua →'),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                if (_kegiatanList.isEmpty)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppTheme.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppTheme.cardBorder),
                    ),
                    child: const Text(
                      'Belum ada agenda kegiatan terdaftar.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  )
                else
                  ..._kegiatanList.take(3).map(
                        (keg) => Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppTheme.cardBorder),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        keg.namaKegiatan,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 13.5,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        '${_formatDateTime(keg.tanggalMulai)}${keg.lokasi != null ? ' · ${keg.lokasi}' : ''}',
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          color: AppTheme.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                StatusBadge.version(keg.version),
                              ],
                            ),
                          ),
                        ),
                      ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        // Dark Card: Proteksi Konflik Update (K7) matching ukm/detail.php
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppTheme.darkBg,
            borderRadius: BorderRadius.circular(16),
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.shield_outlined,
                    size: 16,
                    color: AppTheme.brand200,
                  ),
                  SizedBox(width: 8),
                  Text(
                    'Proteksi Konflik Update (K7)',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.brand200,
                    ),
                  ),
                ],
              ),
              SizedBox(height: 8),
              Text(
                'Setiap perubahan data Ormawa, Kegiatan, dan Keanggotaan mengirim nomor version terakhir. Jika App Web atau pengguna lain mengubah data lebih dulu, server membalas 409 Conflict sehingga data tidak saling menimpa.',
                style: TextStyle(
                  fontSize: 12,
                  color: Color(0xFFCBD5E1),
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ==================== TAB 1: PENGURUS & ANGGOTA ====================
  Widget _buildAnggotaSection() {
    final user = _user;
    final currentUsername = user?.username ?? '';
    final isMahasiswa = user?.isMahasiswa ?? false;
    final isUkmAktif = (_ukm?.status.toLowerCase() ?? 'aktif') == 'aktif';
    final canRegisterMember = (_canManage || isMahasiswa) && isUkmAktif;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Sky info banner + Register / Join button matching ukm/detail.php
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppTheme.sky50,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppTheme.sky200),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline, size: 17, color: AppTheme.sky600),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Pendaftaran anggota baru otomatis berstatus pending (menunggu persetujuan pengurus/admin) melalui sp_daftar_anggota. Pembaruan status/jabatan dan keluar Ormawa dilindungi optimistic locking.',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.sky900,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
              if (canRegisterMember || _isAdmin) ...[
                const SizedBox(height: 10),
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (_isAdmin)
                      OutlinedButton.icon(
                        onPressed: () => _quickAssignPengurus(),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppTheme.indigo700,
                          side: const BorderSide(color: AppTheme.indigo100),
                          backgroundColor: Colors.white,
                          minimumSize: const Size(0, 38),
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                        ),
                        icon: const Icon(
                          Icons.admin_panel_settings_outlined,
                          size: 16,
                        ),
                        label: const Text(
                          'Buat Akun Pengurus',
                          style: TextStyle(fontSize: 12.5),
                        ),
                      ),
                    if (canRegisterMember)
                      FilledButton.icon(
                        onPressed: _createAnggota,
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 38),
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                        ),
                        icon: const Icon(Icons.person_add_alt_1, size: 16),
                        label: Text(
                          isMahasiswa
                              ? 'Ajukan Pendaftaran Ormawa'
                              : 'Daftar Anggota (NIM)',
                          style: const TextStyle(fontSize: 12.5),
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),

        if (_canManage &&
            _pendingCount > 0 &&
            _anggotaStatusFilter != 'pending') ...[
          _buildPendingQueueBanner(),
          const SizedBox(height: 12),
        ],

        if (_isAdmin && _pengurusAccounts.isNotEmpty) ...[
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppTheme.indigo50,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppTheme.indigo100),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.vpn_key_outlined,
                      size: 15,
                      color: AppTheme.indigo700,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Akun Login Pengurus ${_ukm?.namaUkm ?? 'Ormawa'} (${_pengurusAccounts.length})',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.indigo800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: _pengurusAccounts
                      .map(
                        (acc) => ActionChip(
                          avatar: const Icon(
                            Icons.person_outline,
                            size: 15,
                            color: AppTheme.indigo700,
                          ),
                          label: Text(
                            '@${acc.username}',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontFamily: 'monospace',
                              fontWeight: FontWeight.w600,
                              color: AppTheme.indigo800,
                            ),
                          ),
                          backgroundColor: Colors.white,
                          side: const BorderSide(color: AppTheme.indigo100),
                          visualDensity: VisualDensity.compact,
                          onPressed: () => showUserDetailDialog(
                            context,
                            user: acc,
                            repository: widget.repository,
                            onUpdated: _loadPengurusAccounts,
                          ),
                        ),
                      )
                      .toList(),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],

        // Filter card
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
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
                    prefixIcon: const Icon(
                      Icons.search,
                      size: 19,
                      color: AppTheme.textMuted,
                    ),
                    isDense: true,
                    suffixIcon: _anggotaSearchController.text.isNotEmpty
                        ? IconButton(
                            onPressed: () {
                              _anggotaSearchController.clear();
                              _loadAnggota(targetPage: 1);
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
                      FilterChip(
                        label: const Text('Hanya Pengurus'),
                        selected: _onlyPengurusFilter,
                        visualDensity: VisualDensity.compact,
                        onSelected: (val) {
                          setState(() => _onlyPengurusFilter = val);
                          _loadAnggota(targetPage: 1);
                        },
                      ),
                      const SizedBox(width: 8),
                      for (final entry in [
                        (null, 'Semua Status'),
                        (
                          'pending',
                          _pendingCount > 0
                              ? 'Pending ($_pendingCount)'
                              : 'Pending',
                        ),
                        ('aktif', 'Aktif'),
                        ('nonaktif', 'Nonaktif'),
                        ('keluar', 'Keluar'),
                        ('ditolak', 'Ditolak'),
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
                        const SizedBox(width: 4),
                        DropdownButtonHideUnderline(
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: AppTheme.cardBorder),
                            ),
                            child: DropdownButton<int?>(
                              value: _anggotaDivisiFilter,
                              isDense: true,
                              hint: const Text(
                                'Semua Divisi',
                                style: TextStyle(fontSize: 12),
                              ),
                              items: [
                                const DropdownMenuItem<int?>(
                                  value: null,
                                  child: Text(
                                    'Semua Divisi',
                                    style: TextStyle(fontSize: 12),
                                  ),
                                ),
                                ..._divisiList.map(
                                  (d) => DropdownMenuItem<int?>(
                                    value: d.idDivisi,
                                    child: Text(
                                      d.namaDivisi,
                                      style: const TextStyle(fontSize: 12),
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
        ),
        const SizedBox(height: 12),

        if (_loadingAnggota && _anggotaList.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 48),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_anggotaError != null && _anggotaList.isEmpty)
          ApiErrorView(
            message: _anggotaError!.message,
            statusCode: _anggotaError!.statusCode,
            onRetry: _loadAnggota,
          )
        else if (_anggotaList.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: const Text(
                'Belum ada data anggota yang sesuai filter.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppTheme.textSecondary),
              ),
            ),
          )
        else ...[
          if (_loadingAnggota) ...[
            const LinearProgressIndicator(),
            const SizedBox(height: 10),
          ],
          ..._anggotaList.map((anggota) {
            final isSelf = (user?.idMahasiswa != null &&
                    anggota.idMahasiswa != null &&
                    anggota.idMahasiswa == user!.idMahasiswa) ||
                (user?.nim != null &&
                    anggota.nim.isNotEmpty &&
                    anggota.nim == user!.nim) ||
                (currentUsername.isNotEmpty &&
                    anggota.nim.isNotEmpty &&
                    anggota.nim == currentUsername);
            final canSelfLeave = isMahasiswa &&
                isSelf &&
                !anggota.isKeluar &&
                !anggota.isDitolak;
            final matchedPengurusAccount =
                _isAdmin && anggota.isPengurus
                    ? _findPengurusAccountFor(anggota)
                    : null;

            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Card(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(
                    color: isSelf ? AppTheme.brand600 : AppTheme.cardBorder,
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
                                    fontSize: 14.5,
                                    color: AppTheme.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${anggota.nim.isNotEmpty ? anggota.nim : 'NIM —'} · ${anggota.prodi ?? '-'}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontFamily: 'monospace',
                                    color: AppTheme.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          StatusBadge.version(anggota.version),
                        ],
                      ),
                      const SizedBox(height: 9),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          StatusBadge.status(anggota.status),
                          if (anggota.namaJabatan != null)
                            StatusBadge(
                              label: anggota.namaJabatan!,
                              color: anggota.isPengurus
                                  ? AppTheme.indigo800
                                  : AppTheme.slate700,
                              backgroundColor: anggota.isPengurus
                                  ? AppTheme.indigo100
                                  : AppTheme.slate100,
                              borderColor: Colors.transparent,
                            ),
                          if (anggota.isPengurus)
                            const StatusBadge(
                              label: 'Pengurus',
                              color: AppTheme.indigo800,
                              backgroundColor: AppTheme.indigo50,
                              borderColor: AppTheme.indigo100,
                            ),
                          StatusBadge(
                            label: anggota.namaDivisi ?? 'Tanpa divisi',
                            color: AppTheme.brand800,
                            backgroundColor: AppTheme.brand50,
                            borderColor: AppTheme.brand100,
                          ),
                          if (isSelf)
                            const StatusBadge(
                              label: 'Anda',
                              color: AppTheme.amber800,
                              backgroundColor: AppTheme.amber100,
                              borderColor: Colors.transparent,
                            ),
                        ],
                      ),
                      if (anggota.tanggalGabung != null ||
                          anggota.tanggalKeluar != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          'Bergabung: ${anggota.tanggalGabung ?? '-'}${anggota.tanggalKeluar != null ? '  ·  Keluar: ${anggota.tanggalKeluar}' : ''}',
                          style: const TextStyle(
                            fontSize: 11,
                            fontFamily: 'monospace',
                            color: AppTheme.textMuted,
                          ),
                        ),
                      ],
                      if (isSelf && anggota.isPending) ...[
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.amber50,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: AppTheme.amber200),
                          ),
                          child: const Row(
                            children: [
                              Icon(
                                Icons.schedule,
                                size: 14,
                                color: AppTheme.amber800,
                              ),
                              SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'Pendaftaran Anda sedang menunggu persetujuan pengurus organisasi ini.',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: AppTheme.amber800,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      if (_canManage || canSelfLeave) ...[
                        const SizedBox(height: 10),
                        Align(
                          alignment: Alignment.centerRight,
                          child: Wrap(
                            alignment: WrapAlignment.end,
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              if (_canManage && anggota.isPending) ...[
                                _ActionPillButton(
                                  label: 'Setujui',
                                  bg: AppTheme.emerald50,
                                  fg: AppTheme.emerald700,
                                  onTap: () => _approvePendingAnggota(anggota),
                                ),
                                _ActionPillButton(
                                  label: 'Tolak',
                                  bg: AppTheme.rose50,
                                  fg: AppTheme.rose700,
                                  onTap: () => _rejectPendingAnggota(anggota),
                                ),
                              ],
                              if (_isAdmin &&
                                  anggota.isPengurus &&
                                  anggota.isAktif)
                                matchedPengurusAccount != null
                                    ? _ActionPillButton(
                                        label:
                                            'Akun: @${matchedPengurusAccount.username}',
                                        bg: AppTheme.emerald50,
                                        fg: AppTheme.emerald700,
                                        onTap: () => showUserDetailDialog(
                                          context,
                                          user: matchedPengurusAccount,
                                          repository: widget.repository,
                                          onUpdated: _loadPengurusAccounts,
                                        ),
                                      )
                                    : _ActionPillButton(
                                        label: '+ Buat Akun Login',
                                        bg: AppTheme.indigo50,
                                        fg: AppTheme.indigo700,
                                        onTap: () => _quickAssignPengurus(
                                          anggota: anggota,
                                        ),
                                      ),
                              if (_canManage)
                                _ActionPillButton(
                                  label: 'Ubah',
                                  bg: AppTheme.brand50,
                                  fg: AppTheme.brand700,
                                  onTap: () => _editAnggota(anggota),
                                ),
                              if (_canManage &&
                                  !anggota.isKeluar &&
                                  !anggota.isPending &&
                                  !anggota.isDitolak)
                                _ActionPillButton(
                                  label: 'Keluar',
                                  bg: AppTheme.rose50,
                                  fg: AppTheme.rose700,
                                  onTap: () =>
                                      _leaveUkm(anggota, isSelf: isSelf),
                                ),
                              if (canSelfLeave && !_canManage)
                                _ActionPillButton(
                                  label: anggota.isPending
                                      ? 'Batalkan Pendaftaran'
                                      : 'Keluar dari Ormawa',
                                  bg: AppTheme.rose50,
                                  fg: AppTheme.rose700,
                                  onTap: () =>
                                      _leaveUkm(anggota, isSelf: true),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            );
          }),
          if (!_onlyPengurusFilter)
            PaginationBar(
              meta: _anggotaMeta,
              isLoading: _loadingAnggota,
              onPageChanged: (page) => _loadAnggota(targetPage: page),
            ),
        ],
      ],
    );
  }

  // ==================== TAB 2: DIVISI ====================
  Widget _buildDivisiSection() {
    if (_loadingDivisi && _divisiList.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 48),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_divisiError != null && _divisiList.isEmpty) {
      return ApiErrorView(
        message: _divisiError!.message,
        statusCode: _divisiError!.statusCode,
        onRetry: _loadDivisi,
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Daftar Divisi (${_divisiList.length})',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        'Divisi yang masih dipakai anggota ditolak hapus (HTTP 409).',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                if (_canManage)
                  FilledButton.icon(
                    onPressed: _createDivisi,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 38),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                    ),
                    icon: const Icon(Icons.add, size: 16),
                    label: const Text('Tambah', style: TextStyle(fontSize: 12)),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            if (_divisiList.isEmpty)
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: AppTheme.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppTheme.cardBorder),
                ),
                child: const Text(
                  'Belum ada divisi pada Ormawa ini.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppTheme.textSecondary),
                ),
              )
            else
              ..._divisiList.map(
                (divisi) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 11,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppTheme.cardBorder),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: AppTheme.brand50,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            Icons.layers_outlined,
                            size: 18,
                            color: AppTheme.brand700,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                divisi.namaDivisi,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.textPrimary,
                                ),
                              ),
                              Text(
                                'ID #${divisi.idDivisi}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontFamily: 'monospace',
                                  color: AppTheme.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (_canManage)
                          IconButton(
                            tooltip: 'Hapus divisi',
                            onPressed: () => _deleteDivisi(divisi),
                            icon: const Icon(
                              Icons.delete_outline,
                              size: 19,
                              color: AppTheme.rose600,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // ==================== TAB 3: KEGIATAN ====================
  Widget _buildKegiatanSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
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
                      prefixIcon: const Icon(
                        Icons.search,
                        size: 19,
                        color: AppTheme.textMuted,
                      ),
                      isDense: true,
                      suffixIcon: _kegiatanSearchController.text.isNotEmpty
                          ? IconButton(
                              onPressed: () {
                                _kegiatanSearchController.clear();
                                _loadKegiatan(targetPage: 1);
                              },
                              icon: const Icon(Icons.clear, size: 18),
                            )
                          : null,
                    ),
                  ),
                ),
                if (_canManage) ...[
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    onPressed: () => _openKegiatanForm(),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 42),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                    ),
                    icon: const Icon(Icons.add, size: 16),
                    label: const Text('Tambah', style: TextStyle(fontSize: 12)),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (_loadingKegiatan && _kegiatanList.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 48),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_kegiatanError != null && _kegiatanList.isEmpty)
          ApiErrorView(
            message: _kegiatanError!.message,
            statusCode: _kegiatanError!.statusCode,
            onRetry: _loadKegiatan,
          )
        else if (_kegiatanList.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 38, horizontal: 20),
              child: const Column(
                children: [
                  Icon(
                    Icons.event_busy_outlined,
                    size: 40,
                    color: AppTheme.textMuted,
                  ),
                  SizedBox(height: 8),
                  Text(
                    'Belum ada kegiatan',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppTheme.slate700,
                    ),
                  ),
                  SizedBox(height: 3),
                  Text(
                    'Agenda kegiatan Ormawa akan tampil sinkron di App Web & App Mobile.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          )
        else ...[
          if (_loadingKegiatan) ...[
            const LinearProgressIndicator(),
            const SizedBox(height: 10),
          ],
          ..._kegiatanList.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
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
                                fontSize: 15,
                                color: AppTheme.textPrimary,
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
                            size: 14.5,
                            color: AppTheme.brand700,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              '${_formatDateTime(item.tanggalMulai)} — ${_formatDateTime(item.tanggalSelesai)}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppTheme.slate600,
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
                              size: 14.5,
                              color: AppTheme.textMuted,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                item.lokasi!,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppTheme.slate600,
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
                            fontSize: 12.5,
                            color: AppTheme.textSecondary,
                            height: 1.45,
                          ),
                        ),
                      ],
                      if (_canManage) ...[
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            _ActionPillButton(
                              label: 'Edit',
                              bg: AppTheme.brand50,
                              fg: AppTheme.brand700,
                              onTap: () => _openKegiatanForm(existing: item),
                            ),
                            const SizedBox(width: 8),
                            _ActionPillButton(
                              label: 'Hapus',
                              bg: AppTheme.rose50,
                              fg: AppTheme.rose700,
                              onTap: () => _deleteKegiatan(item),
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
      ],
    );
  }
}

class _DetailTabPill extends StatelessWidget {
  const _DetailTabPill({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.count,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final int? count;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(11),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? AppTheme.textPrimary : Colors.transparent,
          borderRadius: BorderRadius.circular(11),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 15,
              color: selected ? Colors.white : AppTheme.slate600,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: selected ? Colors.white : AppTheme.slate600,
              ),
            ),
            if (count != null) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: selected
                      ? Colors.white.withValues(alpha: 0.20)
                      : AppTheme.cardBorder,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontFamily: 'monospace',
                    fontWeight: FontWeight.w700,
                    color: selected ? Colors.white : AppTheme.slate700,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _QuickStatTile extends StatelessWidget {
  const _QuickStatTile({
    required this.label,
    required this.value,
    this.isAmber = false,
    this.onTap,
  });

  final String label;
  final String value;
  final bool isAmber;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: isAmber ? AppTheme.amber50 : AppTheme.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isAmber ? AppTheme.amber200 : AppTheme.cardBorder,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: isAmber ? AppTheme.amber800 : AppTheme.textSecondary,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              value,
              style: TextStyle(
                fontSize: 20,
                fontFamily: 'monospace',
                fontWeight: FontWeight.w800,
                color: isAmber ? AppTheme.amber800 : AppTheme.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionPillButton extends StatelessWidget {
  const _ActionPillButton({
    required this.label,
    required this.bg,
    required this.fg,
    required this.onTap,
  });

  final String label;
  final Color bg;
  final Color fg;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: fg,
          ),
        ),
      ),
    );
  }
}
