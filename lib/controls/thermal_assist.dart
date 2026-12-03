import 'dart:math' as math;
import 'dart:ui';

/// Presentation rules for the map's thermal assistant.
///
/// The assistant follows the behaviour prototyped in
/// `artifact/map_control_thermal_assistant.html`: a strong climb gently zooms
/// the map in, and (in [ThermalAssistMode.bubbles]) the climb is painted as a
/// drift-compensated trail of bubbles whose size and colour follow the vario.
///
/// The pure helpers here are shared by the map control and its tests so the
/// thresholds, ramp and bubble geometry stay in one place.
enum ThermalAssistMode {
  /// The thermal assistant leaves the map untouched.
  off,

  /// Zoom in while the climb is strong, without drawing bubbles.
  zoom,

  /// Zoom in and paint the drifting bubble trail.
  bubbles;

  /// Resolves the persisted setting into a mode. A control with the thermal
  /// layer switched off is [ThermalAssistMode.off] no matter what the mode
  /// value says, so the older `showThermal` toggle keeps working.
  static ThermalAssistMode fromSetting({required bool enabled, String? mode}) {
    if (!enabled) return ThermalAssistMode.off;
    switch (mode) {
      case 'off':
        return ThermalAssistMode.off;
      case 'bubbles':
        return ThermalAssistMode.bubbles;
      case 'zoom':
      default:
        return ThermalAssistMode.zoom;
    }
  }
}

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

/// How long a bubble stays on the map before it is dropped.
const Duration kThermalBubbleLifetime = Duration(seconds: 90);

/// Maximum number of bubbles kept, which bounds the overlay's cost.
const int kThermalBubbleLimit = 240;

/// Climb-assistant colour ramp: grey for sink, then green for weak lift,
/// yellow around 1–2 m/s and red for strong lift.
///
/// [fade] ∈ [0,1] fades aged marks exactly like XCTrack does: 0 for the newest
/// sample (fully opaque), 1 for the oldest (alpha 55).
Color thermalColorFor(double climbMps, double fade) {
  final f = fade.clamp(0.0, 1.0);
  final alpha = (255 - f * 200).clamp(0.0, 255.0).round();
  if (climbMps < 0) {
    // Sink → grey.
    return Color.fromARGB(alpha, 128, 128, 128);
  } else if (climbMps < 1.0) {
    // Grey → green.
    final x = (climbMps * 128).round().clamp(0, 128);
    return Color.fromARGB(alpha, 128 - x, 128 + x, 128 - x);
  } else if (climbMps < 2.0) {
    // Green → yellow.
    final r = ((climbMps - 1.0) * 255).round().clamp(0, 255);
    return Color.fromARGB(alpha, r, 255, 0);
  }
  // Yellow → red.
  final g = (255 - (climbMps - 2.0) * 255 / 3).clamp(0.0, 255.0).round();
  return Color.fromARGB(alpha, 255, g, 0);
}

/// Bubble radius in metres for a sample that was climbing at [climbMps].
///
/// Bubbles grow with the climb rate and shrink as they age ([fade] near 1), so
/// the freshest, strongest part of the spiral is the most prominent.
double thermalBubbleRadiusM(double climbMps, double fade) {
  final normLift = ((climbMps + 0.8) / 4.3).clamp(0.0, 1.0);
  final freshness = 0.55 + 0.45 * (1 - fade.clamp(0.0, 1.0));
  return (14.0 + normLift * 34.0) * freshness;
}

/// Distance in metres that a bubble recorded [ageSeconds] ago has drifted
/// downwind. Thermals rise and travel with the airmass, so older samples slide
/// away from the circling path.
double thermalDriftMeters({
  required double windSpeedMps,
  required double ageSeconds,
  required String windAlgorithm,
}) {
  if (windSpeedMps < 0.5 || windAlgorithm == 'none') return 0;
  // Particle-drift keeps the trail slightly tighter than the classic model.
  final factor = windAlgorithm == 'particle' ? 0.75 : 0.5;
  return windSpeedMps * math.max(0.0, ageSeconds) * factor;
}
