import 'package:flutter/material.dart';

import '../../core/api_exception.dart';
import '../../models/master_models.dart';
import '../../models/ukm_model.dart';
import '../../services/ormawa_repository.dart';
import '../../widgets/api_error_view.dart';
import '../../widgets/status_badge.dart';
import 'dialog_result.dart';

Future<FormDialogResult?> showUkmFormDialog(
  BuildContext context, {
  required OrmawaRepository repository,
  required bool isAdmin,
  UkmModel? existing,
}) {
  return showDialog<FormDialogResult>(
    context: context,
    barrierDismissible: false,
    builder: (context) => _UkmFormDialog(
      repository: repository,
      isAdmin: isAdmin,
      existing: existing,
    ),
  );
}

class _UkmFormDialog extends StatefulWidget {
  const _UkmFormDialog({
    required this.repository,
    required this.isAdmin,
    this.existing,
  });

  final OrmawaRepository repository;
  final bool isAdmin;
  final UkmModel? existing;

  @override
  State<_UkmFormDialog> createState() => _UkmFormDialogState();
}

class _UkmFormDialogState extends State<_UkmFormDialog> {
  final _namaController = TextEditingController();
  final _deskripsiController = TextEditingController();

  List<KategoriModel> _kategoriList = const [];
  bool _loadingMaster = false;
  bool _submitting = false;

  int? _selectedKategoriId;
  String _selectedJenis = 'UKM';
  String _selectedStatus = 'aktif';

  String? _bannerError;
  Map<String, String> _fieldErrors = const {};

  bool get _isEditing => widget.existing != null;
  bool get _pengurusMode => _isEditing && !widget.isAdmin;

  @override
  void initState() {
    super.initState();
    final item = widget.existing;
    if (item != null) {
      _namaController.text = item.namaUkm;
      _deskripsiController.text = item.deskripsi ?? '';
      _selectedJenis = item.jenis;
      _selectedStatus = item.status;
      _selectedKategoriId = item.idKategori;
    }
    if (widget.isAdmin) {
      _loadKategori();
    }
  }

  @override
  void dispose() {
    _namaController.dispose();
    _deskripsiController.dispose();
    super.dispose();
  }

