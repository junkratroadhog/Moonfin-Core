import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:server_core/server_core.dart';

import '../../data/services/picker/downloads_service.dart';
import '../../l10n/app_localizations.dart';
import '../../util/download_utils.dart';
import 'action_pill_button.dart';
import 'quality_badge.dart';
import 'track_selector_dialog.dart';

// Shared "choose a version to play" popup, used by EVERY Play entry point (detail, library, downloads).
// It merges a title's playable Jellyfin versions (selectable rows) with any copies still downloading
// (greyed, non-selectable rows carrying live progress — polled from GET /versions/:tmdbId). Reuses the
// player dialog shell + TrackRow/TrackOption styling so it looks and behaves like the track pickers.
//
// Returns the chosen playable media-source Id, or null if cancelled / nothing picked.
class VersionChooser {
  VersionChooser._();

  static Future<String?> show(
    BuildContext context, {
    required List<Map<String, dynamic>> playable,
    int? tmdbId,
    String? selectedId,
    String? title,
  }) {
    // Wider than the track pickers (version rows carry size/codec/audio detail), and responsive: ~double
    // the default on desktop, but never more than ~90% of the viewport so it never overflows on a phone.
    final screenW = MediaQuery.of(context).size.width;
    final maxW = (screenW >= 900 ? 880.0 : screenW * 0.9).clamp(320.0, 880.0).toDouble();
    return showStyledPlayerDialog<String>(
      context,
      title: AppLocalizations.of(context).selectVersion,
      showCancel: false, // the body supplies its own centered Cancel button (ActionPillButton)
      maxWidth: maxW,
      builder: (ctx) => _VersionChooserBody(
        playable: playable,
        tmdbId: tmdbId,
        selectedId: selectedId,
        title: title,
      ),
    );
  }
}

class _VersionChooserBody extends StatefulWidget {
  final List<Map<String, dynamic>> playable;
  final int? tmdbId;
  final String? selectedId;
  final String? title;

  const _VersionChooserBody({
    required this.playable,
    this.tmdbId,
    this.selectedId,
    this.title,
  });

  @override
  State<_VersionChooserBody> createState() => _VersionChooserBodyState();
}

// A copy that finished downloading but isn't a playable Jellyfin version yet (the scraper is hardlinking
// + merging it). Shown as a greyed "Finalizing…" row so it doesn't just vanish, until it lands as Available.
class _Finalizing {
  final InFlightVersion v;
  final DateTime since;
  final int basePlayableCount; // # of playable versions when it entered finalizing → grew ⇒ it landed
  _Finalizing(this.v, this.since, this.basePlayableCount);
}

