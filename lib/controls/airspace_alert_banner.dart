import 'package:flutter/material.dart';

import '../audio/airspace_alert_audio.dart';
import '../data/airspace_alert/airspace_alert_engine.dart';
import '../data/airspace_alert/airspace_alert_zone.dart';
import '../data/airspace_alert_store.dart';
import '../data/unit_settings.dart';
import '../l10n/app_localizations.dart';
import 'airspace_alert_format.dart';
import 'airspace_alert_settings_sheet.dart';
import 'app_notice.dart';

/// Colours of the alert tiers.
///
/// The palette intentionally matches the map's existing airspace status colours
/// (`map_control.dart`: red `0xFFFF3B30` for penetration, orange `0xFFFF9800`
/// for "about to enter") so the banner and the highlighted polygon read as one
/// signal. The banner uses slightly deeper backgrounds for contrast against a
/// light basemap.
abstract final class AirspaceAlertPalette {
  static const Color approaching = Color(0xFFFBBF24);
  static const Color imminent = Color(0xFFF97316);
  static const Color inside = Color(0xFFDC2626);

  static const Color onApproaching = Color(0xFF1C1917);
  static const Color onStrong = Color(0xFFFFFFFF);

  /// Fill used by the map highlight layer for [tier].
  static Color mapFill(AirspaceAlertTier tier) => switch (tier) {
    AirspaceAlertTier.clear => const Color(0x00000000),
    AirspaceAlertTier.approaching => approaching,
    AirspaceAlertTier.imminent => imminent,
    AirspaceAlertTier.inside => inside,
  };

  static Color background(AirspaceAlertTier tier) => switch (tier) {
    AirspaceAlertTier.clear => const Color(0x00000000),
    AirspaceAlertTier.approaching => approaching,
    AirspaceAlertTier.imminent => imminent,
    AirspaceAlertTier.inside => inside,
  };

  static Color foreground(AirspaceAlertTier tier) =>
      tier == AirspaceAlertTier.approaching ? onApproaching : onStrong;
}

/// The top-of-screen airspace warning banner.
///
/// Renders nothing unless the alert engine reports a tier above
/// [AirspaceAlertTier.clear]. It is mounted once, app-wide, by `AppTopOverlay`
/// in the root navigator's overlay, so it stays visible above every dashboard
/// page and sheet — exactly where an airspace warning belongs on a flight
/// instrument. It is stacked above the voice-announcement caption there, so the
/// caption can never cover it.
///
/// Live values come from [AirspaceAlertStore]; the widget keeps no alert state
/// of its own beyond the pulse animation.
class AirspaceAlertBanner extends StatefulWidget {
  const AirspaceAlertBanner({super.key, this.audio});

  /// Overridable for tests; defaults to the app-wide audio controller so the
  /// "muted" indicator reflects what the pilot actually hears.
  final AirspaceAlertAudioController? audio;

  @override
  State<AirspaceAlertBanner> createState() => _AirspaceAlertBannerState();
}

