import 'dart:async';
import 'dart:ui' show ImageFilter, FontFeature;

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import 'package:moonfin_design/moonfin_design.dart';
import 'package:playback_core/playback_core.dart';
import 'package:server_core/server_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../data/models/aggregated_item.dart';
import '../../../data/services/picker/downloads_service.dart';
import '../../../data/services/picker/picker_models.dart';
import '../../../data/services/picker/picker_service.dart';
import '../../navigation/destinations.dart';
import '../action_pill_button.dart';
import '../detail_glyph.dart';
import '../local_search_field.dart';
import '../quality_badge.dart';
import '../version_chooser.dart';

// "Pick a Torrent" — a faithful Flutter port of the TV app's SelectTorrentPopup
// (tv-client/packages/app/src/components/seerr/SelectTorrentPopup.js + .module.less).
// Themed dark-glass card on a dimmed, blurred backdrop using the app's own theme tokens
// (colorScheme.primary == --theme-accent, .surface == --theme-surface, .onSurface == --theme-on-surface)
// so it matches the rest of the app. Streams per-indexer; NO filtering — pick any release, it downloads.

// ---- helpers (mirrors of the TV module) ----------------------------------------------------------

String _fmtSize(int b) {
  if (b <= 0) return '?';
  if (b >= 1073741824) return '${(b / 1073741824).toStringAsFixed(1)} GB';
  return '${(b / 1048576).round()} MB';
}

final RegExp _tamilPrefix = RegExp(r'^www\.1TamilMV\.[a-z]+ - ', caseSensitive: false);
String _cleanTitle(String? t) => (t ?? '').replaceAll(_tamilPrefix, '');

String _keyOf(TorrentRelease r) =>
    r.guid.isNotEmpty ? r.guid : (r.downloadUrl?.isNotEmpty == true ? r.downloadUrl! : r.title);

const Map<String, int> _qrankMap = {
  '2160p': 4, '4k': 4, 'uhd': 4, '1080p': 3, '720p': 2, '480p': 1, 'cam': 0, 'sd': 0,
};
int _qrank(String? q) => _qrankMap[(q ?? '').toLowerCase()] ?? 0;

// Normalise titles AND the search query the same way so "season 2" / "s2" both match "S02".
final RegExp _seasonWord = RegExp(r'season\s*0*(\d+)');
final RegExp _seasonShort = RegExp(r'\bs0*(\d+)(?=\D|$)');
String _normSearch(String? s) => (s ?? '')
    .toLowerCase()
    .replaceAllMapped(_seasonWord, (m) => 's${m[1]!.padLeft(2, '0')}')
    .replaceAllMapped(_seasonShort, (m) => 's${m[1]!.padLeft(2, '0')}');

// Sort categories, matching the TV CATS array.
class _SortCat {
  final String label;
  final num Function(TorrentRelease) val;
  const _SortCat(this.label, this.val);
}

final List<_SortCat> _cats = [
  _SortCat('Size', (r) => r.size),
  _SortCat('Seeders', (r) => r.seeders),
  _SortCat('Quality', (r) => _qrank(r.quality) * 1e13 + r.size),
];

// Per-release download state keyed by _keyOf(release).
class _Dl {
  final String status; // sending | downloading | completed | failed
  final double progress; // 0..1
  final String? hash;
  final bool imported; // true once the *arr imported it → the row may offer Play (see completed branch)
  final bool inClient; // true only when this release's own torrent is live in qBit → gates Delete
  const _Dl(this.status, {this.progress = 0, this.hash, this.imported = false, this.inClient = false});
}

// Remembered Sort/Quality across popups (SharedPreferences, mirrors the TV localStorage mfp.* keys).
const _kQuality = 'mfp.quality';
const _kSortCat = 'mfp.sortCat';
const _kSortDir = 'mfp.sortDir';

// ---- entry point ---------------------------------------------------------------------------------

void showTorrentPickerDialog(
  BuildContext context, {
  int? tmdbId,
  required String title,
  int? year,
  String? backdrop,
  String mediaType = 'movie',
  double? rating,
  List<TorrentRelease>? presetReleases,
  // Optional override for the completed-row Play button. When null (the usual case), the picker
  // resolves the library item by TMDB id/title and plays it itself — so a finished MOVIE pick always
  // offers Play + Delete. Pass this only if the host wants to handle playback its own way.
  void Function(TorrentRelease release)? onPlay,
}) {
  showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Pick a Torrent',
    barrierColor: Colors.transparent, // the dialog draws its own blurred scrim
    transitionDuration: const Duration(milliseconds: 160),
    pageBuilder: (ctx, _, _) => TorrentPickerDialog(
      tmdbId: tmdbId ?? 0,
      title: title,
      year: year,
      mediaType: mediaType,
      rating: rating,
      presetReleases: presetReleases,
      onPlay: onPlay,
    ),
    transitionBuilder: (ctx, anim, _, child) => FadeTransition(
      opacity: CurvedAnimation(parent: anim, curve: Curves.easeOut),
      child: child,
    ),
  );
}

class TorrentPickerDialog extends StatefulWidget {
  final int tmdbId;
  final String title;
  final int? year;
  final String mediaType;
  final double? rating;
  final List<TorrentRelease>? presetReleases;
  final void Function(TorrentRelease release)? onPlay;

  const TorrentPickerDialog({
    super.key,
    required this.tmdbId,
    required this.title,
    this.year,
    this.mediaType = 'movie',
    this.rating,
    this.presetReleases,
    this.onPlay,
  });

  @override
  State<TorrentPickerDialog> createState() => _TorrentPickerDialogState();
}

