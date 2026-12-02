import 'package:flutter/material.dart';

import '../../core/api_exception.dart';
import '../../models/anggota_model.dart';
import '../../models/divisi_model.dart';
import '../../models/master_models.dart';
import '../../services/ormawa_repository.dart';
import '../../widgets/api_error_view.dart';
import '../../widgets/jabatan_autocomplete_field.dart';
import '../../widgets/status_badge.dart';
import 'dialog_result.dart';

Future<FormDialogResult?> showAnggotaFormDialog(
  BuildContext context, {
  required OrmawaRepository repository,
  required AnggotaModel anggota,
  required List<DivisiModel> divisiList,
}) {
  return showDialog<FormDialogResult>(
    context: context,
    barrierDismissible: false,
    builder: (context) => _AnggotaFormDialog(
      repository: repository,
      anggota: anggota,
      divisiList: divisiList,
    ),
  );
}

class _AnggotaFormDialog extends StatefulWidget {
  const _AnggotaFormDialog({
    required this.repository,
    required this.anggota,
    required this.divisiList,
  });

  final OrmawaRepository repository;
  final AnggotaModel anggota;
  final List<DivisiModel> divisiList;

  @override
  State<_AnggotaFormDialog> createState() => _AnggotaFormDialogState();
}

class _AnggotaFormDialogState extends State<_AnggotaFormDialog> {
  List<JabatanModel> _jabatanList = const [];
  bool _loadingMaster = true;
  bool _submitting = false;

  int? _selectedDivisiId;
  int? _selectedJabatanId;
  String? _customNamaJabatan;
  bool _customIsPengurus = false;
  String _selectedStatus = 'aktif';

  String? _bannerError;
  Map<String, String> _fieldErrors = const {};

  @override
  void initState() {
    super.initState();
    _selectedDivisiId = widget.anggota.idDivisi;
    _selectedJabatanId = widget.anggota.idJabatan;
    final rawStatus = widget.anggota.status.trim().toLowerCase();
    _selectedStatus = AnggotaModel.allowedStatus.contains(rawStatus)
        ? rawStatus
        : 'aktif';
    _loadJabatan();
  }

  Future<void> _loadJabatan() async {
    setState(() {
      _loadingMaster = true;
      _bannerError = null;
    });
    try {
      final list = await widget.repository.getJabatan();
      if (!mounted) return;
      int? matchedId = _selectedJabatanId;
      if (matchedId == null && widget.anggota.namaJabatan != null) {
        final target = widget.anggota.namaJabatan!.toLowerCase();
        for (final j in list) {
          if (j.namaJabatan.toLowerCase() == target) {
            matchedId = j.idJabatan;
            break;
          }
        }
      }
      matchedId ??= list.isNotEmpty ? list.first.idJabatan : null;
      setState(() {
        _jabatanList = list;
        _selectedJabatanId = matchedId;
        _loadingMaster = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _bannerError = e.message;
        _loadingMaster = false;
      });
    }
  }

