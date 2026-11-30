import 'package:flutter/material.dart';

import '../core/api_config.dart';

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

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Pengaturan Server API'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Pilih preset alamat Web API atau masukkan URL custom:',
              style: TextStyle(fontSize: 13, color: Colors.black54),
            ),
            const SizedBox(height: 12),
            ...ApiConfig.presets.map(
              (preset) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () {
                    setState(() {
                      _controller.text = preset.url;
                      _errorText = null;
                    });
                  },
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: _controller.text.trim() == preset.url
                            ? Theme.of(context).colorScheme.primary
                            : const Color(0xFFDCE3EE),
                      ),
                      color: _controller.text.trim() == preset.url
                          ? Theme.of(context)
                              .colorScheme
                              .primary
                              .withValues(alpha: 0.06)
                          : Colors.transparent,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          preset.label,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                        Text(
                          preset.url,
                          style: TextStyle(
                            fontSize: 12,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ),
                        Text(
                          preset.subtitle,
                          style: const TextStyle(
                            fontSize: 11,
                            color: Colors.black54,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _controller,
              keyboardType: TextInputType.url,
              decoration: InputDecoration(
                labelText: 'Base URL API',
                hintText: 'http://192.168.100.20:8080/api/v1',
                errorText: _errorText,
                prefixIcon: const Icon(Icons.dns_outlined),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: _save,
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}
