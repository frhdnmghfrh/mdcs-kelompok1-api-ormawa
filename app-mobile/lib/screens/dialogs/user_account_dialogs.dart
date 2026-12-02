import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/api_exception.dart';
import '../../core/app_theme.dart';
import '../../models/anggota_model.dart';
import '../../models/master_models.dart';
import '../../models/ukm_model.dart';
import '../../models/user_account_model.dart';
import '../../services/ormawa_repository.dart';
import '../../widgets/jabatan_autocomplete_field.dart';
import '../../widgets/status_badge.dart';

/// Hasil pembuatan akun baru beserta password mentah sekali-lihat agar Admin
/// bisa langsung menyalin & membagikan kredensial.
class CreatedCredentialsResult {
  const CreatedCredentialsResult({
    required this.account,
    required this.plainPassword,
    this.anggotaUpdated = false,
    this.warningMessage,
  });

  final UserAccountModel account;
  final String plainPassword;
  final bool anggotaUpdated;
  final String? warningMessage;
}

/// Menghasilkan password acak yang mudah dibaca (minimal 10 karakter) untuk
/// mempercepat pembuatan akun oleh Admin.
String generateQuickPassword({String prefix = 'Ormawa'}) {
  final cleanPrefix = prefix.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '');
  final head = cleanPrefix.length >= 3
      ? '${cleanPrefix[0].toUpperCase()}${cleanPrefix.substring(1, min(4, cleanPrefix.length)).toLowerCase()}'
      : 'Ukm';
  const chars = 'abcdefghjkmnpqrstuvwxyz23456789';
  final rng = Random();
  final digits = List.generate(4, (_) => rng.nextInt(10)).join();
  final tail = List.generate(3, (_) => chars[rng.nextInt(chars.length)]).join();
  return '$head#$digits$tail';
}

String _buildSlug(String raw, {int maxLen = 14}) {
  final cleaned = raw
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
      .replaceAll(RegExp(r'^_+|_+$'), '');
  if (cleaned.isEmpty) return 'ormawa';
  return cleaned.length <= maxLen ? cleaned : cleaned.substring(0, maxLen);
}

String _suggestPengurusUsername(UkmModel ukm, AnggotaModel? anggota) {
  final ukmSlug = _buildSlug(ukm.namaUkm, maxLen: 12);
  if (anggota == null) {
    return 'pengurus_$ukmSlug';
  }
  final nimClean = anggota.nim.replaceAll(RegExp(r'[^0-9]'), '');
  if (nimClean.length >= 4) {
    final tail = nimClean.substring(nimClean.length - 4);
    return 'pengurus_${ukmSlug}_$tail';
  }
  final firstWord = _buildSlug(anggota.nama.split(' ').first, maxLen: 10);
  return 'pengurus_${ukmSlug}_$firstWord';
}

/// Dialog shortcut khusus Admin di halaman Detail Ormawa untuk membuat akun
/// login Pengurus (id_ukm terisi otomatis) dan opsional menaikkan jabatan
/// anggota dalam satu langkah.
Future<CreatedCredentialsResult?> showQuickAssignPengurusDialog(
  BuildContext context, {
  required OrmawaRepository repository,
  required UkmModel ukm,
  AnggotaModel? targetAnggota,
}) {
  return showDialog<CreatedCredentialsResult>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _QuickAssignPengurusDialog(
      repository: repository,
      ukm: ukm,
      targetAnggota: targetAnggota,
    ),
  );
}

class _QuickAssignPengurusDialog extends StatefulWidget {
  const _QuickAssignPengurusDialog({
    required this.repository,
    required this.ukm,
    this.targetAnggota,
  });

  final OrmawaRepository repository;
  final UkmModel ukm;
  final AnggotaModel? targetAnggota;

  @override
  State<_QuickAssignPengurusDialog> createState() =>
      _QuickAssignPengurusDialogState();
}

