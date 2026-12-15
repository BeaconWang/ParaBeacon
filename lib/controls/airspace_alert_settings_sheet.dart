import 'dart:async';

import 'package:flutter/material.dart';

import '../audio/airspace_voice_phrase.dart';
import '../audio/airspace_voice_template_settings.dart';
import '../audio/altitude_announcement_bridge.dart'
    show preferredAnnouncementLanguage;
import '../audio/altitude_announcement_speaker.dart';
import '../data/airspace_alert/airspace_alert_engine.dart';
import '../data/airspace_alert/airspace_alert_suppression.dart';
import '../data/airspace_alert_store.dart';
import '../data/unit_settings.dart';
import '../l10n/app_localizations.dart';
import 'airspace_alert_banner.dart' show AirspaceAlertDisclaimer;
import 'airspace_alert_format.dart';

/// Airspace alert settings, including the "silenced airspaces" list.
Future<void> showAirspaceAlertSettingsSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (context) => const AirspaceAlertSettingsSheet(),
  );
}

/// Just the silenced volumes, reachable from the alert details and from the
/// settings sheet — the "view / restore dismissed airspaces" management view.
Future<void> showSilencedAirspacesSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (context) => const SilencedAirspacesSheet(),
  );
}

class AirspaceAlertSettingsSheet extends StatelessWidget {
  const AirspaceAlertSettingsSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final store = AirspaceAlertStore.instance;