class _VersionChooserBodyState extends State<_VersionChooserBody> {
  final _service = DownloadsService();
  late List<Map<String, dynamic>> _playable = widget.playable;
  List<InFlightVersion> _downloading = const [];
  final Map<String, _Finalizing> _finalizing = {}; // hash → transitional entry
  Set<String> _prevDownloadingHashes = {};
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    if (widget.tmdbId != null) {
      _refresh();
      // 2.5s cadence (same as the downloads popup): re-polls BOTH the downloading set AND the playable
      // Jellyfin versions, so a copy that finishes while the popup is open promotes into Available live.
      _poll = Timer.periodic(const Duration(milliseconds: 2500), (_) => _refresh());
    }
  }

  Future<void> _refresh() async {
    final results = await Future.wait([
      _service.getInFlightVersions(widget.tmdbId!),
      _fetchPlayable(),
    ]);
    if (!mounted) return;
    final dl = results[0] as List<InFlightVersion>;
    final fetched = results[1] as List<Map<String, dynamic>>?;
    final nextPlayable = (fetched != null && fetched.isNotEmpty) ? fetched : _playable;

    // A hash that was downloading last tick but is gone now has finished → hold it as "Finalizing" until
    // it shows up as a playable version (playable count grows) or a safety timeout elapses.
    final nowHashes = dl.map((e) => e.hash).toSet();
    final lastByHash = {for (final v in _downloading) v.hash: v};
    for (final h in _prevDownloadingHashes) {
      if (!nowHashes.contains(h) && !_finalizing.containsKey(h) && lastByHash[h] != null) {
        _finalizing[h] = _Finalizing(lastByHash[h]!, DateTime.now(), _playable.length);
      }
    }
    final now = DateTime.now();
    _finalizing.removeWhere((_, f) =>
        nextPlayable.length > f.basePlayableCount || now.difference(f.since).inSeconds > 90);

    setState(() {
      _downloading = dl;
      _playable = nextPlayable;
      _prevDownloadingHashes = nowHashes;
    });
  }

  // Re-fetch the title's current playable Jellyfin versions (the merged item's media sources). Returns
  // null on failure so the caller keeps the last-known list rather than blanking the popup.
  Future<List<Map<String, dynamic>>?> _fetchPlayable() async {
    if (!GetIt.instance.isRegistered<MediaServerClient>()) return null;
    try {
      final client = GetIt.instance<MediaServerClient>();
      final resp = await client.itemsApi.getItems(
        recursive: true,
        includeItemTypes: const ['Movie'],
        searchTerm: (widget.title != null && widget.title!.isNotEmpty) ? widget.title : null,
        fields: 'MediaSources,ProviderIds',
        limit: 25,
      );
      final items = (resp['Items'] as List?)?.whereType<Map>().toList() ?? const [];
      Map? match;
      if (widget.tmdbId != null) {
        for (final it in items) {
          final t = (it['ProviderIds'] as Map?)?['Tmdb']?.toString();
          if (t == widget.tmdbId.toString()) {
            match = it;
            break;
          }
        }
      }
      match ??= items.isNotEmpty ? items.first : null;
      return (match?['MediaSources'] as List?)
          ?.whereType<Map<String, dynamic>>()
          .toList();
    } catch (_) {
      return null;
    }
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final rows = <Widget>[];

    // Available (playable) versions at the TOP, best quality first (then larger size).
    final sortedPlayable = [..._playable]..sort(_comparePlayable);
    final options = buildVersionOptions(context, sortedPlayable);
    for (var i = 0; i < sortedPlayable.length; i++) {
      final id = sortedPlayable[i]['Id']?.toString();
      rows.add(TrackRow(
        key: ValueKey('avail:$id'),
        option: options[i],
        isSelected: id != null && id == widget.selectedId,
        autofocus: (id != null && id == widget.selectedId) ||
            (widget.selectedId == null && i == 0),
        onTap: () => Navigator.pop(context, id),
      ));
    }

    // Finalizing (just-finished, being placed+merged) — between Available and Downloading.
    final finalizing = _finalizing.values.toList()
      ..sort((a, b) => _compareDownloading(a.v, b.v));
    // Downloading versions at the BOTTOM, same quality-then-size order, greyed with live progress.
    final downloading = [..._downloading]..sort(_compareDownloading);

    if ((finalizing.isNotEmpty || downloading.isNotEmpty) && rows.isNotEmpty) {
      rows.add(Padding(
        key: const ValueKey('divider'),
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Divider(height: 1, color: Colors.white.withValues(alpha: 0.08)),
      ));
    }

    for (final f in finalizing) {
      final v = f.v;
      rows.add(TrackRow(
        key: ValueKey('fin:${v.hash}'),
        option: TrackOption(
          label: _properDownloadLabel(v.title),
          subtitleMaxLines: 2,
          enabled: false,
          showSelectionMark: false,
          trailing: QualityTrailing(
            resolution: v.resolution ?? _resolutionFromName(v.title),
            size: v.size,
          ),
          subtitleWidget: _versionSubtitle(l10n.finalizingDownload, v.languages),
        ),
        isSelected: false,
        onTap: () {},
      ));
    }

    for (final v in downloading) {
      final pct = (v.progress * 100).clamp(0, 100).round();
      final detail = [
        l10n.seerrDownloading,
        '$pct%',
        if (v.speed > 0) '${formatBytes(v.speed)}/s',
      ].join('  •  ');
      rows.add(TrackRow(
        key: ValueKey('dl:${v.hash}'),
        option: TrackOption(
          label: _properDownloadLabel(v.title), // clean quality/source label, not the raw filename
          subtitleMaxLines: 2,
          enabled: false, // greyed, not selectable until it finishes and imports
          showSelectionMark: false,
          // Quality badge + size at the right edge — stays bright so the quality reads even when greyed.
          trailing: QualityTrailing(
            resolution: v.resolution ?? _resolutionFromName(v.title),
            size: v.size,
          ),
          // Languages as chips with a "+N" overflow (full list on hover), not a crammed comma string.
          subtitleWidget: _versionSubtitle(detail, v.languages),
        ),
        isSelected: false,
        onTap: () {},
      ));
    }

    // Cross-fade only when the SET of rows changes (a download finishing → finalizing → promoting to
    // Available, or a new copy appearing) — NOT on every 2.5s progress tick — so transitions are smooth
    // instead of snapping, and progress updates don't flicker the whole list.
    final structureKey = ValueKey(<String>[
      for (final s in sortedPlayable) 'a${s['Id']}',
      for (final f in finalizing) 'f${f.v.hash}',
      for (final v in downloading) 'd${v.hash}',
    ].join('|'));

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            switchInCurve: Curves.easeOut,
            switchOutCurve: Curves.easeIn,
            child: ListView(
              key: structureKey,
              shrinkWrap: true,
              children: rows,
            ),
          ),
        ),
        const SizedBox(height: 4),
        Container(height: 1, color: Colors.white.withValues(alpha: 0.08)),
        const SizedBox(height: 10),
        // Cancel uses the same action button as Play (ActionPillButton), centered — not the odd
        // radio-circle row the shared dialog draws for its default cancel.
        Center(
          child: ActionPillButton(
            icon: Icons.close_rounded,
            label: AppLocalizations.of(context).cancel,
            onPressed: () => Navigator.pop(context),
          ),
        ),
        const SizedBox(height: 4),
      ],
    );
  }
}

