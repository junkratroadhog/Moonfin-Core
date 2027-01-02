import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:moonfin_design/moonfin_design.dart';

import '../../data/services/app_update_service.dart';
import '../../l10n/app_localizations.dart';
import '../../util/platform_detection.dart';
import 'app_update_dialog.dart';
import 'status_banner_pill.dart';

/// Floating glass pill announcing a newer GitHub release. Mirrors the offline
/// banner: slides in, auto-dismisses on a countdown, and stays non-focusable
/// on TV so it never steals d-pad focus from the content underneath.
class AppUpdateBanner extends StatefulWidget {
  /// Overrides the update lookup in tests. Defaults to the registered
  /// [AppUpdateService]'s cooldown-respecting check.
  final Future<DesktopUpdateInfo?> Function()? checkForUpdate;

  const AppUpdateBanner({super.key, this.checkForUpdate});

  @override
  State<AppUpdateBanner> createState() => _AppUpdateBannerState();
}

class _AppUpdateBannerState extends State<AppUpdateBanner>
    with SingleTickerProviderStateMixin {
  static const _autoDismissDuration = Duration(seconds: 7);

  // Built in initState, not as field initializers: a banner that never becomes
  // visible would otherwise run them from dispose, and creating a ticker on a
  // deactivated element throws.
  late final AnimationController _entrance;
  late final CurvedAnimation _entranceCurve;

  DesktopUpdateInfo? _update;
  bool _dismissed = false;
  Timer? _autoDismissTimer;

  @override
  void initState() {
    super.initState();
    _entrance = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
      reverseDuration: const Duration(milliseconds: 180),
    );
    _entranceCurve = CurvedAnimation(
      parent: _entrance,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    // Delay the first check so the root navigator/overlay is reliably ready — on desktop cold-start the
    // immediate post-frame callback could fire before a dialog can be pushed.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Future.delayed(const Duration(seconds: 2), () {
        if (mounted) unawaited(_check());
      });
    });
  }

  @override
  void dispose() {
    _autoDismissTimer?.cancel();
    _entranceCurve.dispose();
    _entrance.dispose();
    super.dispose();
  }

  Future<void> _check() async {
    try {
      DesktopUpdateInfo? update;
      if (widget.checkForUpdate != null) {
        update = await widget.checkForUpdate!();
      } else {
        // Detailed variant so a no-prompt decision is LOGGED (store-managed / disabled / up-to-date /
        // check-failed / rate-limited) instead of failing silently — makes "why didn't the popup show"
        // diagnosable from logs rather than guesswork.
        final result =
            await GetIt.instance<AppUpdateService>().checkForUpdateIfDueDetailed();
        update = result.update;
        if (update == null) {
          debugPrint('AppUpdateBanner: no prompt — status=${result.status.name}');
        }
      }
      if (!mounted || update == null) return;
      final info = update; // non-null binding (closures below don't promote a nullable local)
      // Latch "notified" ONLY after the prompt has actually rendered — never at detection — so a show that
      // never happened can't suppress the update forever (the Windows no-popup RCA).
      void markSeen() {
        if (GetIt.instance.isRegistered<AppUpdateService>()) {
          unawaited(GetIt.instance<AppUpdateService>().markNotified(info.version));
        }
      }
      // Phone/desktop: a persistent MODAL popup (Download / release notes / Later) so the update can't be
      // missed. TV keeps the pill — a modal would steal d-pad focus from the content underneath.
      if (!PlatformDetection.useLeanbackUi) {
        if (!context.mounted) return;   // don't mark seen if we can't show it → retry next launch
        await showAppUpdateDialog(context, info);
        markSeen();
        return;
      }
      setState(() => _update = info);
      _entrance.forward();
      _autoDismissTimer = Timer(_autoDismissDuration, _dismiss);
      markSeen();
    } catch (e, st) {
      // No longer silent: a failure here leaves "notified" UNSET, so the next launch retries.
      debugPrint('AppUpdateBanner: update check/show failed: $e\n$st');
    }
  }

  Future<void> _dismiss() async {
    _autoDismissTimer?.cancel();
    _autoDismissTimer = null;
    await _entrance.reverse();
    if (mounted) setState(() => _dismissed = true);
  }

  /// One-click in-app update: download the release asset (progress dialog) and
  /// hand it to the OS installer. Replaces the old "open the download page".
  Future<void> _startInstall(DesktopUpdateInfo update) async {
    final l10n = AppLocalizations.of(context);
    final navigator = Navigator.of(context, rootNavigator: true);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final progress = ValueNotifier<double>(0);
    unawaited(showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.updateAvailableVersion(update.version)),
        content: ValueListenableBuilder<double>(
          valueListenable: progress,
          builder: (context, v, _) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              LinearProgressIndicator(value: v > 0 ? v : null),
              const SizedBox(height: 12),
              Text('${(v * 100).clamp(0, 100).toStringAsFixed(0)}%'),
            ],
          ),
        ),
      ),
    ));
    try {
      await GetIt.instance<AppUpdateService>()
          .installUpdate(update, onProgress: (p) => progress.value = p);
    } catch (_) {
      messenger?.showSnackBar(SnackBar(content: Text(l10n.updateDownloadFailed)));
    } finally {
      if (navigator.canPop()) navigator.pop();
      progress.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final update = _update;
    if (update == null || _dismissed) {
      return const SizedBox.shrink();
    }

    final l10n = AppLocalizations.of(context);
    final isTv = PlatformDetection.useLeanbackUi;
    final tint = AppColorScheme.statusAvailable;

    final pill = StatusBannerPill(
      icon: Icons.system_update_alt_rounded,
      tint: tint,
      title: l10n.updateAvailableVersion(update.version),
      trailing: [
        if (isTv)
          BannerCountdownBar(duration: _autoDismissDuration, color: tint)
        else ...[
          BannerActionCapsule(
            label: l10n.update,
            tint: tint,
            onTap: () {
              unawaited(_startInstall(update));
              unawaited(_dismiss());
            },
          ),
          const SizedBox(width: 2),
          IconButton(
            onPressed: _dismiss,
            icon: Icon(
              Icons.close_rounded,
              size: 16,
              color: AppColorScheme.onSurface.withValues(alpha: 0.45),
            ),
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
          ),
        ],
      ],
    );

    return SlideTransition(
      position: Tween<Offset>(
        begin: const Offset(0, -0.4),
        end: Offset.zero,
      ).animate(_entranceCurve),
      child: FadeTransition(
        opacity: _entranceCurve,
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: pill,
            ),
          ),
        ),
      ),
    );
  }
}
