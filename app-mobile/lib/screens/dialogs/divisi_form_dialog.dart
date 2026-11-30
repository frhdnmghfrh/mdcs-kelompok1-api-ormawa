import 'package:flutter/material.dart';

import '../../core/api_exception.dart';
import '../../services/ormawa_repository.dart';
import 'dialog_result.dart';

Future<FormDialogResult?> showDivisiFormDialog(
  BuildContext context, {
  required OrmawaRepository repository,
  required int idUkm,
}) {
  return showDialog<FormDialogResult>(
    context: context,
    barrierDismissible: false,
    builder: (context) => _DivisiFormDialog(
      repository: repository,
      idUkm: idUkm,
    ),
  );
}

class _DivisiFormDialog extends StatefulWidget {
  const _DivisiFormDialog({
    required this.repository,
    required this.idUkm,
  });

  final OrmawaRepository repository;
  final int idUkm;

  @override
  State<_DivisiFormDialog> createState() => _DivisiFormDialogState();
}

class _DivisiFormDialogState extends State<_DivisiFormDialog> {
  final _namaController = TextEditingController();
  bool _submitting = false;
  String? _bannerError;
  Map<String, String> _fieldErrors = const {};

  @override
  void dispose() {
    _namaController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _submitting = true;
      _bannerError = null;
      _fieldErrors = const {};
    });

    try {
      await widget.repository.createDivisi(
        idUkm: widget.idUkm,
        namaDivisi: _namaController.text,
      );
      if (!mounted) return;
      Navigator.of(context).pop(FormDialogResult.saved);
    } on ApiException catch (e) {
      if (!mounted) return;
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
      title: const Text('Tambah Divisi'),
      content: SizedBox(
        width: 380,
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
              autofocus: true,
              decoration: InputDecoration(
                labelText: 'Nama Divisi',
                hintText: 'Contoh: Humas, Riset, Media Kreatif',
                errorText: _fieldErrors['nama_divisi'],
              ),
            ),
          ],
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
              : const Text('Tambah'),
        ),
      ],
    );
  }
}
