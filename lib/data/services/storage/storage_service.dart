import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:get_it/get_it.dart';
import 'package:server_core/server_core.dart';

import '../../models/storage_device.dart';

// Storage Manager client — attach/detach local, NAS and cloud (rclone) storage via the scraper.
// Mirrors the TV app's storagesApi.js and shares PickerService/DownloadsService's base + auth
// (Jellyfin token → scraper resolves role; downloader for most ops, admin for library/archive).
//
// The scraper validates + rclone-tests every write before persisting and strips secrets on read, so
// this client never holds credentials and never decides mount/desired state itself.

/// Result of attach/test — carries the server's rclone connectivity probe so the UI can show why it
/// failed without guessing.
class StorageTestResult {
  final bool ok;
  final String? error;
  final int? total;
  final int? free;
  const StorageTestResult({this.ok = false, this.error, this.total, this.free});

  factory StorageTestResult.fromJson(Map<String, dynamic> j) => StorageTestResult(
        ok: j['ok'] as bool? ?? false,
        error: j['error'] as String?,
        total: (j['total'] as num?)?.toInt(),
        free: (j['free'] as num?)?.toInt(),
      );
}

class StorageService {
  final Dio _dio;

  StorageService({Dio? dio})
      : _dio = dio ??
            Dio(BaseOptions(
              connectTimeout: const Duration(seconds: 15),
              // rclone connectivity probes (test/create) can take a while on cold cloud remotes.
              receiveTimeout: const Duration(seconds: 45),
              sendTimeout: const Duration(seconds: 15),
              validateStatus: (_) => true,
            ));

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

  Never _fail(Response res) {
    final code = res.statusCode ?? 0;
    if (code == 401) throw Exception('Not signed in');
    if (code == 403) throw Exception('Admin only');
    // Surface the server's own error message (validation / rclone reason) when present.
    final data = res.data;
    if (data is Map && data['error'] is String) throw Exception(data['error'] as String);
    throw Exception('Request failed ($code)');
  }

  Map<String, dynamic> _okMap(Response res) {
    final code = res.statusCode ?? 0;
    if (code < 200 || code >= 300) _fail(res);
    return res.data is Map<String, dynamic> ? res.data as Map<String, dynamic> : const {};
  }

  // ── Reads ──────────────────────────────────────────────────────────────────

  /// Full device list + aggregate capacity + viewer role.
  Future<StorageList> list() async {
    try {
      final res = await _dio.get('$_baseUrl/storages', options: _opts);
      if (res.statusCode == 200 && res.data is Map<String, dynamic>) {
        return StorageList.fromJson(res.data as Map<String, dynamic>);
      }
      _fail(res);
    } catch (e) {
      debugPrint('[StorageService] list failed: $e');
      rethrow;
    }
  }

  /// Per-type field spec for the data-driven add form.
  Future<StorageSchema> schema() async {
    try {
      final res = await _dio.get('$_baseUrl/storages/schema', options: _opts);
      if (res.statusCode == 200 && res.data is Map<String, dynamic>) {
        return StorageSchema.fromJson(res.data as Map<String, dynamic>);
      }
      _fail(res);
    } catch (e) {
      debugPrint('[StorageService] schema failed: $e');
      rethrow;
    }
  }

  // ── Attach / edit / detach ──────────────────────────────────────────────────

  /// Attach a device. Server rclone-tests it first and only persists if reachable.
  Future<StorageTestResult> create({
    required String name,
    required String type,
    required String role,
    String path = '',
    Map<String, dynamic> params = const {},
  }) async {
    final res = await _dio.post(
      '$_baseUrl/storages',
      data: {'name': name, 'type': type, 'role': role, 'path': path, 'params': params},
      options: _opts,
    );
    final m = _okMap(res);
    return StorageTestResult.fromJson(
      (m['test'] as Map?)?.cast<String, dynamic>() ?? const {'ok': true},
    );
  }

  Future<void> update(
    String id, {
    String? name,
    String? role,
    String? path,
    Map<String, dynamic>? params,
  }) async {
    final res = await _dio.put(
      '$_baseUrl/storages/$id',
      data: {
        if (name != null) 'name': name,
        if (role != null) 'role': role,
        if (path != null) 'path': path,
        if (params != null) 'params': params,
      },
      options: _opts,
    );
    _okMap(res);
  }

  /// Dry-run connectivity check of unsaved form values — used by the "Verify" button before attaching.
  /// Nothing is persisted server-side.
  Future<StorageTestResult> verify({
    required String type,
    String path = '',
    Map<String, dynamic> params = const {},
  }) async {
    final res = await _dio.post(
      '$_baseUrl/storages/verify',
      data: {'type': type, 'path': path, 'params': params},
      options: _opts,
    );
    final m = _okMap(res);
    return StorageTestResult.fromJson(
      (m['test'] as Map?)?.cast<String, dynamic>() ?? {'ok': m['ok'] == true},
    );
  }

  /// Re-probe connectivity.
  Future<StorageTestResult> test(String id) async {
    final res = await _dio.post('$_baseUrl/storages/$id/test', options: _opts);
    final m = _okMap(res);
    return StorageTestResult.fromJson(
      (m['test'] as Map?)?.cast<String, dynamic>() ?? {'ok': m['ok'] == true},
    );
  }

  /// Detach — removes the config (and unmounts). Never deletes the remote's data.
  Future<void> remove(String id) async {
    final res = await _dio.delete('$_baseUrl/storages/$id', options: _opts);
    _okMap(res);
  }

  // ── Mount lifecycle (desired-state; the mounter sidecar reconciles) ───────────
  Future<void> mount(String id) => _post('/storages/$id/mount');
  Future<void> unmount(String id) => _post('/storages/$id/unmount');

  // ── Roles ─────────────────────────────────────────────────────────────────
  /// Register as a Jellyfin + *arr library (admin). kind = movies | tv.
  Future<void> addLibrary(String id, {String kind = 'movies'}) =>
      _post('/storages/$id/library', body: {'kind': kind});
  Future<void> removeLibrary(String id) => _post('/storages/$id/unlibrary');

  Future<void> setDownloadTarget(String id) => _post('/storages/$id/download-target');
  Future<void> unsetDownloadTarget(String id) => _post('/storages/$id/download-target/off');

  Future<void> setArchive(String id, int days) =>
      _post('/storages/$id/archive', body: {'days': days});
  Future<void> archiveOff(String id) => _post('/storages/$id/archive/off');
  Future<void> archiveRun(String id) => _post('/storages/$id/archive/run');

  Future<void> _post(String path, {Map<String, dynamic>? body}) async {
    final res = await _dio.post(
      '$_baseUrl$path',
      data: body,
      options: _opts,
    );
    _okMap(res);
  }
}
