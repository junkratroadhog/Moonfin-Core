import 'package:flutter/material.dart';

// "Ultra HD symbol" style quality badge: the resolution set large on top with a small single-line
// descriptor beneath it ("4K / ULTRA HD", "1080 / FULL HD", "720 / HD"), inside a glossy metallic
// rounded badge — gold for 4K, silver for 1080p/1440p, bronze for 720p. Recreated as a vector (no raster
// asset) so it scales crisply. Trial widget wired only into the 1TamilMV catalog for now.
class _UhdTier {
  final String big; // large top label
  final String sub; // small descriptor line (may be empty)
  final List<Color> gradient; // diagonal metallic stops (light → mid → dark)
  final Color text;
  final Color edge;
  const _UhdTier(this.big, this.sub, this.gradient, this.text, this.edge);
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
  // Match the resolution as a SUBSTRING, not an exact token — so a compound quality string from Radarr/
  // Prowlarr ("WEBDL-2160p", "Bluray-1080p") still resolves to the clean tier instead of showing raw.
  // Order matters: check the highest resolution first. Checked high→low with bare 'hd'/'sd' last to avoid
  // colliding with 'uhd'/'fhd'/'qhd'.
  bool has(List<String> toks) => toks.any((t) => r.contains(t));
  if (has(['4320', '8k'])) return const _UhdTier('8K', 'ULTRA HD', _goldG, _goldText, _goldEdge);
  if (has(['2160', '4k', 'uhd'])) return const _UhdTier('4K', 'ULTRA HD', _goldG, _goldText, _goldEdge);
  if (has(['1440', 'qhd']) || r == '2k') return const _UhdTier('1440', 'QUAD HD', _silverG, _silverText, _silverEdge);
  if (has(['1080', 'fhd'])) return const _UhdTier('1080', 'FULL HD', _silverG, _silverText, _silverEdge);
  if (r.contains('720')) return const _UhdTier('720', 'HD', _bronzeG, _bronzeText, _bronzeEdge);
  if (r.contains('480')) return const _UhdTier('480', 'SD', _slateG, _slateText, _slateEdge);
  if (r == 'hd') return const _UhdTier('HD', '', _bronzeG, _bronzeText, _bronzeEdge);
  if (r == 'sd' || r.isEmpty) return const _UhdTier('SD', '', _slateG, _slateText, _slateEdge);
  // Unknown token: show it as the big label with no descriptor.
  return _UhdTier((resolution ?? '').toUpperCase(), '', _slateG, _slateText, _slateEdge);
}

class UhdQualityBadge extends StatelessWidget {
  final String? resolution;
  // Scales the whole badge; 1.0 ≈ the poster-corner size. Use smaller for inline chip rows.
  final double scale;
  // Full lockup (resolution over "ULTRA HD") vs. a single-line label only. The descriptor turns to mush
  // below ~0.8 scale, so dense inline spots (picker rows, the detail tech strip) drop it.
  final bool showDescriptor;
  const UhdQualityBadge({
    super.key,
    required this.resolution,
    this.scale = 1.0,
    this.showDescriptor = true,
  });

  @override
  Widget build(BuildContext context) {
    final t = _tierFor(resolution);
    final hasSub = t.sub.isNotEmpty && showDescriptor;
    final double bigSize = (t.big.length >= 4 ? 13.0 : 15.0) * scale;
    final double subSize = 7.0 * scale;

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8 * scale, vertical: 3 * scale),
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
          // Glossy top sheen — the "shiny metal" highlight across the upper edge.
          Positioned(
            left: 1 * scale,
            right: 1 * scale,
            top: 1 * scale,
            child: Container(
              height: 8 * scale,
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
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _label(t.big, bigSize, -0.3, t.text),
              if (hasSub) ...[
                SizedBox(height: 1.5 * scale),
                _label(t.sub, subSize, 0.6, t.text),
              ],
            ],
          ),
        ],
      ),
    );
  }

  // Text at max weight, thickened further with a same-colour stroke overlay so the glyphs read ~1.25x
  // bolder than a plain w900 (the font has no heavier weight to go to).
  Widget _label(String text, double size, double spacing, Color color) {
    final base = TextStyle(
      fontSize: size,
      fontWeight: FontWeight.w900,
      height: 1.0,
      letterSpacing: spacing,
    );
    return Stack(
      children: [
        Text(
          text,
          style: base.copyWith(
            foreground: Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = size * 0.03
              ..strokeJoin = StrokeJoin.round
              ..color = color,
          ),
        ),
        Text(text, style: base.copyWith(color: color)),
      ],
    );
  }
}
