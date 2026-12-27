import 'package:flutter/material.dart';

// "Ultra HD symbol" style quality badge: the resolution set large on the left with a small two-line
// descriptor on the right ("4K ULTRA HD", "1080 FULL HD", "720 HD READY"), inside a glossy metallic
// rounded badge — gold for 4K, silver for 1080p/1440p, bronze for 720p. Recreated as a vector (no raster
// asset) so it scales crisply. Trial widget wired only into the 1TamilMV catalog for now.
class _UhdTier {
  final String big; // large left label
  final String top; // small descriptor line 1
  final String bottom; // small descriptor line 2 (may be empty)
  final List<Color> gradient; // diagonal metallic stops (light → mid → dark)
  final Color text;
  final Color edge;
  const _UhdTier(this.big, this.top, this.bottom, this.gradient, this.text, this.edge);
}

const List<Color> _goldG = [Color(0xFFFFF4C2), Color(0xFFEBC55A), Color(0xFFB07D12)];
const List<Color> _silverG = [Color(0xFFFDFEFF), Color(0xFFC9CFD8), Color(0xFF878E99)];
const List<Color> _bronzeG = [Color(0xFFF8D7BC), Color(0xFFC97E4C), Color(0xFF7C4326)];
const List<Color> _slateG = [Color(0xFFCDD3DC), Color(0xFF8C95A2), Color(0xFF566070)];

const Color _goldText = Color(0xFF4A3600), _goldEdge = Color(0xFFFFE9A8);
const Color _silverText = Color(0xFF2B2F36), _silverEdge = Color(0xFFFFFFFF);
const Color _bronzeText = Color(0xFF3A1E0E), _bronzeEdge = Color(0xFFF3C9A8);
const Color _slateText = Color(0xFF1E2430), _slateEdge = Color(0xFFDCE2EA);

_UhdTier _tierFor(String? resolution) {
  final r = (resolution ?? '').toLowerCase().trim();
  if (r == '8k') return const _UhdTier('8K', 'ULTRA', 'HD', _goldG, _goldText, _goldEdge);
  if (r == '4k' || r == '2160p' || r == '2160i' || r == 'uhd') {
    return const _UhdTier('4K', 'ULTRA', 'HD', _goldG, _goldText, _goldEdge);
  }
  if (r == '1440p' || r == '1440i' || r == '2k') {
    return const _UhdTier('1440', 'QUAD', 'HD', _silverG, _silverText, _silverEdge);
  }
  if (r == '1080p' || r == '1080i' || r == 'fhd') {
    return const _UhdTier('1080', 'FULL', 'HD', _silverG, _silverText, _silverEdge);
  }
  if (r == '720p' || r == '720i' || r == 'hd') {
    return const _UhdTier('720', 'HD', 'READY', _bronzeG, _bronzeText, _bronzeEdge);
  }
  if (r == '480p' || r == '480i' || r == 'sd' || r.isEmpty) {
    return const _UhdTier('480', 'SD', '', _slateG, _slateText, _slateEdge);
  }
  // Unknown token: show it as the big label with no descriptor.
  return _UhdTier((resolution ?? '').toUpperCase(), '', '', _slateG, _slateText, _slateEdge);
}

class UhdQualityBadge extends StatelessWidget {
  final String? resolution;
  // Scales the whole badge; 1.0 ≈ 28px tall (poster corner). Use smaller for inline chip rows later.
  final double scale;
  const UhdQualityBadge({super.key, required this.resolution, this.scale = 1.0});

  @override
  Widget build(BuildContext context) {
    final t = _tierFor(resolution);
    final hasSub = t.top.isNotEmpty;
    final double h = 28 * scale;
    final double bigSize = (t.big.length >= 4 ? 13.0 : 15.0) * scale;
    final double subSize = 6.5 * scale;

    return Container(
      height: h,
      padding: EdgeInsets.symmetric(horizontal: 7 * scale),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: t.gradient,
        ),
        borderRadius: BorderRadius.circular(6 * scale),
        border: Border.all(color: t.edge.withValues(alpha: 0.85), width: 1),
        boxShadow: [
          BoxShadow(
              color: const Color(0x59000000), blurRadius: 4 * scale, offset: Offset(0, scale)),
        ],
      ),
      child: Stack(
        children: [
          // Glossy top sheen — the "shiny metal" highlight.
          Positioned(
            left: 2 * scale,
            right: 2 * scale,
            top: 2 * scale,
            child: Container(
              height: h * 0.34,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(5 * scale),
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
          Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Text(
                  t.big,
                  style: TextStyle(
                    fontSize: bigSize,
                    fontWeight: FontWeight.w900,
                    height: 1.0,
                    letterSpacing: -0.3,
                    color: t.text,
                  ),
                ),
                if (hasSub) ...[
                  SizedBox(width: 4 * scale),
                  // Thin divider between the resolution and the descriptor (the UHD-symbol look).
                  Container(
                    width: 1,
                    height: h * 0.52,
                    color: t.text.withValues(alpha: 0.35),
                  ),
                  SizedBox(width: 4 * scale),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        t.top,
                        style: TextStyle(
                          fontSize: subSize,
                          fontWeight: FontWeight.w800,
                          height: 1.05,
                          letterSpacing: 0.4,
                          color: t.text,
                        ),
                      ),
                      if (t.bottom.isNotEmpty)
                        Text(
                          t.bottom,
                          style: TextStyle(
                            fontSize: subSize,
                            fontWeight: FontWeight.w800,
                            height: 1.05,
                            letterSpacing: 0.4,
                            color: t.text,
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
