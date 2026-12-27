import 'package:flutter/material.dart';

import '../../util/download_utils.dart';

// Shiny metallic quality badge for a version row: gold 4K, silver 1080p/1440p, copper 720p, blue for the
// rest — all the same glossy, transparent-background look. Rendered as a vector gradient (no raster
// assets) so it scales crisply and carries no background. Used at the right edge of each version row.
class _Tier {
  final String label;
  final List<Color> gradient; // diagonal metallic stops (light → mid → dark)
  final Color text;
  final Color edge;
  const _Tier(this.label, this.gradient, this.text, this.edge);
}

// Metallic palettes (diagonal light → mid → dark). Shared const lists so each tier can reuse them.
const List<Color> _goldG = [Color(0xFFFFF4C2), Color(0xFFEBC55A), Color(0xFFB07D12)];
const List<Color> _silverG = [Color(0xFFFDFEFF), Color(0xFFC9CFD8), Color(0xFF878E99)];
const List<Color> _copperG = [Color(0xFFF8D7BC), Color(0xFFC97E4C), Color(0xFF7C4326)];
const List<Color> _blueG = [Color(0xFFCDE7FF), Color(0xFF4C8FE0), Color(0xFF1C3C7A)];
const Color _silverText = Color(0xFF2B2F36), _silverEdge = Color(0xFFFFFFFF);

_Tier _tierFor(String? resolution) {
  final r = (resolution ?? '').toLowerCase().trim();
  if (r == '8k') return const _Tier('8K', _goldG, Color(0xFF4A3600), Color(0xFFFFE9A8));
  if (r == '4k' || r == '2160p' || r == 'uhd') {
    return const _Tier('4K', _goldG, Color(0xFF4A3600), Color(0xFFFFE9A8));
  }
  // Interlaced variants (1080i/720i …) share the progressive tier's colour.
  if (r == '1440p' || r == '1440i' || r == '2k') {
    return const _Tier('1440p', _silverG, _silverText, _silverEdge);
  }
  if (r == '1080p' || r == '1080i' || r == 'fhd') {
    return const _Tier('1080p', _silverG, _silverText, _silverEdge);
  }
  if (r == '720p' || r == '720i' || r == 'hd') {
    return const _Tier('720p', _copperG, Color(0xFF3A1E0E), Color(0xFFF3C9A8));
  }
  // Everything else (480p/SD/unknown): blue, labelled with whatever we have.
  final label = r.isEmpty ? 'SD' : (resolution ?? 'SD').toUpperCase();
  return _Tier(label, _blueG, const Color(0xFFFFFFFF), const Color(0xFFBFE0FF));
}

// True when a label is a video resolution (4K/1080p/720i/SD …) — lets the detail screens render a
// resolution among their technical badges as the metallic QualityBadge instead of a plain spec chip.
bool isResolutionBadge(String label) {
  final r = label.toLowerCase().trim();
  if (RegExp(r'^\d{3,4}[pi]?$').hasMatch(r)) return true; // 480/720/1080/1440/2160 (+ optional p/i)
  return r == '4k' || r == '8k' || r == '2k' || r == 'uhd' || r == 'fhd' || r == 'hd' || r == 'sd';
}

class QualityBadge extends StatelessWidget {
  final String? resolution;
  // Compact: an auto-width, ~22px-tall pill that sits inline among other chips (picker rows, the detail
  // technical strip) — same metallic look, scaled down. Non-compact is the fixed 54×30 version-row tile.
  final bool compact;
  const QualityBadge({super.key, required this.resolution, this.compact = false});

  @override
  Widget build(BuildContext context) {
    final t = _tierFor(resolution);
    if (compact) return _buildCompact(t);
    final fontSize = t.label.length >= 5 ? 11.0 : (t.label.length >= 4 ? 12.0 : 14.0);
    return Container(
      width: 54,
      height: 30,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: t.gradient,
        ),
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: t.edge.withValues(alpha: 0.85), width: 1),
        boxShadow: const [
          BoxShadow(color: Color(0x59000000), blurRadius: 4, offset: Offset(0, 1)),
        ],
      ),
      child: Stack(
        children: [
          // Glossy sheen across the top half — the "shiny metal" highlight.
          Positioned(
            left: 2,
            right: 2,
            top: 2,
            child: Container(
              height: 11,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(5),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.white.withValues(alpha: 0.55),
                    Colors.white.withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ),
          Center(
            child: Text(
              t.label,
              style: TextStyle(
                fontSize: fontSize,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.3,
                color: t.text,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Inline pill: auto-width, ~22px tall, slim sheen — the same metallic tiers scaled for a chip row.
  Widget _buildCompact(_Tier t) {
    final fontSize = t.label.length >= 5 ? 9.5 : (t.label.length >= 4 ? 10.5 : 11.5);
    return Container(
      height: 22,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: t.gradient,
        ),
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: t.edge.withValues(alpha: 0.85), width: 1),
        boxShadow: const [
          BoxShadow(color: Color(0x40000000), blurRadius: 2, offset: Offset(0, 1)),
        ],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Slim top sheen (sized to the text width via the Positioned fill).
          Positioned(
            left: 1,
            right: 1,
            top: 1,
            child: Container(
              height: 7,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(4),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.white.withValues(alpha: 0.5),
                    Colors.white.withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ),
          Text(
            t.label,
            style: TextStyle(
              fontSize: fontSize,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.2,
              color: t.text,
            ),
          ),
        ],
      ),
    );
  }
}

// The right-edge trailing for a version row: the metallic quality badge with the file size beneath it.
class QualityTrailing extends StatelessWidget {
  final String? resolution;
  final int? size;
  const QualityTrailing({super.key, required this.resolution, this.size});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        QualityBadge(resolution: resolution),
        if (size != null && size! > 0)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              formatBytes(size!),
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Colors.white.withValues(alpha: 0.6),
              ),
            ),
          ),
      ],
    );
  }
}