class _QuickAssignPengurusDialogState
    extends State<_QuickAssignPengurusDialog> {
  late final TextEditingController _usernameController;
  late final TextEditingController _passwordController;

  List<JabatanModel> _jabatanList = const [];
  bool _loadingJabatan = false;
  bool _alsoUpdateJabatan = false;
  int? _selectedJabatanId;
  String? _customNamaJabatan;
  bool _customIsPengurus = true;

  bool _obscurePassword = false;
  bool _submitting = false;
  String? _bannerError;
  Map<String, String> _fieldErrors = const {};

  bool get _canPromoteJabatan =>
      widget.targetAnggota != null &&
      !widget.targetAnggota!.isPengurus &&
      !widget.targetAnggota!.isKeluar;

  @override
  void initState() {
    super.initState();
    _usernameController = TextEditingController(
      text: _suggestPengurusUsername(widget.ukm, widget.targetAnggota),
    );
    _passwordController = TextEditingController(
      text: generateQuickPassword(prefix: widget.ukm.namaUkm),
    );
    if (_canPromoteJabatan) {
      _alsoUpdateJabatan = true;
      _loadJabatan();
    }
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _loadJabatan() async {
    setState(() => _loadingJabatan = true);
    try {
      final list = await widget.repository.getJabatan();
      if (!mounted) return;
      int? defaultPengurusId;
      for (final j in list) {
        if (j.isPengurus && j.namaJabatan.toLowerCase() == 'ketua') {
          defaultPengurusId = j.idJabatan;
          break;
        }
      }
      defaultPengurusId ??= list
          .where((j) => j.isPengurus)
          .map((j) => j.idJabatan)
          .firstOrNull;
      setState(() {
        _jabatanList = list;
        _selectedJabatanId = defaultPengurusId;
        _loadingJabatan = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _bannerError = e.message;
        _loadingJabatan = false;
      });
    }
  }

  Future<void> _submit() async {
    final username = _usernameController.text.trim();
    final password = _passwordController.text;
    final errors = <String, String>{};

    if (username.length < 3) {
      errors['username'] = 'Username minimal 3 karakter.';
    } else if (!RegExp(r'^[a-zA-Z0-9._-]+$').hasMatch(username)) {
      errors['username'] = 'Hanya huruf, angka, titik, garis bawah, atau strip.';
    }
    if (password.length < 6) {
      errors['password'] = 'Password minimal 6 karakter.';
    }
    final customJabName = _customNamaJabatan?.trim() ?? '';
    final hasCustomJab = _selectedJabatanId == null && customJabName.length >= 2;
    if (_alsoUpdateJabatan && _selectedJabatanId == null && !hasCustomJab) {
      errors['id_jabatan'] =
          'Pilih jabatan pengurus atau ketik nama jabatan baru (min. 2 karakter).';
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
      // Buat akun pengurus dulu agar validasi username unik gagal sebelum
      // mengubah data keanggotaan.
      final created = await widget.repository.createUser(
        username: username,
        password: password,
        role: 'pengurus',
        idUkm: widget.ukm.idUkm,
      );

      var anggotaUpdated = false;
      String? warning;

      final target = widget.targetAnggota;
      if (_alsoUpdateJabatan &&
          target != null &&
          (_selectedJabatanId != null || hasCustomJab)) {
        try {
          await widget.repository.updateAnggota(
            idKeanggotaan: target.idKeanggotaan,
            idDivisi: target.idDivisi,
            idJabatan: _selectedJabatanId,
            namaJabatan: hasCustomJab ? customJabName : null,
            isPengurus: hasCustomJab ? _customIsPengurus : null,
            status: target.status.toLowerCase() == 'pending'
                ? 'aktif'
                : target.status,
            version: target.version,
          );
          anggotaUpdated = true;
        } on ApiException catch (e) {
          warning =
              'Akun pengurus berhasil dibuat, tetapi pembaruan jabatan gagal: ${e.message}';
        }
      }

      if (!mounted) return;
      Navigator.of(context).pop(
        CreatedCredentialsResult(
          account: created,
          plainPassword: password,
          anggotaUpdated: anggotaUpdated,
          warningMessage: warning,
        ),
      );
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
    final target = widget.targetAnggota;
    return AlertDialog(
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            target != null ? 'Assign Akun Pengurus' : 'Buat Akun Pengurus',
            style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 2),
          Text(
            '${widget.ukm.jenis} · ${widget.ukm.namaUkm} (ID #${widget.ukm.idUkm})',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: AppTheme.brand700,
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
              if (target != null) ...[
                Container(
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: AppTheme.indigo50,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppTheme.indigo100),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        target.nama,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${target.nim.isNotEmpty ? 'NIM ${target.nim}' : 'NIM —'} · Jabatan saat ini: ${target.namaJabatan ?? '-'}',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppTheme.indigo800,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],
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
                decoration: InputDecoration(
                  labelText: 'Username Login Pengurus *',
                  hintText: 'Contoh: pengurus_dpm',
                  prefixIcon: const Icon(Icons.person_outline, size: 19),
                  errorText: _fieldErrors['username'],
                  helperText:
                      'Ormawa otomatis terikat ke ${widget.ukm.namaUkm}.',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _passwordController,
                enabled: !_submitting,
                obscureText: _obscurePassword,
                decoration: InputDecoration(
                  labelText: 'Password Awal *',
                  hintText: 'Minimal 6 karakter',
                  prefixIcon: const Icon(Icons.key_outlined, size: 19),
                  errorText: _fieldErrors['password'],
                  suffixIcon: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Acak password baru',
                        onPressed: _submitting
                            ? null
                            : () {
                                _passwordController.text =
                                    generateQuickPassword(
                                  prefix: widget.ukm.namaUkm,
                                );
                                setState(() => _obscurePassword = false);
                              },
                        icon: const Icon(Icons.casino_outlined, size: 19),
                      ),
                      IconButton(
                        tooltip: _obscurePassword ? 'Tampilkan' : 'Sembunyikan',
                        onPressed: () => setState(
                          () => _obscurePassword = !_obscurePassword,
                        ),
                        icon: Icon(
                          _obscurePassword
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          size: 19,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (_canPromoteJabatan) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppTheme.surface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppTheme.cardBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      CheckboxListTile(
                        value: _alsoUpdateJabatan,
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        controlAffinity: ListTileControlAffinity.leading,
                        title: const Text(
                          'Sekaligus ubah jabatan keanggotaan menjadi Pengurus',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        onChanged: _submitting
                            ? null
                            : (val) => setState(
                                  () => _alsoUpdateJabatan = val ?? false,
                                ),
                      ),
                      if (_alsoUpdateJabatan) ...[
                        const SizedBox(height: 6),
                        if (_loadingJabatan)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 10),
                            child: Center(child: CircularProgressIndicator()),
                          )
                        else
                          JabatanAutocompleteField(
                            jabatanList: _jabatanList,
                            selectedJabatanId: _selectedJabatanId,
                            labelText: 'Jabatan Pengurus *',
                            onlyPengurusPriority: true,
                            defaultCustomIsPengurus: true,
                            errorText: _fieldErrors['id_jabatan'] ??
                                _fieldErrors['nama_jabatan'],
                            onSelectionChanged: (sel) => setState(() {
                              _selectedJabatanId = sel.idJabatan;
                              _customNamaJabatan = sel.namaJabatanBaru;
                              _customIsPengurus = sel.isPengurus;
                            }),
                          ),
                      ],
                    ],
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
        FilledButton.icon(
          onPressed: (_submitting || _loadingJabatan) ? null : _submit,
          icon: _submitting
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.check, size: 17),
          label: const Text('Simpan & Buat Akun'),
        ),
      ],
    );
  }
}

/// Dialog satu-kali setelah pembuatan akun baru agar Admin dapat menyalin
/// Username & Password untuk dibagikan ke pengurus/mahasiswa.
Future<void> showCreatedCredentialsDialog(
  BuildContext context, {
  required CreatedCredentialsResult result,
}) {
  final account = result.account;

  Future<void> copyText(String label, String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$label disalin ke clipboard.'),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  return showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Row(
        children: [
          Icon(Icons.verified_user_outlined, color: AppTheme.emerald600),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'Kredensial Akun Siap Dibagikan',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 400,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  StatusBadge.role(account.role),
                  if (account.namaUkm != null)
                    StatusBadge(
                      label: account.namaUkm!,
                      color: AppTheme.brand800,
                      backgroundColor: AppTheme.brand50,
                      borderColor: AppTheme.brand200,
                      icon: Icons.apartment_outlined,
                    ),
                ],
              ),
              if (result.anggotaUpdated) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: AppTheme.emerald50,
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(color: AppTheme.emerald200),
                  ),
                  child: const Text(
                    'Jabatan keanggotaan juga sudah diperbarui menjadi Pengurus.',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppTheme.emerald700,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
              if (result.warningMessage != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: AppTheme.amber50,
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(color: AppTheme.amber200),
                  ),
                  child: Text(
                    result.warningMessage!,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.amber800,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              _CredentialCopyBox(
                label: 'Username',
                value: account.username,
                onCopy: () => copyText('Username', account.username),
              ),
              const SizedBox(height: 8),
              _CredentialCopyBox(
                label: 'Password',
                value: result.plainPassword,
                onCopy: () => copyText('Password', result.plainPassword),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppTheme.amber50,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppTheme.amber200),
                ),
                child: const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.lock_outline,
                      size: 15,
                      color: AppTheme.amber800,
                    ),
                    SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        'Simpan atau salin sekarang. Password di-hash dengan Bcrypt di server sehingga tidak dapat dilihat lagi setelah jendela ini ditutup.',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: AppTheme.amber800,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        OutlinedButton.icon(
          onPressed: () {
            final orgLine =
                account.namaUkm != null ? '\nOrmawa: ${account.namaUkm}' : '';
            copyText(
              'Kredensial akun',
              'Akun Ormawa TRPL Polmed\nRole: ${account.role}$orgLine\nUsername: ${account.username}\nPassword: ${result.plainPassword}',
            );
          },
          icon: const Icon(Icons.copy_all_outlined, size: 17),
          label: const Text('Salin Semua'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: const Text('Selesai'),
        ),
      ],
    ),
  );
}

