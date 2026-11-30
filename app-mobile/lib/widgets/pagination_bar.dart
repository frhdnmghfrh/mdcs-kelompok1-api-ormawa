import 'package:flutter/material.dart';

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
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE3E8F2)),
      ),
      child: Row(
        children: [
          Text(
            'Hal ${meta.page} / $totalPages • ${meta.total} data',
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
              color: Color(0xFF475569),
            ),
          ),
          const Spacer(),
          IconButton.outlined(
            tooltip: 'Halaman sebelumnya',
            onPressed: !isLoading && meta.hasPrev
                ? () => onPageChanged(meta.page - 1)
                : null,
            icon: const Icon(Icons.chevron_left, size: 20),
            visualDensity: VisualDensity.compact,
          ),
          const SizedBox(width: 6),
          IconButton.outlined(
            tooltip: 'Halaman berikutnya',
            onPressed: !isLoading && meta.hasNext
                ? () => onPageChanged(meta.page + 1)
                : null,
            icon: const Icon(Icons.chevron_right, size: 20),
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }
}
