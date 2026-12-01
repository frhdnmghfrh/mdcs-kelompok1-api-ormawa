class ApiPreset {
  const ApiPreset({
    required this.label,
    required this.subtitle,
    required this.url,
  });

  final String label;
  final String subtitle;
  final String url;
}

class ApiConfig {
  static const String renderOnlineUrl =
      'https://mdcs-kelompok1-api-ormawa.onrender.com/api/v1';
  static const String emulatorUrl = 'http://10.0.2.2:8080/api/v1';
  static const String lanServerUrl = 'http://192.168.100.20:8080/api/v1';
  static const String localhostUrl = 'http://localhost:8080/api/v1';

  // Default langsung ke server Web API online di Render
  static String get defaultBaseUrl => renderOnlineUrl;

  static const List<ApiPreset> presets = [
    ApiPreset(
      label: 'Render Online (Default)',
      subtitle: 'Server online tim (cold-start ~50 dtk jika sleep)',
      url: renderOnlineUrl,
    ),
    ApiPreset(
      label: 'Emulator Android (Lokal)',
      subtitle: 'API berjalan lokal di laptop yang sama',
      url: emulatorUrl,
    ),
    ApiPreset(
      label: 'Server LAN Tim (HP Fisik)',
      subtitle: 'HP dan server API dalam satu jaringan WiFi',
      url: lanServerUrl,
    ),
    ApiPreset(
      label: 'Localhost',
      subtitle: 'Chrome / Web / Desktop lokal',
      url: localhostUrl,
    ),
  ];

  static String normalizeBaseUrl(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return defaultBaseUrl;
    }
    return trimmed.endsWith('/')
        ? trimmed.substring(0, trimmed.length - 1)
        : trimmed;
  }

  static String rootUrlFrom(String apiBaseUrl) {
    final normalized = normalizeBaseUrl(apiBaseUrl);
    return normalized.replaceFirst(RegExp(r'/api/v\d+$'), '');
  }

  static String swaggerUrlFrom(String apiBaseUrl) {
    return '${rootUrlFrom(apiBaseUrl)}/docs/index.html';
  }
}