/// Dialog Detail Akun lengkap di halaman Kelola Pengguna & Detail Ormawa (khusus Admin).
Future<void> showUserDetailDialog(
  BuildContext context, {
  required UserAccountModel user,
  OrmawaRepository? repository,
  VoidCallback? onUpdated,
}) async {
  Future<void> copyValue(String label, String value) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$label disalin ke clipboard.'),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  final initials = user.username.length >= 2
      ? user.username.substring(0, 2).toUpperCase()
      : user.username.toUpperCase();

  final shouldOpenReset = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      titlePadding: const EdgeInsets.fromLTRB(20, 18, 14, 0),
      title: Row(
        children: [
          CircleAvatar(
            radius: 19,
            backgroundColor: AppTheme.textPrimary,
            child: Text(
              initials,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user.namaMahasiswa ?? user.username,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  'Detail Akun · ID #${user.idUser}',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            icon: const Icon(Icons.close, size: 20),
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
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  StatusBadge.role(user.role),
                  StatusBadge.status(user.isActive ? 'aktif' : 'nonaktif'),
                  if (user.namaUkm != null)
                    StatusBadge(
                      label: user.namaUkm!,
                      color: AppTheme.brand800,
                      backgroundColor: AppTheme.brand50,
                      borderColor: AppTheme.brand200,
                      icon: Icons.apartment_outlined,
                    ),
                ],
              ),
              const SizedBox(height: 14),
              const Text(
                'KREDENSIAL LOGIN',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.7,
                  color: AppTheme.textMuted,
                ),
              ),
              const SizedBox(height: 6),
              _CredentialCopyBox(
                label: 'Username',
                value: user.username,
                onCopy: () => copyValue('Username', user.username),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: AppTheme.surface,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppTheme.cardBorder),
                ),
                child: const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.shield_outlined,
                          size: 15,
                          color: AppTheme.textSecondary,
                        ),
                        SizedBox(width: 6),
                        Text(
                          'Password',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 4),
                    Text(
                      '••••••••••••  (Terenkripsi Bcrypt)',
                      style: TextStyle(
                        fontSize: 13,
                        fontFamily: 'monospace',
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Password disimpan sebagai hash Bcrypt satu arah demi keamanan. Mahasiswa bisa reset mandiri lewat "Lupa Password?" di halaman Login, sedangkan Pengurus/Admin dapat direset langsung lewat tombol Reset Password di bawah.',
                      style: TextStyle(
                        fontSize: 11,
                        color: AppTheme.textMuted,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              if (user.nim != null ||
                  user.namaMahasiswa != null ||
                  user.kelas != null) ...[
                const SizedBox(height: 14),
                const Text(
                  'IDENTITAS MAHASISWA',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.7,
                    color: AppTheme.textMuted,
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppTheme.cardBorder),
                  ),
                  child: Column(
                    children: [
                      _DetailInfoRow(
                        label: 'Nama Lengkap',
                        value: user.namaMahasiswa ?? '—',
                      ),
                      const Divider(height: 14, color: AppTheme.slate100),
                      _DetailInfoRow(
                        label: 'NIM',
                        value: user.nim ?? '—',
                        monospace: true,
                        trailing: user.nim != null
                            ? IconButton(
                                tooltip: 'Salin NIM',
                                visualDensity: VisualDensity.compact,
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(),
                                onPressed: () => copyValue('NIM', user.nim!),
                                icon: const Icon(
                                  Icons.copy_outlined,
                                  size: 16,
                                  color: AppTheme.brand700,
                                ),
                              )
                            : null,
                      ),
                      const Divider(height: 14, color: AppTheme.slate100),
                      _DetailInfoRow(
                        label: 'Kelas',
                        value: user.kelas ?? '—',
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 14),
              const Text(
                'INFORMASI AKUN & AKTIVITAS',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.7,
                  color: AppTheme.textMuted,
                ),
              ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppTheme.cardBorder),
                ),
                child: Column(
                  children: [
                    _DetailInfoRow(
                      label: 'ID User',
                      value: '#${user.idUser}',
                      monospace: true,
                    ),
                    if (user.idUkm != null || user.namaUkm != null) ...[
                      const Divider(height: 14, color: AppTheme.slate100),
                      _DetailInfoRow(
                        label: 'Ormawa Dikelola',
                        value:
                            '${user.namaUkm ?? 'Ormawa'} ${user.idUkm != null ? '(#${user.idUkm})' : ''}',
                      ),
                    ],
                    const Divider(height: 14, color: AppTheme.slate100),
                    _DetailInfoRow(
                      label: 'Login Terakhir',
                      value: user.lastLoginAt ?? 'Belum pernah login',
                      monospace: user.lastLoginAt != null,
                    ),
                    const Divider(height: 14, color: AppTheme.slate100),
                    _DetailInfoRow(
                      label: 'Dibuat Pada',
                      value: user.createdAt ?? '—',
                      monospace: user.createdAt != null,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        OutlinedButton.icon(
          onPressed: () => copyValue('Username', user.username),
          icon: const Icon(Icons.copy_outlined, size: 16),
          label: const Text('Salin Username'),
        ),
        if (repository != null)
          FilledButton.tonalIcon(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            icon: const Icon(Icons.lock_reset_outlined, size: 16),
            label: const Text('Reset Password'),
          ),
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('Tutup'),
        ),
      ],
    ),
  );

  if (shouldOpenReset == true && repository != null && context.mounted) {
    final outcome = await showResetUserPasswordDialog(
      context,
      repository: repository,
      user: user,
    );
    if (outcome != null && context.mounted) {
      onUpdated?.call();
      if (outcome.newPlainPassword != null &&
          outcome.newPlainPassword!.isNotEmpty) {
        await showCreatedCredentialsDialog(
          context,
          result: CreatedCredentialsResult(
            account: outcome.account,
            plainPassword: outcome.newPlainPassword!,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Akun @${outcome.account.username} berhasil diperbarui.',
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }
}

/// Hasil pembaruan akun oleh Admin (PUT /api/v1/users/{id}).
class UserUpdateOutcome {
  const UserUpdateOutcome({
    required this.account,
    this.newPlainPassword,
  });

  final UserAccountModel account;
  final String? newPlainPassword;
}

/// Dialog khusus Admin untuk mereset password, mengubah username, atau
/// mengaktifkan/menonaktifkan akun pengurus/mahasiswa/admin.
Future<UserUpdateOutcome?> showResetUserPasswordDialog(
  BuildContext context, {
  required OrmawaRepository repository,
  required UserAccountModel user,
}) {
  return showDialog<UserUpdateOutcome>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _ResetUserPasswordDialog(
      repository: repository,
      user: user,
    ),
  );
}

class _ResetUserPasswordDialog extends StatefulWidget {
  const _ResetUserPasswordDialog({
    required this.repository,
    required this.user,
  });

  final OrmawaRepository repository;
  final UserAccountModel user;

  @override
  State<_ResetUserPasswordDialog> createState() =>
      _ResetUserPasswordDialogState();
}

class _ResetUserPasswordDialogState extends State<_ResetUserPasswordDialog> {
  late final TextEditingController _usernameController;
  final _passwordController = TextEditingController();
  late bool _isActive;
  bool _obscurePassword = false;
  bool _submitting = false;
  String? _bannerError;
  Map<String, String> _fieldErrors = const {};

  @override
  void initState() {
    super.initState();
    _usernameController = TextEditingController(text: widget.user.username);
    _isActive = widget.user.isActive;
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final nextUsername = _usernameController.text.trim();
    final nextPassword = _passwordController.text;
    final errors = <String, String>{};

    if (nextUsername.length < 3) {
      errors['username'] = 'Username minimal 3 karakter.';
    } else if (!RegExp(r'^[a-zA-Z0-9._-]+$').hasMatch(nextUsername)) {
      errors['username'] = 'Hanya huruf, angka, titik, garis bawah, atau strip.';
    }
    if (nextPassword.isNotEmpty && nextPassword.length < 6) {
      errors['password'] = 'Password baru minimal 6 karakter.';
    }
    if (errors.isNotEmpty) {
      setState(() => _fieldErrors = errors);
      return;
    }

    final changedUsername = nextUsername != widget.user.username;
    final changedActive = _isActive != widget.user.isActive;
    final hasNewPassword = nextPassword.isNotEmpty;

    if (!changedUsername && !changedActive && !hasNewPassword) {
      setState(() {
        _bannerError =
            'Isi Password Baru (atau ubah Username / Status Aktif) terlebih dahulu.';
      });
      return;
    }

    setState(() {
      _submitting = true;
      _bannerError = null;
      _fieldErrors = const {};
    });

    try {
      final updated = await widget.repository.updateUser(
        idUser: widget.user.idUser,
        username: changedUsername ? nextUsername : null,
        password: hasNewPassword ? nextPassword : null,
        isActive: changedActive ? (_isActive ? 1 : 0) : null,
      );
      if (!mounted) return;
      Navigator.of(context).pop(
        UserUpdateOutcome(
          account: updated,
          newPlainPassword: hasNewPassword ? nextPassword : null,
        ),
      );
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
    final user = widget.user;
    return AlertDialog(
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Reset Password & Edit Akun',
            style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 2),
          Text(
            'ID #${user.idUser} · ${user.role.toUpperCase()}${user.namaUkm != null ? ' · ${user.namaUkm}' : ''}',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: AppTheme.brand700,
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
                controller: _usernameController,
                enabled: !_submitting,
                decoration: InputDecoration(
                  labelText: 'Username Akun *',
                  prefixIcon: const Icon(Icons.person_outline, size: 19),
                  errorText: _fieldErrors['username'],
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _passwordController,
                enabled: !_submitting,
                obscureText: _obscurePassword,
                decoration: InputDecoration(
                  labelText: 'Password Baru (kosongkan jika tidak diganti)',
                  hintText: 'Minimal 6 karakter atau klik ikon dadu',
                  prefixIcon: const Icon(Icons.lock_reset_outlined, size: 19),
                  errorText: _fieldErrors['password'],
                  suffixIcon: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Acak password baru',
                        onPressed: _submitting
                            ? null
                            : () {
                                _passwordController.text =
                                    generateQuickPassword(
                                  prefix: user.namaUkm ?? user.role,
                                );
                                setState(() => _obscurePassword = false);
                              },
                        icon: const Icon(Icons.casino_outlined, size: 19),
                      ),
                      IconButton(
                        tooltip: _obscurePassword ? 'Tampilkan' : 'Sembunyikan',
                        onPressed: () => setState(
                          () => _obscurePassword = !_obscurePassword,
                        ),
                        icon: Icon(
                          _obscurePassword
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          size: 19,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.surface,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppTheme.cardBorder),
                ),
                child: SwitchListTile(
                  value: _isActive,
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: const Text(
                    'Status Akun Aktif',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(
                    _isActive
                        ? 'Akun dapat digunakan untuk login.'
                        : 'Akun dinonaktifkan (ditolak saat login).',
                    style: const TextStyle(fontSize: 11.5),
                  ),
                  onChanged: _submitting
                      ? null
                      : (val) => setState(() => _isActive = val),
                ),
              ),
              if (_fieldErrors['is_active'] != null) ...[
                const SizedBox(height: 6),
                Text(
                  _fieldErrors['is_active']!,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppTheme.rose700,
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
        FilledButton.icon(
          onPressed: _submitting ? null : _submit,
          icon: _submitting
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.save_outlined, size: 17),
          label: const Text('Simpan Perubahan'),
        ),
      ],
    );
  }
}

class _CredentialCopyBox extends StatelessWidget {
  const _CredentialCopyBox({
    required this.label,
    required this.value,
    required this.onCopy,
  });

  final String label;
  final String value;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 9, 6, 9),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.cardBorder),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 2),
                SelectableText(
                  value,
                  style: const TextStyle(
                    fontSize: 14,
                    fontFamily: 'monospace',
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Salin $label',
            onPressed: onCopy,
            icon: const Icon(
              Icons.copy_outlined,
              size: 18,
              color: AppTheme.brand700,
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailInfoRow extends StatelessWidget {
  const _DetailInfoRow({
    required this.label,
    required this.value,
    this.monospace = false,
    this.trailing,
  });

  final String label;
  final String value;
  final bool monospace;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(
          width: 110,
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              color: AppTheme.textSecondary,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: TextStyle(
              fontSize: 12.5,
              fontFamily: monospace ? 'monospace' : null,
              fontWeight: FontWeight.w600,
              color: AppTheme.textPrimary,
            ),
          ),
        ),
        ?trailing,
      ],
    );
  }
}
