import 'dart:ui';

// Presentation rules shared by the map's thermal assistant and the drawn
// flight path, taken from the prototype
// (artifact/map_control_thermal_assistant.html): the six-band see-you colour
// ramp, the 2.6-8.2 px bubble geometry, the strong-lift thresholds and the
// zoom gain.
//
// Three behaviours are deliberately different from the prototype, per later
// requests: bubbles never drift with the wind (so they trace the path exactly),
// they fade with age down to a floor of kBubbleFloorOpacity instead of
// shrinking to nothing, and they grow in over a configurable duration up to
// twice the prototype's diameter.

/// Turn correction the assistant suggests while circling a known core:
/// steer further into the core, or widen the circle to keep it inside.
enum ThermalTurnHint { tighten, flatten }

/// Vario (m/s) that counts as a strong climb and starts the zoom-in.
const double kThermalStrongLiftMps = 2.45;

/// Vario the climb has to fall back to before the zoom releases. Keeping this
/// below [kThermalStrongLiftMps] stops the map from twitching around the
/// threshold.
const double kThermalStrongLiftReleaseMps = 1.8;

/// Extra zoom levels applied on top of the current zoom while lift is strong.
const double kThermalZoomLevels = 1.6;

/// Smallest bubble radius, in screen pixels: what a sinking or level sample
/// settles at.
const double kBubbleMinRadiusPx = 2.6;

/// Largest bubble radius the prototype drew, in screen pixels (2.6 + 5.6).
const double kBubblePrototypeMaxRadiusPx = 8.2;

/// Opacity the oldest bubbles settle at, so the trail never disappears.
const double kBubbleFloorOpacity = 0.2;

/// How long a bubble takes to fade from fully opaque to
/// [kBubbleFloorOpacity]. Kept short so the trail always shows the last
/// minute of flight at full strength and anything older at or near the floor.
const Duration kBubbleFadeSpan = Duration(seconds: 60);

/// Largest bubble radius on the scale, in pixels: twice the prototype's, so a
/// strong core stays readable at a glance. A sample reaches it at
/// [kBubbleGrowPeakVarioMps] and stays there above it.
const double kBubbleMaxRadiusPx = 2 * kBubblePrototypeMaxRadiusPx;

/// Reference peak climb, in m/s: the climb rate at which the bubble reaches
/// [kBubbleMaxRadiusPx], and therefore also the strongest case the grow-in
/// animation has to cover.
const double kBubbleGrowPeakVarioMps = 7.0;

/// Default time a bubble takes to grow from nothing to [kBubbleMaxRadiusPx],
/// in seconds. Every smaller bubble therefore finishes growing sooner, and no
/// bubble is still expanding once this long has passed since it was recorded.
const double kDefaultBubbleGrowSeconds = 2.0;

/// Longest grow-in the pilot can configure from the map settings.
const double kMaxBubbleGrowSeconds = 5.0;

/// Frame interval used while a bubble is growing in. Coarser than 60 fps on
/// purpose: the trail is rebuilt from scratch on every frame.
const Duration kBubbleGrowFrameInterval = Duration(milliseconds: 33);

/// The prototype's flight-path / bubble ramp: six discrete bands from deep
/// blue (sink) through light blue, green and yellow to orange and red for a
/// strong core. Used verbatim for both the path line and its bubbles.
Color thermalPathColorFor(double vario) {
  if (vario < -0.4) return const Color(0xFF1D4ED8); // deep blue (sink)
  if (vario < 0.3) return const Color(0xFF0EA5E9); // light blue
  if (vario < 1.1) return const Color(0xFF22C55E); // green
  if (vario < 2.0) return const Color(0xFFEAB308); // yellow
  if (vario < 3.0) return const Color(0xFFF97316); // orange
  return const Color(0xFFDC2626); // red core
}

