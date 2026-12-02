import 'package:flutter/material.dart';

import '../../core/api_exception.dart';
import '../../core/app_theme.dart';
import '../../models/divisi_model.dart';
import '../../models/master_models.dart';
import '../../models/user_session.dart';
import '../../services/ormawa_repository.dart';
import '../../widgets/api_error_view.dart';
import '../../widgets/jabatan_autocomplete_field.dart';
import 'dialog_result.dart';

Future<FormDialogResult?> showAnggotaCreateDialog(
  BuildContext context, {
  required OrmawaRepository repository,
  required int idUkm,
  required String namaUkm,
  required UserProfile user,
  required List<DivisiModel> divisiList,
}) {
  return showDialog<FormDialogResult>(
    context: context,
    barrierDismissible: false,
    builder: (context) => _AnggotaCreateDialog(
      repository: repository,
      idUkm: idUkm,
      namaUkm: namaUkm,
      user: user,
      divisiList: divisiList,
    ),
  );
}

class _AnggotaCreateDialog extends StatefulWidget {
  const _AnggotaCreateDialog({
    required this.repository,
    required this.idUkm,
    required this.namaUkm,
    required this.user,
    required this.divisiList,
  });

  final OrmawaRepository repository;
  final int idUkm;
  final String namaUkm;
  final UserProfile user;
  final List<DivisiModel> divisiList;

  @override
  State<_AnggotaCreateDialog> createState() => _AnggotaCreateDialogState();
}

class _AnggotaCreateDialogState extends State<_AnggotaCreateDialog> {
  final _nimController = TextEditingController();
  final _namaController = TextEditingController();
  final _kelasController = TextEditingController();

  List<JabatanModel> _jabatanList = const [];
  bool _loadingMaster = false;
  bool _showFallback = false;
  bool _submitting = false;

  int? _selectedDivisiId;
  int? _selectedJabatanId;
  String? _customNamaJabatan;
  bool _customIsPengurus = false;

  String? _bannerError;
  Map<String, String> _fieldErrors = const {};

  bool get _isMahasiswaSelf => widget.user.isMahasiswa;
  bool get _nimLocked =>
      _isMahasiswaSelf && widget.user.effectiveNim != null;

  @override
  void initState() {
    super.initState();
    if (_isMahasiswaSelf && widget.user.effectiveNim != null) {
      _nimController.text = widget.user.effectiveNim!;
    }
    if (!_isMahasiswaSelf) {
      _loadJabatan();
    }
  }

  @override
  void dispose() {
    _nimController.dispose();
    _namaController.dispose();
    _kelasController.dispose();
    super.dispose();
  }

  Future<void> _loadJabatan() async {
    setState(() => _loadingMaster = true);
    try {
      final list = await widget.repository.getJabatan();
      if (!mounted) return;
      int? defaultId;
      for (final j in list) {
        if (j.namaJabatan.toLowerCase() == 'anggota') {
          defaultId = j.idJabatan;
          break;
        }
      }
      setState(() {
        _jabatanList = list;
        _selectedJabatanId = defaultId;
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
    if (!_isMahasiswaSelf &&
        _selectedJabatanId == null &&
        customName.isNotEmpty &&
        customName.length < 2) {
      setState(() {
        _fieldErrors = {
          'nama_jabatan': 'Nama jabatan baru minimal 2 karakter.',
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
      await widget.repository.createAnggota(
        idUkm: widget.idUkm,
        nim: _nimController.text,
        idDivisi: _selectedDivisiId,
        idJabatan: _isMahasiswaSelf ? null : _selectedJabatanId,
        namaJabatan: (!_isMahasiswaSelf && _selectedJabatanId == null && customName.isNotEmpty)
            ? customName
            : null,
        isPengurus: (!_isMahasiswaSelf && _selectedJabatanId == null && customName.isNotEmpty)
            ? _customIsPengurus
            : null,
        nama: _namaController.text,
        kelas: _kelasController.text,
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
      setState(() {
        _bannerError = e.message;
        _fieldErrors = e.fieldErrors;
        if (e.fieldErrors.containsKey('nama') ||
            e.fieldErrors.containsKey('kelas')) {
          _showFallback = true;
        }
        _submitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _isMahasiswaSelf
                ? 'Ajukan Pendaftaran ${widget.namaUkm}'
                : 'Daftarkan Anggota (NIM)',
            style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 2),
          Text(
            _isMahasiswaSelf
                ? 'Pendaftaran diverifikasi via API Mahasiswa dan berstatus pending hingga disetujui pengurus.'
                : 'Masukkan NIM mahasiswa untuk sinkronisasi API Mahasiswa. Status awal pendaftaran adalah pending (menunggu ACC).',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w400,
              color: AppTheme.textSecondary,
            ),
          ),
        ],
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
              TextField(
                controller: _nimController,
                enabled: !_nimLocked && !_submitting,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'NIM Mahasiswa *',
                  hintText: 'Contoh: 2305181001',
                  prefixIcon: const Icon(Icons.badge_outlined, size: 19),
                  errorText: _fieldErrors['nim'],
                  helperText: _nimLocked
                      ? 'Menggunakan NIM yang tertaut pada akun Anda.'
                      : null,
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int?>(
                key: ValueKey('div_create_$_selectedDivisiId'),
                initialValue: _selectedDivisiId,
                decoration: InputDecoration(
                  labelText: 'Divisi (opsional)',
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
                onChanged: (value) => setState(() => _selectedDivisiId = value),
              ),
              if (!_isMahasiswaSelf) ...[
                const SizedBox(height: 12),
                if (_loadingMaster)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 10),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else
                  JabatanAutocompleteField(
                    jabatanList: _jabatanList,
                    selectedJabatanId: _selectedJabatanId,
                    labelText: 'Jabatan Awal',
                    allowEmpty: true,
                    emptyHelperText:
                        'Kosongkan untuk default (Anggota), atau ketik jabatan baru bebas.',
                    errorText: _fieldErrors['id_jabatan'] ??
                        _fieldErrors['nama_jabatan'],
                    onSelectionChanged: (sel) => setState(() {
                      _selectedJabatanId = sel.idJabatan;
                      _customNamaJabatan = sel.namaJabatanBaru;
                      _customIsPengurus = sel.isPengurus;
                    }),
                  ),
              ],
              const SizedBox(height: 10),
              TextButton.icon(
                onPressed: () => setState(() => _showFallback = !_showFallback),
                style: TextButton.styleFrom(
                  alignment: Alignment.centerLeft,
                  padding: EdgeInsets.zero,
                ),
                icon: Icon(
                  _showFallback ? Icons.expand_less : Icons.expand_more,
                  size: 18,
                ),
                label: const Text(
                  'Isi Nama & Kelas manual (fallback jika API Mahasiswa offline)',
                  style: TextStyle(fontSize: 11.5),
                ),
              ),
              if (_showFallback) ...[
                const SizedBox(height: 6),
                TextField(
                  controller: _namaController,
                  decoration: InputDecoration(
                    labelText: 'Nama Lengkap (opsional)',
                    errorText: _fieldErrors['nama'],
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _kelasController,
                  decoration: InputDecoration(
                    labelText: 'Kelas (opsional)',
                    hintText: 'Contoh: TRPL 5A',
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
          onPressed: (_submitting || _loadingMaster) ? null : _submit,
          child: _submitting
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : Text(_isMahasiswaSelf ? 'Ajukan Pendaftaran' : 'Daftarkan'),
        ),
      ],
    );
  }
}