  Future<void> _submit() async {
    final customName = _customNamaJabatan?.trim() ?? '';
    final hasValidCustom = _selectedJabatanId == null && customName.length >= 2;
    if (_selectedJabatanId == null && !hasValidCustom) {
      setState(() {
        _fieldErrors = {
          'id_jabatan':
              'Jabatan wajib diisi (pilih dari saran atau ketik minimal 2 karakter).',
        };
      });
      return;
    }

    setState(() {
      _submitting = true;
      _bannerError = null;
      _fieldErrors = const {};
    });

    try {
      await widget.repository.updateAnggota(
        idKeanggotaan: widget.anggota.idKeanggotaan,
        idDivisi: _selectedDivisiId,
        idJabatan: _selectedJabatanId,
        namaJabatan: hasValidCustom ? customName : null,
        isPengurus: hasValidCustom ? _customIsPengurus : null,
        status: _selectedStatus,
        version: widget.anggota.version,
      );
      if (!mounted) return;
      Navigator.of(context).pop(FormDialogResult.saved);
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.isActiveOrmawaConflict) {
        setState(() {
          _bannerError = e.formattedDetails;
          _submitting = false;
        });
        await showActiveOrmawaConflictDialog(context, error: e);
        return;
      }
      if (e.isConflict) {
        setState(() => _submitting = false);
        final shouldReload = await showConflictReloadDialog(
          context,
          error: e,
          sentVersion: widget.anggota.version,
        );
        if (shouldReload && mounted) {
          Navigator.of(context).pop(FormDialogResult.reloadNeeded);
        }
        return;
      }
      setState(() {
        _bannerError = e.message;
        _fieldErrors = e.fieldErrors;
        _submitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final validDivisiIds = widget.divisiList.map((d) => d.idDivisi).toSet();
    final safeDivisiValue = validDivisiIds.contains(_selectedDivisiId)
        ? _selectedDivisiId
        : null;

    return AlertDialog(
      title: Row(
        children: [
          const Expanded(child: Text('Ubah Keanggotaan')),
          StatusBadge.version(widget.anggota.version),
        ],
      ),
      content: SizedBox(
        width: 400,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.anggota.nama,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    Text(
                      'NIM: ${widget.anggota.nim}',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: Colors.black54,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              if (_bannerError != null) ...[
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFFECACA)),
                  ),
                  child: Text(
                    _bannerError!,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: Color(0xFF991B1B),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              if (_loadingMaster)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Center(child: CircularProgressIndicator()),
                )
              else ...[
                DropdownButtonFormField<int?>(
                  key: ValueKey('div_$safeDivisiValue'),
                  initialValue: safeDivisiValue,
                  decoration: InputDecoration(
                    labelText: 'Divisi',
                    errorText: _fieldErrors['id_divisi'],
                  ),
                  items: [
                    const DropdownMenuItem<int?>(
                      value: null,
                      child: Text('Tanpa Divisi'),
                    ),
                    ...widget.divisiList.map(
                      (d) => DropdownMenuItem<int?>(
                        value: d.idDivisi,
                        child: Text(d.namaDivisi),
                      ),
                    ),
                  ],
                  onChanged: (value) => setState(() {
                    _selectedDivisiId = value;
                  }),
                ),
                const SizedBox(height: 12),
                JabatanAutocompleteField(
                  jabatanList: _jabatanList,
                  selectedJabatanId: _selectedJabatanId,
                  labelText: 'Jabatan *',
                  errorText: _fieldErrors['id_jabatan'] ??
                      _fieldErrors['nama_jabatan'],
                  onSelectionChanged: (sel) => setState(() {
                    _selectedJabatanId = sel.idJabatan;
                    _customNamaJabatan = sel.namaJabatanBaru;
                    _customIsPengurus = sel.isPengurus;
                    if (_fieldErrors.containsKey('id_jabatan') ||
                        _fieldErrors.containsKey('nama_jabatan')) {
                      final next = Map<String, String>.from(_fieldErrors)
                        ..remove('id_jabatan')
                        ..remove('nama_jabatan');
                      _fieldErrors = next;
                    }
                  }),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  key: ValueKey('st_$_selectedStatus'),
                  isExpanded: true,
                  initialValue: AnggotaModel.allowedStatus.contains(_selectedStatus)
                      ? _selectedStatus
                      : 'aktif',
                  decoration: InputDecoration(
                    labelText: 'Status Keanggotaan',
                    errorText: _fieldErrors['status'],
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: 'pending',
                      child: Text('Menunggu Persetujuan (Pending)'),
                    ),
                    DropdownMenuItem(value: 'aktif', child: Text('Aktif')),
                    DropdownMenuItem(
                      value: 'nonaktif',
                      child: Text('Nonaktif'),
                    ),
                    DropdownMenuItem(value: 'keluar', child: Text('Keluar')),
                    DropdownMenuItem(value: 'ditolak', child: Text('Ditolak')),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      setState(() => _selectedStatus = value);
                    }
                  },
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
          onPressed: (_submitting || _loadingMaster) ? null : _submit,
          child: _submitting
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Simpan'),
        ),
      ],
    );
  }
}
