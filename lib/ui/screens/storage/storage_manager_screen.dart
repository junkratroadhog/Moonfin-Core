import 'package:flutter/material.dart';
import 'package:moonfin_design/moonfin_design.dart';

import '../../../data/models/storage_device.dart';
import '../../../data/services/storage/storage_service.dart';
import '../../../util/download_utils.dart';
import '../../../util/platform_detection.dart';
import '../../widgets/action_pill_button.dart';
import '../../widgets/navigation_layout.dart';

// Storage Manager — Flutter port of the TV app's views/Storage/Storage.js. Lists the app's own volume
// plus every attached device (local/NAS/cloud) with live capacity + mount state, read from the scraper's
// /picker/api/storages (which merges the mounter sidecar's actual mount state). Phase 2 = read-only view;
// attach/mount/role actions arrive in later phases. Every control is the app's ActionPillButton.

const _red = Color(0xFFFF8F8F);

// Human labels — mirror the TV app's TYPE_LABELS / ROLE_LABELS exactly.
const Map<String, String> _typeLabels = {
  's3': 'S3 bucket', 'b2': 'Backblaze B2', 'drive': 'Google Drive', 'onedrive': 'OneDrive',
  'dropbox': 'Dropbox', 'sftp': 'SFTP / remote', 'webdav': 'WebDAV', 'smb': 'SMB / NAS', 'local': 'Local',
};
const Map<String, String> _roleLabels = {
  'downloads': 'Downloads', 'movies': 'Movies', 'tv': 'TV',
  'archive': 'Archive', 'library': 'Library', 'download': 'Download target',
};

class StorageManagerScreen extends StatefulWidget {
  const StorageManagerScreen({super.key});

  @override
  State<StorageManagerScreen> createState() => _StorageManagerScreenState();
}

class _StorageManagerScreenState extends State<StorageManagerScreen> {
  final StorageService _service = StorageService();

