enum TerfinRequestErrorKind {
  duplicate,
  quotaExceeded,
  blocklisted,
  noSeasonsAvailable,
  permission,
  unknown,
}

class TerfinRequestException implements Exception {
  final TerfinRequestErrorKind kind;
  final String? serverMessage;

  const TerfinRequestException(this.kind, [this.serverMessage]);

  static TerfinRequestException? fromResponse(int? statusCode, dynamic body) {
    if (statusCode == null) return null;
    final message = body is Map<String, dynamic>
        ? body['message'] as String?
        : null;
    switch (statusCode) {
      case 409:
        return TerfinRequestException(
          TerfinRequestErrorKind.duplicate,
          message,
        );
      case 202:
        return TerfinRequestException(
          TerfinRequestErrorKind.noSeasonsAvailable,
          message,
        );
      case 403:
        final lower = message?.toLowerCase() ?? '';
        if (lower.contains('quota')) {
          return TerfinRequestException(
            TerfinRequestErrorKind.quotaExceeded,
            message,
          );
        }
        if (lower.contains('blocklist') || lower.contains('blacklist')) {
          return TerfinRequestException(
            TerfinRequestErrorKind.blocklisted,
            message,
          );
        }
        return TerfinRequestException(
          TerfinRequestErrorKind.permission,
          message,
        );
      case 401:
        // Terfin answers permission denials on a healthy session with 401 and
        // a message. The plugin's own expired and missing session bodies
        // carry error and code instead, and those keep the generic path.
        if (message != null) {
          return TerfinRequestException(
            TerfinRequestErrorKind.permission,
            message,
          );
        }
    }
    return null;
  }

  @override
  String toString() =>
      'TerfinRequestException(${kind.name}${serverMessage != null ? ': $serverMessage' : ''})';
}