/// Climb-assistant colour ramp: grey for sink, then green for weak lift,
/// yellow around 1-2 m/s and red for strong lift.
///
/// [fade] in [0,1] fades aged marks exactly like XCTrack does: 0 for the newest
/// sample (fully opaque), 1 for the oldest (alpha 55).
Color thermalColorFor(double climbMps, double fade) {
  final f = fade.clamp(0.0, 1.0);
  final alpha = (255 - f * 200).clamp(0.0, 255.0).round();
  if (climbMps < 0) {
    // Sink -> grey.
    return Color.fromARGB(alpha, 128, 128, 128);
  } else if (climbMps < 1.0) {
    // Grey -> green.
    final x = (climbMps * 128).round().clamp(0, 128);
    return Color.fromARGB(alpha, 128 - x, 128 + x, 128 - x);
  } else if (climbMps < 2.0) {
    // Green -> yellow.
    final r = ((climbMps - 1.0) * 255).round().clamp(0, 255);
    return Color.fromARGB(alpha, r, 255, 0);
  }
  // Yellow -> red.
  final g = (255 - (climbMps - 2.0) * 255 / 3).clamp(0.0, 255.0).round();
  return Color.fromARGB(alpha, 255, g, 0);
}

/// Settled bubble radius in screen pixels for a sample that was climbing at
/// [climbMps].
///
/// The final size varies *linearly* from [kBubbleMinRadiusPx] at 0 m/s (and for
/// any sink) to [kBubbleMaxRadiusPx] at [kBubbleGrowPeakVarioMps], and stays at
/// the maximum for anything stronger. Age is expressed through
/// [thermalBubbleOpacity] instead of shrinking the bubble, and the grow-in is
/// applied separately by [thermalBubbleGrowthRadiusPx].
double thermalBubbleRadiusPx(double climbMps) {
  final normLift = (climbMps / kBubbleGrowPeakVarioMps).clamp(0.0, 1.0);
  return kBubbleMinRadiusPx +
      normLift * (kBubbleMaxRadiusPx - kBubbleMinRadiusPx);
}

/// Radius of a bubble [ageSeconds] after its sample was recorded.
///
/// A freshly recorded bubble grows in from nothing, expanding at a constant
/// rate chosen so that the largest bubble on the scale - the one a climb
/// peaking at [kBubbleGrowPeakVarioMps] produces - reaches its full diameter
/// within [durationSeconds]. A weaker climb reaches its smaller
/// [targetRadiusPx] sooner. Once the target is reached the radius stops
/// changing and stays there for the rest of the bubble's life.
///
/// [durationSeconds] is the pilot's grow-in duration, defaulting to
/// [kDefaultBubbleGrowSeconds]; zero (or less) turns the animation off so every
/// bubble appears at its final size straight away.
///
/// A sample whose timestamp sits slightly in the future (device clock behind
/// the GPS clock) is treated as already grown rather than as a zero-radius
/// bubble, which would otherwise hide it until the clocks realign.
double thermalBubbleGrowthRadiusPx(
  double targetRadiusPx,
  double ageSeconds, {
  double durationSeconds = kDefaultBubbleGrowSeconds,
}) {
  if (!(durationSeconds > 0) || ageSeconds < 0) return targetRadiusPx;
  final grownRadius = kBubbleMaxRadiusPx * (ageSeconds / durationSeconds);
  return grownRadius >= targetRadiusPx ? targetRadiusPx : grownRadius;
}

/// How far a bubble has grown in, as a fraction in [0,1]: 0 at birth, 1 once
/// it has reached [targetRadiusPx].
///
/// This is the progress of the grow-in animation, so the same curve drives the
/// bubble's opacity: it fades in from fully transparent while it expands and is
/// fully opaque the moment it is fully grown.
double thermalBubbleGrowFraction(
  double targetRadiusPx,
  double ageSeconds, {
  double durationSeconds = kDefaultBubbleGrowSeconds,
}) {
  if (!(targetRadiusPx > 0)) return 1.0;
  final radius = thermalBubbleGrowthRadiusPx(
    targetRadiusPx,
    ageSeconds,
    durationSeconds: durationSeconds,
  );
  return (radius / targetRadiusPx).clamp(0.0, 1.0);
}

/// Opacity of a bubble recorded [ageSeconds] ago: fully opaque when new, then
/// a straight fade to [kBubbleFloorOpacity] over [kBubbleFadeSpan], where it
/// stays so the whole path remains visible.
double thermalBubbleOpacity(double ageSeconds) {
  if (ageSeconds <= 0) return 1.0;
  final progress = ageSeconds / kBubbleFadeSpan.inSeconds;
  if (progress >= 1) return kBubbleFloorOpacity;
  return 1.0 - (1.0 - kBubbleFloorOpacity) * progress;
}
