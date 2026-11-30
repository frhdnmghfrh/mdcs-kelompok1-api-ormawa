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
  });

  final AuthService authService;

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
            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.danger,
            ),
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

    return Scaffold(
      appBar: AppBar(
        flexibleSpace: Container(
          decoration: const BoxDecoration(gradient: AppTheme.heroGradient),
        ),
        title: const Text('Profil & Koneksi'),
        actions: [
          IconButton(
            tooltip: 'Sinkronkan /me',
            onPressed: _refreshing ? null : _refreshProfile,
            icon: _refreshing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.sync),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Dark Midnight-Teal Identity Hero Card matching App Web theme
          Container(
            decoration: BoxDecoration(
              gradient: AppTheme.heroGradient,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: AppTheme.darkBg.withValues(alpha: 0.18),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                const BrandLogoBadge(size: 52, iconSize: 28),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user.username,
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          letterSpacing: -0.2,
                        ),
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        'Ormawa TRPL Polmed · Kelompok 1',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppTheme.textMuted,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          StatusBadge.role(user.role, onDark: true),
                          StatusBadge(
                            label: 'ID User #${user.idUser}',
                            color: const Color(0xFFCBD5E1),
                            onDark: true,
                          ),
                          if (user.idUkm != null)
                            StatusBadge(
                              label: 'Kelola UKM #${user.idUkm}',
                              color: AppTheme.accentGlow,
                              onDark: true,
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
                  leading: const Icon(
                    Icons.dns_outlined,
                    color: AppTheme.primary,
                  ),
                  title: const Text(
                    'Endpoint Web API',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                  ),
                  subtitle: Text(
                    widget.authService.baseUrl,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 12,
                    ),
                  ),
                  trailing: TextButton(
                    onPressed: _changeServer,
                    child: const Text('Ubah'),
                  ),
                ),
                const Divider(height: 1, color: AppTheme.cardBorder),
                ListTile(
                  leading: const Icon(
                    Icons.security_outlined,
                    color: AppTheme.primary,
                  ),
                  title: const Text(
                    'Hak Akses Aktif',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                  ),
                  subtitle: Text(
                    user.isAdmin
                        ? 'Admin: CRUD penuh pada seluruh UKM, Divisi, Kegiatan, dan Anggota.'
                        : user.isPengurus
                            ? 'Pengurus: Kelola deskripsi UKM #${user.idUkm}, Divisi, Kegiatan, dan Anggota UKM terkait.'
                            : 'Mahasiswa: Jelajah UKM/LPM, lihat divisi, kegiatan, daftar anggota, dan keluar dari keanggotaan sendiri.',
                    style: const TextStyle(fontSize: 12.5),
                  ),
                ),
                const Divider(height: 1, color: AppTheme.cardBorder),
                const ListTile(
                  leading: Icon(
                    Icons.verified_user_outlined,
                    color: AppTheme.primary,
                  ),
                  title: Text(
                    'Keamanan & Konsistensi',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                  ),
                  subtitle: Text(
                    'JWT Bearer Auth • Optimistic Locking (version + HTTP 409) • Validasi Form (422) • Pagination & Filter',
                    style: TextStyle(fontSize: 12.5),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          OutlinedButton.icon(
            onPressed: _confirmLogout,
            icon: const Icon(Icons.logout, color: AppTheme.danger),
            label: const Text(
              'Keluar dari Akun',
              style: TextStyle(
                color: AppTheme.danger,
                fontWeight: FontWeight.w600,
              ),
            ),
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: Color(0xFFFCA5A5)),
              backgroundColor: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}
