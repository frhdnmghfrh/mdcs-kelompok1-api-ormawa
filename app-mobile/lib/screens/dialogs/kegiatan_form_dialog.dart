import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/api_exception.dart';
import '../../models/kegiatan_model.dart';
import '../../services/ormawa_repository.dart';
import '../../widgets/api_error_view.dart';
import '../../widgets/status_badge.dart';
import 'dialog_result.dart';

Future<FormDialogResult?> showKegiatanFormDialog(
  BuildContext context, {
  required OrmawaRepository repository,
  required int idUkm,
  KegiatanModel? existing,
}) {
  return showDialog<FormDialogResult>(
    context: context,
    barrierDismissible: false,
    builder: (context) => _KegiatanFormDialog(
      repository: repository,
      idUkm: idUkm,
      existing: existing,
    ),
  );
}

class _KegiatanFormDialog extends StatefulWidget {
  const _KegiatanFormDialog({
    required this.repository,
    required this.idUkm,
    this.existing,
  });

  final OrmawaRepository repository;
  final int idUkm;
  final KegiatanModel? existing;

  @override
  State<_KegiatanFormDialog> createState() => _KegiatanFormDialogState();
}

class _KegiatanFormDialogState extends State<_KegiatanFormDialog> {
  static final _apiDateFormat = DateFormat('yyyy-MM-dd HH:mm:ss');

  final _namaController = TextEditingController();
  final _lokasiController = TextEditingController();
  final _deskripsiController = TextEditingController();
  final _mulaiController = TextEditingController();
  final _selesaiController = TextEditingController();

  bool _submitting = false;
  String? _bannerError;
  Map<String, String> _fieldErrors = const {};

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final item = widget.existing;
    if (item != null) {
      _namaController.text = item.namaKegiatan;
      _lokasiController.text = item.lokasi ?? '';
      _deskripsiController.text = item.deskripsi ?? '';
      _mulaiController.text = _normalizeApiDate(item.tanggalMulai);
      _selesaiController.text = _normalizeApiDate(item.tanggalSelesai);
    } else {
      final now = DateTime.now();
      final start = DateTime(now.year, now.month, now.day, 9, 0);
      final end = start.add(const Duration(hours: 3));
      _mulaiController.text = _apiDateFormat.format(start);
      _selesaiController.text = _apiDateFormat.format(end);
    }
  }

  String _normalizeApiDate(String raw) {
    final parsed = DateTime.tryParse(raw.replaceFirst(' ', 'T'));
    if (parsed == null) return raw;
    return _apiDateFormat.format(parsed);
  }

  @override
  void dispose() {
    _namaController.dispose();
    _lokasiController.dispose();
    _deskripsiController.dispose();
    _mulaiController.dispose();
    _selesaiController.dispose();
    super.dispose();
  }

  Future<void> _pickDateTime(TextEditingController controller) async {
    final current = DateTime.tryParse(
          controller.text.trim().replaceFirst(' ', 'T'),
        ) ??
        DateTime.now();

    final pickedDate = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (pickedDate == null || !mounted) return;

    final pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(current),
    );
    if (pickedTime == null || !mounted) return;

    final combined = DateTime(
      pickedDate.year,
      pickedDate.month,
      pickedDate.day,
      pickedTime.hour,
      pickedTime.minute,
    );
    setState(() {
      controller.text = _apiDateFormat.format(combined);
    });
  }

  Future<void> _submit() async {
    setState(() {
      _submitting = true;
      _bannerError = null;
      _fieldErrors = const {};
    });

    try {
      if (_isEditing) {
        await widget.repository.updateKegiatan(
          idKegiatan: widget.existing!.idKegiatan,
          namaKegiatan: _namaController.text,
          deskripsi: _deskripsiController.text,
          lokasi: _lokasiController.text,
          tanggalMulai: _mulaiController.text.trim(),
          tanggalSelesai: _selesaiController.text.trim(),
          version: widget.existing!.version,
        );
      } else {
        await widget.repository.createKegiatan(
          idUkm: widget.idUkm,
          namaKegiatan: _namaController.text,
          deskripsi: _deskripsiController.text,
          lokasi: _lokasiController.text,
          tanggalMulai: _mulaiController.text.trim(),
          tanggalSelesai: _selesaiController.text.trim(),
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
    return AlertDialog(
      title: Row(
        children: [
          Expanded(
            child: Text(_isEditing ? 'Edit Kegiatan' : 'Tambah Kegiatan'),
          ),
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
              TextField(
                controller: _namaController,
                decoration: InputDecoration(
                  labelText: 'Nama Kegiatan',
                  hintText: 'Contoh: Rapat Kerja Tahunan',
                  errorText: _fieldErrors['nama_kegiatan'],
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _lokasiController,
                decoration: InputDecoration(
                  labelText: 'Lokasi',
                  hintText: 'Contoh: Aula Gedung N',
                  errorText: _fieldErrors['lokasi'],
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _mulaiController,
                decoration: InputDecoration(
                  labelText: 'Tanggal Mulai (YYYY-MM-DD HH:MM:SS)',
                  errorText: _fieldErrors['tanggal_mulai'],
                  suffixIcon: IconButton(
                    tooltip: 'Pilih tanggal & jam',
                    icon: const Icon(Icons.calendar_today_outlined),
                    onPressed: () => _pickDateTime(_mulaiController),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _selesaiController,
                decoration: InputDecoration(
                  labelText: 'Tanggal Selesai (YYYY-MM-DD HH:MM:SS)',
                  errorText: _fieldErrors['tanggal_selesai'],
                  suffixIcon: IconButton(
                    tooltip: 'Pilih tanggal & jam',
                    icon: const Icon(Icons.event_available_outlined),
                    onPressed: () => _pickDateTime(_selesaiController),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _deskripsiController,
                maxLines: 3,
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
          onPressed: _submitting ? null : _submit,
          child: _submitting
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(_isEditing ? 'Simpan' : 'Buat Kegiatan'),
        ),
      ],
    );
  }
}
