import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:get_it/get_it.dart';
import 'package:package_info_plus/package_info_plus.dart';
// server_core also exports a PackageInfo (plugin model) — hide it so the one from
// package_info_plus is unambiguous; we only need MediaServerClient from here.
import 'package:server_core/server_core.dart' hide PackageInfo;

import '../../../util/app_distribution.dart';
import '../log_service.dart';
import 'update_installer.dart';

/// A newer native build published to terfin for this platform.
class TerfinUpdateInfo {
  final String version;
  final String fileUrl;
  final String fileName;
  final String? sha256; // null until the publish side populates it
  final String? notes;

  const TerfinUpdateInfo({
    required this.version,
    required this.fileUrl,
    required this.fileName,
    this.sha256,
    this.notes,
  });
}

/// Native (Windows / Android) self-updater backed by the LAN **terfin** build
/// server. Reads `:8101/updates.json` (schema 1: `platforms.<p>.{version, file,
/// sha256, date, notes}`), compares the published version to this build's own,
/// and — on confirm — downloads the artifact from `:8101/<platform>/<file>`,
/// verifies its sha256, and launches the OS installer. Web updates through
/// [WebUpdateService] instead; store builds update through their store.
class TerfinUpdateService {
  TerfinUpdateService({Dio? dio})
      : _dio = dio ??
            Dio(BaseOptions(
              connectTimeout: const Duration(seconds: 10),
              receiveTimeout: const Duration(seconds: 15),
              validateStatus: (_) => true,
            ));

  /// Override the terfin base URL (e.g. `--dart-define=MOONFIN_TERFIN_URL=http://host:8101`).
  /// Otherwise it's derived from the connected media-server host.
  static const String _override = String.fromEnvironment('MOONFIN_TERFIN_URL');
  static const int _port = 8101;

  final Dio _dio;

  /// Whether this platform self-updates via terfin at all.
  bool get isSupported => _platformKey != null && _terfinBase() != null;

  /// terfin platform folder/key for this build, or null if it doesn't apply
  /// (web, stores, iOS, linux, etc.).
  String? get _platformKey {
    if (kIsWeb) return null;
    switch (AppDistribution.channel) {
      case DistributionChannel.windows:
        return 'windows';
      case DistributionChannel.apk:
      case DistributionChannel.androidTvApk:
        return 'android';
      default:
        return null;
    }
  }

  String? _terfinBase() {
    if (_override.isNotEmpty) return _override;
    // terfin lives beside the media server on the LAN, on :8101.
    try {
      if (GetIt.instance.isRegistered<MediaServerClient>()) {
        final raw = GetIt.instance<MediaServerClient>().baseUrl;
        final uri = Uri.tryParse(raw);
        if (uri != null && uri.host.isNotEmpty) {
          return 'http://${uri.host}:$_port';
        }
      }
    } catch (_) {}
    return null;
  }

  /// Returns the available update, or null if up to date / unpublished / unsupported.
  Future<TerfinUpdateInfo?> checkForUpdate() async {
    final key = _platformKey;
    final base = _terfinBase();
    if (key == null || base == null) return null;
    try {
      final res = await _dio.getUri<dynamic>(
        Uri.parse('$base/updates.json').replace(queryParameters: {
          '_cb': DateTime.now().millisecondsSinceEpoch.toString(),
        }),
      );
      if (res.statusCode != 200) {
        _log('updates.json HTTP ${res.statusCode}', LogLevel.warning);
        return null;
      }
      final data = res.data;
      final map = data is String
          ? jsonDecode(data) as Map<String, dynamic>
          : (data as Map).cast<String, dynamic>();
      final platforms = (map['platforms'] as Map?)?.cast<String, dynamic>();
      final entry = (platforms?[key] as Map?)?.cast<String, dynamic>();
      if (entry == null) return null;

      final version = entry['version']?.toString();
      final file = entry['file']?.toString();
      // Unpublished platforms carry nulls — nothing to offer.
      if (version == null || version.isEmpty || file == null || file.isEmpty) {
        return null;
      }

      final current = await _currentVersion();
      if (!_isNewer(version, current)) return null;

      final sha = entry['sha256']?.toString();
      if (sha == null || sha.isEmpty) {
        _log('terfin $key v$version has no sha256 — download will be '
            'unverified until the publish side adds it', LogLevel.warning);
      }
      return TerfinUpdateInfo(
        version: version,
        // Binaries are published as GitHub Release assets, so `file` is an absolute URL
        // (https://github.com/.../releases/download/vX/...). Use it directly; fall back to
        // treating it as a terfin-root-relative path for any legacy/LAN-served entry.
        fileUrl: file.startsWith('http') ? file : '$base/$file',
        fileName: Uri.parse(file).pathSegments.isNotEmpty
            ? Uri.parse(file).pathSegments.last
            : file.split('/').last,
        sha256: sha,
        notes: entry['notes']?.toString(),
      );
    } catch (e) {
      _log('check failed: $e', LogLevel.warning);
      return null;
    }
  }

  /// Download + verify + launch the OS installer. Throws on download/checksum
  /// failure so the caller can surface it.
  Future<void> apply(TerfinUpdateInfo info,
      {void Function(double progress)? onProgress}) {
    return downloadAndInstall(
      url: info.fileUrl,
      fileName: info.fileName,
      sha256Hex: info.sha256,
      onProgress: onProgress,
    );
  }

  Future<String> _currentVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      final v = info.version.trim();
      if (v.isNotEmpty) return v;
    } catch (_) {}
    return '0.0.0';
  }

  /// Numeric semver-core compare (ignores build metadata / pre-release tags).
  bool _isNewer(String candidate, String current) {
    final a = _coreParts(candidate);
    final b = _coreParts(current);
    final n = a.length > b.length ? a.length : b.length;
    for (var i = 0; i < n; i++) {
      final l = i < a.length ? a[i] : 0;
      final r = i < b.length ? b[i] : 0;
      if (l != r) return l > r;
    }
    return false;
  }

  List<int> _coreParts(String raw) {
    var s = raw.trim();
    if (s.startsWith('v') || s.startsWith('V')) s = s.substring(1);
    final core = s.split('-').first.split('+').first;
    final parts = core
        .split('.')
        .map((p) => int.tryParse(p.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0)
        .toList();
    while (parts.length < 3) {
      parts.add(0);
    }
    return parts;
  }

  void _log(String message, [LogLevel level = LogLevel.info]) {
    if (!GetIt.instance.isRegistered<LogService>()) return;
    GetIt.instance<LogService>()
        .log(LogCategory.sync, 'TerfinUpdate: $message', level: level);
  }
}
