class ApiException implements Exception {
  const ApiException({
    required this.message,
    this.statusCode,
    this.fieldErrors = const {},
    this.currentVersion,
    this.activeUkmId,
    this.activeUkmName,
    this.isNetworkError = false,
  });

  final String message;
  final int? statusCode;
  final Map<String, String> fieldErrors;
  final int? currentVersion;
  final int? activeUkmId;
  final String? activeUkmName;
  final bool isNetworkError;

  bool get isUnauthorized => statusCode == 401;
  bool get isForbidden => statusCode == 403;
  bool get isNotFound => statusCode == 404;
  bool get isConflict => statusCode == 409;
  bool get isActiveOrmawaConflict =>
      isConflict && (activeUkmId != null || activeUkmName != null);
  bool get isVersionConflict =>
      isConflict &&
      !isActiveOrmawaConflict &&
      (currentVersion != null ||
          message.toLowerCase().contains('versi') ||
          message.toLowerCase().contains('version'));
  bool get isValidation => statusCode == 422;
  bool get isRateLimited => statusCode == 429;

  String get formattedDetails {
    if (isActiveOrmawaConflict) {
      if (activeUkmName != null &&
          !message.toLowerCase().contains(activeUkmName!.toLowerCase())) {
        return '$message (Aktif di: $activeUkmName)';
      }
      return message;
    }
    if (fieldErrors.isEmpty) {
      if (currentVersion != null) {
        return '$message (Versi terbaru di server: v$currentVersion)';
      }
      return message;
    }
    final lines = fieldErrors.entries.map((e) => '• ${e.key}: ${e.value}');
    return '$message\n${lines.join('\n')}';
  }

  @override
  String toString() => message;
}
