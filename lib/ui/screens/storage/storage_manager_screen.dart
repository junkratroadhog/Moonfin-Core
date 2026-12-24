import 'dart:async';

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
// /picker/api/storages (which merges the mounter sidecar's actual mount state).
//
// Phase 2: read-only view.  Phase 3 (this): attach / test / edit / detach — the add form is built
// dynamically from /storages/schema so new server-side storage types need no client change, and every
// attach/edit is rclone-tested by the server before it persists. Mount + role actions arrive next phase.
// Every control is the app's ActionPillButton; inputs/chips mirror indexers_screen.dart.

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
  StorageSchema? _schema;
  String? _error;
  bool _loading = true;

  // Add / edit form.
  bool _formOpen = false;
  String? _editingId; // null ⇒ attaching a new device
  final _fName = TextEditingController();
  String _fType = '';
  String _fRole = 'archive';
  final _fPath = TextEditingController();
  final Map<String, TextEditingController> _fParams = {}; // field key → controller
  bool _fBusy = false;
  String? _fErr;
  // Pre-attach Verify (dry-run connectivity check of the current form values).
  bool _fVerifyBusy = false;
  String? _fVerifyMsg;
  bool _fVerifyOk = false;
  bool _fAdvanced = false; // reveal optional/advanced credential fields

  // Per-row transient state.
  String? _rowBusy; // device id currently testing/detaching
  String? _confirmDetach; // device id awaiting detach confirm
  final Map<String, String> _rowInfo = {}; // id → last test result / error
  final Map<String, bool> _rowInfoErr = {}; // id → whether _rowInfo is an error

  // Bounded mount-reconcile watch: after a mount/unmount, refetch every few seconds ONLY while a device
  // is still transitioning (the mounter sidecar reconciles async), then stop. No idle/background poll.
  Timer? _mountPoll;
  int _mountPollTicks = 0;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  @override
  void dispose() {
    _fName.dispose();
    _fPath.dispose();
    for (final c in _fParams.values) {
      c.dispose();
    }
    _mountPoll?.cancel();
    super.dispose();
  }

  // True while any attached device's actual mount state hasn't caught up to the desired state.
  bool _anyTransitioning(StorageList data) => data.devices.any((d) =>
      !d.isLocalMain &&
      ((d.mountDesired && !d.mounted && (d.mountError == null || d.mountError!.isEmpty)) ||
          (!d.mountDesired && d.mounted)));

  void _startMountWatch() {
    _mountPoll?.cancel();
    _mountPollTicks = 0;
    _mountPoll = Timer.periodic(const Duration(seconds: 3), (t) async {
      _mountPollTicks++;
      try {
        final data = await _service.list();
        if (!mounted) {
          t.cancel();
          return;
        }
        setState(() => _data = data);
        if (!_anyTransitioning(data) || _mountPollTicks >= 12) t.cancel();
      } catch (_) {
        t.cancel();
      }
    });
  }

  Future<void> _toggleMount(StorageDevice d) async {
    final desired = !d.mountDesired;
    setState(() {
      _rowBusy = d.id;
      _rowInfo.remove(d.id);
    });
    try {
      if (desired) {
        await _service.mount(d.id);
      } else {
        await _service.unmount(d.id);
      }
      if (!mounted) return;
      await _reload(); // immediate flip to "mounting…/unmounting"
      _startMountWatch(); // then bounded refetch until the sidecar settles it
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _rowInfo[d.id] = _msg(e);
        _rowInfoErr[d.id] = true;
      });
    } finally {
      if (mounted) setState(() => _rowBusy = null);
    }
  }

  Future<void> _reload() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([_service.list(), _service.schema()]);
      if (!mounted) return;
      setState(() {
        _data = results[0] as StorageList;
        _schema = results[1] as StorageSchema;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = _msg(e);
        _loading = false;
      });
    }
  }

  String _msg(Object e) => e.toString().replaceFirst('Exception: ', '');
  String _fmt(int? bytes) => bytes == null ? '—' : formatBytes(bytes);

  // Humanise a field key for its label, e.g. 'access_key_id' → 'Access key id'.
  String _label(String key) {
    if (key.isEmpty) return key;
    final s = key.replaceAll('_', ' ');
    return s[0].toUpperCase() + s.substring(1);
  }

  StorageTypeSpec? get _spec => _schema?.types[_fType];

  // ── Form lifecycle ──────────────────────────────────────────────────────────
  void _rebuildParams(String type, {Map<String, dynamic>? prefill}) {
    for (final c in _fParams.values) {
      c.dispose();
    }
    _fParams.clear();
    final spec = _schema?.types[type];
    if (spec == null) return;
    for (final f in spec.fields) {
      // Never prefill a secret — the server only ever returns it masked ('••••'); leaving it blank on
      // edit keeps the stored one (PUT merges only non-empty values).
      final seed = (prefill != null && !f.secret) ? (prefill[f.key]?.toString() ?? '') : '';
      _fParams[f.key] = TextEditingController(text: seed);
    }
  }

  void _resetVerify() {
    _fVerifyMsg = null;
    _fVerifyOk = false;
  }

  void _openAdd() {
    final types = _schema?.types.keys.toList() ?? const [];
    setState(() {
      _editingId = null;
      _fErr = null;
      _resetVerify();
      _fAdvanced = false;
      _fName.clear();
      _fType = types.isNotEmpty ? types.first : '';
      _fRole = (_schema?.roles.isNotEmpty ?? false) ? _schema!.roles.first : 'archive';
      _fPath.clear();
      _rebuildParams(_fType);
      _formOpen = true;
    });
  }

  void _openEdit(StorageDevice d) {
    setState(() {
      _editingId = d.id;
      _fErr = null;
      _resetVerify();
      _fAdvanced = false;
      _fName.text = d.name;
      _fType = d.type;
      _fRole = d.role.isNotEmpty ? d.role : 'archive';
      _fPath.text = d.path;
      _rebuildParams(d.type, prefill: d.options);
      _formOpen = true;
    });
  }

  void _closeForm() => setState(() {
        _formOpen = false;
        _editingId = null;
        _fErr = null;
      });

  bool get _canSubmit {
    if (_fBusy || _fName.text.trim().isEmpty || _fType.isEmpty) return false;
    final spec = _spec;
    if (spec == null) return false;
    // On ADD, required fields + a required path must be present. On EDIT, blanks keep existing values,
    // so we don't block (the server re-tests and reports any real problem).
    if (_editingId == null) {
      for (final f in spec.fields) {
        if (f.required && (_fParams[f.key]?.text.trim().isEmpty ?? true)) return false;
      }
      if (spec.pathRequired && _fPath.text.trim().isEmpty) return false;
    }
    return true;
  }

  // Non-empty form params. For Drive, a pasted folder LINK is reduced to its id so root_folder_id
  // confines all access to that one folder (rclone roots there — nothing outside is reachable).
  Map<String, dynamic> _formParams() {
    final params = <String, dynamic>{};
    for (final e in _fParams.entries) {
      final v = e.value.text.trim();
      if (v.isNotEmpty) params[e.key] = v;
    }
    if (_fType == 'drive' && params['root_folder_id'] is String) {
      params['root_folder_id'] = _driveFolderId(params['root_folder_id'] as String);
    }
    return params;
  }

  String _driveFolderId(String s) {
    final m = RegExp(r'(?:folders/|[?&]id=)([A-Za-z0-9_-]{10,})').firstMatch(s);
    return (m != null ? m.group(1)! : s).trim();
  }

  // Front-and-centre fields vs the rest. Drive is simplified to just sign-in + folder.
  List<StorageField> _primaryFields(StorageTypeSpec spec) => _fType == 'drive'
      ? spec.fields.where((f) => f.key == 'token' || f.key == 'root_folder_id').toList()
      : spec.fields.where((f) => f.required).toList();

  List<StorageField> _advancedFields(StorageTypeSpec spec) {
    final primary = _primaryFields(spec).map((f) => f.key).toSet();
    return spec.fields.where((f) => !primary.contains(f.key)).toList();
  }

  Widget _schemaField(StorageField f, bool editing) {
    var label = _label(f.key);
    var hint = editing && f.secret ? 'leave blank to keep current' : f.hint;
    if (_fType == 'drive' && f.key == 'token') {
      label = 'Google sign-in';
      hint = editing ? 'leave blank to keep current' : 'paste the token from:  rclone authorize "drive"';
    } else if (_fType == 'drive' && f.key == 'root_folder_id') {
      label = 'Folder';
      hint = 'paste the Drive folder link or ID — Moonfin only ever touches this folder';
    }
    return _field(label, _fParams[f.key]!, hint, required: f.required && !editing, obscure: f.secret);
  }

  bool get _canVerify {
    if (_fVerifyBusy || _fType.isEmpty) return false;
    final spec = _spec;
    if (spec == null) return false;
    for (final f in spec.fields) {
      if (f.required && (_fParams[f.key]?.text.trim().isEmpty ?? true)) return false;
    }
    if (spec.pathRequired && _fPath.text.trim().isEmpty) return false;
    return true;
  }

  Future<void> _verify() async {
    final params = _formParams();
    setState(() {
      _fVerifyBusy = true;
      _resetVerify();
    });
    try {
      final t = await _service.verify(type: _fType, path: _fPath.text.trim(), params: params);
      if (!mounted) return;
      setState(() {
        _fVerifyOk = t.ok;
        _fVerifyMsg = t.ok
            ? 'Reachable${t.free != null ? ' — ${formatBytes(t.free!)} free' : ''}'
            : (t.error ?? 'Unreachable');
        _fVerifyBusy = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _fVerifyOk = false;
        _fVerifyMsg = _msg(e);
        _fVerifyBusy = false;
      });
    }
  }

  Future<void> _submitForm() async {
    final params = _formParams(); // omit blanks → create validates, edit keeps existing
    setState(() {
      _fBusy = true;
      _fErr = null;
    });
    try {
      if (_editingId == null) {
        final t = await _service.create(
          name: _fName.text.trim(),
          type: _fType,
          role: _fRole,
          path: _fPath.text.trim(),
          params: params,
        );
        if (!t.ok) throw Exception(t.error ?? 'Could not reach the storage');
      } else {
        await _service.update(
          _editingId!,
          name: _fName.text.trim(),
          role: _fRole,
          path: _fPath.text.trim(),
          params: params.isEmpty ? null : params,
        );
      }
      if (!mounted) return;
      _closeForm();
      await _reload();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _fErr = _msg(e);
        _fBusy = false;
      });
      return;
    }
    if (mounted) setState(() => _fBusy = false);
  }

  // ── Row actions ──────────────────────────────────────────────────────────────
  // Generic one-shot row action (role toggles): mark busy, run, refetch, surface any server error.
  Future<void> _rowAction(String id, Future<void> Function() op) async {
    setState(() {
      _rowBusy = id;
      _rowInfo.remove(id);
    });
    try {
      await op();
      if (!mounted) return;
      await _reload();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _rowInfo[id] = _msg(e);
        _rowInfoErr[id] = true;
      });
    } finally {
      if (mounted) setState(() => _rowBusy = null);
    }
  }

  Future<void> _test(String id) async {
    setState(() {
      _rowBusy = id;
      _rowInfo.remove(id);
    });
    try {
      final t = await _service.test(id);
      if (!mounted) return;
      setState(() {
        _rowInfo[id] = t.ok ? 'Reachable' : (t.error ?? 'Unreachable');
        _rowInfoErr[id] = !t.ok;
        _rowBusy = null;
      });
      await _reload(); // picks up refreshed capacity/status
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _rowInfo[id] = _msg(e);
        _rowInfoErr[id] = true;
        _rowBusy = null;
      });
    }
  }

  Future<void> _detach(String id) async {
    setState(() {
      _rowBusy = id;
      _confirmDetach = null;
    });
    try {
      await _service.remove(id);
      if (!mounted) return;
      await _reload();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _rowInfo[id] = _msg(e);
        _rowInfoErr[id] = true;
        _rowBusy = null;
      });
    }
  }

  // ── Build ──────────────────────────────────────────────────────────────────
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
                    if (_formOpen) ...[
                      _formCard(),
                      const SizedBox(height: 22),
                    ],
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
    final canAttach = _schema != null && !_formOpen;
    return Row(
      children: [
        _actionBtn(Icons.arrow_back, 'Back', onTap: () => Navigator.of(context).maybePop()),
        const SizedBox(width: 12),
        const Expanded(
          child: Text('Storage Manager',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: Colors.white)),
        ),
        _actionBtn(Icons.refresh, 'Refresh', enabled: !_loading, onTap: _reload),
        const SizedBox(width: 8),
        _actionBtn(Icons.add, 'Attach',
            enabled: canAttach, alwaysExpanded: true, onTap: _openAdd),
      ],
    );
  }

  Widget _sectionTitle(String t) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(t,
            style: const TextStyle(
                fontSize: 13, fontWeight: FontWeight.w700, letterSpacing: 0.4, color: Colors.white60)),
      );

  // ── Add / edit form ──
  Widget _formCard() {
    final spec = _spec;
    final editing = _editingId != null;
    final types = _schema?.types.keys.toList() ?? const [];
    final roles = _schema?.roles ?? const ['archive', 'library', 'download'];
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Title left, close (X) top-right — the standard dialog-box layout.
          Row(
            children: [
              Expanded(
                child: Text(editing ? 'Edit storage' : 'Attach storage',
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w700, color: Colors.white)),
              ),
              IconButton(
                onPressed: _fBusy ? null : _closeForm,
                icon: const Icon(Icons.close, size: 20),
                color: Colors.white70,
                splashRadius: 20,
                tooltip: 'Close',
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          const SizedBox(height: 6),
          _field('Name', _fName, 'e.g. My NAS', required: true),

          // Type — fixed when editing (changing a backend type isn't a thing; detach + re-add instead).
          Text('Type', style: _labelStyle()),
          const SizedBox(height: 6),
          if (editing)
            Text(_typeLabels[_fType] ?? _fType,
                style: const TextStyle(fontSize: 14, color: Colors.white))
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final t in types)
                  _selectChip(_typeLabels[t] ?? t, _fType == t, () {
                    setState(() {
                      _fType = t;
                      _rebuildParams(t);
                      _fErr = null;
                      _resetVerify();
                    });
                  }),
              ],
            ),
          const SizedBox(height: 14),

          // Role.
          Text('Role', style: _labelStyle()),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final r in roles)
                _selectChip(_roleLabels[r] ?? r, _fRole == r, () => setState(() => _fRole = r)),
            ],
          ),
          const SizedBox(height: 14),

          // Credential fields — the essentials up front, the rest tucked under "Advanced".
          if (spec != null) ...[
            for (final f in _primaryFields(spec)) _schemaField(f, editing),
            // Path / subfolder (Drive is confined by its Folder field, so it needs no separate path).
            if (_fType != 'drive' && (spec.pathRequired || spec.pathExample.isNotEmpty))
              _field('Path', _fPath, spec.pathExample, required: spec.pathRequired && !editing),
            if (_advancedFields(spec).isNotEmpty) ...[
              InkWell(
                onTap: () => setState(() => _fAdvanced = !_fAdvanced),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(_fAdvanced ? Icons.expand_less : Icons.expand_more,
                        size: 18, color: Colors.white54),
                    const SizedBox(width: 4),
                    const Text('Advanced options',
                        style: TextStyle(fontSize: 12.5, color: Colors.white54)),
                  ]),
                ),
              ),
              if (_fAdvanced)
                for (final f in _advancedFields(spec)) _schemaField(f, editing),
            ],
          ],

          if (_fErr != null)
            Padding(
              padding: const EdgeInsets.only(top: 2, bottom: 4),
              child: Text(_fErr!, style: const TextStyle(color: _red, fontSize: 12.5)),
            ),
          // Verify result (dry-run connectivity check).
          if (_fVerifyMsg != null)
            Padding(
              padding: const EdgeInsets.only(top: 2, bottom: 4),
              child: Row(
                children: [
                  Icon(_fVerifyOk ? Icons.check_circle_outline : Icons.error_outline,
                      size: 15, color: _fVerifyOk ? AppColorScheme.statusAvailable : _red),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(_fVerifyMsg!,
                        style: TextStyle(
                            fontSize: 12.5,
                            color: _fVerifyOk ? AppColorScheme.statusAvailable : _red)),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 10),
          Row(
            children: [
              // Verify — a dry-run check before committing. Add-mode only: an edit keeps existing
              // secrets server-side, which a fresh dry-run can't see, so Save (which re-tests) is used.
              if (!editing) ...[
                _actionBtn(Icons.network_check, _fVerifyBusy ? 'Verifying…' : 'Verify',
                    enabled: _canVerify, onTap: _verify),
                const SizedBox(width: 8),
              ],
              _actionBtn(
                editing ? Icons.save_outlined : Icons.add,
                _fBusy ? (editing ? 'Saving…' : 'Testing…') : (editing ? 'Save' : 'Attach'),
                enabled: _canSubmit,
                onTap: _submitForm,
              ),
            ],
          ),
          if (!_fBusy)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                editing
                    ? 'Saving re-checks the connection.'
                    : 'Verify checks the connection; Attach verifies then saves.',
                style: const TextStyle(fontSize: 11.5, color: Colors.white30),
              ),
            ),
        ],
      ),
    );
  }

  // ── Aggregate ──
  Widget _aggregateCard(StorageAggregate agg) => _card(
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
            Text('${_fmt(agg.free)} free', style: const TextStyle(fontSize: 12, color: Colors.white38)),
          ],
        ),
      );

  // ── One device ──
  Widget _deviceCard(StorageDevice d) {
    final roles = (d.roles.isNotEmpty ? d.roles : [d.role]).where((r) => r.isNotEmpty);
    final roleText = roles.map((r) => _roleLabels[r] ?? r).join(' · ');
    final info = _rowInfo[d.id];
    final infoErr = _rowInfoErr[d.id] ?? false;
    final busy = _rowBusy == d.id;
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
              Text('${_fmt(d.free)} free', style: const TextStyle(fontSize: 12, color: Colors.white38)),
            ],
          ),
          if (!d.isLocalMain && d.path.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(d.path,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11.5, color: Colors.white30)),
          ],
          if (info != null) ...[
            const SizedBox(height: 8),
            Text(info,
                style: TextStyle(
                    fontSize: 12,
                    color: infoErr ? _red : AppColorScheme.statusAvailable)),
          ],
          // Actions — only for attached devices (local-main is app infrastructure).
          if (!d.isLocalMain) ...[
            const SizedBox(height: 12),
            if (_confirmDetach == d.id)
              Row(
                children: [
                  const Expanded(
                    child: Text(
                        'Detach forgets this device and removes its library. Your files are kept, but '
                        're-adding it later re-catalogues it. To pause temporarily and keep everything, '
                        'use Unmount instead.',
                        style: TextStyle(fontSize: 12.5, color: Colors.white54)),
                  ),
                  _actionBtn(Icons.close, 'Cancel',
                      enabled: !busy, onTap: () => setState(() => _confirmDetach = null)),
                  const SizedBox(width: 8),
                  _actionBtn(Icons.link_off, busy ? 'Detaching…' : 'Yes, detach',
                      enabled: !busy, onTap: () => _detach(d.id)),
                ],
              )
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _actionBtn(
                      d.mountDesired ? Icons.pause_circle_outline : Icons.play_circle_outline,
                      busy ? 'Working…' : (d.mountDesired ? 'Unmount' : 'Mount'),
                      enabled: !busy, onTap: () => _toggleMount(d)),
                  _actionBtn(Icons.wifi_tethering, busy ? 'Testing…' : 'Test',
                      enabled: !busy, onTap: () => _test(d.id)),
                  _actionBtn(Icons.edit_outlined, 'Edit',
                      enabled: !busy && !_formOpen, onTap: () => _openEdit(d)),
                  _actionBtn(Icons.link_off, 'Detach',
                      enabled: !busy, onTap: () => setState(() => _confirmDetach = d.id)),
                ],
              ),
          ],
          if (!d.isLocalMain && d.mounted && _confirmDetach != d.id) _roleActions(d),
        ],
      ),
    );
  }

  // ── Role controls (only for an attached, MOUNTED device with the matching role; server re-enforces) ──
  Widget _roleActions(StorageDevice d) {
    final isAdmin = _data?.viewer.isAdmin ?? false;
    final busy = _rowBusy == d.id;
    final canLibrary = isAdmin && d.role == 'library';
    final canDownload = d.role == 'download';
    final canArchive = isAdmin && d.role == 'archive';
    if (!canLibrary && !canDownload && !canArchive) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Divider(color: Colors.white.withValues(alpha: 0.08), height: 1),
          const SizedBox(height: 12),
          if (canLibrary) _libraryRow(d, busy),
          if (canDownload) _downloadRow(d, busy),
          if (canArchive) _archiveRow(d, busy),
        ],
      ),
    );
  }

  Widget _libraryRow(StorageDevice d, bool busy) {
    if (d.library) {
      return Row(
        children: [
          Expanded(
            child: Text('Library: ${d.libraryName ?? d.libraryKind ?? 'added'}',
                style: const TextStyle(fontSize: 13, color: Colors.white70)),
          ),
          _actionBtn(Icons.link_off, 'Remove library',
              enabled: !busy, onTap: () => _rowAction(d.id, () => _service.removeLibrary(d.id))),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Add to library', style: _labelStyle()),
        const SizedBox(height: 6),
        Wrap(spacing: 8, runSpacing: 8, children: [
          _actionBtn(Icons.movie_outlined, 'Movies',
              enabled: !busy,
              onTap: () => _rowAction(d.id, () => _service.addLibrary(d.id, kind: 'movies'))),
          _actionBtn(Icons.tv_outlined, 'TV',
              enabled: !busy,
              onTap: () => _rowAction(d.id, () => _service.addLibrary(d.id, kind: 'tv'))),
        ]),
      ],
    );
  }

  Widget _downloadRow(StorageDevice d, bool busy) {
    if (d.downloadTarget) {
      return Row(
        children: [
          const Expanded(
            child: Text('New downloads land here',
                style: TextStyle(fontSize: 13, color: Colors.white70)),
          ),
          _actionBtn(Icons.cancel_outlined, 'Unset',
              enabled: !busy,
              onTap: () => _rowAction(d.id, () => _service.unsetDownloadTarget(d.id))),
        ],
      );
    }
    return Align(
      alignment: Alignment.centerLeft,
      child: _actionBtn(Icons.download_outlined, 'Set as download target',
          enabled: !busy, onTap: () => _rowAction(d.id, () => _service.setDownloadTarget(d.id))),
    );
  }

  Widget _archiveRow(StorageDevice d, bool busy) {
    if (d.archiveDays > 0) {
      final moved = d.archiveMovedCount > 0 ? '  •  ${d.archiveMovedCount} moved' : '';
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Archiving titles older than ${d.archiveDays} days$moved',
              style: const TextStyle(fontSize: 13, color: Colors.white70)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            _actionBtn(Icons.play_arrow_rounded, 'Run now',
                enabled: !busy, onTap: () => _rowAction(d.id, () => _service.archiveRun(d.id))),
            _actionBtn(Icons.cancel_outlined, 'Turn off',
                enabled: !busy, onTap: () => _rowAction(d.id, () => _service.archiveOff(d.id))),
            _actionBtn(Icons.edit_outlined, 'Change…', enabled: !busy, onTap: () => _promptArchive(d)),
          ]),
        ],
      );
    }
    return Align(
      alignment: Alignment.centerLeft,
      child: _actionBtn(Icons.inventory_2_outlined, 'Set archive policy',
          enabled: !busy, onTap: () => _promptArchive(d)),
    );
  }

  Future<void> _promptArchive(StorageDevice d) async {
    final ctrl = TextEditingController(text: d.archiveDays > 0 ? '${d.archiveDays}' : '90');
    final days = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF15161C),
        title: const Text('Archive policy', style: TextStyle(color: Colors.white, fontSize: 16)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
                'Move library titles whose newest file is older than this many days onto this device.',
                style: TextStyle(fontSize: 12.5, color: Colors.white54)),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              keyboardType: TextInputType.number,
              autofocus: true,
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(
                  labelText: 'Days', labelStyle: TextStyle(color: Colors.white54)),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, int.tryParse(ctrl.text.trim())),
              child: const Text('Set')),
        ],
      ),
    );
    ctrl.dispose();
    if (!mounted || days == null || days <= 0) return;
    _rowAction(d.id, () => _service.setArchive(d.id, days));
  }

  // ── Shared bits ──
  TextStyle _labelStyle() => const TextStyle(
      fontSize: 12.5, fontWeight: FontWeight.w600, color: Colors.white60);

  Widget _card({required Widget child}) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.04),
          borderRadius: AppRadius.circular(12),
          border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
        ),
        child: child,
      );

  Widget _actionBtn(IconData icon, String label,
      {bool enabled = true, bool alwaysExpanded = false, required VoidCallback onTap}) {
    final btn = ActionPillButton(
      icon: icon,
      label: label,
      height: 42,
      alwaysExpanded: alwaysExpanded,
      onPressed: enabled ? onTap : () {},
    );
    if (enabled) return btn;
    return Opacity(opacity: 0.45, child: IgnorePointer(child: btn));
  }

  Widget _selectChip(String label, bool active, VoidCallback onTap) {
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
              style: _labelStyle(),
              children: [
                TextSpan(text: label),
                if (required) const TextSpan(text: ' *', style: TextStyle(color: _red)),
              ],
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: c,
            obscureText: obscure,
            onChanged: (_) => setState(() {}), // live-enable the submit button
            style: const TextStyle(color: Colors.white, fontSize: 14),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: const TextStyle(color: Colors.white24, fontSize: 13),
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              filled: true,
              fillColor: Colors.white.withValues(alpha: 0.04),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.12)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: Theme.of(context).colorScheme.primary, width: 1.5),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Usage bar with the TV app's colour tiers: ok < 75% < mid < 90% < high.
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
            if (percent < 100) Expanded(flex: 100 - percent, child: ColoredBox(color: track)),
          ],
        ),
      ),
    );
  }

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