class _TorrentPickerDialogState extends State<TorrentPickerDialog> {
  final PickerService _service = PickerService();
  final TextEditingController _searchCtl = TextEditingController();
  final FocusNode _searchFocus = FocusNode();

  List<TorrentRelease> _releases = [];
  Map<String, _Dl> _dl = {};
  // Remembers resolved 'completed' status across dialog opens (keyed by _keyOf). On a reopen the row can
  // paint Play/Delete on the FIRST frame instead of flashing Download until the first /grab/status
  // round-trip lands (that round-trip is ~1s because the backend scans *arr import history). Only the
  // terminal 'completed' state is memoised; transient states (downloading/sending) are not.
  static final Map<String, _Dl> _statusMemo = {};
  // Rows the user just cancelled (key → when). The torrent can linger in qBit for a poll cycle or two
  // before removal propagates, so /grab/status would keep reporting it 'downloading' and the poll would
  // revert the optimistic Download back to Cancel. While a key is here, the poll ignores a still-active
  // status for it (keeps Download); cleared the moment the backend reports it gone, on re-grab, or after
  // a short grace (so a cancel that genuinely failed correctly flips back to Cancel).
  final Map<String, DateTime> _cancelledAt = {};
  static const _cancelGrace = Duration(seconds: 12);
  // False until per-release status is authoritative for the current list — either the backend embedded it
  // (preset / cached /releases, both `statusResolved`) or the first /grab/status poll has returned. While
  // false, a row with no known status shows a reserved-width placeholder (NOT Download) so it never
  // flashes the wrong button before resolving — matching the TV app's SelectTorrentPopup.
  bool _dlLoaded = false;
  bool _searching = false;
  String? _error;
  int? _progDone;
  int? _progTotal;

  String _search = '';
  String _quality = 'All';
  int _catIdx = 0;
  String _dir = 'desc';

  int _runId = 0;
  CancelToken? _cancel;
  Timer? _poll;
  SharedPreferences? _prefs;

  @override
  void initState() {
    super.initState();
    _loadPrefs();
    _openLoad();
    _poll = Timer.periodic(const Duration(milliseconds: 2500), (_) => _pollStatus());
  }

