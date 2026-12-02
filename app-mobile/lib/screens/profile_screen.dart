import 'package:flutter/material.dart';

import '../core/api_exception.dart';
import '../core/app_theme.dart';
import '../services/auth_service.dart';
import '../widgets/api_error_view.dart';
import '../widgets/server_settings_dialog.dart';
import '../widgets/status_badge.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
    required this.authService,
    this.onOpenDrawer,
  });

  final AuthService authService;
  final VoidCallback? onOpenDrawer;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _refreshing = false;

  Future<void> _refreshProfile() async {
    setState(() => _refreshing = true);
    try {
      await widget.authService.refreshProfile();
      if (!mounted) return;
      showSuccessSnackBar(context, 'Data profil (/me) berhasil disinkronkan.');
    } on ApiException catch (e) {
      if (!mounted) return;
      showErrorSnackBar(context, e);
    } finally {
      if (mounted) {
        setState(() => _refreshing = false);
      }
    }
  }

  Future<void> _changeServer() async {
    final newUrl = await showServerSettingsDialog(
      context,
      currentUrl: widget.authService.baseUrl,
    );
    if (newUrl != null) {
      await widget.authService.updateBaseUrl(newUrl);
      if (!mounted) return;
      showSuccessSnackBar(context, 'Base URL API diperbarui ke $newUrl');
    }
  }

  Future<void> _confirmLogout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Keluar Akun?'),
        content: const Text(
          'Token sesi akan dihapus dari perangkat ini. Anda perlu login kembali untuk mengakses data.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(backgroundColor: AppTheme.rose600),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
    if (confirm == true) {
      await widget.authService.logout();
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.authService.user;
    if (user == null) {
      return const SizedBox.shrink();
    }

    final initials = user.initials;
    final effectiveNim = user.effectiveNim;

    return Scaffold(
      appBar: AppBar(
        leading: widget.onOpenDrawer != null
            ? IconButton(
                tooltip: 'Buka menu',
                onPressed: widget.onOpenDrawer,
                icon: const Icon(Icons.menu),
              )
            : null,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Profil & Koneksi API'),
            Text(
              'Sesi JWT aktif dan konfigurasi server Web API',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w400,
                color: AppTheme.textSecondary,
              ),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: OutlinedButton.icon(
              onPressed: _refreshing ? null : _refreshProfile,
              icon: _refreshing
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.refresh, size: 15),
              label: const Text('Muat Ulang', style: TextStyle(fontSize: 12)),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 34),
                padding: const EdgeInsets.symmetric(horizontal: 10),
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Dark Hero Identity Card matching App Web dark card language
          Container(
            decoration: BoxDecoration(
              gradient: AppTheme.pengurusBannerGradient,
              borderRadius: BorderRadius.circular(16),
            ),
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 26,
                  backgroundColor: Colors.white.withValues(alpha: 0.14),
                  child: Text(
                    initials,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user.displayName,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          letterSpacing: -0.2,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        user.isMahasiswa
                            ? '${effectiveNim != null ? 'NIM $effectiveNim' : 'Username: ${user.username}'}${user.kelas != null ? ' · ${user.kelas}' : ''}'
                            : 'Ormawa TRPL Polmed · Kelompok 1',
                        style: const TextStyle(
                          fontSize: 12,
                          fontFamily: 'monospace',
                          color: Color(0xFFCBD5E1),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          StatusBadge.role(user.role, onDark: true),
                          StatusBadge(
                            label: 'ID User #${user.idUser}',
                            color: const Color(0xFFCBD5E1),
                            onDark: true,
                            monospace: true,
                          ),
                          if (effectiveNim != null && user.nama != null)
                            StatusBadge(
                              label: effectiveNim,
                              color: AppTheme.brand100,
                              onDark: true,
                              monospace: true,
                            ),
                          if (user.idUkm != null)
                            StatusBadge(
                              label: 'Kelola Ormawa #${user.idUkm}',
                              color: AppTheme.brand200,
                              onDark: true,
                              monospace: true,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: AppTheme.brand50,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.dns_outlined,
                      size: 18,
                      color: AppTheme.brand700,
                    ),
                  ),
                  title: const Text(
                    'Endpoint Web API Aktif',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                  ),
                  subtitle: Text(
                    widget.authService.baseUrl,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 12,
                      color: AppTheme.slate600,
                    ),
                  ),
                  trailing: TextButton(
                    onPressed: _changeServer,
                    child: const Text('Ubah'),
                  ),
                ),
                const Divider(height: 1, color: AppTheme.slate100),
                ListTile(
                  leading: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: AppTheme.indigo50,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.security_outlined,
                      size: 18,
                      color: AppTheme.indigo700,
                    ),
                  ),
                  title: const Text(
                    'Hak Akses Role',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                  ),
                  subtitle: Text(
                    user.isAdmin
                        ? 'Administrator: CRUD penuh pada seluruh Ormawa, Divisi, Kegiatan, dan Anggota.'
                        : user.isPengurus
                            ? 'Pengurus Ormawa: Kelola deskripsi Ormawa #${user.idUkm}, Divisi, Kegiatan, dan Anggota Ormawa terkait.'
                            : 'Mahasiswa: Jelajah Ormawa, lihat divisi, kegiatan, ajukan pendaftaran, dan kelola keanggotaan sendiri.',
                    style: const TextStyle(fontSize: 12.5),
                  ),
                ),
                const Divider(height: 1, color: AppTheme.slate100),
                ListTile(
                  leading: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: AppTheme.emerald50,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.verified_user_outlined,
                      size: 18,
                      color: AppTheme.emerald700,
                    ),
                  ),
                  title: const Text(
                    'Arsitektur Client-Server',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                  ),
                  subtitle: const Text(
                    'App Mobile (Flutter) → REST API JWT → Neon PostgreSQL (bersama App Web CI4)',
                    style: TextStyle(fontSize: 12, fontFamily: 'monospace'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: _confirmLogout,
            icon: const Icon(Icons.logout, size: 18, color: AppTheme.rose600),
            label: const Text(
              'Keluar dari Akun',
              style: TextStyle(
                color: AppTheme.rose700,
                fontWeight: FontWeight.w700,
              ),
            ),
            style: OutlinedButton.styleFrom(
              backgroundColor: AppTheme.rose50,
              side: const BorderSide(color: AppTheme.rose200),
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'App Mobile Ormawa TRPL Polmed · Proyek Akhir MDCS (PLMKB502) Kelompok 1',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 11.5, color: AppTheme.textMuted),
          ),
        ],
      ),
    );
  }
}
