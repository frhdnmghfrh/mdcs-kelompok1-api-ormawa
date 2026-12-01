import 'package:flutter/material.dart';

import '../core/app_theme.dart';

class StatusBadge extends StatelessWidget {
  const StatusBadge({
    super.key,
    required this.label,
    required this.color,
    this.backgroundColor,
    this.borderColor,
    this.icon,
    this.showDot = false,
    this.monospace = false,
    this.onDark = false,
  });

  final String label;
  final Color color;
  final Color? backgroundColor;
  final Color? borderColor;
  final IconData? icon;
  final bool showDot;
  final bool monospace;
  final bool onDark;

  factory StatusBadge.status(String status) {
    final normalized = status.toLowerCase();
    return switch (normalized) {
      'aktif' => const StatusBadge(
          label: 'Aktif',
          color: AppTheme.emerald700,
          backgroundColor: AppTheme.emerald50,
          borderColor: AppTheme.emerald200,
          showDot: true,
        ),
      'nonaktif' => const StatusBadge(
          label: 'Nonaktif',
          color: AppTheme.amber700,
          backgroundColor: AppTheme.amber50,
          borderColor: AppTheme.amber200,
          showDot: true,
        ),
      'keluar' => const StatusBadge(
          label: 'Keluar',
          color: AppTheme.rose700,
          backgroundColor: AppTheme.rose50,
          borderColor: AppTheme.rose200,
          showDot: true,
        ),
      _ => StatusBadge(
          label: status,
          color: AppTheme.slate600,
          backgroundColor: AppTheme.slate100,
          borderColor: AppTheme.cardBorder,
        ),
    };
  }

  factory StatusBadge.jenis(String jenis) {
    final isLpm = jenis.toUpperCase() == 'LPM';
    return StatusBadge(
      label: jenis.toUpperCase(),
      color: isLpm ? AppTheme.indigo800 : AppTheme.brand800,
      backgroundColor: isLpm ? AppTheme.indigo100 : AppTheme.brand100,
      borderColor: Colors.transparent,
    );
  }

  factory StatusBadge.role(String role, {bool onDark = false}) {
    return switch (role.toLowerCase()) {
      'admin' => StatusBadge(
          label: 'Administrator',
          color: onDark ? AppTheme.brand100 : AppTheme.brand800,
          backgroundColor:
              onDark ? Colors.white.withValues(alpha: 0.12) : AppTheme.brand100,
          borderColor: Colors.transparent,
          onDark: onDark,
        ),
      'pengurus' => StatusBadge(
          label: 'Pengurus UKM',
          color: onDark ? const Color(0xFFC7D2FE) : AppTheme.indigo800,
          backgroundColor: onDark
              ? Colors.white.withValues(alpha: 0.12)
              : AppTheme.indigo100,
          borderColor: Colors.transparent,
          onDark: onDark,
        ),
      'mahasiswa' => StatusBadge(
          label: 'Mahasiswa',
          color: onDark ? const Color(0xFFBAE6FD) : AppTheme.sky900,
          backgroundColor:
              onDark ? Colors.white.withValues(alpha: 0.12) : AppTheme.sky50,
          borderColor: onDark ? Colors.transparent : AppTheme.sky200,
          onDark: onDark,
        ),
      _ => StatusBadge(
          label: role,
          color: onDark ? Colors.white70 : AppTheme.slate600,
          onDark: onDark,
        ),
    };
  }

  factory StatusBadge.version(int version) {
    return StatusBadge(
      label: 'v$version',
      color: AppTheme.amber800,
      backgroundColor: AppTheme.amber50,
      borderColor: AppTheme.amber200,
      icon: Icons.commit_rounded,
      monospace: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final bg = backgroundColor ??
        (onDark
            ? Colors.white.withValues(alpha: 0.10)
            : color.withValues(alpha: 0.10));
    final border = borderColor ??
        (onDark
            ? color.withValues(alpha: 0.35)
            : color.withValues(alpha: 0.25));

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8.5, vertical: 3.5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(showDot ? 20 : 7),
        border: Border.all(color: border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showDot) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: color,
              ),
            ),
            const SizedBox(width: 5),
          ] else if (icon != null) ...[
            Icon(icon, size: 12.5, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              fontFamily: monospace ? 'monospace' : null,
            ),
          ),
        ],
      ),
    );
  }
}
