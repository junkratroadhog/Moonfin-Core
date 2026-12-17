/// Web / unsupported-platform stub. The native updater is only ever invoked off
/// web, so this exists purely so the conditional export compiles there.
Future<void> downloadAndInstall({
  required String url,
  required String fileName,
  String? sha256Hex,
  void Function(double progress)? onProgress,
}) async {
  throw UnsupportedError('In-app update install is native-only');
}
