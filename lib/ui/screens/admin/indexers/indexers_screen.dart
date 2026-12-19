import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../data/services/picker/indexers_service.dart';
import '../../../../util/platform_detection.dart';
import '../../../widgets/action_pill_button.dart';
import '../../../widgets/detail_glyph.dart';
import '../../../widgets/navigation_layout.dart';

// Admin indexer ("tracker") manager — Flutter port of the TV app's views/Trackers/Trackers.js. Lists
// installed indexers (favicon + name + health), a public catalog to Add from, a custom-indexer form,
// and the 1TamilMV catalog hard-refresh (confirm-gated, live sync progress). Logic mirrors the TV view
// 1:1; every actionable control is the app's default expand-on-hover ActionPillButton (same as the
// torrent picker's Play/Download/Delete) — NOT a bespoke flat button.

// Material "dns" / server-rack glyph (0 0 24 24) — the fallback when a site has no favicon, same as the
// TV app's DEFAULT_ICON.
const String _kDnsPath =
    'M20 13H4c-.55 0-1 .45-1 1v6c0 .55.45 1 1 1h16c.55 0 1-.45 1-1v-6c0-.55-.45-1-1-1zM7 19c-1.1 0-2-.9-2-2s.9-2 2-2 2 .9 2 2-.9 2-2 2zM20 3H4c-.55 0-1 .45-1 1v6c0 .55.45 1 1 1h16c.55 0 1-.45 1-1V4c0-.55-.45-1-1-1zM7 9c-1.1 0-2-.9-2-2s.9-2 2-2 2 .9 2 2-.9 2-2 2z';

const _green = Color(0xFF5FD97E);
const _red = Color(0xFFFF8F8F);

class IndexersManagerScreen extends StatefulWidget {
  const IndexersManagerScreen({super.key});

  @override
  State<IndexersManagerScreen> createState() => _IndexersManagerScreenState();
}

class _IndexersManagerScreenState extends State<IndexersManagerScreen> {
  final IndexersService _service = IndexersService();

  List<InstalledTracker>? _installed;
  List<CatalogTracker>? _cat;
  String? _error;
  String? _pending; // catalog name currently being added
  final Map<String, String> _rowErrors = {};
  bool _removing = false;

  // Custom-indexer form.
  bool _showCustom = false;
  final _cfName = TextEditingController();
  final _cfUrl = TextEditingController();
  final _cfKey = TextEditingController();
  String _cfKind = 'torznab';
  bool _cfBusy = false;
  String? _cfErr;

  // 1TamilMV catalog hard-refresh (confirm-gated) + live sync status.
  TamilmvStatus? _tmv;
  bool _tmvConfirm = false;
  bool _tmvBusy = false;
  String? _tmvErr;
  Timer? _tmvPoll;

  @override
  void initState() {
    super.initState();
    _reload();
    _loadCatalog();
    _loadTmv();
  }

