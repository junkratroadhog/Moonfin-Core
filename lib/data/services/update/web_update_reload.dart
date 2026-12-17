// Reloads the page to pick up a freshly-deployed coreweb build. Web-only; a
// no-op stub is used on every other platform so this imports cleanly everywhere.
export 'web_update_reload_stub.dart'
    if (dart.library.js_interop) 'web_update_reload_web.dart';
