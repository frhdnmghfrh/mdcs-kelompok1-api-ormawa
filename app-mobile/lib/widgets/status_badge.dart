import 'package:flutter/material.dart';

class StatusBadge extends StatelessWidget {
  const StatusBadge({
    super.key,
    required this.label,
    required this.color,
    this.icon,
  });

  final String label;
  final Color color;
  final IconData? icon;

  factory StatusBadge.status(String status) {
    final normalized = status.toLowerCase();
    return switch (normalized) {
      'aktif' => const StatusBadge(
          label: 'Aktif',
          color: Color(0xFF15803D),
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
      color: isLpm ? const Color(0xFF7C3AED) : const Color(0xFF1A4D8F),
    );
  }

  factory StatusBadge.role(String role) {
    return switch (role.toLowerCase()) {
      'admin' => const StatusBadge(
          label: 'Admin',
          color: Color(0xFF991B1B),
          icon: Icons.admin_panel_settings_outlined,
        ),
      'pengurus' => const StatusBadge(
          label: 'Pengurus',
          color: Color(0xFF0E7C7B),
          icon: Icons.manage_accounts_outlined,
        ),
      'mahasiswa' => const StatusBadge(
          label: 'Mahasiswa',
          color: Color(0xFF1D4ED8),
          icon: Icons.school_outlined,
        ),
      _ => StatusBadge(label: role, color: const Color(0xFF475569)),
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
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.3)),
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
