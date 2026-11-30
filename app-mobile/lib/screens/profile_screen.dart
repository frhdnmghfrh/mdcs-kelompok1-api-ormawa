import 'package:flutter/material.dart';

import '../core/api_exception.dart';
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
              backgroundColor: const Color(0xFFB91C1C),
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
        title: const Text('Profil & Koneksi'),
        actions: [
          IconButton(
            tooltip: 'Sinkronkan /me',
            onPressed: _refreshing ? null : _refreshProfile,
            icon: _refreshing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.sync),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 28,
                    backgroundColor: Theme.of(context)
                        .colorScheme
                        .primary
                        .withValues(alpha: 0.14),
                    child: Icon(
                      Icons.person,
                      size: 30,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user.username,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            StatusBadge.role(user.role),
                            StatusBadge(
                              label: 'ID User #${user.idUser}',
                              color: const Color(0xFF475569),
                            ),
                            if (user.idUkm != null)
                              StatusBadge(
                                label: 'Kelola UKM #${user.idUkm}',
                                color: const Color(0xFF0E7C7B),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.dns_outlined),
                  title: const Text('Endpoint Web API'),
                  subtitle: Text(widget.authService.baseUrl),
                  trailing: TextButton(
                    onPressed: _changeServer,
                    child: const Text('Ubah'),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.security_outlined),
                  title: const Text('Hak Akses Aktif'),
                  subtitle: Text(
                    user.isAdmin
                        ? 'Admin: CRUD penuh pada seluruh UKM, Divisi, Kegiatan, dan Anggota.'
                        : user.isPengurus
                            ? 'Pengurus: Kelola deskripsi UKM #${user.idUkm}, Divisi, Kegiatan, dan Anggota UKM terkait.'
                            : 'Mahasiswa: Jelajah UKM/LPM, lihat divisi, kegiatan, daftar anggota, dan keluar dari keanggotaan sendiri.',
                  ),
                ),
                const Divider(height: 1),
                const ListTile(
                  leading: Icon(Icons.verified_user_outlined),
                  title: Text('Keamanan & Konsistensi'),
                  subtitle: Text(
                    'JWT Bearer Auth • Optimistic Locking (version + 409) • Validasi Form (422) • Pagination & Filter',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          OutlinedButton.icon(
            onPressed: _confirmLogout,
            icon: const Icon(Icons.logout, color: Color(0xFFB91C1C)),
            label: const Text(
              'Keluar dari Akun',
              style: TextStyle(color: Color(0xFFB91C1C)),
            ),
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: Color(0xFFFCA5A5)),
            ),
          ),
        ],
      ),
    );
  }
}
