import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../models/pagination_meta.dart';

class PaginationBar extends StatelessWidget {
  const PaginationBar({
    super.key,
    required this.meta,
    required this.onPageChanged,
    this.isLoading = false,
  });

  final PaginationMeta meta;
  final ValueChanged<int> onPageChanged;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    if (meta.total == 0) return const SizedBox.shrink();

    final totalPages = meta.totalPages == 0 ? 1 : meta.totalPages;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.cardBorder),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Hal ${meta.page} / $totalPages (${meta.total} total)',
              style: const TextStyle(
                fontSize: 12,
                fontFamily: 'monospace',
                fontWeight: FontWeight.w600,
                color: AppTheme.slate600,
              ),
            ),
          ),
          OutlinedButton(
            onPressed: !isLoading && meta.hasPrev
                ? () => onPageChanged(meta.page - 1)
                : null,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 34),
              padding: const EdgeInsets.symmetric(horizontal: 10),
            ),
            child: const Text('← Prev', style: TextStyle(fontSize: 12)),
          ),
          const SizedBox(width: 6),
          OutlinedButton(
            onPressed: !isLoading && meta.hasNext
                ? () => onPageChanged(meta.page + 1)
                : null,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 34),
              padding: const EdgeInsets.symmetric(horizontal: 10),
            ),
            child: const Text('Next →', style: TextStyle(fontSize: 12)),
          ),
        ],
      ),
    );
  }
}