  @override
  void dispose() {
    _runId++;
    _cancel?.cancel('closed');
    _poll?.cancel();
    _searchCtl.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  Future<void> _loadPrefs() async {
    final p = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _prefs = p;
      _quality = p.getString(_kQuality) ?? 'All';
      _catIdx = p.getInt(_kSortCat) ?? 0;
      _dir = p.getString(_kSortDir) ?? 'desc';
    });
  }

  void _savePrefs() {
    _prefs
      ?..setString(_kQuality, _quality)
      ..setInt(_kSortCat, _catIdx)
      ..setString(_kSortDir, _dir);
  }

  // Build the initial per-release state from the status the backend embedded in the releases, so an
  // already-downloaded row paints Play/Delete (or Cancel+progress) on the FIRST frame instead of waiting
  // for the first /grab/status poll. Also warms the cross-open memo for instant reopens.
  Map<String, _Dl> _seedFromReleases(List<TorrentRelease> rels) {
    final m = <String, _Dl>{};
    for (final r in rels) {
      final s = r.grabStatus;
      if (s == 'completed' || s == 'downloading') {
        final k = _keyOf(r);
        final d = _Dl(s!, progress: s == 'completed' ? 1.0 : 0.0, hash: r.grabHash, imported: r.imported, inClient: r.inClient);
        m[k] = d;
        if (s == 'completed') _statusMemo[k] = d;
      }
    }
    return m;
  }

  // On open: preset mode shows the row's own magnets; otherwise show cached results instantly, only
  // stream if nothing is cached. Repeat opens are therefore instant; Refresh always re-streams fresh.
  Future<void> _openLoad() async {
    final preset = widget.presetReleases;
    if (preset != null) {
      setState(() {
        // Seed from the local memo + the catalog's embedded status, then show buttons immediately
        // (`_dlLoaded = true`): a known-downloading/completed row (this device, via memo) paints
        // Cancel/Play instantly, and everything else shows Download with NO placeholder delay. A row
        // that's actually downloading on ANOTHER device shows Download for the moment it takes the poll
        // below to confirm, then flips to Cancel — and that's harmless: /grab is idempotent (qBit dedupes
        // by infohash, Radarr monitor + registry upsert are no-ops), so a stray click can't double-grab.
        _dl = _seedFromReleases(preset);
        _dlLoaded = true;
        _error = null;
        _progDone = null;
        _progTotal = null;
        _releases = preset;
        _searching = false;
      });
      _pollStatus();
      return;
    }
    // No tmdbId (e.g. a Seerr title whose id didn't resolve) → don't show an empty list; go straight to
    // a title-based indexer search so clicking Download always kicks off a live search.
    if (widget.tmdbId <= 0) {
      if (widget.title.isNotEmpty) _startSearch();
      return;
    }
    setState(() {
      _dl = {};
      _dlLoaded = false; // placeholder until the cache fetch (or poll) resolves status
      _error = null;
      _progDone = null;
      _progTotal = null;
    });
    try {
      final cached = await _service.getReleasesCacheOnly(
        tmdbId: widget.tmdbId,
        mediaType: widget.mediaType,
      );
      if (!mounted) return;
      if (cached.releases.isNotEmpty) {
        setState(() {
          _releases = cached.releases;
          _dl = _seedFromReleases(cached.releases);
          _dlLoaded = cached.statusResolved; // authoritative when the backend embedded status
          _searching = false;
        });
        _pollStatus();
        return;
      }
    } catch (_) {
      /* fall through to stream */
    }
    _startSearch();
  }

  // tmdbId path (Details) or title-only path (Regional/1TamilMV catalog items have no tmdbId).
  void _startSearch() {
    if (widget.tmdbId <= 0 && widget.title.isEmpty) return;
    _cancel?.cancel('superseded');
    final ac = CancelToken();
    _cancel = ac;
    final myRun = ++_runId;

    // In preset mode keep the row's own 1TamilMV magnets and dedupe live results against them, so a
    // Refresh ADDS every other indexer's torrents rather than replacing 1TamilMV's.
    final seeded = widget.presetReleases ?? const <TorrentRelease>[];
    final seen = seeded.map(_keyOf).toSet();

    setState(() {
      _releases = List.of(seeded);
      _error = null;
      _progDone = null;
      _progTotal = null;
      _searching = true;
    });

    _service
        .streamReleasesEvents(
          tmdbId: widget.tmdbId > 0 ? widget.tmdbId : null,
          title: widget.title,
          year: widget.year,
          mediaType: widget.mediaType,
          cancelToken: ac,
          onStart: (total) {
            if (myRun != _runId || !mounted) return;
            setState(() {
              _progDone = 0;
              _progTotal = total;
            });
          },
          onIndexer: (done, total, rels) {
            if (myRun != _runId || !mounted) return;
            final incoming = <TorrentRelease>[];
            for (final r in rels) {
              final k = _keyOf(r);
              if (seen.add(k)) incoming.add(r);
            }
            setState(() {
              _progDone = done;
              _progTotal = total;
              if (incoming.isNotEmpty) _releases = [..._releases, ...incoming];
            });
          },
          onError: (e) {
            if (myRun != _runId || !mounted) return;
            setState(() => _error = e);
          },
        )
        .then((_) {
      if (myRun == _runId && mounted) setState(() => _searching = false);
    }).catchError((e) {
      if (e is DioException && CancelToken.isCancel(e)) return; // expected on close/supersede
      if (myRun == _runId && mounted) {
        setState(() {
          _error = e.toString();
          _searching = false;
        });
      }
    });
  }

  // Poll per-release download status so rows reflect reality (downloading w/ live % / on the server /
  // not grabbed). A row mid-grab ('sending') is left untouched by the poll.
  Future<void> _pollStatus() async {
    if (!mounted || _releases.isEmpty) return;
    final keys = _releases.map(_keyOf).where((k) => k.isNotEmpty).toList();
    if (keys.isEmpty) return;
    // Send each release's title too, so a downloaded torrent is recognised by name (same-named
    // re-uploads / grabbed-outside-the-picker) and not just by the exact magnet/infohash we grabbed.
    final titles = {for (final r in _releases) _keyOf(r): r.title};
    try {
      final st = await _service.getGrabStatusKeys(keys, titles: titles);
      if (!mounted) return;
      setState(() {
        final next = Map<String, _Dl>.of(_dl);
        st.forEach((k, v) {
          final s = next[k]?.status;
          if (s == 'sending' || s == 'deleting') return; // don't clobber an in-flight grab/delete
          if (v is Map<String, dynamic>) {
            final g = GrabStatus.fromJson(v);
            // Just-cancelled row: ignore a status that still says it's here (removal hasn't propagated),
            // so the optimistic Download isn't reverted to Cancel. Clear the guard once it's actually gone
            // or the grace lapses (a cancel that truly failed then correctly flips back to Cancel).
            final cancelledAt = _cancelledAt[k];
            if (cancelledAt != null) {
              final stillHere = g.status == 'downloading' || g.status == 'completed' || g.status == 'sending';
              if (stillHere && DateTime.now().difference(cancelledAt) < _cancelGrace) return;
              _cancelledAt.remove(k);
            }
            next[k] = _Dl(
              g.status,
              progress: g.progress > 1.0 ? g.progress / 100.0 : g.progress,
              hash: g.hash,
              imported: g.imported,
              inClient: g.inClient,
            );
            // Memoise an ACTIVE state ('completed' → Play/Delete, 'downloading' → Cancel+progress) so a
            // reopen paints the right button on the FIRST frame; drop it on any other state ('gone' /
            // removed) so a no-longer-active row can't resurrect the wrong button on the next open.
            if (g.status == 'completed' || g.status == 'downloading') {
              _statusMemo[k] = next[k]!;
            } else {
              _statusMemo.remove(k);
            }
          }
        });
        _dl = next;
        _dlLoaded = true; // first full status in → unknown rows may now show Download, not placeholder
      });
    } catch (_) {
      // Even on error the first attempt is done → let unknown rows fall back to Download (no stuck placeholder).
      if (mounted) setState(() => _dlLoaded = true);
    }
  }

  Future<void> _onGrab(TorrentRelease rel) async {
    final k = _keyOf(rel);
    _cancelledAt.remove(k); // a fresh grab clears any lingering cancel-suppression for this row
    setState(() => _dl = {..._dl, k: const _Dl('sending')});
    try {
      final hash = await _service.grabReleaseResult(
        release: rel,
        tmdbId: widget.tmdbId,
        title: widget.title,
        year: widget.year,
        mediaType: widget.mediaType,
      );
      if (!mounted) return;
      final d = _Dl('downloading', progress: 0, hash: hash, inClient: true);
      _statusMemo[k] = d; // remember immediately so a close+reopen before the first poll still shows Cancel
      setState(() => _dl = {..._dl, k: d});
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _dl = {..._dl, k: const _Dl('failed')};
        _error = e.toString();
      });
    }
  }

  Future<void> _onCancel(TorrentRelease rel) async {
    final k = _keyOf(rel);
    final hash = _dl[k]?.hash;
    _statusMemo.remove(k); // forget it so a reopen shows Download again, not Cancel
    _cancelledAt[k] = DateTime.now(); // suppress a stale 'still downloading' poll until removal propagates
    setState(() => _dl = {..._dl}..remove(k)); // back to Download immediately
    try {
      await _service.cancelGrab(hash: hash, key: k);
    } catch (_) {/* next poll reconciles */}
  }

  Future<void> _onDelete(TorrentRelease rel) async {
    final k = _keyOf(rel);
    final hash = _dl[k]?.hash;
    setState(() => _dl = {..._dl, k: const _Dl('deleting')}); // disable the row while it tears down
    try {
      final ok = await _service.deleteGrab(hash: hash, key: k);
      if (!mounted) return;
      if (ok) {
        _statusMemo.remove(k); // forget it so a reopen shows Download again, not Play/Delete
        setState(() => _dl = {..._dl}..remove(k));
      } else {
        setState(() => _dl = {..._dl, k: _Dl('completed', hash: hash, inClient: true)});
      }
    } catch (_) {
      if (mounted) setState(() => _dl = {..._dl, k: _Dl('completed', hash: hash)});
    }
  }

  // Play an already-in-library MOVIE pick, mirroring the TV app's onPlayRow: resolve the Jellyfin item
  // (by TMDB id, else by title), hand it to the app's player, then close the picker. Uses the same
  // playback path as the library (PlaybackManager.playItems → push the video player route).
  Future<void> _playRelease(TorrentRelease rel) async {
    // If the host wired its own onPlay (e.g. the detail screen has the item in hand), defer to it.
    if (widget.onPlay != null) {
      widget.onPlay!(rel);
      return;
    }
    if (!GetIt.instance.isRegistered<MediaServerClient>() ||
        !GetIt.instance.isRegistered<PlaybackManager>()) {
      if (mounted) setState(() => _error = 'Playback is unavailable.');
      return;
    }
    final router = GoRouter.of(context); // capture before any pop so navigation survives the close
    try {
      final client = GetIt.instance<MediaServerClient>();
      final resp = await client.itemsApi.getItems(
        recursive: true,
        includeItemTypes: const ['Movie'],
        searchTerm: widget.title.isNotEmpty ? widget.title : rel.title,
        fields: 'ProviderIds,MediaSources',
        limit: 50,
      );
      final list = (resp['Items'] as List?)?.whereType<Map>().toList() ?? const [];
      Map? match;
      if (widget.tmdbId > 0) {
        for (final it in list) {
          final tmdb = (it['ProviderIds'] as Map?)?['Tmdb']?.toString();
          if (tmdb == widget.tmdbId.toString()) {
            match = it;
            break;
          }
        }
      }
      match ??= list.isNotEmpty ? list.first : null;
      if (match == null) {
        if (mounted) setState(() => _error = 'Not in your library yet.');
        return;
      }
      final item = AggregatedItem(
        id: match['Id']?.toString() ?? '',
        serverId: client.baseUrl,
        rawData: match.cast<String, dynamic>(),
      );
      // Ask which version to play when there's a choice — more than one playable version, or a copy
      // still downloading — reusing the shared chooser (same as the detail Play). One version and nothing
      // downloading → play straight away.
      final sources = item.mediaSources;
      final tmdbId = widget.tmdbId > 0 ? widget.tmdbId : null;
      String? chosenSourceId;
      var needChooser = sources.length > 1;
      if (!needChooser && tmdbId != null) {
        needChooser = (await DownloadsService().getInFlightVersions(tmdbId)).isNotEmpty;
        if (!mounted) return;
      }
      if (needChooser) {
        chosenSourceId = await VersionChooser.show(
          context,
          playable: sources,
          tmdbId: tmdbId,
          selectedId: sources.isNotEmpty ? sources.first['Id']?.toString() : null,
          title: widget.title.isNotEmpty ? widget.title : rel.title,
        );
        if (!mounted || chosenSourceId == null) return; // cancelled
      }
      await GetIt.instance<PlaybackManager>()
          .playItems([item], mediaSourceId: chosenSourceId);
      if (mounted) Navigator.of(context).maybePop(); // close the picker, then show the player
      router.push(Destinations.videoPlayer);
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not start playback: $e');
    }
  }

  void _cycleCat() {
    setState(() => _catIdx = (_catIdx + 1) % _cats.length);
    _savePrefs();
  }

  void _toggleDir() {
    setState(() => _dir = _dir == 'desc' ? 'asc' : 'desc');
    _savePrefs();
  }

  void _pickQuality(String q) {
    setState(() => _quality = q);
    _savePrefs();
  }

  List<String> get _qualities {
    final set = _releases.map((r) => r.quality).where((q) => q.isNotEmpty).toSet().toList();
    set.sort((a, b) => _qrank(b) - _qrank(a));
    return ['All', ...set];
  }

  List<TorrentRelease> get _visible {
    var list = List<TorrentRelease>.of(_releases);
    final quals = _qualities;
    if (_quality != 'All' && quals.contains(_quality)) {
      list = list.where((r) => r.quality == _quality).toList();
    }
    final q = _normSearch(_search).trim();
    if (q.isNotEmpty) {
      final tokens = q.split(RegExp(r'\s+')).where((t) => t.isNotEmpty);
      list = list.where((r) {
        final h = _normSearch(r.title);
        return tokens.every(h.contains);
      }).toList();
    }
    final val = _cats[_catIdx].val;
    list.sort((a, b) =>
        _dir == 'desc' ? val(b).compareTo(val(a)) : val(a).compareTo(val(b)));
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final mq = MediaQuery.of(context);
    final width = (820.0).clamp(0.0, mq.size.width * 0.94);
    final height = (mq.size.height * 0.84)
        .clamp(0.0, mq.size.height - mq.viewInsets.bottom - 24);

    return Material(
      type: MaterialType.transparency,
      child: Stack(
        children: [
          // Blurred, dimmed scrim — tap to close (mirrors the TV .scrim + backdrop-filter).
          Positioned.fill(
            child: GestureDetector(
              onTap: () => Navigator.of(context).maybePop(),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                child: Container(color: cs.scrim.withValues(alpha: 0.6)),
              ),
            ),
          ),
          Center(
            child: SizedBox(
              width: width.toDouble(),
              height: height.toDouble(),
              child: _surface(cs),
            ),
          ),
        ],
      ),
    );
  }

  Widget _surface(ColorScheme cs) {
    final ink = cs.onSurface;
    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 30, sigmaY: 30),
        child: Container(
          padding: const EdgeInsets.fromLTRB(26, 22, 26, 14),
          decoration: BoxDecoration(
            color: cs.surface.withValues(alpha: 0.92),
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: ink.withValues(alpha: 0.12)),
            boxShadow: const [
              BoxShadow(color: Color(0x80000000), blurRadius: 29, offset: Offset(0, 6)),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _header(cs),
              const SizedBox(height: 14),
              _searchBox(cs),
              const SizedBox(height: 10),
              _filters(cs),
              const SizedBox(height: 10),
              Expanded(child: _body(cs)),
              const SizedBox(height: 12),
              Center(child: _pill(cs, 'Close', () => Navigator.of(context).maybePop())),
            ],
          ),
        ),
      ),
    );
  }

  // The best quality present across all fetched releases (for the header badge), or null if unknown.
  String? get _maxQuality {
    String? best;
    for (final r in _releases) {
      if (r.quality.isEmpty) continue;
      if (best == null || _qrank(r.quality) > _qrank(best)) best = r.quality;
    }
    return best;
  }

  Widget _ratingPill(ColorScheme cs) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.star, size: 16, color: AppColors.orange500),
          const SizedBox(width: 3),
          Text(widget.rating!.toStringAsFixed(1),
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: cs.onSurface)),
        ],
      );

  Widget _header(ColorScheme cs) {
    final ink = cs.onSurface;
    final vis = _visible.length;
    final total = _releases.length;
    final results = total == 0
        ? ''
        : ' · $vis${vis != total ? ' of $total' : ''} results';
    final progressText =
        _searching && _progTotal != null ? '${_progDone ?? 0}/$_progTotal' : null;
    return Row(
      children: [
        Text('Pick a Torrent',
            style: TextStyle(fontSize: 21, fontWeight: FontWeight.w700, color: ink)),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            '${widget.title}$results',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 13, color: ink.withValues(alpha: 0.5)),
          ),
        ),
        if (progressText != null) ...[
          const SizedBox(width: 10),
          Text(progressText,
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: ink.withValues(alpha: 0.6),
                  fontFeatures: const [FontFeature.tabularFigures()])),
        ],
        // Movie rating + the best quality available, sitting between the "results" text and Refresh.
        if (widget.rating != null && widget.rating! > 0) ...[
          const SizedBox(width: 12),
          _ratingPill(cs),
        ],
        if (_maxQuality != null) ...[
          const SizedBox(width: 10),
          QualityBadge(resolution: _maxQuality!),
        ],
        const SizedBox(width: 10),
        // Circular icon that expands into a labeled pill on hover/focus (the TV ActionButton).
        ActionPillButton(
          height: 40,
          iconBuilder: _searching
              ? (size, color) => _Spinner(
                  color: color,
                  size: size,
                  path: PickerChromeIconPaths.refresh,
                  viewBox: PickerChromeIconPaths.viewBox)
              : (size, color) => DetailGlyph(PickerChromeIconPaths.refresh,
                  size: size, color: color, viewBox: PickerChromeIconPaths.viewBox),
          label: 'Refresh',
          onPressed: _searching ? () {} : _startSearch,
        ),
        const SizedBox(width: 8),
        _circleBtn(
          cs,
          size: 39,
          onTap: () => Navigator.of(context).maybePop(),
          child: DetailGlyph(PickerChromeIconPaths.close,
              size: 20,
              color: ink.withValues(alpha: 0.8),
              viewBox: PickerChromeIconPaths.viewBox),
          tooltip: 'Close',
        ),
      ],
    );
  }

  Widget _searchBox(ColorScheme cs) {
    // The app's standard library search box (rounded, filled, clear button, focus border) — not a
    // bespoke field — so the picker matches every other search surface in the app.
    return LocalSearchField(
      controller: _searchCtl,
      focusNode: _searchFocus,
      hint: 'Search the list — e.g. season 2, complete, 1080p, S02E05',
      onChanged: (v) => setState(() => _search = v),
    );
  }

  Widget _filters(ColorScheme cs) {
    final ink = cs.onSurface;
    Widget label(String t) => Padding(
          padding: const EdgeInsets.only(right: 8),
          child: Text(t.toUpperCase(),
              style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                  color: ink.withValues(alpha: 0.4))),
        );
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      runSpacing: 6,
      children: [
        label('Sort by'),
        _chip(cs, _cats[_catIdx].label, active: false, onTap: _cycleCat),
        _chip(cs,
            null,
            active: false,
            onTap: _toggleDir,
            iconPath: _dir == 'desc' ? PickerChromeIconPaths.down : PickerChromeIconPaths.up),
        const SizedBox(width: 16),
        label('Quality'),
        for (final q in _qualities)
          _chip(cs, q, active: q == _quality, onTap: () => _pickQuality(q)),
      ],
    );
  }

  Widget _body(ColorScheme cs) {
    final ink = cs.onSurface;
    final vis = _visible;
    if (_searching && vis.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _Spinner(
                color: cs.primary,
                size: 40,
                path: PickerChromeIconPaths.refresh,
                viewBox: PickerChromeIconPaths.viewBox),
            const SizedBox(height: 16),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Fetching data',
                    style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: ink.withValues(alpha: 0.8))),
                _BlinkingDots(color: ink.withValues(alpha: 0.8)),
              ],
            ),
          ],
        ),
      );
    }
    if (_error != null && vis.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Text(_error!,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, color: Color(0xFFFF8F8F))),
        ),
      );
    }
    if (vis.isEmpty) {
      final t = widget.year != null ? '${widget.title} (${widget.year})' : widget.title;
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Text(
            _releases.isEmpty
                ? 'No matching torrents found for $t.'
                : 'No results match your filter — clear the search box or Quality filter above.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: ink.withValues(alpha: 0.6)),
          ),
        ),
      );
    }
    // Movies can always be played from a finished pick — the picker resolves the library item and plays
    // it itself (the host doesn't need to wire onPlay). TV packs don't map to one playable item.
    final canPlay = widget.mediaType != 'tv';
    return ListView.builder(
      padding: EdgeInsets.zero,
      itemCount: vis.length,
      itemBuilder: (_, i) {
        final r = vis[i];
        return _TorrentRow(
          cs: cs,
          rel: r,
          // Fall back to the remembered 'completed' state so a reopen paints Play/Delete immediately.
          dl: _dl[_keyOf(r)] ?? _statusMemo[_keyOf(r)],
          loaded: _dlLoaded,
          canPlay: canPlay,
          onGrab: () => _onGrab(r),
          onCancel: () => _onCancel(r),
          onDelete: () => _onDelete(r),
          onPlay: () => _playRelease(r),
        );
      },
    );
  }

  // ---- small shared chrome ----

  Widget _circleBtn(ColorScheme cs,
      {required double size, VoidCallback? onTap, required Widget child, String? tooltip}) {
    final ink = cs.onSurface;
    final btn = Material(
      color: ink.withValues(alpha: 0.08),
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        focusColor: cs.primary.withValues(alpha: 0.24),
        hoverColor: ink.withValues(alpha: 0.14),
        child: SizedBox(width: size, height: size, child: Center(child: child)),
      ),
    );
    return tooltip != null ? Tooltip(message: tooltip, child: btn) : btn;
  }

  Widget _chip(ColorScheme cs, String? text,
      {required bool active, required VoidCallback onTap, String? iconPath}) {
    final ink = cs.onSurface;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Material(
        color: active ? cs.primary : ink.withValues(alpha: 0.08),
        shape: StadiumBorder(
            side: BorderSide(
                color: active ? Colors.transparent : ink.withValues(alpha: 0.12))),
        child: InkWell(
          onTap: onTap,
          customBorder: const StadiumBorder(),
          focusColor: cs.primary.withValues(alpha: 0.24),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
            child: iconPath != null
                ? DetailGlyph(iconPath,
                    size: 15,
                    color: active ? Colors.white : ink.withValues(alpha: 0.9),
                    viewBox: PickerChromeIconPaths.viewBox)
                : Text(text ?? '',
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: active ? Colors.white : ink.withValues(alpha: 0.9))),
          ),
        ),
      ),
    );
  }

  Widget _pill(ColorScheme cs, String text, VoidCallback onTap) {
    final ink = cs.onSurface;
    return Material(
      color: ink.withValues(alpha: 0.08),
      shape: StadiumBorder(side: BorderSide(color: ink.withValues(alpha: 0.12))),
      child: InkWell(
        onTap: onTap,
        customBorder: const StadiumBorder(),
        focusColor: cs.primary.withValues(alpha: 0.24),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 9),
          child: Text(text,
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: ink)),
        ),
      ),
    );
  }
}

