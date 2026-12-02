import 'package:flutter/material.dart';

import '../../core/api_exception.dart';
import '../../core/app_theme.dart';
import '../../services/auth_service.dart';

/// Dialog "Lupa Password?" di halaman Login (POST /api/v1/auth/forgot-password).
/// Khusus reset password mandiri akun Mahasiswa dengan verifikasi Username + NIM + Kelas.
Future<String?> showForgotPasswordDialog(
  BuildContext context, {
  required AuthService authService,
  String initialUsername = '',
}) {
  return showDialog<String>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _ForgotPasswordDialog(
      authService: authService,
      initialUsername: initialUsername,
    ),
  );
}

class _ForgotPasswordDialog extends StatefulWidget {
  const _ForgotPasswordDialog({
    required this.authService,
    required this.initialUsername,
  });

  final AuthService authService;
  final String initialUsername;

  @override
  State<_ForgotPasswordDialog> createState() => _ForgotPasswordDialogState();
}

class _ForgotPasswordDialogState extends State<_ForgotPasswordDialog> {
  late final TextEditingController _usernameController;
  late final TextEditingController _nimController;
  final _kelasController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _obscureNew = true;
  bool _obscureConfirm = true;
  bool _submitting = false;
  String? _bannerError;
  Map<String, String> _fieldErrors = const {};

  @override
  void initState() {
    super.initState();
    final initial = widget.initialUsername.trim();
    _usernameController = TextEditingController(text: initial);
    _nimController = TextEditingController(
      text: RegExp(r'^[0-9]{6,20}$').hasMatch(initial) ? initial : '',
    );
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _nimController.dispose();
    _kelasController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final username = _usernameController.text.trim();
    final nim = _nimController.text.trim();
    final kelas = _kelasController.text.trim();
    final newPassword = _newPasswordController.text;
    final confirmPassword = _confirmPasswordController.text;

    final errors = <String, String>{};
    if (username.length < 3) {
      errors['username'] = 'Username minimal 3 karakter.';
    }
    if (!RegExp(r'^[0-9]{6,20}$').hasMatch(nim)) {
      errors['nim'] = 'NIM wajib berupa angka (6-20 digit).';
    }
    if (kelas.length < 2) {
      errors['kelas'] = 'Kelas wajib diisi (contoh: TRPL 5B).';
    }
    if (newPassword.length < 6) {
      errors['new_password'] = 'Password baru minimal 6 karakter.';
    }
    if (confirmPassword != newPassword) {
      errors['new_password_confirmation'] =
          'Konfirmasi password harus sama dengan password baru.';
    }

    if (errors.isNotEmpty) {
      setState(() => _fieldErrors = errors);
      return;
    }

    setState(() {
      _submitting = true;
      _bannerError = null;
      _fieldErrors = const {};
    });

    try {
      await widget.authService.forgotPassword(
        username: username,
        nim: nim,
        kelas: kelas,
        newPassword: newPassword,
        confirmPassword: confirmPassword,
      );
      if (!mounted) return;
      Navigator.of(context).pop(username);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _bannerError = e.message;
        _fieldErrors = e.fieldErrors;
        _submitting = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _bannerError = e.toString();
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
            'Reset Password Mahasiswa',
            style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800),
          ),
          SizedBox(height: 2),
          Text(
            'Verifikasi Username, NIM, dan Kelas terdaftar untuk menyetel password baru.',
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
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppTheme.sky50,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppTheme.sky200),
                ),
                child: const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.shield_outlined,
                      size: 16,
                      color: AppTheme.sky600,
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Reset mandiri hanya untuk akun Mahasiswa. Password baru otomatis di-hash (Bcrypt). Pengurus/Admin silakan hubungi Administrator.',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: AppTheme.sky900,
                          height: 1.35,
                        ),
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
                controller: _usernameController,
                enabled: !_submitting,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: 'Username Akun *',
                  hintText: 'Contoh: 2405181082',
                  prefixIcon: const Icon(Icons.person_outline, size: 19),
                  errorText: _fieldErrors['username'],
                ),
              ),
              const SizedBox(height: 11),
              TextField(
                controller: _nimController,
                enabled: !_submitting,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: 'NIM Mahasiswa *',
                  hintText: 'Contoh: 2405181082',
                  prefixIcon: const Icon(Icons.badge_outlined, size: 19),
                  errorText: _fieldErrors['nim'],
                ),
              ),
              const SizedBox(height: 11),
              TextField(
                controller: _kelasController,
                enabled: !_submitting,
                textCapitalization: TextCapitalization.characters,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: 'Kelas Terdaftar *',
                  hintText: 'Contoh: TRPL 5B',
                  prefixIcon: const Icon(Icons.school_outlined, size: 19),
                  errorText: _fieldErrors['kelas'],
                ),
              ),
              const SizedBox(height: 11),
              TextField(
                controller: _newPasswordController,
                enabled: !_submitting,
                obscureText: _obscureNew,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: 'Password Baru *',
                  hintText: 'Minimal 6 karakter',
                  prefixIcon: const Icon(Icons.lock_reset_outlined, size: 19),
                  errorText: _fieldErrors['new_password'],
                  suffixIcon: IconButton(
                    onPressed: () =>
                        setState(() => _obscureNew = !_obscureNew),
                    icon: Icon(
                      _obscureNew
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      size: 19,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 11),
              TextField(
                controller: _confirmPasswordController,
                enabled: !_submitting,
                obscureText: _obscureConfirm,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _submit(),
                decoration: InputDecoration(
                  labelText: 'Konfirmasi Password Baru *',
                  hintText: 'Ketik ulang password baru',
                  prefixIcon: const Icon(Icons.verified_user_outlined, size: 19),
                  errorText: _fieldErrors['new_password_confirmation'],
                  suffixIcon: IconButton(
                    onPressed: () =>
                        setState(() => _obscureConfirm = !_obscureConfirm),
                    icon: Icon(
                      _obscureConfirm
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      size: 19,
                    ),
                  ),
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
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Text('Simpan Password Baru'),
        ),
      ],
    );
  }
}