  Future<void> _loadKategori() async {
    setState(() {
      _loadingMaster = true;
      _bannerError = null;
    });
    try {
      final list = await widget.repository.getKategori();
      if (!mounted) return;
      int? matchedId = _selectedKategoriId;
      if (matchedId == null && widget.existing?.namaKategori != null) {
        final target = widget.existing!.namaKategori!.toLowerCase();
        for (final k in list) {
          if (k.namaKategori.toLowerCase() == target) {
            matchedId = k.idKategori;
            break;
          }
        }
      }
      matchedId ??= list.isNotEmpty ? list.first.idKategori : null;
      setState(() {
        _kategoriList = list;
        _selectedKategoriId = matchedId;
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
    setState(() {
      _submitting = true;
      _bannerError = null;
      _fieldErrors = const {};
    });

    try {
      if (!_isEditing) {
        if (_selectedKategoriId == null) {
          setState(() {
            _fieldErrors = {'id_kategori': 'Kategori wajib dipilih.'};
            _submitting = false;
          });
          return;
        }
        await widget.repository.createUkm(
          idKategori: _selectedKategoriId!,
          jenis: _selectedJenis,
          namaUkm: _namaController.text,
          deskripsi: _deskripsiController.text,
          status: _selectedStatus,
        );
      } else if (_pengurusMode) {
        await widget.repository.updateUkmPengurus(
          idUkm: widget.existing!.idUkm,
          deskripsi: _deskripsiController.text,
          version: widget.existing!.version,
        );
      } else {
        if (_selectedKategoriId == null) {
          setState(() {
            _fieldErrors = {'id_kategori': 'Kategori wajib dipilih.'};
            _submitting = false;
          });
          return;
        }
        await widget.repository.updateUkmAdmin(
          idUkm: widget.existing!.idUkm,
          idKategori: _selectedKategoriId!,
          jenis: _selectedJenis,
          namaUkm: _namaController.text,
          deskripsi: _deskripsiController.text,
          status: _selectedStatus,
          version: widget.existing!.version,
        );
      }

      if (!mounted) return;
      Navigator.of(context).pop(FormDialogResult.saved);
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.isConflict) {
        setState(() => _submitting = false);
        final shouldReload = await showConflictReloadDialog(
          context,
          error: e,
          sentVersion: widget.existing?.version,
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
    final title = !_isEditing
        ? 'Tambah Ormawa'
        : _pengurusMode
            ? 'Edit Deskripsi Ormawa'
            : 'Edit Ormawa';

    return AlertDialog(
      title: Row(
        children: [
          Expanded(child: Text(title)),
          if (_isEditing) StatusBadge.version(widget.existing!.version),
        ],
      ),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_pengurusMode) ...[
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF0FDFA),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFCCFBF1)),
                  ),
                  child: const Text(
                    'Role Pengurus hanya dapat memperbarui deskripsi Ormawa yang dikelola. Version dikirim otomatis untuk optimistic locking.',
                    style: TextStyle(fontSize: 12, color: Color(0xFF0F766E)),
                  ),
                ),
                const SizedBox(height: 12),
              ],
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
              if (!_pengurusMode) ...[
                TextField(
                  controller: _namaController,
                  decoration: InputDecoration(
                    labelText: 'Nama Ormawa',
                    errorText: _fieldErrors['nama_ukm'],
                  ),
                ),
                const SizedBox(height: 12),
                if (_loadingMaster)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else
                  DropdownButtonFormField<int>(
                    key: ValueKey('kat_${_selectedKategoriId}_${_kategoriList.length}'),
                    initialValue: _selectedKategoriId,
                    decoration: InputDecoration(
                      labelText: 'Kategori',
                      errorText: _fieldErrors['id_kategori'],
                    ),
                    items: _kategoriList
                        .map(
                          (k) => DropdownMenuItem<int>(
                            value: k.idKategori,
                            child: Text(k.namaKategori),
                          ),
                        )
                        .toList(),
                    onChanged: (value) => setState(() {
                      _selectedKategoriId = value;
                    }),
                  ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        key: ValueKey('jenis_$_selectedJenis'),
                        initialValue: UkmModel.allowedJenis
                                .contains(_selectedJenis)
                            ? _selectedJenis
                            : UkmModel.allowedJenis.first,
                        decoration: InputDecoration(
                          labelText: 'Jenis',
                          errorText: _fieldErrors['jenis'],
                        ),
                        items: UkmModel.allowedJenis
                            .map(
                              (j) => DropdownMenuItem(value: j, child: Text(j)),
                            )
                            .toList(),
                        onChanged: (value) {
                          if (value != null) {
                            setState(() => _selectedJenis = value);
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        key: ValueKey('status_$_selectedStatus'),
                        initialValue: _selectedStatus,
                        decoration: InputDecoration(
                          labelText: 'Status',
                          errorText: _fieldErrors['status'],
                        ),
                        items: const [
                          DropdownMenuItem(value: 'aktif', child: Text('Aktif')),
                          DropdownMenuItem(
                            value: 'nonaktif',
                            child: Text('Nonaktif'),
                          ),
                        ],
                        onChanged: (value) {
                          if (value != null) {
                            setState(() => _selectedStatus = value);
                          }
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
              ],
              TextField(
                controller: _deskripsiController,
                maxLines: 4,
                decoration: InputDecoration(
                  labelText: 'Deskripsi',
                  alignLabelWithHint: true,
                  errorText: _fieldErrors['deskripsi'],
                ),
              ),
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
              : Text(_isEditing ? 'Simpan Perubahan' : 'Buat Ormawa'),
        ),
      ],
    );
  }
}