// --- sorting: best quality first, then larger size ---
int _qualityRank(String? res) {
  switch (res) {
    case '4K':
      return 4;
    case '1080p':
      return 3;
    case '720p':
      return 2;
    case '480p':
      return 1;
    default:
      return 0;
  }
}

int _comparePlayable(Map<String, dynamic> a, Map<String, dynamic> b) {
  int rank(Map<String, dynamic> s) {
    final streams = (s['MediaStreams'] as List?)
            ?.whereType<Map<String, dynamic>>()
            .toList() ??
        const <Map<String, dynamic>>[];
    return _qualityRank(_resolutionFromStreams(streams));
  }

  final rd = rank(b) - rank(a); // higher quality first
  if (rd != 0) return rd;
  final sa = (a['Size'] as int?) ?? 0;
  final sb = (b['Size'] as int?) ?? 0;
  return sb.compareTo(sa); // larger first
}

int _compareDownloading(InFlightVersion a, InFlightVersion b) {
  final rd = _qualityRank(_resolutionFromName(b.title)) -
      _qualityRank(_resolutionFromName(a.title));
  if (rd != 0) return rd;
  return b.size.compareTo(a.size);
}

// Build the enriched, selectable rows for a title's playable Jellyfin media sources: resolution / codec /
// HDR badges and a container • size • bitrate • audio-languages detail line. Order matches the input list,
// so the caller can zip each option back to its source. Shared so every Play surface shows the same rows.
List<TrackOption> buildVersionOptions(
  BuildContext context,
  List<Map<String, dynamic>> sources,
) {
  final l10n = AppLocalizations.of(context);
  return sources.asMap().entries.map((entry) {
    final s = entry.value;
    final streams = (s['MediaStreams'] as List?)
            ?.whereType<Map<String, dynamic>>()
            .toList() ??
        const <Map<String, dynamic>>[];
    Map<String, dynamic>? video;
    final audioLangs = <String>{};
    for (final st in streams) {
      final type = st['Type'];
      if (type == 'Video') {
        video ??= st;
      } else if (type == 'Audio') {
        final lang = (st['DisplayLanguage'] ?? st['Language'])?.toString().trim();
        if (lang != null && lang.isNotEmpty) audioLangs.add(lang);
      }
    }
    // Resolution + size live in the right-edge quality badge; the codec (HEVC/H264) pill is dropped as
    // noise. Only an HDR/DV pill remains (it's the one extra thing worth calling out).
    final badges = <String>[];
    final res = _resolutionFromStreams(streams);
    final range = (video?['VideoRangeType'] ?? video?['VideoRange'])?.toString();
    if (range != null && range.trim().isNotEmpty && range.toUpperCase() != 'SDR') {
      badges.add(range.toUpperCase());
    }
    final size = s['Size'] as int?;
    final bitrate = s['Bitrate'] as int?;
    final container = s['Container'] as String?;
    // Languages go in their own chip row (with a "+N" overflow), not crammed into this line.
    final detail = [
      if (container != null && container.isNotEmpty) container.toUpperCase(),
      if (bitrate != null && bitrate > 0)
        '${(bitrate / 1000000).toStringAsFixed(1)} Mbps',
    ].join('  •  ');
    return TrackOption(
      label: s['Name'] as String? ?? l10n.versionNumber(entry.key + 1),
      labelMaxLines: null,
      subtitleMaxLines: 2,
      badges: badges,
      trailing: QualityTrailing(resolution: res, size: size),
      subtitleWidget: _versionSubtitle(detail, audioLangs.toList()),
      showSelectionMark: false, // tap-to-play list — no checkbox/radio
    );
  }).toList();
}

