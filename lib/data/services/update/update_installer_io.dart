import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

/// Native side fires the Android install intent (PackageInstaller + FileProvider).
/// The Kotlin handler lives on the `android` branch (MainActivity).
const MethodChannel _installerChannel = MethodChannel('moonfin/updater');

/// Downloads [url] to a temp file, verifies [sha256Hex] when provided, then
/// hands the file to the OS installer:
///   • Windows → runs the Inno Setup `.exe` (it replaces the running app, UAC).
///   • Android → native install intent for the `.apk` (system "Install?" prompt).
/// The artifact comes from the LAN terfin server, so sha256 is the integrity
/// gate — a mismatch deletes the download and throws rather than installing.
Future<void> downloadAndInstall({
  required String url,
  required String fileName,
  String? sha256Hex,
  void Function(double progress)? onProgress,
}) async {
  final dir = await getTemporaryDirectory();
  final savePath = '${dir.path}/$fileName';

  final dio = Dio();
  await dio.download(
    url,
    savePath,
    onReceiveProgress: (received, total) {
      if (total > 0) onProgress?.call(received / total);
    },
  );

  if (sha256Hex != null && sha256Hex.isNotEmpty) {
    // Stream the file through sha256 (no full load into memory).
    final digest = await sha256.bind(File(savePath).openRead()).first;
    if (digest.toString().toLowerCase() != sha256Hex.toLowerCase()) {
      try {
        File(savePath).deleteSync();
      } catch (_) {}
      throw Exception(
        'Checksum mismatch for $fileName — refusing to install (expected '
        '$sha256Hex, got $digest)',
      );
    }
  }

  if (Platform.isWindows) {
    await Process.start(savePath, const <String>[],
        mode: ProcessStartMode.detached);
    return;
  }
  if (Platform.isAndroid) {
    await _installerChannel
        .invokeMethod<void>('installApk', <String, dynamic>{'path': savePath});
    return;
  }
  throw UnsupportedError('In-app install is not supported on this platform');
}