    return AnimatedBuilder(
      animation: Listenable.merge([store, UnitSettings.instance]),
      builder: (context, _) {
        final settings = store.settings;
        void apply(AirspaceAlertSettings next) =>
            unawaited(store.updateSettings(next));

        return SingleChildScrollView(
          padding: const EdgeInsetsDirectional.fromSTEB(20, 4, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(l10n.airspaceAlertSettingsTitle, style: theme.textTheme.titleLarge),
              const SizedBox(height: 4),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.airspaceAlertSettingsEnabled),
                subtitle: Text(l10n.airspaceAlertSettingsEnabledSubtitle),
                value: settings.enabled,
                onChanged: (value) =>
                    apply(settings.copyWith(enabled: value)),
              ),
              const Divider(height: 12),
              _SliderTile(
                title: l10n.airspaceAlertSettingsProximity,
                subtitle: l10n.airspaceAlertSettingsProximitySubtitle,
                value: settings.farProximityM,
                min: 300,
                max: 5000,
                divisions: 47,
                display: AirspaceAlertFormat.distance(settings.farProximityM),
                onChanged: (value) =>
                    apply(settings.copyWith(farProximityM: value)),
              ),
              _SliderTile(
                title: l10n.airspaceAlertSettingsVertical,
                subtitle: l10n.airspaceAlertSettingsVerticalSubtitle,
                value: settings.verticalBandM,
                min: 0,
                max: 1000,
                divisions: 20,
                display: AirspaceAlertFormat.altitude(settings.verticalBandM),
                onChanged: (value) =>
                    apply(settings.copyWith(verticalBandM: value)),
              ),
              _SliderTile(
                title: l10n.airspaceAlertSettingsImminent,
                subtitle: l10n.airspaceAlertSettingsImminentSubtitle,
                value: settings.imminentSeconds.toDouble(),
                min: 10,
                max: 90,
                divisions: 16,
                display: l10n.airspaceAlertSecondsShort(
                  settings.imminentSeconds,
                ),
                onChanged: (value) => apply(
                  settings.copyWith(imminentSeconds: value.round()),
                ),
              ),
              _SliderTile(
                title: l10n.airspaceAlertSettingsSnooze,
                value: settings.snoozeDuration.inMinutes.toDouble(),
                min: 5,
                max: 60,
                divisions: 11,
                display: AirspaceAlertFormat.duration(
                  settings.snoozeDuration,
                  l10n,
                ),
                onChanged: (value) => apply(
                  settings.copyWith(
                    snoozeDuration: Duration(minutes: value.round()),
                  ),
                ),
              ),
              _SliderTile(
                title: l10n.airspaceAlertSettingsRepeat,
                value: settings.alarmRepeatInterval.inSeconds.toDouble(),
                min: 1,
                max: 10,
                divisions: 9,
                display: l10n.airspaceAlertSecondsShort(
                  settings.alarmRepeatInterval.inSeconds,
                ),
                onChanged: (value) => apply(
                  settings.copyWith(
                    alarmRepeatInterval: Duration(seconds: value.round()),
                  ),
                ),
              ),
              const Divider(height: 20),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.airspaceAlertSettingsAltitude),
                subtitle: Text(l10n.airspaceAlertSettingsAltitudeSubtitle),
              ),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final source in AirspaceAltitudeSource.values)
                    ChoiceChip(
                      label: Text(switch (source) {
                        AirspaceAltitudeSource.automatic =>
                          l10n.airspaceAlertRefAutomatic,
                        AirspaceAltitudeSource.barometric =>
                          l10n.airspaceAlertRefBarometric,
                        AirspaceAltitudeSource.gps => l10n.airspaceAlertRefGps,
                      }),
                      selected: settings.altitudeSource == source,
                      onSelected: (_) =>
                          apply(settings.copyWith(altitudeSource: source)),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.airspaceAlertSettingsMute),
                subtitle: Text(l10n.airspaceAlertSettingsMuteSubtitle),
                value: settings.muteAlarm,
                onChanged: (value) =>
                    apply(settings.copyWith(muteAlarm: value)),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.airspaceAlertSettingsRespectVarioMute),
                subtitle: Text(
                  l10n.airspaceAlertSettingsRespectVarioMuteSubtitle,
                ),
                value: settings.respectVarioMute,
                onChanged: (value) =>
                    apply(settings.copyWith(respectVarioMute: value)),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.airspaceAlertSettingsDuck),
                subtitle: Text(l10n.airspaceAlertSettingsDuckSubtitle),
                value: settings.duckVario,
                onChanged: (value) => apply(settings.copyWith(duckVario: value)),
              ),
              const Divider(height: 20),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                secondary: Icon(
                  Icons.record_voice_over_outlined,
                  color: theme.colorScheme.primary,
                ),
                title: Text(l10n.airspaceAlertSettingsVoice),
                subtitle: Text(l10n.airspaceAlertSettingsVoiceSubtitle),
                value: settings.voiceEnabled,
                onChanged: (value) =>
                    apply(settings.copyWith(voiceEnabled: value)),
              ),
              if (settings.voiceEnabled) ...[
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.airspaceAlertSettingsVoiceApproaching),
                  subtitle: Text(
                    l10n.airspaceAlertSettingsVoiceApproachingSubtitle,
                  ),
                  value: settings.voiceApproaching,
                  onChanged: (value) =>
                      apply(settings.copyWith(voiceApproaching: value)),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.airspaceAlertSettingsVoiceExited),
                  subtitle: Text(
                    l10n.airspaceAlertSettingsVoiceExitedSubtitle,
                  ),
                  value: settings.voiceExited,
                  onChanged: (value) =>
                      apply(settings.copyWith(voiceExited: value)),
                ),
                _SliderTile(
                  title: l10n.airspaceAlertSettingsVoiceRepeat,
                  subtitle: l10n.airspaceAlertSettingsVoiceRepeatSubtitle,
                  value: settings.voiceRepeatInterval.inSeconds.toDouble(),
                  min: 10,
                  max: 30,
                  divisions: 20,
                  display: l10n.airspaceAlertSecondsShort(
                    settings.voiceRepeatInterval.inSeconds,
                  ),
                  onChanged: (value) => apply(
                    settings.copyWith(
                      voiceRepeatInterval: Duration(seconds: value.round()),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                const AirspaceVoicePhrasesSection(),
              ],
              const Divider(height: 20),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.airspaceAlertSettingsHideAbove),
                subtitle: Text(l10n.airspaceAlertSettingsHideAboveSubtitle),
                value: settings.hideZonesAboveMslM != null,
                onChanged: (value) => apply(
                  value
                      ? settings.copyWith(hideZonesAboveMslM: 4000)
                      : settings.copyWith(clearHideZonesAbove: true),
                ),
              ),
              if (settings.hideZonesAboveMslM != null)
                _SliderTile(
                  value: settings.hideZonesAboveMslM!,
                  min: 500,
                  max: 10000,
                  divisions: 38,
                  display: AirspaceAlertFormat.altitude(
                    settings.hideZonesAboveMslM!,
                  ),
                  onChanged: (value) =>
                      apply(settings.copyWith(hideZonesAboveMslM: value)),
                ),
              const SizedBox(height: 12),
              _SilencedList(store: store, l10n: l10n, dense: true),
              const SizedBox(height: 12),
              const AirspaceAlertDisclaimer(),
            ],
          ),
        );
      },
    );
  }
}

