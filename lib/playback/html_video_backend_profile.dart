
import 'dart:ui' show PlatformDispatcher;

import '../preference/preference_constants.dart';
import '../preference/user_preferences.dart';
import '../util/platform_detection.dart';

import 'device_profile_builder.dart';
import 'known_defects.dart';

/// The tallest display the client could render onto, in physical pixels. Reads
/// both each view's own surface and the monitor it sits on and takes the
/// larger, so a windowed browser on a 4K monitor still reports 4K rather than
/// the current window size. Returns 0 when nothing can be read.
int _clientDisplayHeightPx() {
  var tallest = 0;
  for (final view in PlatformDispatcher.instance.views) {
    for (final h in <double>[
      view.physicalSize.height,
      view.display.size.height,
    ]) {
      if (h.isFinite && h.round() > tallest) tallest = h.round();
    }
  }
  return tallest;
}

/// The smallest standard resolution tier that still covers a panel [heightPx]
/// tall, so the stream never drops below the display but never climbs past
/// what it can show. [MaxVideoResolution.auto] when the height is unknown.
MaxVideoResolution _resolutionTierForHeight(int heightPx) {
  if (heightPx <= 0) return MaxVideoResolution.auto;
  if (heightPx <= MaxVideoResolution.res480p.height) {
    return MaxVideoResolution.res480p;
  }
  if (heightPx <= MaxVideoResolution.res720p.height) {
    return MaxVideoResolution.res720p;
  }
  if (heightPx <= MaxVideoResolution.res1080p.height) {
    return MaxVideoResolution.res1080p;
  }
  return MaxVideoResolution.res2160p;
}

/// The narrower of two resolution caps by height. [MaxVideoResolution.auto]
/// means no cap, so it yields to any concrete tier.
MaxVideoResolution _narrowerResolution(
  MaxVideoResolution a,
  MaxVideoResolution b,
) {
  if (a == MaxVideoResolution.auto) return b;
  if (b == MaxVideoResolution.auto) return a;
  return a.height <= b.height ? a : b;
}

Map<String, dynamic> buildHtmlVideoBackendDeviceProfile(
  UserPreferences prefs, {
  bool useProgressiveTranscode = false,
}) {
  final maxBitrate = int.tryParse(prefs.get(UserPreferences.maxBitrate));
  // Client-resource cap: a browser gains nothing from a stream taller than its
  // display, and decoding one spends the client's CPU/GPU and bandwidth where
  // the server can deliver the panel resolution instead. Rebuilt per playback
  // so it follows the current display; only ever narrows the user's own cap.
  final maxResolution = _narrowerResolution(
    prefs.get(UserPreferences.maxVideoResolution),
    _resolutionTierForHeight(_clientDisplayHeightPx()),
  );
  final audioFallbackCodec = prefs.resolveAudioFallbackCodec();
  final audioCapabilityProfile = prefs.detectedAudioCapabilities;

  return DeviceProfileBuilder.build(
    maxBitrateMbps: maxBitrate,
    audioCapabilityProfile: audioCapabilityProfile,
    audioFallbackCodec: audioFallbackCodec,
    ac3PassthroughEnabled: prefs.resolveAc3PassthroughEnabled(),
    eac3PassthroughEnabled: prefs.resolveEac3PassthroughEnabled(),
    dtsCorePassthroughEnabled: prefs.resolveDtsCorePassthroughEnabled(),
    trueHdPassthroughEnabled: prefs.resolveTrueHdPassthroughEnabled(),
    maxAudioChannels: prefs.resolveMaxAudioChannels(),
    downmixToStereo: prefs.get(UserPreferences.downmixToStereo),
    maxResolution: maxResolution,
    pgsDirectPlay: prefs.get(UserPreferences.pgsDirectPlay),
    assDirectPlay: prefs.get(UserPreferences.assDirectPlay),
    supportsEmbeddedSubtitles: false,
    supportsExternalTextSubtitles: false,
    supportsAvc: PlatformDetection.supportsAvc,
    supportsAvcHigh10: PlatformDetection.supportsAvcHigh10,
    avcMainLevel: PlatformDetection.avcMainLevel,
    avcHigh10Level: PlatformDetection.avcHigh10Level,
    supportsHevc: PlatformDetection.supportsHevc,
    supportsHevcMain10: PlatformDetection.supportsHevcMain10,
    hevcMainLevel: PlatformDetection.hevcMainLevel,
    supportsHevcDolbyVision: PlatformDetection.supportsHevcDolbyVision,
    supportsHevcDolbyVisionEl: PlatformDetection.supportsHevcDolbyVisionEl,
    supportsHevcHdr10: PlatformDetection.supportsHevcHdr10,
    supportsHevcHdr10Plus: PlatformDetection.supportsHevcHdr10Plus,
    supportsAv1: PlatformDetection.supportsAv1,
    supportsAv1Main10: PlatformDetection.supportsAv1Main10,
    supportsAv1DolbyVision: PlatformDetection.supportsAv1DolbyVision,
    supportsAv1Hdr10: PlatformDetection.supportsAv1Hdr10,
    supportsAv1Hdr10Plus: PlatformDetection.supportsAv1Hdr10Plus,
    supportsVc1: PlatformDetection.supportsVc1,
    maxResolutionAvcWidth: PlatformDetection.maxResolutionAvcWidth,
    maxResolutionAvcHeight: PlatformDetection.maxResolutionAvcHeight,
    maxResolutionHevcWidth: PlatformDetection.maxResolutionHevcWidth,
    maxResolutionHevcHeight: PlatformDetection.maxResolutionHevcHeight,
    maxResolutionAv1Width: PlatformDetection.maxResolutionAv1Width,
    maxResolutionAv1Height: PlatformDetection.maxResolutionAv1Height,
    maxResolutionVc1Width: PlatformDetection.maxResolutionVc1Width,
    maxResolutionVc1Height: PlatformDetection.maxResolutionVc1Height,
    supportsDvProfile5: PlatformDetection.supportsDoViProfile5,
    supportsDvProfile7: PlatformDetection.supportsDoViProfile7,
    supportsDvProfile8: PlatformDetection.supportsDoViProfile8,
    knownHevcDoviHdr10PlusBug: PlatformDetection.knownHevcDoviHdr10PlusBug,
    allowDolbyVisionProfile7ElDirectPlay:
        KnownDefects.shouldAllowDolbyVisionProfile7ElDirectPlay(
          behavior: prefs.get(
            UserPreferences.dolbyVisionProfile7DirectPlayBehavior,
          ),
        ),
  );
}