// ---- row -----------------------------------------------------------------------------------------

class _TorrentRow extends StatelessWidget {
  final ColorScheme cs;
  final TorrentRelease rel;
  final _Dl? dl;
  final bool loaded;
  final bool canPlay;
  final VoidCallback onGrab;
  final VoidCallback onCancel;
  final VoidCallback onDelete;
  final VoidCallback onPlay;

  const _TorrentRow({
    required this.cs,
    required this.rel,
    required this.dl,
    required this.loaded,
    required this.canPlay,
    required this.onGrab,
    required this.onCancel,
    required this.onDelete,
    required this.onPlay,
  });

  @override
  Widget build(BuildContext context) {
    final ink = cs.onSurface;
    final status = dl?.status;
    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
      decoration: BoxDecoration(
        color: ink.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: ink.withValues(alpha: 0.06)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_cleanTitle(rel.title),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: ink.withValues(alpha: 0.95))),
                const SizedBox(height: 5),
                _meta(ink, status == 'completed'),
              ],
            ),
          ),
          const SizedBox(width: 14),
          SizedBox(
            width: 76,
            child: Text(_fmtSize(rel.size),
                textAlign: TextAlign.right,
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: ink.withValues(alpha: 0.78))),
          ),
          // Half the previous gap; the action is content-sized (not a fixed cell) so when it expands on
          // hover the title (Expanded) gives way and the size slides left — the button never overlaps it.
          const SizedBox(width: 7),
          _action(context),
        ],
      ),
    );
  }

  Widget _meta(Color ink, bool completed) {
    return Row(
      children: [
        // The metallic quality badge (same as the version chooser / catalog), compact for the row.
        rel.quality.isEmpty
            ? _mchip('?', ink.withValues(alpha: 0.06), ink.withValues(alpha: 0.5))
            : QualityBadge(resolution: rel.quality, compact: true),
        const SizedBox(width: 8),
        _mchip('${rel.seeders} seeds', const Color(0xFF34C759).withValues(alpha: 0.18),
            const Color(0xFF5FD97E),
            leading: const DetailGlyph(PickerChromeIconPaths.seed,
                size: 13,
                color: Color(0xFF5FD97E),
                viewBox: PickerChromeIconPaths.viewBox)),
        if (completed) ...[
          const SizedBox(width: 8),
          _mchip('In Library', const Color(0xFF34C759).withValues(alpha: 0.18),
              const Color(0xFF5FD97E),
              bold: true),
        ],
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            rel.indexer.replaceAll(' (Prowlarr)', ''),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11, color: ink.withValues(alpha: 0.4)),
          ),
        ),
      ],
    );
  }

  Widget _mchip(String text, Color bg, Color fg, {Widget? leading, bool bold = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (leading != null) ...[leading, const SizedBox(width: 3)],
          Text(text,
              style: TextStyle(
                  fontSize: 11,
                  fontWeight: bold ? FontWeight.w700 : FontWeight.w600,
                  color: fg)),
        ],
      ),
    );
  }

  // Morph smoothly between action states (Download → "Starting…" circle → Cancel pill → Play/Delete):
  // AnimatedSwitcher cross-fades the content while AnimatedSize animates the box from the 46px circle to
  // the wider pill, so the shape/width change eases instead of snapping. Keyed by the VISUAL state so a
  // live progress update (same 'downloading' key) just repaints the gradient — no re-transition, no jitter.
  Widget _action(BuildContext context) {
    return AnimatedSize(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeInOutCubic,
      alignment: Alignment.centerRight,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 220),
        switchInCurve: Curves.easeOut,
        switchOutCurve: Curves.easeIn,
        // Right-align the stacked outgoing/incoming children so the box grows leftward from the fixed
        // right edge of the row (default is centre, which would make it jump).
        layoutBuilder: (current, previous) => Stack(
          alignment: Alignment.centerRight,
          children: [...previous, if (current != null) current],
        ),
        transitionBuilder: (child, anim) => FadeTransition(opacity: anim, child: child),
        child: KeyedSubtree(key: ValueKey(_actionStateKey()), child: _actionInner(context)),
      ),
    );
  }

  // Stable per-visual-state key for the AnimatedSwitcher above (progress % intentionally excluded so a
  // poll within 'downloading' doesn't retrigger the transition).
  String _actionStateKey() {
    final status = dl?.status;
    if (!loaded && status == null) return 'placeholder';
    if (status == 'downloading') return 'downloading';
    if (status == 'completed') {
      final showPlay = canPlay && (dl?.imported ?? false);
      final showDelete = dl?.inClient ?? false;
      if (showPlay || showDelete) return 'done';
    }
    if (status == 'sending') return 'sending';
    if (status == 'deleting') return 'deleting';
    return status == 'failed' ? 'retry' : 'download';
  }

  Widget _actionInner(BuildContext context) {
    final ink = cs.onSurface;
    final status = dl?.status;
    final pct = (((dl?.progress ?? 0) * 100).round()).clamp(0, 100);

    // Until status is authoritative (backend-embedded for preset/cached, else the first poll) a row with
    // no known status shows a reserved-width placeholder — NOT Download — so it never flashes the wrong
    // button before resolving. Matches the TV app's SelectTorrentPopup. Downloaded rows don't hit this:
    // their status is embedded (frame 1) or remembered in _statusMemo from a prior open.
    if (!loaded && status == null) {
      return const SizedBox(width: 46, height: 46);
    }
    if (status == 'downloading') {
      final frac = (pct / 100).clamp(0.0, 1.0);
      return _progressPill(
        onTap: onCancel,
        gradient: LinearGradient(
          colors: [cs.primary, cs.primary, ink.withValues(alpha: 0.12), ink.withValues(alpha: 0.12)],
          stops: [0.0, frac, frac, 1.0],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const DetailGlyph(DetailIconPaths.cancelRequest, size: 18, color: Colors.white),
            const SizedBox(width: 7),
            Text('Cancel · $pct%',
                style: const TextStyle(
                    fontSize: 13, fontWeight: FontWeight.w700, color: Colors.white)),
          ],
        ),
      );
    }
    if (status == 'completed') {
      // Play only once the *arr imported the file into the library (dl.imported) — only then can the
      // player open it. Delete ONLY when this release's own torrent is actually live in qBit
      // (dl.inClient) — so a title/library match that merely makes the movie "available" can't put a
      // Delete on a release you never downloaded. If it's neither playable nor a real torrent, drop to
      // the Download button below so the row can still grab it.
      final showPlay = canPlay && (dl?.imported ?? false);
      final showDelete = dl?.inClient ?? false;
      if (showPlay || showDelete) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (showPlay) ...[
              ActionPillButton(
                iconBuilder: (s, c) => DetailGlyph(DetailIconPaths.play, size: s, color: c),
                label: 'Play',
                onPressed: onPlay,
              ),
              if (showDelete) const SizedBox(width: 8),
            ],
            if (showDelete)
              ActionPillButton(
                iconBuilder: (s, c) => DetailGlyph(DetailIconPaths.delete, size: s, color: c),
                label: 'Delete',
                onPressed: onDelete,
              ),
          ],
        );
      }
      // Completed in the registry but no live torrent and not playable → treat as grabbable again.
    }
    if (status == 'sending') {
      // Just-clicked Download → loop the download arrow flowing down into its tray until the grab lands
      // (then the row flips to the Cancel+progress pill). Replaces the old wobbly rotating spinner.
      return _circleChild(context, _DownloadingGlyph(color: ink, size: 24), null, 'Starting…');
    }
    if (status == 'deleting') {
      return _circleChild(context, _Spinner(color: ink, size: 24), null, 'Removing…');
    }
    return ActionPillButton(
      iconBuilder: (s, c) => DetailGlyph(DetailIconPaths.download, size: s, color: c),
      label: status == 'failed' ? 'Retry' : 'Download',
      onPressed: onGrab,
    );
  }

  Widget _circleChild(BuildContext ctx, Widget child, VoidCallback? onTap, String tip) {
    final ink = cs.onSurface;
    return Tooltip(
      message: tip,
      child: Material(
        color: ink.withValues(alpha: 0.08),
        shape: const CircleBorder(),
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          focusColor: cs.primary.withValues(alpha: 0.24),
          hoverColor: ink.withValues(alpha: 0.14),
          child: SizedBox(width: 46, height: 46, child: Center(child: child)),
        ),
      ),
    );
  }

  Widget _progressPill(
      {required VoidCallback onTap, required Widget child, Gradient? gradient}) {
    // Fully-rounded pill (radius = height/2) — matches the circular action buttons it morphs from/to,
    // instead of the old rounded-rectangle look.
    final radius = BorderRadius.circular(23);
    return InkWell(
      onTap: onTap,
      borderRadius: radius,
      child: Container(
        constraints: const BoxConstraints(minWidth: 132),
        height: 46,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        decoration: BoxDecoration(
          gradient: gradient,
          borderRadius: radius,
        ),
        child: child,
      ),
    );
  }
}