// Subtitle for a version row: a detail line (container • bitrate, or Downloading • % • speed) with a row
// of language chips beneath it. Null when there's nothing to show.
Widget? _versionSubtitle(String detail, List<String> languages) {
  final hasDetail = detail.isNotEmpty;
  if (!hasDetail && languages.isEmpty) return null;
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      if (hasDetail) Text(detail, maxLines: 1, overflow: TextOverflow.ellipsis),
      if (languages.isNotEmpty)
        Padding(padding: const EdgeInsets.only(top: 4), child: LanguageChips(languages)),
    ],
  );
}

// A compact, research-backed way to show many audio languages without clutter: a few name chips inline,
// then a "+N" overflow chip, with the FULL list revealed on hover/long-press (Tooltip). A small audio
// glyph marks the row as spoken languages. We never show a vague "Multi".
class LanguageChips extends StatelessWidget {
  final List<String> languages;
  final int maxInline;
  const LanguageChips(this.languages, {super.key, this.maxInline = 3});

  @override
  Widget build(BuildContext context) {
    if (languages.isEmpty) return const SizedBox.shrink();
    final shown = languages.take(maxInline).toList();
    final extra = languages.length - shown.length;
    return Tooltip(
      message: languages.join(', '),
      waitDuration: const Duration(milliseconds: 300),
      child: Wrap(
        spacing: 4,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Icon(Icons.volume_up_rounded, size: 13, color: Colors.white.withValues(alpha: 0.5)),
          for (final l in shown) _chip(l),
          if (extra > 0) _chip('+$extra', emphasised: true),
        ],
      ),
    );
  }

  Widget _chip(String text, {bool emphasised = false}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: emphasised ? 0.16 : 0.08),
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: Colors.white.withValues(alpha: 0.16), width: 1),
        ),
        child: Text(
          text,
          style: TextStyle(
            fontSize: 11,
            fontWeight: emphasised ? FontWeight.w700 : FontWeight.w500,
            color: Colors.white.withValues(alpha: 0.78),
          ),
        ),
      );
}

// Resolution bucket from a Jellyfin video stream's dimensions (mirrors the detail screen's helper).
String? _resolutionFromStreams(List<Map<String, dynamic>> streams) {
  for (final s in streams) {
    if (s['Type'] != 'Video') continue;
    final w = (s['Width'] as num?)?.toInt() ?? 0;
    final h = (s['Height'] as num?)?.toInt() ?? 0;
    final m = w >= h ? w : h;
    if (m >= 3800) return '4K';
    if (m >= 1900) return '1080p';
    if (m >= 1200) return '720p';
    if (m >= 700) return '480p';
    if (m > 0) return '${h}p';
  }
  return null;
}

// Resolution token from a release/torrent name, for the greyed downloading row's badge.
String? _resolutionFromName(String name) {
  final m = RegExp(r'\b(2160p|1080p|720p|480p|4K|UHD)\b', caseSensitive: false).firstMatch(name);
  if (m == null) return null;
  final t = m.group(0)!.toUpperCase();
  return (t == '2160P' || t == 'UHD' || t == '4K') ? '4K' : t.toLowerCase();
}

// A proper, readable label for a downloading row: the quality + source (e.g. "4K WEB-DL", "1080p WEBRip"),
// instead of the raw torrent filename. Falls back to a cleaned filename when nothing parses.
String _properDownloadLabel(String name) {
  final res = _resolutionFromName(name);
  final src = RegExp(r'\b(BluRay|REMUX|WEB[-.]?DL|WEBRip|HDRip|BRRip|HDTV|DVDRip|CAM|TS)\b',
          caseSensitive: false)
      .firstMatch(name)
      ?.group(0);
  final parts = <String>[
    if (res != null) res,
    if (src != null) src.toUpperCase().replaceAll('.', '-'),
  ];
  return parts.isEmpty ? _cleanName(name) : parts.join(' ');
}

// A tidy, short label for a downloading row from the torrent name (drop release-group/website noise).
String _cleanName(String name) {
  var n = name.replaceAll(RegExp(r'^www\.[^\s-]+\s*-\s*', caseSensitive: false), '');
  n = n.replaceAll(RegExp(r'\.(mkv|mp4|avi|m4v)$', caseSensitive: false), '');
  n = n.replaceAll(RegExp(r'[._]'), ' ').trim();
  return n.length > 60 ? '${n.substring(0, 57)}…' : n;
}