  @override
  void dispose() {
    _tmvPoll?.cancel();
    _cfName.dispose();
    _cfUrl.dispose();
    _cfKey.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    try {
      final list = await _service.list();
      if (!mounted) return;
      setState(() {
        _installed = list;
        _error = null;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _installed = const [];
          _error = _msg(e);
        });
      }
    }
  }

  Future<void> _loadCatalog() async {
    try {
      final list = await _service.catalog();
      if (mounted) setState(() => _cat = list);
    } catch (e) {
      if (mounted) {
        setState(() {
          _cat = const [];
          _error = _msg(e);
        });
      }
    }
  }

  void _loadTmv() {
    _service.tamilmvSyncStatus().then((s) {
      if (!mounted) return;
      setState(() => _tmv = s);
      // Poll progress only while a sync is actually running, then stop (no idle polling).
      if (s.running) {
        _tmvPoll ??= Timer.periodic(const Duration(seconds: 3), (_) => _loadTmv());
      } else {
        _tmvPoll?.cancel();
        _tmvPoll = null;
      }
    }).catchError((_) {});
  }

  Future<void> _onAdd(String name) async {
    setState(() {
      _pending = name;
      _rowErrors.remove(name);
    });
    try {
      await _service.add(name);
      if (mounted) {
        setState(() {
          _cat = _cat
              ?.map((d) => d.name == name
                  ? CatalogTracker(
                      name: d.name,
                      protocol: d.protocol,
                      language: d.language,
                      domain: d.domain,
                      added: true)
                  : d)
              .toList();
        });
      }
      await _reload();
    } catch (e) {
      if (mounted) setState(() => _rowErrors[name] = _msg(e));
    } finally {
      if (mounted) setState(() => _pending = null);
    }
  }

  Future<void> _onRemove(String id) async {
    setState(() {
      _removing = true;
      _error = null;
    });
    try {
      await _service.remove(id);
      await _reload();
    } catch (e) {
      if (mounted) setState(() => _error = _msg(e));
    } finally {
      if (mounted) setState(() => _removing = false);
    }
  }

  void _openCustom() {
    _cfName.clear();
    _cfUrl.clear();
    _cfKey.clear();
    setState(() {
      _cfKind = 'torznab';
      _cfErr = null;
      _showCustom = true;
    });
  }

  void _cancelCustom() => setState(() {
        _showCustom = false;
        _cfErr = null;
      });

  Future<void> _submitCustom() async {
    setState(() {
      _cfBusy = true;
      _cfErr = null;
    });
    try {
      await _service.addCustom(
        name: _cfName.text.trim(),
        url: _cfUrl.text.trim(),
        apiKey: _cfKey.text.trim(),
        kind: _cfKind,
      );
      if (mounted) setState(() => _showCustom = false);
      await _reload();
    } catch (e) {
      if (mounted) setState(() => _cfErr = _msg(e));
    } finally {
      if (mounted) setState(() => _cfBusy = false);
    }
  }

  Future<void> _doTmvRefresh() async {
    setState(() {
      _tmvConfirm = false;
      _tmvBusy = true;
      _tmvErr = null;
    });
    try {
      await _service.tamilmvHardRefresh();
      _loadTmv();
    } catch (e) {
      if (mounted) setState(() => _tmvErr = _msg(e));
    } finally {
      if (mounted) setState(() => _tmvBusy = false);
    }
  }

  String _msg(Object e) => e.toString().replaceFirst('Exception: ', '');

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0C0D12),
      body: NavigationLayout(
        showBackButton: false,
        child: SafeArea(
          child: Padding(
            padding:
                EdgeInsets.only(left: PlatformDetection.useMobileUi ? 0.0 : 72.0),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1000),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
                  children: [
                    _header(),
                    const SizedBox(height: 6),
                    const Text('Sources that search finds torrents from.',
                        style: TextStyle(fontSize: 13, color: Colors.white54)),
                    if (_error != null) ...[
                      const SizedBox(height: 10),
                      Text(_error!, style: const TextStyle(color: _red, fontSize: 13)),
                    ],
                    const SizedBox(height: 22),
                    _sectionTitle('1TamilMV Catalog'),
                    _tmvRow(),
                    if (_showCustom) ...[
                      const SizedBox(height: 22),
                      _customForm(),
                    ],
                    const SizedBox(height: 22),
                    _sectionTitle('Installed'),
                    _installedList(),
                    const SizedBox(height: 22),
                    _sectionTitle('Add an indexer (public)'),
                    _catalogList(),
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
        _action(
          path: PickerChromeIconPaths.close,
          viewBox: PickerChromeIconPaths.viewBox,
          label: 'Back',
          onTap: () => Navigator.of(context).maybePop(),
        ),
        const SizedBox(width: 12),
        const Expanded(
          child: Text('Indexers',
              style: TextStyle(
                  fontSize: 22, fontWeight: FontWeight.w700, color: Colors.white)),
        ),
        _action(
          path: DetailIconPaths.add,
          label: 'Custom',
          onTap: _openCustom,
        ),
      ],
    );
  }

  Widget _sectionTitle(String t) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(t,
            style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.4,
                color: Colors.white60)),
      );

  // ── 1TamilMV catalog row ──
  Widget _tmvRow() {
    final s = _tmv;
    final running = s?.running ?? false;
    final String info;
    if (running) {
      info = s?.phase != null
          ? 'Syncing — ${s!.phase} ${s.percent ?? 0}%'
          : 'Syncing…';
    } else if (s?.lastSync != null && s!.lastSync!.isNotEmpty) {
      info = 'Last updated ${s.lastSync!.replaceFirst('T', ' ').substring(0, s.lastSync!.length.clamp(0, 16))}';
    } else {
      info = 'Not synced yet';
    }

    return _card(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(info,
                    style: const TextStyle(fontSize: 13.5, color: Colors.white70)),
                if (_tmvConfirm)
                  const Padding(
                    padding: EdgeInsets.only(top: 6),
                    child: Text(
                        'Full re-scrape of the whole homepage — this uses a lot of resources. Continue?',
                        style: TextStyle(fontSize: 12.5, color: Colors.white38)),
                  ),
                if (_tmvErr != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(_tmvErr!,
                        style: const TextStyle(fontSize: 12.5, color: _red)),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          if (!_tmvConfirm)
            _action(
              path: PickerChromeIconPaths.refresh,
              viewBox: PickerChromeIconPaths.viewBox,
              label: running ? 'Syncing…' : 'Refresh catalog',
              enabled: !_tmvBusy && !running,
              onTap: () => setState(() => _tmvConfirm = true),
            )
          else
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _action(
                  path: PickerChromeIconPaths.close,
                  viewBox: PickerChromeIconPaths.viewBox,
                  label: 'Cancel',
                  enabled: !_tmvBusy,
                  onTap: () => setState(() => _tmvConfirm = false),
                ),
                const SizedBox(width: 8),
                _action(
                  path: DetailIconPaths.restart,
                  label: _tmvBusy ? 'Starting…' : 'Yes, refresh',
                  enabled: !_tmvBusy,
                  onTap: _doTmvRefresh,
                ),
              ],
            ),
        ],
      ),
    );
  }

  // ── Custom indexer form ──
  Widget _customForm() {
    final canSubmit =
        !_cfBusy && _cfName.text.trim().isNotEmpty && _cfUrl.text.trim().isNotEmpty;
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle('Add a custom indexer'),
          Row(
            children: [
              _chip('Torznab (torrent)', _cfKind == 'torznab',
                  () => setState(() => _cfKind = 'torznab')),
              const SizedBox(width: 8),
              _chip('Newznab (usenet)', _cfKind == 'newznab',
                  () => setState(() => _cfKind = 'newznab')),
            ],
          ),
          const SizedBox(height: 14),
          _field('Name', _cfName, 'e.g. My Torznab', required: true),
          _field('URL', _cfUrl, 'https://host/api or /torznab/…', required: true),
          _field('API key (optional)', _cfKey, 'if the indexer needs one',
              obscure: true),
          if (_cfErr != null)
            Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 4),
              child: Text(_cfErr!, style: const TextStyle(color: _red, fontSize: 12.5)),
            ),
          const SizedBox(height: 10),
          Row(
            children: [
              _action(
                path: PickerChromeIconPaths.close,
                viewBox: PickerChromeIconPaths.viewBox,
                label: 'Cancel',
                enabled: !_cfBusy,
                onTap: _cancelCustom,
              ),
              const SizedBox(width: 8),
              _action(
                path: DetailIconPaths.add,
                label: _cfBusy ? 'Adding…' : 'Add indexer',
                enabled: canSubmit,
                onTap: _submitCustom,
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ── Installed list ──
  Widget _installedList() {
    if (_installed == null) return _loading();
    if (_installed!.isEmpty) return _dim('No indexers yet.');
    return Column(
      children: [
        for (final t in _installed!)
          _row(
            domain: t.domain,
            title: t.name,
            caption: t.message,
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _statusPill(t.healthy ? 'Healthy' : 'Failing', t.healthy),
                const SizedBox(width: 10),
                _action(
                  path: DetailIconPaths.delete,
                  label: 'Remove',
                  enabled: !_removing,
                  onTap: () => _onRemove(t.id),
                ),
              ],
            ),
          ),
      ],
    );
  }

  // ── Public catalog list ──
  Widget _catalogList() {
    if (_cat == null) return _loading();
    if (_cat!.isEmpty) return _dim('No public indexers available.');
    return Column(
      children: [
        for (final d in _cat!)
          _row(
            domain: d.domain,
            title: d.name,
            caption: _rowErrors[d.name] ?? d.protocol ?? '',
            captionIsError: _rowErrors.containsKey(d.name),
            trailing: d.added
                ? _statusPill('Added', true)
                : _pending == d.name
                    ? _dim('Adding…')
                    : _action(
                        path: _rowErrors.containsKey(d.name)
                            ? DetailIconPaths.restart
                            : DetailIconPaths.add,
                        label: _rowErrors.containsKey(d.name) ? 'Retry' : 'Add',
                        onTap: () => _onAdd(d.name),
                      ),
          ),
      ],
    );
  }

  // ── shared bits ──

  // The app's default expand-on-hover action button (same as the torrent picker's Play/Download/Delete):
  // a glyph that grows into a labeled pill on hover/focus. Disabled → dimmed + non-interactive.
  Widget _action({
    required String path,
    String? viewBox,
    required String label,
    bool enabled = true,
    required VoidCallback onTap,
  }) {
    final btn = ActionPillButton(
      iconBuilder: (s, c) => DetailGlyph(path, size: s, color: c, viewBox: viewBox),
      label: label,
      height: 42,
      onPressed: enabled ? onTap : () {},
    );
    if (enabled) return btn;
    return Opacity(opacity: 0.45, child: IgnorePointer(child: btn));
  }

  Widget _card({required Widget child}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.03),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
        ),
        child: child,
      );

  Widget _row({
    required String? domain,
    required String title,
    required String caption,
    bool captionIsError = false,
    required Widget trailing,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Row(
        children: [
          _favicon(domain),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w600, color: Colors.white)),
                if (caption.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(caption,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 12.5,
                          color: captionIsError ? _red : Colors.white38)),
                ],
              ],
            ),
          ),
          const SizedBox(width: 12),
          trailing,
        ],
      ),
    );
  }

  Widget _favicon(String? domain) {
    final fallback = SizedBox(
      width: 28,
      height: 28,
      child: Center(
        child: DetailGlyph(_kDnsPath,
            size: 22,
            color: Colors.white38,
            viewBox: PickerChromeIconPaths.viewBox),
      ),
    );
    if (domain == null || domain.isEmpty) return fallback;
    return Image.network(
      'https://www.google.com/s2/favicons?domain=${Uri.encodeComponent(domain)}&sz=64',
      width: 28,
      height: 28,
      errorBuilder: (context, error, stack) => fallback,
    );
  }

  Widget _statusPill(String text, bool ok) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          color: (ok ? _green : _red).withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(text,
            style: TextStyle(
                fontSize: 12, fontWeight: FontWeight.w700, color: ok ? _green : _red)),
      );

  Widget _chip(String label, bool active, VoidCallback onTap) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: active ? cs.primary : Colors.white.withValues(alpha: 0.08),
      shape: StadiumBorder(
          side: BorderSide(
              color: active ? Colors.transparent : Colors.white.withValues(alpha: 0.12))),
      child: InkWell(
        onTap: onTap,
        customBorder: const StadiumBorder(),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
          child: Text(label,
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: active ? Colors.white : Colors.white.withValues(alpha: 0.9))),
        ),
      ),
    );
  }

  Widget _field(String label, TextEditingController c, String hint,
      {bool required = false, bool obscure = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          RichText(
            text: TextSpan(
              style: const TextStyle(
                  fontSize: 12.5, fontWeight: FontWeight.w600, color: Colors.white60),
              children: [
                TextSpan(text: label),
                if (required)
                  const TextSpan(text: ' *', style: TextStyle(color: _red)),
              ],
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: c,
            obscureText: obscure,
            onChanged: (_) => setState(() {}), // live-enable the Add button
            style: const TextStyle(color: Colors.white, fontSize: 14),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: const TextStyle(color: Colors.white24, fontSize: 13),
              isDense: true,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              filled: true,
              fillColor: Colors.white.withValues(alpha: 0.04),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.12)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide:
                    BorderSide(color: Theme.of(context).colorScheme.primary, width: 1.5),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _loading() => const Padding(
        padding: EdgeInsets.symmetric(vertical: 10),
        child: Row(children: [
          SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white54)),
          SizedBox(width: 10),
          Text('Loading…', style: TextStyle(color: Colors.white54, fontSize: 13)),
        ]),
      );

  Widget _dim(String t) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text(t, style: const TextStyle(color: Colors.white38, fontSize: 13)),
      );
}