// ---- tiny animation widgets ----------------------------------------------------------------------

class _Spinner extends StatefulWidget {
  final Color color;
  final double size;
  // The glyph that spins. Defaults to the TV `restart` icon (row "sending" state); the
  // header Refresh + "Fetching data" overlay pass the TV `refresh` two-arrows glyph,
  // matching the TV's `css.spinning` on each respective icon.
  final String path;
  final String? viewBox;
  const _Spinner(
      {required this.color,
      required this.size,
      this.path = DetailIconPaths.restart,
      this.viewBox});

  @override
  State<_Spinner> createState() => _SpinnerState();
}

class _SpinnerState extends State<_Spinner> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 850))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RotationTransition(
        turns: _c,
        child: DetailGlyph(widget.path,
            size: widget.size, color: widget.color, viewBox: widget.viewBox),
      );
}

// The app's canonical download glyph (DetailIconPaths.download) is TWO subpaths — the arrow (top) and the
// tray / open box (bottom). Split here so the animation moves ONLY the arrow while the tray stays put.
const String _dlArrowPath = 'M480-320 280-520l56-58 104 104v-326h80v326l104-104 56 58-200 200Z';
const String _dlTrayPath =
    'M240-160q-33 0-56.5-23.5T160-240v-120h80v120h480v-120h80v120q0 33-23.5 56.5T800-160H240Z';