class SilencedAirspacesSheet extends StatelessWidget {
  const SilencedAirspacesSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final store = AirspaceAlertStore.instance;

    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        return SingleChildScrollView(
          padding: const EdgeInsetsDirectional.fromSTEB(20, 4, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(l10n.airspaceAlertSilencedTitle, style: theme.textTheme.titleLarge),
              const SizedBox(height: 8),
              _SilencedList(store: store, l10n: l10n, dense: false),
            ],
          ),
        );
      },
    );
  }
}

/// Editor for the three spoken airspace phrases.
///
/// Templates are stored per language (see [AirspaceVoiceTemplateSettings]), and
/// this section always edits the templates of the *current* app language, which
/// is also the language the announcer speaks — so what is edited is exactly what
/// will be heard. Each row shows a live preview rendered with representative
/// values, and expands into the editable text.
class AirspaceVoicePhrasesSection extends StatefulWidget {
  const AirspaceVoicePhrasesSection({super.key, this.templates});

  /// Overridable for tests; defaults to the app-wide store.
  final AirspaceVoiceTemplateSettings? templates;

  @override
  State<AirspaceVoicePhrasesSection> createState() =>
      _AirspaceVoicePhrasesSectionState();
}

class _AirspaceVoicePhrasesSectionState
    extends State<AirspaceVoicePhrasesSection> {
  late final AirspaceVoiceTemplateSettings _templates =
      widget.templates ?? AirspaceVoiceTemplateSettings.instance;

  final Set<AirspaceVoiceKind> _expanded = {};

  /// Bumped per kind to rebuild the field with the default text after a reset.
  final Map<AirspaceVoiceKind, int> _resetTicks = {};

  @override
  void initState() {
    super.initState();
    _templates.addListener(_onTemplatesChanged);
  }

  @override
  void dispose() {
    _templates.removeListener(_onTemplatesChanged);
    super.dispose();
  }

  void _onTemplatesChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final language = preferredAnnouncementLanguage();
    final languageName = language == AnnouncementLanguage.chinese
        ? l10n.languageChineseSimplified
        : l10n.languageEnglish;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.airspaceAlertVoicePhrases,
          style: theme.textTheme.labelLarge?.copyWith(
            color: theme.colorScheme.primary,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          l10n.airspaceAlertVoicePhrasesSubtitle(languageName),
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        for (final kind in AirspaceVoiceKind.values)
          _tile(context, l10n, kind, language),
      ],
    );
  }

  Widget _tile(
    BuildContext context,
    AppLocalizations l10n,
    AirspaceVoiceKind kind,
    AnnouncementLanguage language,
  ) {
    final theme = Theme.of(context);
    final custom = _templates.isCustom(kind, language);
    final text = _templates.textFor(kind, language);
    final preview = AirspaceVoiceTemplate.render(
      text,
      language,
      AirspaceVoiceTemplate.sampleFor(kind),
    );
    final expanded = _expanded.contains(kind);
    final title = switch (kind) {
      AirspaceVoiceKind.approaching => l10n.airspaceAlertVoicePhraseApproaching,
      AirspaceVoiceKind.imminent => l10n.airspaceAlertVoicePhraseImminent,
      AirspaceVoiceKind.inside => l10n.airspaceAlertVoicePhraseInside,
      AirspaceVoiceKind.exited => l10n.airspaceAlertVoicePhraseExited,
    };

    return Padding(
      padding: const EdgeInsetsDirectional.only(top: 6),
      child: Material(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(12, 6, 4, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: theme.textTheme.titleSmall),
                        const SizedBox(height: 2),
                        Text(
                          l10n.airspaceAlertVoicePreview(preview),
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: l10n.airspaceAlertVoiceEdit,
                    isSelected: expanded,
                    icon: const Icon(Icons.edit_outlined),
                    selectedIcon: const Icon(Icons.check),
                    onPressed: () => setState(() {
                      if (expanded) {
                        _expanded.remove(kind);
                      } else {
                        _expanded.add(kind);
                      }
                    }),
                  ),
                  if (custom)
                    IconButton(
                      tooltip: l10n.airspaceAlertVoiceReset,
                      icon: const Icon(Icons.restart_alt),
                      onPressed: () {
                        _templates.reset(kind, language);
                        setState(() {
                          _resetTicks[kind] = (_resetTicks[kind] ?? 0) + 1;
                        });
                      },
                    ),
                ],
              ),
              if (expanded) ...[
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8),
                  child: TextFormField(
                    // `initialValue` only applies when the field is (re)created,
                    // so typing never fights a controller round-trip. The reset
                    // tick forces a fresh field with the default text.
                    key: ValueKey(
                      'airspaceVoice-${kind.name}-${language.name}-'
                      '${_resetTicks[kind] ?? 0}',
                    ),
                    initialValue: text,
                    onChanged: (value) =>
                        _templates.setTemplate(kind, language, value),
                    maxLength: AirspaceVoiceTemplate.maxLength,
                    minLines: 1,
                    maxLines: 3,
                    keyboardType: TextInputType.text,
                    textInputAction: TextInputAction.done,
                    decoration: const InputDecoration(
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
                Text(
                  l10n.airspaceAlertVoicePlaceholders(
                    AirspaceVoicePlaceholder.values
                        .map((placeholder) => placeholder.token)
                        .join(' '),
                  ),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 4),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Snoozed and "dismissed for today" volumes with a per-row restore action.
class _SilencedList extends StatelessWidget {
  const _SilencedList({
    required this.store,
    required this.l10n,
    required this.dense,
  });

  final AirspaceAlertStore store;
  final AppLocalizations l10n;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final silenced = store.silencedAirspaces();
    if (silenced.isEmpty) {
      return Padding(
        padding: const EdgeInsetsDirectional.symmetric(vertical: 6),
        child: Text(
          l10n.airspaceAlertSilencedEmpty,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                l10n.airspaceAlertSilencedTitle,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            TextButton(
              onPressed: () => unawaited(store.restoreAll()),
              child: Text(l10n.airspaceAlertRestoreAll),
            ),
          ],
        ),
        for (final silencedAirspace in silenced)
          ListTile(
            dense: dense,
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.notifications_off_outlined, size: 20),
            title: Text(
              _zoneName(silencedAirspace.zoneId),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(
              switch (silencedAirspace.entry.kind) {
                AirspaceSuppressionKind.snooze =>
                  l10n.airspaceAlertSilencedSnoozed(
                    AirspaceAlertFormat.clockTime(silencedAirspace.entry.until),
                  ),
                AirspaceSuppressionKind.dismissedForDay =>
                  l10n.airspaceAlertSilencedDismissed,
              },
            ),
            trailing: IconButton(
              tooltip: l10n.airspaceAlertRestore,
              icon: const Icon(Icons.restore, size: 20),
              onPressed: () =>
                  unawaited(store.restoreZone(silencedAirspace.zoneId)),
            ),
          ),
      ],
    );
  }

  String _zoneName(String zoneId) {
    final zone = store.zoneById(zoneId);
    if (zone != null && zone.name.trim().isNotEmpty) return zone.name;
    return zoneId;
  }
}

class _SliderTile extends StatelessWidget {
  const _SliderTile({
    this.title,
    this.subtitle,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.display,
    required this.onChanged,
  });

  final String? title;
  final String? subtitle;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final String display;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final clamped = value.clamp(min, max).toDouble();
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (title != null)
            Row(
              children: [
                Expanded(
                  child: Text(title!, style: theme.textTheme.bodyMedium),
                ),
                Text(
                  display,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.primary,
                  ),
                ),
              ],
            ),
          if (subtitle != null)
            Text(
              subtitle!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          Slider(
            value: clamped,
            min: min,
            max: max,
            divisions: divisions,
            label: display,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}
