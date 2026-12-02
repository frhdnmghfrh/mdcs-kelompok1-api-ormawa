import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../screens/swagger_docs_screen.dart';
import '../services/auth_service.dart';
import '../widgets/server_settings_dialog.dart';
import '../widgets/status_badge.dart';
import 'api_error_view.dart';

class AppSidebarDrawer extends StatelessWidget {
  const AppSidebarDrawer({
    super.key,
    required this.authService,
    required this.activeKey,
    required this.onSelectDashboard,
    required this.onSelectUkmList,
    required this.onSelectProfile,
    this.onSelectUsers,
    this.onSelectMyUkm,
  });

  final AuthService authService;
  final String activeKey; // 'dashboard' | 'ukm' | 'users' | 'my_ukm' | 'profile'
  final VoidCallback onSelectDashboard;
  final VoidCallback onSelectUkmList;
  final VoidCallback onSelectProfile;
  final VoidCallback? onSelectUsers;
  final VoidCallback? onSelectMyUkm;

  @override
  Widget build(BuildContext context) {
    final user = authService.user;
    final shortInitials = user?.initials ?? 'U';

    return Drawer(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
      child: SafeArea(
        child: Column(
          children: [
            // Brand header (matches layouts/admin.php)
            Container(
              height: 64,
              padding: const EdgeInsets.symmetric(horizontal: 18),
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: AppTheme.slate100)),
              ),
              child: Row(
                children: [
                  const BrandLogoBadge(size: 36, iconSize: 19),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Ormawa Polmed',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 14.5,
                            color: AppTheme.textPrimary,
                            letterSpacing: -0.2,
                          ),
                        ),
                        Text(
                          'App Mobile · TRPL',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Tutup menu',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(
                      Icons.close,
                      size: 20,
                      color: AppTheme.textMuted,
                    ),
                  ),
                ],
              ),
            ),

            // Navigation items
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 16,
                ),
                children: [
                  const Padding(
                    padding: EdgeInsets.fromLTRB(12, 0, 12, 8),
                    child: Text(
                      'MENU UTAMA',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                        color: AppTheme.textMuted,
                      ),
                    ),
                  ),
                  _DrawerNavItem(
                    icon: Icons.dashboard_outlined,
                    label: 'Dashboard',
                    selected: activeKey == 'dashboard',
                    onTap: () {
                      Navigator.of(context).pop();
                      onSelectDashboard();
                    },
                  ),
                  const SizedBox(height: 4),
                  _DrawerNavItem(
                    icon: Icons.apartment_outlined,
                    label: 'Data Ormawa',
                    selected: activeKey == 'ukm',
                    onTap: () {
                      Navigator.of(context).pop();
                      onSelectUkmList();
                    },
                  ),
                  if (user != null &&
                      user.isAdmin &&
                      onSelectUsers != null) ...[
                    const SizedBox(height: 4),
                    _DrawerNavItem(
                      icon: Icons.manage_accounts_outlined,
                      label: 'Kelola Pengguna',
                      selected: activeKey == 'users',
                      onTap: () {
                        Navigator.of(context).pop();
                        onSelectUsers!();
                      },
                    ),
                  ],
                  if (user != null &&
                      user.isPengurus &&
                      user.idUkm != null &&
                      onSelectMyUkm != null) ...[
                    const SizedBox(height: 4),
                    _DrawerNavItem(
                      icon: Icons.star_outline_rounded,
                      label: 'Ormawa Saya',
                      selected: activeKey == 'my_ukm',
                      trailing: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.brand100,
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: Text(
                          '#${user.idUkm}',
                          style: const TextStyle(
                            fontSize: 10.5,
                            fontFamily: 'monospace',
                            fontWeight: FontWeight.w700,
                            color: AppTheme.brand800,
                          ),
                        ),
                      ),
                      onTap: () {
                        Navigator.of(context).pop();
                        onSelectMyUkm!();
                      },
                    ),
                  ],
                  const Padding(
                    padding: EdgeInsets.fromLTRB(12, 20, 12, 8),
                    child: Text(
                      'INTEGRASI API',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                        color: AppTheme.textMuted,
                      ),
                    ),
                  ),
                  _DrawerNavItem(
                    icon: Icons.dns_outlined,
                    label: 'Server Web API',
                    selected: false,
                    trailing: Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppTheme.emerald500,
                      ),
                    ),
                    onTap: () async {
                      final nav = Navigator.of(context);
                      nav.pop();
                      final newUrl = await showServerSettingsDialog(
                        context,
                        currentUrl: authService.baseUrl,
                      );
                      if (newUrl != null) {
                        await authService.updateBaseUrl(newUrl);
                        if (context.mounted) {
                          showSuccessSnackBar(
                            context,
                            'Base URL API diubah ke $newUrl',
                          );
                        }
                      }
                    },
                  ),
                  const SizedBox(height: 4),
                  _DrawerNavItem(
                    icon: Icons.menu_book_outlined,
                    label: 'Dokumentasi Swagger',
                    selected: false,
                    trailing: const Icon(
                      Icons.open_in_new,
                      size: 15,
                      color: AppTheme.textMuted,
                    ),
                    onTap: () {
                      final nav = Navigator.of(context);
                      nav.pop();
                      nav.push(
                        MaterialPageRoute(
                          builder: (_) => SwaggerDocsScreen(
                            authService: authService,
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 4),
                  _DrawerNavItem(
                    icon: Icons.person_outline,
                    label: 'Profil & Sesi',
                    selected: activeKey == 'profile',
                    onTap: () {
                      Navigator.of(context).pop();
                      onSelectProfile();
                    },
                  ),
                ],
              ),
            ),

            // Bottom user card & endpoint box (matches layouts/admin.php)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: const BoxDecoration(
                color: AppTheme.surface,
                border: Border(top: BorderSide(color: AppTheme.slate100)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppTheme.cardBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'ENDPOINT AKTIF',
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.7,
                            color: AppTheme.textMuted,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          authService.baseUrl,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11,
                            fontFamily: 'monospace',
                            color: AppTheme.slate700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (user != null) ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 18,
                          backgroundColor: AppTheme.textPrimary,
                          child: Text(
                            shortInitials,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                user.displayName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.textPrimary,
                                ),
                              ),
                              if (user.nama != null &&
                                  user.effectiveNim != null)
                                Text(
                                  user.effectiveNim!,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontFamily: 'monospace',
                                    color: AppTheme.textSecondary,
                                  ),
                                ),
                              const SizedBox(height: 2),
                              StatusBadge.role(user.role),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Keluar',
                          onPressed: () async {
                            Navigator.of(context).pop();
                            await authService.logout();
                          },
                          icon: const Icon(
                            Icons.logout,
                            size: 19,
                            color: AppTheme.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DrawerNavItem extends StatelessWidget {
  const _DrawerNavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.trailing,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppTheme.brand50 : Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? AppTheme.brand200 : Colors.transparent,
            ),
          ),
          child: Row(
            children: [
              Icon(
                icon,
                size: 18,
                color: selected ? AppTheme.brand700 : AppTheme.textMuted,
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected ? AppTheme.brand800 : AppTheme.slate600,
                  ),
                ),
              ),
              ?trailing,
            ],
          ),
        ),
      ),
    );
  }
}
