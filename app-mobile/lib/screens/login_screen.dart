import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/api_exception.dart';
import '../core/app_theme.dart';
import '../services/auth_service.dart';
import '../widgets/api_error_view.dart';
import '../widgets/server_settings_dialog.dart';
import 'dialogs/forgot_password_dialog.dart';
import 'dialogs/register_dialog.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({
    super.key,
    required this.authService,
  });

  final AuthService authService;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _obscurePassword = true;
  String? _errorMessage;
  Map<String, String> _fieldErrors = const {};

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _errorMessage = null;
      _fieldErrors = const {};
    });

    try {
      await widget.authService.login(
        username: _usernameController.text,
        password: _passwordController.text,
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.message;
        _fieldErrors = e.fieldErrors;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString();
      });
    }
  }

  Future<void> _openServerSettings() async {
    final newUrl = await showServerSettingsDialog(
      context,
      currentUrl: widget.authService.baseUrl,
    );
    if (newUrl != null) {
      await widget.authService.updateBaseUrl(newUrl);
    }
  }

  Future<void> _openRegister() async {
    final registeredUsername = await showRegisterMahasiswaDialog(
      context,
      authService: widget.authService,
    );
    if (registeredUsername != null && mounted) {
      _usernameController.text = registeredUsername;
      _passwordController.clear();
      setState(() {
        _errorMessage = null;
        _fieldErrors = const {};
      });
      showSuccessSnackBar(
        context,
        'Akun "$registeredUsername" berhasil didaftarkan! Silakan login.',
      );
    }
  }

  Future<void> _openForgotPassword() async {
    final resetUsername = await showForgotPasswordDialog(
      context,
      authService: widget.authService,
      initialUsername: _usernameController.text,
    );
    if (resetUsername != null && mounted) {
      _usernameController.text = resetUsername;
      _passwordController.clear();
      setState(() {
        _errorMessage = null;
        _fieldErrors = const {};
      });
      showSuccessSnackBar(
        context,
        'Password untuk "$resetUsername" berhasil diperbarui! Silakan login.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: AppTheme.surface,
        body: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 860;
          if (isWide) {
            return Row(
              children: [
                Expanded(
                  flex: 11,
                  child: _buildHeroPanel(isWide: true),
                ),
                Expanded(
                  flex: 12,
                  child: Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 32,
                        vertical: 28,
                      ),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 440),
                        child: _buildLoginCardSection(),
                      ),
                    ),
                  ),
                ),
              ],
            );
          }

          // Mobile portrait/compact layout: dark midnight-teal hero header + floating white card
          return SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildHeroPanel(isWide: false),
                Transform.translate(
                  offset: const Offset(0, -22),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 460),
                        child: _buildLoginCardSection(),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ),
          );
        },
      ),
      ),
    );
  }

  Widget _buildHeroPanel({required bool isWide}) {
    final topInset = MediaQuery.paddingOf(context).top;
    return Container(
      decoration: const BoxDecoration(
        gradient: AppTheme.heroGradient,
      ),
      child: Stack(
        children: [
          // Subtle ambient radial teal glow matching reference
          Positioned(
            top: -70,
            left: -40,
            child: Container(
              width: 240,
              height: 240,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppTheme.accentMint.withValues(alpha: 0.14),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              isWide ? 42 : 20,
              (isWide ? 36 : 20) + topInset,
              isWide ? 42 : 20,
              isWide ? 28 : 42,
            ),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: isWide
                    ? MainAxisAlignment.spaceBetween
                    : MainAxisAlignment.start,
                children: [
                  // Top brand row
                  Row(
                    children: [
                      const BrandLogoBadge(size: 42, iconSize: 22),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Ormawa TRPL Polmed',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 16.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.2,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Politeknik Negeri Medan · App Mobile',
                              style: TextStyle(
                                color: AppTheme.textMuted,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: isWide ? 32 : 20),
                  // Center hero copy
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Course pill badge with glowing dot
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.07),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.12),
                          ),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.circle,
                              size: 8,
                              color: AppTheme.accentMint,
                            ),
                            SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                'Manajemen Database Client Server (PLMKB502)',
                                style: TextStyle(
                                  color: Color(0xFFCBD5E1),
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(height: isWide ? 22 : 14),
                      Text(
                        'Kelola Ormawa, Pengurus, Anggota, dan Kegiatan secara Terpusat.',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: isWide ? 32 : 22,
                          height: 1.22,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.4,
                        ),
                      ),
                      const SizedBox(height: 12),
                      RichText(
                        text: TextSpan(
                          style: TextStyle(
                            color: const Color(0xFF94A3B8),
                            fontSize: isWide ? 14 : 12.8,
                            height: 1.55,
                          ),
                          children: const [
                            TextSpan(
                              text:
                                  'Aplikasi Mobile ini terhubung langsung ke Web API Ormawa menggunakan autentikasi JWT yang sama dengan App Web, dilengkapi kontrol hak akses role dan ',
                            ),
                            TextSpan(
                              text: 'optimistic locking (version)',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                                fontFamily: 'monospace',
                              ),
                            ),
                            TextSpan(text: '.'),
                          ],
                        ),
                      ),
                      SizedBox(height: isWide ? 24 : 16),
                      // Two glass mini feature cards
                      const Row(
                        children: [
                          Expanded(
                            child: _HeroFeatureTile(
                              icon: Icons.admin_panel_settings_outlined,
                              title: 'Multi-Role JWT',
                              subtitle:
                                  'Akses mahasiswa, pengurus & admin otomatis sesuai token.',
                            ),
                          ),
                          SizedBox(width: 10),
                          Expanded(
                            child: _HeroFeatureTile(
                              icon: Icons.sync_outlined,
                              title: 'Anti Konflik Update',
                              subtitle:
                                  'Deteksi bentrok versi HTTP 409 lintas aplikasi.',
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  if (isWide) ...[
                    const SizedBox(height: 28),
                    Container(
                      padding: const EdgeInsets.only(top: 16),
                      decoration: BoxDecoration(
                        border: Border(
                          top: BorderSide(
                            color: Colors.white.withValues(alpha: 0.1),
                          ),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Kelompok 1 · D-4 TRPL',
                            style: TextStyle(
                              color: AppTheme.textMuted,
                              fontSize: 12,
                            ),
                          ),
                          Flexible(
                            child: Text(
                              widget.authService.baseUrl,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppTheme.textMuted,
                                fontSize: 12,
                                fontFamily: 'monospace',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildLoginCardSection() {
    final sessionNotice = widget.authService.sessionNotice;
    final isBusy = widget.authService.isBusy;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppTheme.cardBorder),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0F172A).withValues(alpha: 0.06),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          padding: const EdgeInsets.all(22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Masuk ke App Mobile',
                style: TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.textPrimary,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 4),
              RichText(
                text: const TextSpan(
                  style: TextStyle(
                    fontSize: 13.5,
                    color: AppTheme.textSecondary,
                  ),
                  children: [
                    TextSpan(text: 'Gunakan akun '),
                    TextSpan(
                      text: 'Mahasiswa (NIM)',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    TextSpan(text: ', '),
                    TextSpan(
                      text: 'Pengurus',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    TextSpan(text: ', atau '),
                    TextSpan(
                      text: 'Admin',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    TextSpan(text: '.'),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              // Warm amber info / session banner matching screenshot
              if (_errorMessage == null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.warningBg,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppTheme.warningBorder),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(top: 1),
                        child: Icon(
                          Icons.warning_amber_rounded,
                          color: Color(0xFFB45309),
                          size: 18,
                        ),
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          sessionNotice ??
                              'Silakan login terlebih dahulu untuk mengakses App Mobile.',
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: AppTheme.warningText,
                            height: 1.4,
                          ),
                        ),
                      ),
                      if (sessionNotice != null)
                        InkWell(
                          onTap: widget.authService.clearSessionNotice,
                          child: const Padding(
                            padding: EdgeInsets.only(left: 4),
                            child: Icon(
                              Icons.close,
                              size: 16,
                              color: AppTheme.warningText,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              if (_errorMessage != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFFECACA)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(top: 1),
                        child: Icon(
                          Icons.error_outline,
                          color: AppTheme.danger,
                          size: 18,
                        ),
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          _errorMessage!,
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: Color(0xFF991B1B),
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 18),
              // Username field with external top label
              const Text(
                'Username',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF334155),
                ),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _usernameController,
                enabled: !isBusy,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  hintText: 'contoh: mahasiswa_tes, pengurus_tes, atau admin',
                  prefixIcon: const Icon(
                    Icons.person_outline,
                    size: 20,
                    color: AppTheme.textMuted,
                  ),
                  errorText: _fieldErrors['username'],
                ),
              ),
              const SizedBox(height: 14),
              // Password field with external top label + Lupa Password?
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Password',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF334155),
                    ),
                  ),
                  TextButton(
                    onPressed: isBusy ? null : _openForgotPassword,
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 2,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      foregroundColor: AppTheme.brand700,
                    ),
                    child: const Text(
                      'Lupa Password?',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _passwordController,
                enabled: !isBusy,
                obscureText: _obscurePassword,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _submit(),
                decoration: InputDecoration(
                  hintText: 'Masukkan password',
                  prefixIcon: const Icon(
                    Icons.key_outlined,
                    size: 20,
                    color: AppTheme.textMuted,
                  ),
                  errorText: _fieldErrors['password'],
                  suffixIcon: IconButton(
                    tooltip: _obscurePassword
                        ? 'Tampilkan password'
                        : 'Sembunyikan password',
                    onPressed: () => setState(() {
                      _obscurePassword = !_obscurePassword;
                    }),
                    icon: Icon(
                      _obscurePassword
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      size: 20,
                      color: AppTheme.textMuted,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              // Primary Emerald-Teal "Masuk ->" button matching screenshot
              FilledButton(
                onPressed: isBusy ? null : _submit,
                child: isBusy
                    ? const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox(
                            width: 17,
                            height: 17,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          ),
                          SizedBox(width: 10),
                          Text('Memproses...'),
                        ],
                      )
                    : const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text('Masuk'),
                          SizedBox(width: 8),
                          Icon(Icons.arrow_forward, size: 18),
                        ],
                      ),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: isBusy ? null : _openRegister,
                icon: const Icon(Icons.person_add_alt_1_outlined, size: 17),
                label: const Text('Daftar Akun Mahasiswa (NIM)'),
              ),
              const SizedBox(height: 14),
              const Divider(height: 1, color: Color(0xFFF1F5F9)),
              const SizedBox(height: 12),
              // Inline Server API bar inside the card (matching screenshot)
              Row(
                children: [
                  const Icon(
                    Icons.dns_outlined,
                    size: 16,
                    color: AppTheme.textMuted,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: RichText(
                      overflow: TextOverflow.ellipsis,
                      text: TextSpan(
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.textSecondary,
                        ),
                        children: [
                          const TextSpan(text: 'Server API: '),
                          TextSpan(
                            text: widget.authService.baseUrl,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              color: AppTheme.textPrimary,
                              fontFamily: 'monospace',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  InkWell(
                    onTap: isBusy ? null : _openServerSettings,
                    borderRadius: BorderRadius.circular(6),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                      child: Text(
                        'Ubah',
                        style: TextStyle(
                          color: AppTheme.primary,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        const Text(
          'Endpoint autentikasi: POST /api/v1/auth/login (bersama App Web)',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 11.5,
            color: AppTheme.textMuted,
            fontFamily: 'monospace',
          ),
        ),
      ],
    );
  }
}

class _HeroFeatureTile extends StatelessWidget {
  const _HeroFeatureTile({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.10),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 15, color: AppTheme.accentGlow),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: const TextStyle(
              color: Color(0xFF94A3B8),
              fontSize: 11,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }
}