  StorageList? _data;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await _service.list();
      if (!mounted) return;
      setState(() {
        _data = data;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  String _fmt(int? bytes) => bytes == null ? '—' : formatBytes(bytes);

  @override
  Widget build(BuildContext context) {
    final data = _data;
    return Scaffold(
      backgroundColor: const Color(0xFF0C0D12),
      body: NavigationLayout(
        showBackButton: false,
        child: SafeArea(
          child: Padding(
            padding: EdgeInsets.only(left: PlatformDetection.useMobileUi ? 0.0 : 72.0),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1000),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
                  children: [
                    _header(),
                    const SizedBox(height: 6),
                    const Text(
                      'Attach, mount and manage where your media lives — local, NAS or cloud.',
                      style: TextStyle(fontSize: 13, color: Colors.white54),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 10),
                      Text(_error!, style: const TextStyle(color: _red, fontSize: 13)),
                    ],
                    const SizedBox(height: 22),
                    if (_loading && data == null)
                      const Padding(
                        padding: EdgeInsets.only(top: 60),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (data != null) ...[
                      _aggregateCard(data.aggregate),
                      const SizedBox(height: 22),
                      _sectionTitle('Devices'),
                      if (data.devices.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 24),
                          child: Text('No storage devices.',
                              style: TextStyle(color: Colors.white38, fontSize: 13)),
                        )
                      else
                        for (final d in data.devices) ...[
                          _deviceCard(d),
                          const SizedBox(height: 12),
                        ],
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _header() {
    return Row(
      children: [
        ActionPillButton(
          icon: Icons.arrow_back,
          label: 'Back',
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        const SizedBox(width: 12),
        const Expanded(
          child: Text('Storage Manager',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: Colors.white)),
        ),
        ActionPillButton(
          icon: Icons.refresh,
          label: 'Refresh',
          onPressed: _loading ? () {} : _reload,
        ),
      ],
    );
  }

  Widget _sectionTitle(String t) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(t,
            style: const TextStyle(
                fontSize: 13, fontWeight: FontWeight.w700, letterSpacing: 0.4, color: Colors.white60)),
      );

  // ── Aggregate (total capacity across every visible device) ──
  Widget _aggregateCard(StorageAggregate agg) {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.pie_chart_outline_rounded, size: 18, color: Colors.white70),
              const SizedBox(width: 8),
              const Text('Total capacity',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Colors.white)),
              const Spacer(),
              Text('${_fmt(agg.used)} of ${_fmt(agg.total)}',
                  style: TextStyle(fontSize: 13, color: Colors.white.withValues(alpha: 0.75))),
            ],
          ),
          const SizedBox(height: 10),
          _capacityBar(agg.usedPercent),
          const SizedBox(height: 6),
          Text('${_fmt(agg.free)} free',
              style: const TextStyle(fontSize: 12, color: Colors.white38)),
        ],
      ),
    );
  }

  // ── One device ──
  Widget _deviceCard(StorageDevice d) {
    final roles = d.roles.isNotEmpty ? d.roles : [d.role];
    final roleText = roles
        .where((r) => r.isNotEmpty)
        .map((r) => _roleLabels[r] ?? r)
        .join(' · ');
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Flexible(
                child: Text(d.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w600, color: Colors.white)),
              ),
              const SizedBox(width: 10),
              if (d.isLocalMain) _chip('Default', Colors.white54) else _mountPill(d),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            [
              _typeLabels[d.type] ?? d.type,
              if (roleText.isNotEmpty) roleText,
              if (!d.isLocalMain && (d.ownerName?.isNotEmpty ?? false)) 'by ${d.ownerName}',
            ].join('  •  '),
            style: const TextStyle(fontSize: 12.5, color: Colors.white54),
          ),
          if (d.mountError != null && d.mountError!.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(d.mountError!, style: const TextStyle(color: _red, fontSize: 12)),
          ],
          const SizedBox(height: 12),
          _capacityBar(d.usedPercent),
          const SizedBox(height: 6),
          Row(
            children: [
              Text('${_fmt(d.used)} of ${_fmt(d.total)}',
                  style: const TextStyle(fontSize: 12, color: Colors.white60)),
              const Spacer(),
              Text('${_fmt(d.free)} free',
                  style: const TextStyle(fontSize: 12, color: Colors.white38)),
            ],
          ),
          if (!d.isLocalMain && d.path.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(d.path,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11.5, color: Colors.white30)),
          ],
        ],
      ),
    );
  }

  // ── Shared bits ──
  Widget _card({required Widget child}) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.04),
          borderRadius: AppRadius.circular(12),
          border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
        ),
        child: child,
      );

  /// Usage bar with the TV app's colour tiers: ok < 75% < mid < 90% < high.
  /// Null percent ⇒ unknown (faint track), never a faked 0%.
  Widget _capacityBar(int? percent) {
    final track = Colors.white.withValues(alpha: 0.10);
    if (percent == null) {
      return ClipRRect(
        borderRadius: AppRadius.circular(4),
        child: SizedBox(height: 8, child: ColoredBox(color: track)),
      );
    }
    final color = percent >= 90
        ? _red
        : percent >= 75
            ? AppColors.orange500
            : AppColorScheme.statusAvailable;
    return ClipRRect(
      borderRadius: AppRadius.circular(4),
      child: SizedBox(
        height: 8,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(flex: percent, child: ColoredBox(color: color)),
            if (percent < 100)
              Expanded(flex: 100 - percent, child: ColoredBox(color: track)),
          ],
        ),
      ),
    );
  }

  /// Mount status pill — mirrors the TV app: mounted / mounting… / mount error.
  Widget _mountPill(StorageDevice d) {
    switch (d.mountState) {
      case 'mounted':
        return _chip('● Mounted', AppColorScheme.statusAvailable);
      case 'mounting':
        return _chip('◐ Mounting…', AppColors.orange500);
      case 'error':
        return _chip('⚠ Mount error', _red);
      default:
        return _chip('Not mounted', Colors.white38);
    }
  }

  Widget _chip(String text, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.14),
          borderRadius: AppRadius.circular(20),
        ),
        child: Text(text,
            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: color)),
      );
}
