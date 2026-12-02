import 'package:flutter/material.dart';

import 'control_settings.dart';
import 'placed_control.dart';

/// Wraps a placed control while the dashboard is in view (non-editable) mode.
///
/// Whether the control receives pointer events is a per-control setting
/// (`receivesTouch`), defaulting to what the control can actually do: the map,
/// buttons, task controls and the debug sensor take part in hit testing, while
/// readouts and instruments stay inert so taps and long-presses fall through to
/// whatever is drawn beneath them.
///
/// Controls that do receive events stay locked until a long-press flips them
/// into the interactive state, so a stray tap on the map cannot pan the flight
/// view.
class ViewModeControl extends StatelessWidget {
  const ViewModeControl({
    super.key,
    required this.control,
    required this.child,
    this.onUnlock,
  });

  final PlacedControl control;

  /// The rendered control face.
  final Widget child;

  /// Called when the control is long-pressed; the dashboard uses it to flip the
  /// control into its interactive ("controlled") state.
  final VoidCallback? onUnlock;

  /// Whether this control takes part in hit testing in view mode.
  bool get receivesTouch => control.boolSetting(
    'receivesTouch',
    fallback: controlReceivesTouchByDefault(control.type.id),
  );

  @override
  Widget build(BuildContext context) {
    // Swallow nothing: an inert control must not even claim the hit, so the
    // controls stacked underneath keep receiving their own gestures.
    if (!receivesTouch) return IgnorePointer(child: child);

    return GestureDetector(
      // Translucent so vertical drags starting on a locked control still reach
      // the fullscreen background gesture layer that opens the top menu.
      behavior: HitTestBehavior.translucent,
      onLongPress: onUnlock,
      child: IgnorePointer(child: child),
    );
  }
}