// The "grab is being submitted" indicator: the download arrow repeatedly flows DOWN into the static tray,
// looping until the grab lands (then the row flips to the Cancel+progress pill). Uses the app's own
// download glyph (arrow + tray), animating the arrow only.
class _DownloadingGlyph extends StatefulWidget {
  final Color color;
  final double size;
  const _DownloadingGlyph({required this.color, required this.size});

  @override
  State<_DownloadingGlyph> createState() => _DownloadingGlyphState();
}

class _DownloadingGlyphState extends State<_DownloadingGlyph>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1000))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
        width: widget.size,
        height: widget.size,
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            // Static tray (the open box) + the arrow sliding down into it on a loop: fades in up top,
            // descends, fades out as it meets the tray — the download glyph's OWN arrow, tray held stable.
            final t = _c.value;
            final travel = Curves.easeIn.transform(t);
            final dy = (-0.16 + 0.40 * travel) * widget.size;
            final a = t < 0.14 ? t / 0.14 : (t > 0.72 ? (1 - t) / 0.28 : 1.0);
            return Stack(
              alignment: Alignment.center,
              children: [
                DetailGlyph(_dlTrayPath, size: widget.size, color: widget.color), // tray — never moves
                Opacity(
                  opacity: a.clamp(0.0, 1.0),
                  child: Transform.translate(
                    offset: Offset(0, dy),
                    child: DetailGlyph(_dlArrowPath, size: widget.size, color: widget.color),
                  ),
                ),
              ],
            );
          },
        ),
      );
}

class _BlinkingDots extends StatefulWidget {
  final Color color;
  const _BlinkingDots({required this.color});

  @override
  State<_BlinkingDots> createState() => _BlinkingDotsState();
}

class _BlinkingDotsState extends State<_BlinkingDots> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1300))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  double _op(int i) {
    final v = ((_c.value + i * 0.22) % 1.0);
    final o = v < 0.5 ? 0.2 + 1.6 * v : 1.0 - 1.6 * (v - 0.5);
    return o.clamp(0.2, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (_, _) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < 3; i++)
            Opacity(
              opacity: _op(i),
              child: Text('.',
                  style: TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w600, color: widget.color)),
            ),
        ],
      ),
    );
  }
}