class _AirspaceAlertBannerState extends State<AirspaceAlertBanner>
    with SingleTickerProviderStateMixin {
  final AirspaceAlertStore _store = AirspaceAlertStore.instance;

  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
    lowerBound: 0,
    upperBound: 1,
  );

  @override
  void initState() {
    super.initState();
    _store.addListener(_syncPulse);
    _syncPulse();
  }

  @override
  void dispose() {
    _store.removeListener(_syncPulse);
    _pulse.dispose();
    super.dispose();
  }

  /// Pulses only for the red intrusion tier; quieter tiers stay still so the
  /// screen does not draw attention for an advisory.
  void _syncPulse() {
    final inside = _store.state.tier == AirspaceAlertTier.inside;
    if (inside) {
      if (!_pulse.isAnimating) _pulse.repeat(reverse: true);
    } else if (_pulse.isAnimating || _pulse.value != 0) {
      _pulse.stop();
      _pulse.value = 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final audio = widget.audio ?? AirspaceAlertAudioController.instance;
    return AnimatedBuilder(
      animation: Listenable.merge([
        _store,
        UnitSettings.instance,
        AppNotice.instance,
        _pulse,
      ]),
      builder: (context, _) {
        final state = _store.state;
        final l10n = AppLocalizations.of(context);

        if (!state.tier.showsBanner) {
          // A degraded fix is worth surfacing; "no fix" is not (indoors, on the
          // ground, on desktop), so only the accuracy case draws a chip.
          if (state.blockReason != AirspaceAlertBlockReason.poorAccuracy) {
            return const SizedBox.shrink();
          }
          return _positioned(
            top: _topInset(context),
            child: _StatusChip(
              icon: Icons.gps_off,
              label: l10n.airspaceAlertStatusPoorAccuracy,
            ),
          );
        }

        return _positioned(
          top: _topInset(context),
          child: _banner(context, l10n, state, audio, _pulse.value),
        );
      },
    );
  }

  /// Keeps the banner clear of a transient app notice when one is showing.
  double _topInset(BuildContext context) =>
      AppNotice.instance.current == null ? 8 : 76;

  Widget _positioned({required double top, required Widget child}) {
    return SafeArea(
      bottom: false,
      child: Align(
        alignment: Alignment.topCenter,
        // Shrink-wrap vertically so the banner also works stacked in a column
        // (`AppTopOverlay`) instead of claiming the overlay's full height.
        heightFactor: 1,
        child: Padding(
          padding: EdgeInsetsDirectional.only(start: 10, end: 10, top: top),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: child,
          ),
        ),
      ),
    );
  }

  Widget _banner(
    BuildContext context,
    AppLocalizations l10n,
    AirspaceAlertState state,
    AirspaceAlertAudioController audio,
    double pulse,
  ) {
    final tier = state.tier;
    final zone = state.zone;
    if (zone == null) return const SizedBox.shrink();

    final foreground = AirspaceAlertPalette.foreground(tier);
    final background = AirspaceAlertPalette.background(tier);
    final muted = audio.isMuted;
    final title = switch (tier) {
      AirspaceAlertTier.inside => l10n.airspaceAlertInside,
      AirspaceAlertTier.imminent => l10n.airspaceAlertImminent,
      AirspaceAlertTier.approaching => l10n.airspaceAlertApproaching,
      AirspaceAlertTier.clear => '',
    };

    return Transform.scale(
      scale: tier == AirspaceAlertTier.inside ? 1.0 + 0.015 * pulse : 1.0,
      child: Material(
        elevation: tier == AirspaceAlertTier.inside ? 16 : 10,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        color: Colors.transparent,
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: AlignmentDirectional.topStart,
              end: AlignmentDirectional.bottomEnd,
              colors: [
                background,
                Color.lerp(background, Colors.black, 0.22) ?? background,
              ],
            ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: foreground.withAlpha(
                tier == AirspaceAlertTier.inside ? 140 + (60 * pulse).round() : 90,
              ),
              width: tier == AirspaceAlertTier.inside ? 2 : 1.2,
            ),
          ),
          child: Semantics(
            liveRegion: true,
            container: true,
            child: InkWell(
              onTap: () => showAirspaceAlertDetails(context),
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 6, 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _LeadingBadge(tier: tier, foreground: foreground),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  zone.name.isEmpty
                                      ? l10n.airspaceAlertSectionAirspace
                                      : zone.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.titleMedium
                                      ?.copyWith(
                                        color: foreground,
                                        fontWeight: FontWeight.w700,
                                      ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              _ClassChip(
                                code: AirspaceAlertFormat.classCode(zone),
                                foreground: foreground,
                              ),
                              if (muted) ...[
                                const SizedBox(width: 6),
                                Icon(
                                  Icons.volume_off,
                                  size: 15,
                                  color: foreground.withAlpha(210),
                                  semanticLabel: l10n.airspaceAlertMuted,
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.labelMedium
                                ?.copyWith(
                                  color: foreground.withAlpha(230),
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: 0.3,
                                ),
                          ),
                          const SizedBox(height: 4),
                          Wrap(
                            spacing: 12,
                            runSpacing: 2,
                            children: [
                              // Hidden when the aircraft is already over the
                              // volume horizontally: "0 m to boundary" would be
                              // noise next to the vertical clearance.
                              if (state.horizontalM > 0)
                                _Metric(
                                  icon: Icons.straighten,
                                  text: l10n.airspaceAlertDistanceToBoundary(
                                    AirspaceAlertFormat.distance(
                                      state.horizontalM,
                                    ),
                                  ),
                                  foreground: foreground,
                                ),
                              _Metric(
                                icon: state.isAboveCeiling
                                    ? Icons.arrow_upward
                                    : state.isBelowFloor
                                    ? Icons.arrow_downward
                                    : Icons.vertical_align_center,
                                text: switch (state.verticalRelation) {
                                  AirspaceVerticalRelation.within =>
                                    l10n.airspaceAlertWithinBand,
                                  AirspaceVerticalRelation.aboveCeiling =>
                                    l10n.airspaceAlertAboveCeiling(
                                      AirspaceAlertFormat.altitude(
                                        state.verticalM,
                                      ),
                                    ),
                                  AirspaceVerticalRelation.belowFloor =>
                                    l10n.airspaceAlertBelowFloor(
                                      AirspaceAlertFormat.altitude(
                                        state.verticalM,
                                      ),
                                    ),
                                },
                                foreground: foreground,
                              ),
                              if (state.secondsToEntry != null &&
                                  !state.isIntrusion)
                                _Metric(
                                  icon: Icons.timer_outlined,
                                  text: l10n.airspaceAlertEntryIn(
                                    AirspaceAlertFormat.seconds(
                                      state.secondsToEntry!,
                                      l10n,
                                    ),
                                  ),
                                  foreground: foreground,
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _QuickAction(
                          icon: Icons.snooze,
                          tooltip: l10n.airspaceAlertSnoozeFor(
                            AirspaceAlertFormat.duration(
                              _store.settings.snoozeDuration,
                              l10n,
                            ),
                          ),
                          foreground: foreground,
                          onPressed: () => _store.snoozeActive(),
                        ),
                        _QuickAction(
                          icon: Icons.visibility_off_outlined,
                          tooltip: l10n.airspaceAlertDismissToday,
                          foreground: foreground,
                          onPressed: () => _store.dismissActiveForToday(),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LeadingBadge extends StatelessWidget {
  const _LeadingBadge({required this.tier, required this.foreground});

  final AirspaceAlertTier tier;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    final icon = switch (tier) {
      AirspaceAlertTier.inside => Icons.gpp_bad,
      AirspaceAlertTier.imminent => Icons.warning_amber_rounded,
      AirspaceAlertTier.approaching => Icons.shield_outlined,
      AirspaceAlertTier.clear => Icons.shield_outlined,
    };
    return Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(
        color: foreground.withAlpha(38),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: foreground.withAlpha(70)),
      ),
      child: Icon(icon, size: 20, color: foreground),
    );
  }
}

class _ClassChip extends StatelessWidget {
  const _ClassChip({required this.code, required this.foreground});

  final String code;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: BoxDecoration(
        color: foreground.withAlpha(30),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        code,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: foreground,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({
    required this.icon,
    required this.text,
    required this.foreground,
  });

  final IconData icon;
  final String text;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: foreground.withAlpha(215)),
        const SizedBox(width: 3),
        Text(
          text,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
            color: foreground,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.tooltip,
    required this.foreground,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final Color foreground;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: Icon(icon, size: 19),
      color: foreground,
      tooltip: tooltip,
      visualDensity: VisualDensity.compact,
      constraints: const BoxConstraints(minWidth: 34, minHeight: 30),
      padding: EdgeInsets.zero,
      onPressed: onPressed,
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surface.withAlpha(215),
      borderRadius: BorderRadius.circular(20),
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: theme.colorScheme.onSurfaceVariant),
            const SizedBox(width: 6),
            Text(
              label,
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Full airspace details, opened by tapping the banner.
///
/// Besides the metadata (name, class, floor/ceiling, active hours, notes) this
/// exposes the two suppression actions and the entry point to the "silenced
/// airspaces" management list, plus the situational-awareness disclaimer.
Future<void> showAirspaceAlertDetails(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (context) => const AirspaceAlertDetailsSheet(),
  );
}

class AirspaceAlertDetailsSheet extends StatelessWidget {
  const AirspaceAlertDetailsSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final store = AirspaceAlertStore.instance;

    return AnimatedBuilder(
      animation: Listenable.merge([store, UnitSettings.instance]),
      builder: (context, _) {
        final state = store.state;
        final zone = state.zone;
        final tier = state.tier;

        return SingleChildScrollView(
          padding: const EdgeInsetsDirectional.fromSTEB(20, 4, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Container(
                    width: 6,
                    height: 26,
                    decoration: BoxDecoration(
                      color: tier == AirspaceAlertTier.clear
                          ? theme.colorScheme.outlineVariant
                          : AirspaceAlertPalette.background(tier),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      zone?.name ?? l10n.airspaceAlertDetailsTitle,
                      style: theme.textTheme.titleLarge,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (zone != null)
                    _ClassChip(
                      code: AirspaceAlertFormat.classCode(zone),
                      foreground: theme.colorScheme.onSurfaceVariant,
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                switch (tier) {
                  AirspaceAlertTier.inside => l10n.airspaceAlertInside,
                  AirspaceAlertTier.imminent => l10n.airspaceAlertImminent,
                  AirspaceAlertTier.approaching =>
                    l10n.airspaceAlertApproaching,
                  AirspaceAlertTier.clear => switch (state.blockReason) {
                    AirspaceAlertBlockReason.noFix =>
                      l10n.airspaceAlertStatusNoFix,
                    AirspaceAlertBlockReason.poorAccuracy =>
                      l10n.airspaceAlertStatusPoorAccuracy,
                    _ => l10n.airspaceAlertStatusClear,
                  },
                },
                style: theme.textTheme.labelLarge?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),
              if (zone != null) ...[
                _SectionLabel(l10n.airspaceAlertSectionPosition),
                _DetailRow(
                  label: l10n.airspaceAlertAltitudeReference,
                  value: AirspaceAlertFormat.altitudeReference(
                    l10n,
                    state.altitude,
                  ),
                ),
                _DetailRow(
                  label: l10n.airspaceAlertBand,
                  value: AirspaceAlertFormat.band(zone, l10n),
                ),
                _DetailRow(
                  label: l10n.airspaceAlertHorizontalDistance,
                  value: state.isIntrusion
                      ? l10n.airspaceAlertInside
                      : AirspaceAlertFormat.distance(state.horizontalM),
                ),
                _DetailRow(
                  label: l10n.airspaceAlertVerticalClearance,
                  value: switch (state.verticalRelation) {
                    AirspaceVerticalRelation.within =>
                      l10n.airspaceAlertWithinBand,
                    AirspaceVerticalRelation.aboveCeiling =>
                      l10n.airspaceAlertAboveCeiling(
                        AirspaceAlertFormat.altitude(state.verticalM),
                      ),
                    AirspaceVerticalRelation.belowFloor =>
                      l10n.airspaceAlertBelowFloor(
                        AirspaceAlertFormat.altitude(state.verticalM),
                      ),
                  },
                ),
                _DetailRow(
                  label: l10n.airspaceAlertEntryTime,
                  value: state.secondsToEntry == null
                      ? l10n.airspaceAlertNoEntryProjected
                      : switch (state.tier) {
                          AirspaceAlertTier.inside =>
                            l10n.airspaceAlertWithinBand,
                          _ => AirspaceAlertFormat.seconds(
                            state.secondsToEntry!,
                            l10n,
                          ),
                        },
                ),
                const SizedBox(height: 12),
                _SectionLabel(l10n.airspaceAlertSectionAirspace),
                if (zone.schedule != null)
                  _DetailRow(
                    label: l10n.airspaceAlertActiveHours,
                    value: zone.schedule!.label,
                  ),
                if (zone.frequency.trim().isNotEmpty)
                  _DetailRow(
                    label: l10n.airspaceAlertFrequencyLabel,
                    value: zone.frequency,
                  ),
                if (zone.note.trim().isNotEmpty)
                  _DetailRow(
                    label: l10n.airspaceAlertNoteLabel,
                    value: zone.note,
                  ),
                const SizedBox(height: 8),
              ],
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (zone != null)
                    FilledButton.tonalIcon(
                      onPressed: () => store.snoozeActive(),
                      icon: const Icon(Icons.snooze, size: 18),
                      label: Text(
                        l10n.airspaceAlertSnoozeFor(
                          AirspaceAlertFormat.duration(
                            store.settings.snoozeDuration,
                            l10n,
                          ),
                        ),
                      ),
                    ),
                  if (zone != null)
                    FilledButton.tonalIcon(
                      onPressed: () => store.dismissActiveForToday(),
                      icon: const Icon(Icons.visibility_off_outlined, size: 18),
                      label: Text(l10n.airspaceAlertDismissToday),
                    ),
                  OutlinedButton.icon(
                    onPressed: () => showAirspaceAlertSettingsSheet(context),
                    icon: const Icon(Icons.tune, size: 18),
                    label: Text(l10n.airspaceAlertSettingsTitle),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => showSilencedAirspacesSheet(context),
                    icon: const Icon(Icons.notifications_off_outlined, size: 18),
                    label: Text(l10n.airspaceAlertManageSilenced),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const AirspaceAlertDisclaimer(),
            ],
          ),
        );
      },
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: 6, bottom: 4),
      child: Text(
        text.toUpperCase(),
        style: theme.textTheme.labelSmall?.copyWith(
          color: theme.colorScheme.primary,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.8,
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The situational-awareness disclaimer required next to every airspace alert
/// surface.
class AirspaceAlertDisclaimer extends StatelessWidget {
  const AirspaceAlertDisclaimer({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withAlpha(120),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.info_outline,
            size: 16,
            color: theme.colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              l10n.airspaceAlertDisclaimer,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
