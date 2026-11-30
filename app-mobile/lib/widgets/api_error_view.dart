import 'package:flutter/material.dart';

import '../core/api_exception.dart';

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
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              statusCode == 403
                  ? Icons.lock_outline
                  : Icons.cloud_off_outlined,
              size: 48,
              color: Colors.red.shade400,
            ),
            const SizedBox(height: 12),
            Text(
              statusCode != null ? 'Gagal memuat data (HTTP $statusCode)' : 'Terjadi Kesalahan',
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 16,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              message,
              style: const TextStyle(color: Colors.black54, fontSize: 13.5),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Coba Lagi'),
            ),
          ],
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
        content: Text(message),
        backgroundColor: const Color(0xFF0F766E),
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
        content: Text(text),
        backgroundColor: const Color(0xFFB91C1C),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 5),
      ),
    );
}

Future<bool> showConflictReloadDialog(
  BuildContext context, {
  required ApiException error,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      icon: const Icon(
        Icons.sync_problem,
        color: Color(0xFFB45309),
        size: 34,
      ),
      title: const Text('Konflik Data (409)'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(error.message),
          if (error.currentVersion != null) ...[
            const SizedBox(height: 8),
            Text(
              'Versi terbaru di server: v${error.currentVersion}',
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                color: Color(0xFFB45309),
              ),
            ),
          ],
          const SizedBox(height: 8),
          const Text(
            'Data sudah diubah oleh pengguna atau aplikasi lain. Muat ulang data terbaru sebelum menyimpan ulang.',
            style: TextStyle(fontSize: 13, color: Colors.black54),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Tutup'),
        ),
        FilledButton.icon(
          onPressed: () => Navigator.of(context).pop(true),
          icon: const Icon(Icons.refresh),
          label: const Text('Muat Ulang Data'),
        ),
      ],
    ),
  );
  return result ?? false;
}
