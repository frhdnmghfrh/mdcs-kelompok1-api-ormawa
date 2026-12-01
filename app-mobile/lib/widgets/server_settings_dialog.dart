import 'package:flutter/material.dart';

import '../core/api_config.dart';
import '../core/app_theme.dart';

Future<String?> showServerSettingsDialog(
  BuildContext context, {
  required String currentUrl,
}) {
  return showDialog<String>(
    context: context,
    builder: (context) => _ServerSettingsDialog(currentUrl: currentUrl),
  );
}

class _ServerSettingsDialog extends StatefulWidget {
  const _ServerSettingsDialog({required this.currentUrl});

  final String currentUrl;

  @override
  State<_ServerSettingsDialog> createState() => _ServerSettingsDialogState();
}

class _ServerSettingsDialogState extends State<_ServerSettingsDialog> {
  late final TextEditingController _controller;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.currentUrl);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    final text = _controller.text.trim();
    final uri = Uri.tryParse(text);
    if (text.isEmpty || uri == null || !uri.hasScheme || uri.host.isEmpty) {
      setState(() {
        _errorText = 'Masukkan URL valid, contoh: http://10.0.2.2:8080/api/v1';
      });
      return;
    }
    Navigator.of(context).pop(ApiConfig.normalizeBaseUrl(text));
  }

  void _resetDefault() {
    Navigator.of(context).pop(ApiConfig.defaultBaseUrl);
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: AppTheme.cardBorder),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header matching layouts/admin.php apiConfigModal
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 12, 14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Konfigurasi Server Web API',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          SizedBox(height: 3),
                          Text(
                            'Ubah target API tanpa rebuild aplikasi (berguna saat demo LAN/WiFi atau pindah ke Render).',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Tutup',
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
              const Divider(height: 1, color: AppTheme.slate100),

              // Body
              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Base URL Web API',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.slate700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _controller,
                      keyboardType: TextInputType.url,
                      onChanged: (_) {
                        if (_errorText != null) {
                          setState(() => _errorText = null);
                        } else {
                          setState(() {});
                        }
                      },
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 13,
                      ),
                      decoration: InputDecoration(
                        hintText: 'https://mdcs-kelompok1-api-ormawa.onrender.com/api/v1',
                        errorText: _errorText,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: ApiConfig.presets.map((preset) {
                        final selected = _controller.text.trim() == preset.url;
                        return InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: () {
                            setState(() {
                              _controller.text = preset.url;
                              _errorText = null;
                            });
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: selected
                                  ? AppTheme.brand50
                                  : AppTheme.slate100,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: selected
                                    ? AppTheme.brand600
                                    : Colors.transparent,
                              ),
                            ),
                            child: Text(
                              preset.label,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontFamily: 'monospace',
                                fontWeight: selected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: selected
                                    ? AppTheme.brand800
                                    : AppTheme.slate700,
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1, color: AppTheme.slate100),

              // Footer matching layouts/admin.php apiConfigModal
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 16, 14),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    TextButton(
                      onPressed: _resetDefault,
                      style: TextButton.styleFrom(
                        foregroundColor: AppTheme.slate600,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                      ),
                      child: const Text(
                        'Reset Default',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        FilledButton(
                          onPressed: () => Navigator.of(context).pop(),
                          style: FilledButton.styleFrom(
                            backgroundColor: AppTheme.slate100,
                            foregroundColor: AppTheme.slate600,
                            minimumSize: const Size(0, 38),
                            padding:
                                const EdgeInsets.symmetric(horizontal: 14),
                          ),
                          child: const Text(
                            'Batal',
                            style: TextStyle(fontSize: 12.5),
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          onPressed: _save,
                          style: FilledButton.styleFrom(
                            backgroundColor: AppTheme.brand700,
                            foregroundColor: Colors.white,
                            minimumSize: const Size(0, 38),
                            padding:
                                const EdgeInsets.symmetric(horizontal: 14),
                          ),
                          child: const Text(
                            'Simpan URL',
                            style: TextStyle(fontSize: 12.5),
                          ),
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
    );
  }
}
