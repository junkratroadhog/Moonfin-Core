import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:get_it/get_it.dart';
import 'package:server_core/server_core.dart';

// Admin-only indexer ("tracker") management via the scraper, which proxies Prowlarr — a Flutter port of
// the TV app's services/trackersApi.js. Same base + auth as PickerService/DownloadsService (Jellyfin
// token → scraper resolves admin role; non-admins get 403). Adding a tracker auto-syncs to
// Radarr/Sonarr so Seerr search uses it.

/// An installed indexer (GET /trackers).
class InstalledTracker {
  final String id;
  final String name;
  final bool enabled;
  final String? protocol;
  final String? privacy;
  final String? domain;
  final bool healthy;
  final String status;
  final String message;

  const InstalledTracker({
    required this.id,
    required this.name,
    this.enabled = true,
    this.protocol,
    this.privacy,
    this.domain,
    this.healthy = true,
    this.status = 'healthy',
    this.message = '',
  });

  factory InstalledTracker.fromJson(Map<String, dynamic> j) => InstalledTracker(
        id: (j['id'] ?? '').toString(),
        name: j['name'] as String? ?? '',
        enabled: j['enabled'] as bool? ?? true,
        protocol: j['protocol'] as String?,
        privacy: j['privacy'] as String?,
        domain: j['domain'] as String?,
        healthy: j['healthy'] as bool? ?? true,
        status: j['status'] as String? ?? 'healthy',
        message: j['message'] as String? ?? '',
      );
}

/// A public indexer definition the admin can add (GET /trackers/catalog).
class CatalogTracker {
  final String name;
  final String? protocol;
  final String? language;
  final String? domain;
  final bool added;

  const CatalogTracker({
    required this.name,
    this.protocol,
    this.language,
    this.domain,
    this.added = false,
  });

  factory CatalogTracker.fromJson(Map<String, dynamic> j) => CatalogTracker(
        name: j['name'] as String? ?? '',
        protocol: j['protocol'] as String?,
        language: j['language'] as String?,
        domain: j['domain'] as String?,
        added: j['added'] as bool? ?? false,
      );
}

/// 1TamilMV catalog sync status (GET /tamilmv/sync-status).
class TamilmvStatus {
  final bool running;
  final String? lastSync;
  final String? phase;
  final int? percent;

  const TamilmvStatus({
    this.running = false,
    this.lastSync,
    this.phase,
    this.percent,
  });

  factory TamilmvStatus.fromJson(Map<String, dynamic> j) {
    final p = j['progress'];
    return TamilmvStatus(
      running: j['running'] as bool? ?? false,
      lastSync: j['lastSync'] as String?,
      phase: p is Map<String, dynamic> ? p['phase'] as String? : null,
      percent: p is Map<String, dynamic> ? (p['percent'] as num?)?.toInt() : null,
    );
  }
}

class IndexersService {
  final Dio _dio;

  IndexersService({Dio? dio})
      : _dio = dio ??
            Dio(BaseOptions(
              connectTimeout: const Duration(seconds: 15),
              receiveTimeout: const Duration(seconds: 30),
              sendTimeout: const Duration(seconds: 15),
              validateStatus: (_) => true,
            ));

  // Same base/auth resolution as PickerService: web → same-origin /picker/api (coreweb nginx proxies to
  // the scraper), native → <server-host>:5056/picker/api (mirrors the TV getMoonfinConnection).
  String get _baseUrl {
    if (kIsWeb) return '${Uri.base.origin}/picker/api';
    if (GetIt.instance.isRegistered<MediaServerClient>()) {
      final client = GetIt.instance<MediaServerClient>();
      if (client.baseUrl.isNotEmpty) {
        final uri = Uri.tryParse(client.baseUrl);
        if (uri != null && uri.host.isNotEmpty) {
          final scheme = uri.scheme.isNotEmpty ? uri.scheme : 'http';
          return '$scheme://${uri.host}:5056/picker/api';
        }
      }
    }
    return 'http://192.168.0.243:5056/picker/api';
  }

  String? get _token {
    if (GetIt.instance.isRegistered<MediaServerClient>()) {
      final client = GetIt.instance<MediaServerClient>();
      final t = client.accessToken;
      if (t != null && t.isNotEmpty) return t;
    }
    return null;
  }

  Options get _opts {
    final t = _token;
    return Options(headers: {
      'Content-Type': 'application/json',
      if (t != null && t.isNotEmpty) 'X-Jellyfin-Token': t,
    });
  }

  // Map the scraper's status codes to the same friendly errors the TV trackersApi throws.
  Never _fail(Response res) {
    final code = res.statusCode ?? 0;
    final body = res.data;
    final apiMsg = body is Map<String, dynamic> ? body['error'] as String? : null;
    if (code == 401) throw Exception('Not signed in');
    if (code == 403) throw Exception('Admin only');
    if (code == 409) throw Exception(apiMsg ?? 'A refresh is already running');
    throw Exception(apiMsg ?? 'Request failed ($code)');
  }

  bool _ok(Response res) {
    final code = res.statusCode ?? 0;
    return code >= 200 && code < 300;
  }

  Future<List<InstalledTracker>> list() async {
    final res = await _dio.get('$_baseUrl/trackers', options: _opts);
    if (_ok(res) && res.data is List) {
      return (res.data as List)
          .whereType<Map<String, dynamic>>()
          .map(InstalledTracker.fromJson)
          .toList();
    }
    _fail(res);
  }

  Future<List<CatalogTracker>> catalog({String? q}) async {
    final res = await _dio.get(
      '$_baseUrl/trackers/catalog${(q != null && q.isNotEmpty) ? '?q=${Uri.encodeQueryComponent(q)}' : ''}',
      options: _opts,
    );
    if (_ok(res) && res.data is List) {
      return (res.data as List)
          .whereType<Map<String, dynamic>>()
          .map(CatalogTracker.fromJson)
          .toList();
    }
    _fail(res);
  }

  Future<void> add(String name) async {
    final res = await _dio.post('$_baseUrl/trackers',
        data: {'name': name}, options: _opts);
    if (!_ok(res)) _fail(res);
  }

  Future<void> addCustom({
    required String name,
    required String url,
    String? apiKey,
    String kind = 'torznab',
  }) async {
    final res = await _dio.post(
      '$_baseUrl/trackers/custom',
      data: {
        'name': name,
        'url': url,
        'apiKey': apiKey ?? '',
        'kind': kind,
      },
      options: _opts,
    );
    if (!_ok(res)) _fail(res);
  }

  Future<void> remove(String id) async {
    final res = await _dio.delete('$_baseUrl/trackers/$id', options: _opts);
    if (!_ok(res)) _fail(res);
  }

  Future<TamilmvStatus> tamilmvSyncStatus() async {
    final res = await _dio.get('$_baseUrl/tamilmv/sync-status', options: _opts);
    if (_ok(res) && res.data is Map<String, dynamic>) {
      return TamilmvStatus.fromJson(res.data as Map<String, dynamic>);
    }
    return const TamilmvStatus();
  }

  Future<void> tamilmvHardRefresh() async {
    final res = await _dio.post('$_baseUrl/tamilmv/refresh', options: _opts);
    if (!_ok(res)) _fail(res);
  }
}
