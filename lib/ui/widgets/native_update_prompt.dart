import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';

import '../../data/services/update/terfin_update_service.dart';
import '../../l10n/app_localizations.dart';

/// Invisible shell sentinel (Windows / Android): on launch it asks terfin for a
/// newer build and, if one is published, pops an update dialog. Confirming
/// downloads the artifact (with a progress dialog), verifies its checksum, and
/// launches the OS installer. Web updates through [WebUpdatePrompt] instead.
class NativeUpdatePrompt extends StatefulWidget {
  const NativeUpdatePrompt({super.key});

  @override
  State<NativeUpdatePrompt> createState() => _NativeUpdatePromptState();
}

class _NativeUpdatePromptState extends State<NativeUpdatePrompt> {
  bool _checked = false;

  @override
  void initState() {
    super.initState();
    if (kIsWeb) return; // web has its own updater
    if (!GetIt.instance.isRegistered<TerfinUpdateService>()) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  Future<void> _check() async {
    if (_checked || !mounted) return;
    _checked = true;
    final service = GetIt.instance<TerfinUpdateService>();
    if (!service.isSupported) return;
    final info = await service.checkForUpdate();
    if (info == null || !mounted) return;

    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.system_update_alt_rounded),
        title: Text(l10n.updateAvailableVersion(info.version)),
        content: Text(
          (info.notes != null && info.notes!.trim().isNotEmpty)
              ? info.notes!.trim()
              : 'A new version of Moonfin is available. Download and install it now?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.dismiss),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l10n.update),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await _downloadAndInstall(service, info);
    }
  }

  Future<void> _downloadAndInstall(
      TerfinUpdateService service, TerfinUpdateInfo info) async {
    final progress = ValueNotifier<double>(0);
    final l10n = AppLocalizations.of(context);
    // Modal progress while the artifact downloads; the OS installer takes over
    // once it completes.
    final dialog = showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.updateAvailableVersion(info.version)),
        content: ValueListenableBuilder<double>(
          valueListenable: progress,
          builder: (context, value, _) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              LinearProgressIndicator(value: value > 0 ? value : null),
              const SizedBox(height: 12),
              Text('${(value * 100).clamp(0, 100).toStringAsFixed(0)}%'),
            ],
          ),
        ),
      ),
    );

    try {
      await service.apply(info, onProgress: (p) => progress.value = p);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(content: Text(l10n.updateDownloadFailed)),
        );
      }
    } finally {
      // Close the progress dialog (installer launch already handed off).
      if (mounted) Navigator.of(context, rootNavigator: true).pop();
      await dialog; // ensure the route is settled
      progress.dispose();
    }
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
