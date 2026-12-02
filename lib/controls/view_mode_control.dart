import 'package:flutter/material.dart';

import 'control_catalog.dart';
import 'placed_control.dart';

/// Wraps a placed control while the dashboard is in view (non-editable) mode.
///
/// Data readouts are pure displays: they take no pointer events at all, so a
/// tap or long-press falls through to whatever is drawn beneath them (usually
/// the map) instead of selecting the readout. Widget-style controls keep the
/// established behaviour of a long-press that unlocks them for interaction.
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

  /// Called when a non-data control is long-pressed; the dashboard uses it to
  /// flip the control into its interactive ("controlled") state.
  final VoidCallback? onUnlock;

  /// Whether this control ignores pointer events in view mode.
  bool get isInert => control.type.kind == ControlKind.data;

  @override
  Widget build(BuildContext context) {
    // Swallow nothing: an inert readout must not even claim the hit, so the
    // controls stacked underneath keep receiving their own gestures.
    if (isInert) return IgnorePointer(child: child);

    return GestureDetector(
      // Translucent so vertical drags starting on a locked control still reach
      // the fullscreen background gesture layer that opens the top menu.
      behavior: HitTestBehavior.translucent,
      onLongPress: onUnlock,
      child: IgnorePointer(child: child),
    );
  }
}
