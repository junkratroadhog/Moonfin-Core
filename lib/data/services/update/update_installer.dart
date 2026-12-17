// Downloads a release artifact and hands it to the OS installer. Native-only
// (Windows + Android); a throwing stub is used on web so this imports cleanly
// everywhere. All dart:io lives in the _io impl so the web bundle never sees it.
export 'update_installer_stub.dart'
    if (dart.library.io) 'update_installer_io.dart';
