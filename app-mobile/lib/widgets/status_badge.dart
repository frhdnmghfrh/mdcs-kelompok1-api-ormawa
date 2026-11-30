import 'package:flutter/material.dart';

import '../core/app_theme.dart';

class StatusBadge extends StatelessWidget {
  const StatusBadge({
    super.key,
    required this.label,
    required this.color,
    this.icon,
    this.onDark = false,
  });

  final String label;
  final Color color;
  final IconData? icon;
  final bool onDark;

  factory StatusBadge.status(String status) {
    final normalized = status.toLowerCase();
    return switch (normalized) {
      'aktif' => const StatusBadge(
          label: 'Aktif',
          color: Color(0xFF0F766E),
          icon: Icons.check_circle_outline,
        ),
      'nonaktif' => const StatusBadge(
          label: 'Nonaktif',
          color: Color(0xFFB45309),
          icon: Icons.pause_circle_outline,
        ),
      'keluar' => const StatusBadge(
          label: 'Keluar',
          color: Color(0xFFB91C1C),
          icon: Icons.exit_to_app,
        ),
      _ => StatusBadge(
          label: status,
          color: const Color(0xFF475569),
        ),
    };
  }

  factory StatusBadge.jenis(String jenis) {
    final isLpm = jenis.toUpperCase() == 'LPM';
    return StatusBadge(
      label: jenis.toUpperCase(),
      color: isLpm ? const Color(0xFF0369A1) : AppTheme.primary,
    );
  }

  factory StatusBadge.role(String role, {bool onDark = false}) {
    return switch (role.toLowerCase()) {
      'admin' => StatusBadge(
          label: 'Admin',
          color: onDark ? const Color(0xFFFCA5A5) : const Color(0xFF991B1B),
          icon: Icons.admin_panel_settings_outlined,
          onDark: onDark,
        ),
      'pengurus' => StatusBadge(
          label: 'Pengurus',
          color: onDark ? AppTheme.accentGlow : AppTheme.primary,
          icon: Icons.manage_accounts_outlined,
          onDark: onDark,
        ),
      'mahasiswa' => StatusBadge(
          label: 'Mahasiswa',
          color: onDark ? const Color(0xFF7DD3FC) : const Color(0xFF0369A1),
          icon: Icons.school_outlined,
          onDark: onDark,
        ),
      _ => StatusBadge(
          label: role,
          color: onDark ? Colors.white70 : const Color(0xFF475569),
          onDark: onDark,
        ),
    };
  }

  factory StatusBadge.version(int version) {
    return StatusBadge(
      label: 'v$version',
      color: const Color(0xFF475569),
      icon: Icons.history,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: onDark
            ? Colors.white.withValues(alpha: 0.08)
            : color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: onDark
              ? color.withValues(alpha: 0.45)
              : color.withValues(alpha: 0.26),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
