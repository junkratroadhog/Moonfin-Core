import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:get_it/get_it.dart';

import '../log_service.dart';
import 'web_update_reload.dart';

/// Detects when a NEW coreweb build has been deployed (web only) and exposes a
/// latch the UI watches to pop an update prompt.
///
/// How it knows: `deploy-coreweb.sh` stamps one value into BOTH the built
/// bundle (`--dart-define=MOONFIN_BUILD_STAMP`) and the published
/// `version.json`. This running bundle compares its baked-in stamp to the
/// server's current one; a mismatch means a newer build is live. No version
/// numbers to bump — every deploy gets a fresh stamp.
class WebUpdateService {
  WebUpdateService({Dio? dio, Duration? pollInterval, this.versionPath = 'version.json'})
      : _pollInterval = pollInterval ?? const Duration(minutes: 15),
        _dio = dio ??
            Dio(BaseOptions(
              connectTimeout: const Duration(seconds: 10),
              receiveTimeout: const Duration(seconds: 10),
              validateStatus: (_) => true,
            ));

  /// Stamp baked in at build time. Empty for dev / non-deployed builds, which
  /// disables self-checking (there is nothing authoritative to compare against).
  static const String _builtStamp = String.fromEnvironment('MOONFIN_BUILD_STAMP');

  final Dio _dio;
  final Duration _pollInterval;
  final String versionPath;
  Timer? _timer;

  /// Flips to true (and stays true) once a newer deployed build is seen.
  final ValueNotifier<bool> updateAvailable = ValueNotifier<bool>(false);

  /// Begin periodic checking. Safe to call more than once. No-op unless this is
  /// a stamped web build.
  void start() {
    if (!kIsWeb || _builtStamp.isEmpty) return;
    unawaited(_check());
    _timer ??= Timer.periodic(_pollInterval, (_) => unawaited(_check()));
  }

  /// Trigger an out-of-band check (e.g. when the tab/app regains focus) so a
  /// user returning after a deploy is prompted promptly, not up to a poll away.
  void checkSoon() {
    if (kIsWeb && _builtStamp.isNotEmpty) unawaited(_check());
  }

  Future<void> _check() async {
    if (updateAvailable.value) return; // already latched for this build
    try {
      final serverStamp = await _fetchServerStamp();
      if (serverStamp != null && serverStamp.isNotEmpty && serverStamp != _builtStamp) {
        _log('new coreweb build detected (running=$_builtStamp, server=$serverStamp) → prompting update');
        updateAvailable.value = true;
        _timer?.cancel();
        _timer = null;
      }
    } catch (e) {
      // Never throw from a background poll; log so a persistent failure is visible.
      _log('version check failed: $e', LogLevel.warning);
    }
  }

  Future<String?> _fetchServerStamp() async {
    final url = Uri.base.resolve(versionPath).replace(queryParameters: {
      // Cache-bust the poll itself (belt-and-suspenders alongside nginx no-cache).
      '_cb': DateTime.now().millisecondsSinceEpoch.toString(),
    });
    final res = await _dio.getUri<dynamic>(url);
    if (res.statusCode != 200) return null;
    final data = res.data;
    final Map<String, dynamic> map = data is String
        ? (jsonDecode(data) as Map<String, dynamic>)
        : (data as Map).cast<String, dynamic>();
    // deploy-coreweb.sh writes {"buildStamp": "...", "builtAt": "..."}; builtAt
    // is the human-readable mirror and an acceptable fallback stamp.
    return (map['buildStamp'] ?? map['builtAt'])?.toString();
  }

  /// Apply the update: reload the page onto the freshly-deployed bundle.
  Future<void> applyUpdate() => reloadForWebUpdate();

  void _log(String message, [LogLevel level = LogLevel.info]) {
    if (!GetIt.instance.isRegistered<LogService>()) return;
    GetIt.instance<LogService>().log(LogCategory.sync, 'WebUpdate: $message', level: level);
  }
}
