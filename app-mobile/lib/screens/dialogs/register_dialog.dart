import 'package:flutter/material.dart';

import '../../core/api_exception.dart';
import '../../core/app_theme.dart';
import '../../services/auth_service.dart';

Future<String?> showRegisterMahasiswaDialog(
  BuildContext context, {
  required AuthService authService,
}) {
  return showDialog<String>(
    context: context,
    barrierDismissible: false,
    builder: (context) => _RegisterMahasiswaDialog(authService: authService),
  );
}

class _RegisterMahasiswaDialog extends StatefulWidget {
  const _RegisterMahasiswaDialog({required this.authService});

  final AuthService authService;

  @override
  State<_RegisterMahasiswaDialog> createState() =>
      _RegisterMahasiswaDialogState();
}

class _RegisterMahasiswaDialogState extends State<_RegisterMahasiswaDialog> {
  final _nimController = TextEditingController();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _namaController = TextEditingController();
  final _kelasController = TextEditingController();

  bool _usernameEditedManually = false;
  bool _obscurePassword = true;
  bool _showFallback = false;
  bool _submitting = false;
  String? _bannerError;
  Map<String, String> _fieldErrors = const {};

  @override
  void dispose() {
    _nimController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    _namaController.dispose();
    _kelasController.dispose();
    super.dispose();
  }

  void _onNimChanged(String value) {
    if (!_usernameEditedManually) {
      _usernameController.text = value.trim();
    }
  }

  Future<void> _submit() async {
    setState(() {
      _submitting = true;
      _bannerError = null;
      _fieldErrors = const {};
    });

    try {
      await widget.authService.registerMahasiswa(
        nim: _nimController.text,
        username: _usernameController.text,
        password: _passwordController.text,
        nama: _namaController.text,
        kelas: _kelasController.text,
      );
      if (!mounted) return;
      Navigator.of(context).pop(_usernameController.text.trim());
    } on ApiException catch (e) {
      if (!mounted) return;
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
      title: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Daftar Akun Mahasiswa',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          SizedBox(height: 2),
          Text(
            'Data nama & kelas otomatis diverifikasi via API Mahasiswa menggunakan NIM.',
            style: TextStyle(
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
                keyboardType: TextInputType.number,
                onChanged: _onNimChanged,
                decoration: InputDecoration(
                  labelText: 'NIM Mahasiswa *',
                  hintText: '6–20 digit angka',
                  prefixIcon: const Icon(Icons.badge_outlined, size: 19),
                  errorText: _fieldErrors['nim'],
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _usernameController,
                onChanged: (_) => _usernameEditedManually = true,
                decoration: InputDecoration(
                  labelText: 'Username Login *',
                  hintText: 'Disarankan sama dengan NIM',
                  prefixIcon: const Icon(Icons.person_outline, size: 19),
                  errorText: _fieldErrors['username'],
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _passwordController,
                obscureText: _obscurePassword,
                decoration: InputDecoration(
                  labelText: 'Password *',
                  hintText: 'Minimal 6 karakter',
                  prefixIcon: const Icon(Icons.key_outlined, size: 19),
                  errorText: _fieldErrors['password'],
                  suffixIcon: IconButton(
                    onPressed: () =>
                        setState(() => _obscurePassword = !_obscurePassword),
                    icon: Icon(
                      _obscurePassword
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      size: 19,
                    ),
                  ),
                ),
              ),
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
                  'Isi Nama & Kelas manual (opsional jika API Mahasiswa offline)',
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
          onPressed: _submitting ? null : _submit,
          child: _submitting
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Text('Daftar Sekarang'),
        ),
      ],
    );
  }
}
