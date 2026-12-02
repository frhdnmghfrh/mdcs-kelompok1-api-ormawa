import 'package:flutter/material.dart';

import '../core/api_exception.dart';
import '../core/app_theme.dart';

class ApiErrorView extends StatelessWidget {
  const ApiErrorView({
    super.key,
    required this.message,
    required this.onRetry,
    this.statusCode,
  });

  final String message;
  final VoidCallback onRetry;
  final int? statusCode;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppTheme.rose200),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: AppTheme.rose50,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  statusCode == 403
                      ? Icons.lock_outline
                      : Icons.wifi_off_rounded,
                  size: 26,
                  color: AppTheme.rose600,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                statusCode != null
                    ? 'Gagal mengambil data (HTTP $statusCode)'
                    : 'Gagal mengambil data dari Web API',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                  color: AppTheme.textPrimary,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              Text(
                message,
                style: const TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 13,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh, size: 18),
                label: const Text('Muat Ulang'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

void showSuccessSnackBar(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.check_circle_outline, color: Colors.white, size: 18),
            const SizedBox(width: 8),
            Expanded(child: Text(message)),
          ],
        ),
        backgroundColor: AppTheme.brand700,
        behavior: SnackBarBehavior.floating,
      ),
    );
}

void showErrorSnackBar(BuildContext context, Object error) {
  final text = error is ApiException ? error.formattedDetails : error.toString();
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.error_outline, color: Colors.white, size: 18),
            const SizedBox(width: 8),
            Expanded(child: Text(text)),
          ],
        ),
        backgroundColor: AppTheme.rose600,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 5),
      ),
    );
}

Future<bool> showConflictReloadDialog(
  BuildContext context, {
  required ApiException error,
  int? sentVersion,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      backgroundColor: AppTheme.amber50,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: AppTheme.amber400, width: 1.8),
      ),
      title: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: AppTheme.amber100,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.compare_arrows_rounded,
              color: AppTheme.amber700,
              size: 22,
            ),
          ),
          const SizedBox(width: 10),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Konflik Update (HTTP 409)',
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF451A03),
                  ),
                ),
                Text(
                  'Optimistic Locking',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontFamily: 'monospace',
                    fontWeight: FontWeight.w600,
                    color: AppTheme.amber800,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            error.message,
            style: const TextStyle(fontSize: 13.5, color: Color(0xFF78350F)),
          ),
          if (sentVersion != null || error.currentVersion != null) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (sentVersion != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.rose50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppTheme.rose200),
                    ),
                    child: Text(
                      'Versi Anda: v$sentVersion',
                      style: const TextStyle(
                        fontSize: 12,
                        fontFamily: 'monospace',
                        fontWeight: FontWeight.w700,
                        color: AppTheme.rose700,
                      ),
                    ),
                  ),
                if (error.currentVersion != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.emerald50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppTheme.emerald200),
                    ),
                    child: Text(
                      'Versi Server Terbaru: v${error.currentVersion}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontFamily: 'monospace',
                        fontWeight: FontWeight.w700,
                        color: AppTheme.emerald700,
                      ),
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          const Text(
            'Perubahan Anda tidak ditimpa secara paksa demi menjaga konsistensi data lintas aplikasi (App Web & App Mobile). Muat ulang data versi terbaru lalu coba lagi.',
            style: TextStyle(fontSize: 12, color: AppTheme.amber800, height: 1.4),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          style: TextButton.styleFrom(foregroundColor: AppTheme.amber800),
          child: const Text('Tutup'),
        ),
        FilledButton.icon(
          onPressed: () => Navigator.of(context).pop(true),
          style: FilledButton.styleFrom(
            backgroundColor: AppTheme.amber600,
            foregroundColor: Colors.white,
          ),
          icon: const Icon(Icons.refresh, size: 17),
          label: const Text('Muat Ulang Data Terbaru'),
        ),
      ],
    ),
  );
  return result ?? false;
}

Future<void> showActiveOrmawaConflictDialog(
  BuildContext context, {
  required ApiException error,
}) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: AppTheme.rose50,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: AppTheme.rose200, width: 1.6),
      ),
      title: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppTheme.rose200),
            ),
            child: const Icon(
              Icons.block_rounded,
              color: AppTheme.rose600,
              size: 21,
            ),
          ),
          const SizedBox(width: 10),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Sudah Aktif di Ormawa Lain',
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.rose700,
                  ),
                ),
                Text(
                  'Aturan 1 Mahasiswa · 1 Ormawa Aktif (409)',
                  style: TextStyle(
                    fontSize: 11,
                    fontFamily: 'monospace',
                    fontWeight: FontWeight.w600,
                    color: AppTheme.rose600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            error.message,
            style: const TextStyle(
              fontSize: 13.5,
              color: AppTheme.textPrimary,
              height: 1.45,
            ),
          ),
          if (error.activeUkmName != null || error.activeUkmId != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppTheme.rose200),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.apartment_outlined,
                    size: 16,
                    color: AppTheme.rose700,
                  ),
                  const SizedBox(width: 7),
                  Flexible(
                    child: Text(
                      'Aktif di: ${error.activeUkmName ?? 'Ormawa'}${error.activeUkmId != null ? ' (#${error.activeUkmId})' : ''}',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.rose700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          const Text(
            'Ubah status keanggotaan di organisasi sebelumnya menjadi Nonaktif atau Keluar terlebih dahulu sebelum mendaftar/mengaktifkan di organisasi ini.',
            style: TextStyle(
              fontSize: 12,
              color: AppTheme.textSecondary,
              height: 1.4,
            ),
          ),
        ],
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          style: FilledButton.styleFrom(
            backgroundColor: AppTheme.rose600,
            foregroundColor: Colors.white,
          ),
          child: const Text('Mengerti'),
        ),
      ],
    ),
  );
}
