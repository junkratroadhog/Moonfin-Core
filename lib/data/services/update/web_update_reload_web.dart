import 'package:web/web.dart' as web;

/// coreweb serves every file with `Cache-Control: no-cache, must-revalidate`
/// (see coreweb.nginx.conf) and the app is built `--pwa-strategy=none` (no
/// service-worker cache), so a plain reload revalidates ETags and pulls the
/// freshly-deployed bundle. No cache-busting gymnastics required.
Future<void> reloadForWebUpdate() async {
  web.window.location.reload();
}
