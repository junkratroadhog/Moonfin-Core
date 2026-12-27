import 'package:flutter/material.dart';

import '../../util/download_utils.dart';
import 'uhd_quality_badge.dart';

// Quality badge for a version/release row. This is now a thin wrapper over UhdQualityBadge (the "4K
// ULTRA HD symbol" lockup) so every surface — catalog posters, the picker, the version chooser, the
// detail technical strip — shows the one badge. `compact` renders a single-line label (for inline chip
// rows); the full form shows the resolution over its descriptor.
class QualityBadge extends StatelessWidget {
  final String? resolution;
  final bool compact;
  const QualityBadge({super.key, required this.resolution, this.compact = false});

  @override
  Widget build(BuildContext context) => UhdQualityBadge(
        resolution: resolution,
        scale: compact ? 0.82 : 1.0,
        showDescriptor: !compact,
      );
}

// True when a label is a video resolution (4K/1080p/720i/SD …) — lets the detail screens render a
// resolution among their technical badges as the metallic QualityBadge instead of a plain spec chip.
bool isResolutionBadge(String label) {
  final r = label.toLowerCase().trim();
  if (RegExp(r'^\d{3,4}[pi]?$').hasMatch(r)) return true; // 480/720/1080/1440/2160 (+ optional p/i)
  return r == '4k' || r == '8k' || r == '2k' || r == 'uhd' || r == 'fhd' || r == 'hd' || r == 'sd';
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
