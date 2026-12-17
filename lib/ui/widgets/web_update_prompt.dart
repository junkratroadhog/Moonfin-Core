import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';

import '../../data/services/update/web_update_service.dart';
import '../../l10n/app_localizations.dart';

/// Invisible sentinel that lives in the app shell (web only): it starts the
/// [WebUpdateService] poll and pops a dialog the moment a newer coreweb build is
/// deployed. Rendered as a zero-size widget — it only shows a dialog.
class WebUpdatePrompt extends StatefulWidget {
  const WebUpdatePrompt({super.key});

  @override
  State<WebUpdatePrompt> createState() => _WebUpdatePromptState();
}

class _WebUpdatePromptState extends State<WebUpdatePrompt> {
  WebUpdateService? _service;
  bool _shown = false;

  @override
  void initState() {
    super.initState();
    if (!kIsWeb) return; // native builds update through their own channels
    if (!GetIt.instance.isRegistered<WebUpdateService>()) return;
    final service = GetIt.instance<WebUpdateService>();
    _service = service;
    service.start();
    service.updateAvailable.addListener(_onUpdateFlag);
    if (service.updateAvailable.value) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _promptIfNeeded());
    }
  }

  void _onUpdateFlag() => _promptIfNeeded();

  Future<void> _promptIfNeeded() async {
    final service = _service;
    if (service == null || _shown || !mounted || !service.updateAvailable.value) {
      return;
    }
    _shown = true; // one prompt per detected build; the user can reload anytime after dismiss
    final l10n = AppLocalizations.of(context);
    final shouldUpdate = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.system_update_alt_rounded),
        title: Text(l10n.updateAvailable),
        content: const Text(
          'A new version of Moonfin is ready. Reload now to get the latest.',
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
    if (shouldUpdate == true) {
      await service.applyUpdate(); // reloads the page onto the new bundle
    }
  }

  @override
  void dispose() {
    _service?.updateAvailable.removeListener(_onUpdateFlag);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
