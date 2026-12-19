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
  if (r == '4k' || r == '2160p' || r == 'uhd') {
    return const _Tier('4K', _goldG, Color(0xFF4A3600), Color(0xFFFFE9A8));
  }
  if (r == '1440p' || r == '2k') return const _Tier('1440p', _silverG, _silverText, _silverEdge);
  if (r == '1080p' || r == 'fhd') return const _Tier('1080p', _silverG, _silverText, _silverEdge);
  if (r == '720p' || r == 'hd') {
    return const _Tier('720p', _copperG, Color(0xFF3A1E0E), Color(0xFFF3C9A8));
  }
  // Everything else (480p/SD/unknown): blue, labelled with whatever we have.
  final label = r.isEmpty ? 'SD' : (resolution ?? 'SD').toUpperCase();
  return _Tier(label, _blueG, const Color(0xFFFFFFFF), const Color(0xFFBFE0FF));
}

class QualityBadge extends StatelessWidget {
  final String? resolution;
  const QualityBadge({super.key, required this.resolution});

  @override
  Widget build(BuildContext context) {
    final t = _tierFor(resolution);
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
