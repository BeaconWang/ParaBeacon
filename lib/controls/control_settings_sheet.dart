import 'dart:async';

import 'package:flutter/material.dart';

import '../data/color_palette_settings.dart';
import '../data/vario_color_settings.dart';
import '../l10n/app_localizations.dart';
import 'decimal_places.dart';
import 'control_settings.dart';
import 'placed_control.dart';

/// Shows a modal bottom sheet to edit a single control's settings.
///
/// Mutates [control.settings] live as the user changes values and calls
/// [onChanged] so the host can rebuild. Returns when dismissed.
Future<void> showControlSettingsSheet(
  BuildContext context, {
  required PlacedControl control,
  required VoidCallback onChanged,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    // Let the sheet's own Material resolve its color from
    // `Theme.of(context).bottomSheetTheme.modalBackgroundColor` lazily, so
    // theme switches propagate live. Capturing `Theme.of(context)鈥 here
    // would bake the caller's palette into the route.
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (context) =>
        _ControlSettingsSheet(control: control, onChanged: onChanged),
  );
}

/// Tabs of the settings sheet.
///
/// Only the map control carries enough settings to be split up; every other
/// control folds its whole schema into [_SettingsGroup.appearance], so it keeps
/// rendering as one plain list.
enum _SettingsGroup {
  appearance,
  map,
  layers,
  thermal,
  pilots,
  markers,
  precision,
}

/// Styling rows shared by every control, plus the hit-testing switch.
const Set<String> _appearanceKeys = {
  'showTitle',
  'showBorder',
  'borderColor',
  'borderWidth',
  'borderRadius',
  'controlOpacity',
  'backgroundColor',
  'backgroundOpacity',
  'textColor',
  'textOpacity',
  'receivesTouch',
};

/// Basemap, orientation and the on-screen chrome of the map.
const Set<String> _mapTabKeys = {
  'follow',
  'tileSource',
  'rotation',
  'showNorth',
  'showScale',
  'showLegend',
  'showZoomLevel',
  'showAttribution',
  'showStatus',
};

/// Own track, wind and the other overlays drawn on the map.
const Set<String> _layersTabKeys = {
  'pilotArrowCoef',
  'lineThickness',
  'tracklogMinutes',
  'showTrack',
  'showWind',
  'showSun',
  'showBearing',
  'showAirspace',
  'airspaceCount',
};

/// Everything that drives the thermal assistant: the on/off switch, its action
/// sound, how many worked cores stay on the map and how wind feeds the core
/// estimate.
const Set<String> _thermalTabKeys = {
  'thermalAssist',
  'thermalDetect',
  'thermalActionSound',
  'latestThermals',
  'bubbleGrowSeconds',
  'windAlgorithm',
};

/// Live pilots and the competition-task filter.
const Set<String> _pilotsTabKeys = {
  'showPublicPilots',
  'showOfflinePilots',
  'showPilotName',
  'showPilotAltitude',
  'showPilotSpeed',
  'pilotTrailOpacity',
  'showTask',
  'filterOtherPilotsByTask',
};

/// Take-off and landing markers and the lines drawn to them.
const Set<String> _markersTabKeys = {
  'showTakeoffPoint',
  'takeoffPointColor',
  'showDefaultLandingPoint',
  'defaultLandingPointColor',
  'showNearestLandingPoint',
  'nearestLandingPointColor',
  'showTakeoffLine',
  'takeoffLineColor',
  'showDefaultLandingLine',
  'defaultLandingLineColor',
  'showNearestLandingLine',
  'nearestLandingLineColor',
};

/// Pilots-vs-task filter row. It is stored on the map control like any other
/// setting but has no entry in the shared schema, so it is added here.
const ControlSetting _taskFilterSetting = ControlSetting.toggle(
  key: 'filterOtherPilotsByTask',
  label: 'Filter pilots by current competition task',
  defaultValue: false,
);

class _ControlSettingsSheet extends StatefulWidget {
  final PlacedControl control;
  final VoidCallback onChanged;

  const _ControlSettingsSheet({required this.control, required this.onChanged});

  @override
  State<_ControlSettingsSheet> createState() => _ControlSettingsSheetState();
}

class _ControlSettingsSheetState extends State<_ControlSettingsSheet>
    with SingleTickerProviderStateMixin {
  late final String _typeId = widget.control.type.id;
  late final List<ControlSetting> _schema = settingsSchemaFor(_typeId);

  /// Everything shown in the sheet, including the rows that are not part of the
  /// shared schema but are still stored on the control.
  late final List<ControlSetting> _entries = [
    ..._schema,
    if (_typeId == 'map') _taskFilterSetting,
  ];

  /// Non-empty groups in tab order. A single group means the sheet keeps its
  /// plain one-list layout, which is what every control except the map gets.
  late final List<_SettingsGroup> _groups = _groupsFor(_entries);

  TabController? _tabs;

  @override
  void initState() {
    super.initState();
    final control = widget.control;
    if (control.type.id == 'map' &&
        control.settings.containsKey('showLandingPoints')) {
      final legacyVisibility = control.boolSetting(
        'showLandingPoints',
        fallback: true,
      );
      control.settings.putIfAbsent(
        'showDefaultLandingPoint',
        () => legacyVisibility,
      );
      control.settings.putIfAbsent(
        'showNearestLandingPoint',
        () => legacyVisibility,
      );
    }
    // The old "show thermal assistant" toggle folded into the mode setting;
    // "on" keeps the full assistant (zoom + bubbles) the pilot had before.
    if (control.type.id == 'map' &&
        !control.settings.containsKey('thermalAssist') &&
        control.settings.containsKey('showThermal')) {
      final enabled = control.boolSetting('showThermal', fallback: true);
      control.settings['thermalAssist'] = enabled ? 'bubbles' : 'off';
    }
    if (_groups.length > 1) {
      _tabs = TabController(length: _groups.length, vsync: this);
    }
  }

  @override
  void dispose() {
    _tabs?.dispose();
    super.dispose();
  }

  List<_SettingsGroup> _groupsFor(List<ControlSetting> settings) {
    final present = {for (final setting in settings) _groupOf(setting.key)};
    return [
      for (final group in _SettingsGroup.values)
        if (present.contains(group)) group,
    ];
  }

  _SettingsGroup _groupOf(String key) {
    if (_appearanceKeys.contains(key)) return _SettingsGroup.appearance;
    if (_typeId != 'map') return _SettingsGroup.appearance;
    if (_mapTabKeys.contains(key)) return _SettingsGroup.map;
    if (_thermalTabKeys.contains(key)) return _SettingsGroup.thermal;
    if (_markersTabKeys.contains(key)) return _SettingsGroup.markers;
    if (_pilotsTabKeys.contains(key)) return _SettingsGroup.pilots;
    if (key.endsWith('Decimals')) return _SettingsGroup.precision;
    // A new map setting shows up on the layers tab instead of vanishing, but
    // trips a debug assert so it can be classified deliberately.
    assert(_layersTabKeys.contains(key), 'Unclassified map setting key: $key');
    return _SettingsGroup.layers;
  }

  String _groupLabel(AppLocalizations l10n, _SettingsGroup group) =>
      switch (group) {
        _SettingsGroup.appearance => l10n.controlSettingsTabAppearance,
        _SettingsGroup.map => l10n.controlSettingsTabMap,
        _SettingsGroup.layers => l10n.controlSettingsTabLayers,
        _SettingsGroup.thermal => l10n.controlSettingsTabThermal,
        _SettingsGroup.pilots => l10n.controlSettingsTabPilots,
        _SettingsGroup.markers => l10n.controlSettingsTabMarkers,
        _SettingsGroup.precision => l10n.controlSettingsTabPrecision,
      };

  void _set(String key, dynamic value) {
    setState(() => widget.control.settings[key] = value);
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final control = widget.control;
    // Rows hidden behind a switch are filtered out before grouping, so a tab
    // never shows a dangling child row.
    final visible = _entries.where((setting) {
      final visibleWhenKey = setting.visibleWhenKey;
      if (visibleWhenKey == null) return true;
      final toggle = _entries.firstWhere(
        (candidate) => candidate.key == visibleWhenKey,
      );
      return control.boolSetting(
        visibleWhenKey,
        fallback: toggle.defaultValue as bool,
      );
    }).toList();

    final header = Row(
      children: [
        Icon(control.type.icon, color: theme.colorScheme.primary),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            l10n.controlSettingsTitle(control.type.labelOf(l10n)),
            style: theme.textTheme.titleLarge,
          ),
        ),
      ],
    );
    final varioNote = control.type.id == 'vario'
        ? Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              l10n.settingVarioColorsGlobalNote,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          )
        : null;

    final tabs = _tabs;
    if (tabs != null) {
      final grouped = <_SettingsGroup, List<ControlSetting>>{
        for (final group in _groups)
          group: [
            for (final setting in visible)
              if (_groupOf(setting.key) == group) setting,
          ],
      };
      return SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: SizedBox(
            height: MediaQuery.sizeOf(context).height * 0.8,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                header,
                const SizedBox(height: 8),
                ?varioNote,
                TabBar(
                  controller: tabs,
                  isScrollable: true,
                  tabAlignment: TabAlignment.start,
                  tabs: [
                    for (final group in _groups)
                      Tab(text: _groupLabel(l10n, group)),
                  ],
                ),
                Expanded(
                  child: TabBarView(
                    controller: tabs,
                    children: [
                      for (final group in _groups)
                        _buildGroup(context, l10n, grouped[group]!),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            header,
            const SizedBox(height: 8),
            ?varioNote,
            if (visible.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Center(
                  child: Text(
                    l10n.controlNoSettings,
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
              )
            else
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: visible.length,
                  separatorBuilder: (context, index) =>
                      const Divider(height: 1),
                  itemBuilder: (context, index) =>
                      _buildSettingTile(context, l10n, visible[index]),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// Rows of a single tab. The list is not lazy on purpose: each tab holds a
  /// dozen rows at most, and building them all keeps `ensureVisible` (and
  /// therefore scroll-to-row behaviour) working for the whole tab.
  Widget _buildGroup(
    BuildContext context,
    AppLocalizations l10n,
    List<ControlSetting> settings,
  ) {
    if (settings.isEmpty) {
      return Center(
        child: Text(
          l10n.controlNoSettings,
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      );
    }
    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < settings.length; i++) ...[
            if (i > 0) const Divider(height: 1),
            _buildSettingTile(context, l10n, settings[i]),
          ],
        ],
      ),
    );
  }

  Widget _buildSettingTile(
    BuildContext context,
    AppLocalizations l10n,
    ControlSetting setting,
  ) {
    final control = widget.control;

    // Border color/width only take effect when `showBorder` is on. Grey out
    // those rows in that case so the user understands why toggling them has
    // no visible effect, but still let them edit the value ahead of time.
    final borderOff = !control.boolSetting('showBorder', fallback: true);
    final isBorderChild =
        setting.key == 'borderColor' || setting.key == 'borderWidth';
    final dimmed = isBorderChild && borderOff;
    final tile = _buildSettingTileBody(context, l10n, setting);
    if (!dimmed) return tile;
    return Opacity(opacity: 0.5, child: tile);
  }

  Widget _buildSettingTileBody(
    BuildContext context,
    AppLocalizations l10n,
    ControlSetting setting,
  ) {
    final theme = Theme.of(context);
    final control = widget.control;
    final label = setting.labelOf(l10n);

    switch (setting.kind) {
      case SettingKind.toggle:
        final value = control.boolSetting(
          setting.key,
          fallback: setting.defaultValue as bool,
        );
        return SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(label),
          subtitle: setting.key == 'showPublicPilots'
              ? Text(l10n.settingShowPublicPilotsSubtitle)
              : null,
          value: value,
          onChanged: (v) => _set(setting.key, v),
        );

      case SettingKind.slider:
        final value = control.doubleSetting(
          setting.key,
          fallback: setting.defaultValue as double,
        );
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(child: Text(label)),
                  Text(
                    '${value.toStringAsFixed(setting.divisions != null && (setting.max - setting.min) <= setting.divisions! ? 0 : 1)}'
                    '${setting.unit.isNotEmpty ? ' ${setting.unit}' : ''}',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ],
              ),
              Slider(
                value: value.clamp(setting.min, setting.max),
                min: setting.min,
                max: setting.max,
                divisions: setting.divisions,
                label: value.toStringAsFixed(1),
                onChanged: (v) => _set(setting.key, v),
              ),
            ],
          ),
        );

      case SettingKind.choice:
        final value = control.setting(setting.key) ?? setting.defaultValue;
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: setting.options.entries.map((entry) {
                  return ChoiceChip(
                    label: Text(setting.optionLabelOf(l10n, entry.key)),
                    selected: value == entry.key,
                    onSelected: (_) => _set(setting.key, entry.key),
                  );
                }).toList(),
              ),
            ],
          ),
        );

      case SettingKind.decimalRange:
        final range = DecimalPlaceRange.parse(control.setting(setting.key));
        final maxPlaces = setting.maxDecimalPlaces
            .clamp(1, DecimalPlaceRange.maxSupportedPlaces)
            .toInt();
        final selectedRange = range ?? DecimalPlaceRange(0, maxPlaces);
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(child: Text(label)),
                  Text(
                    range == null
                        ? l10n.settingDecimalPlacesDefault
                        : '${selectedRange.min}鈥?{selectedRange.max}',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ],
              ),
              RangeSlider(
                values: RangeValues(
                  selectedRange.min.toDouble(),
                  selectedRange.max.toDouble(),
                ),
                min: 0,
                max: maxPlaces.toDouble(),
                divisions: maxPlaces,
                labels: RangeLabels(
                  selectedRange.min.toString(),
                  selectedRange.max.toString(),
                ),
                onChanged: (values) => _set(
                  setting.key,
                  DecimalPlaceRange(
                    values.start.round(),
                    values.end.round(),
                  ).encode(),
                ),
              ),
              ChoiceChip(
                label: Text(l10n.settingDecimalPlacesDefault),
                selected: range == null,
                onSelected: (_) => _set(setting.key, 'default'),
              ),
            ],
          ),
        );

      case SettingKind.color:
        final value = control.intSetting(
          setting.key,
          fallback: setting.defaultValue as int,
        );
        return _ColorSettingEditor(
          key: ValueKey(setting.key),
          label: label,
          value: value,
          onColorSelected: (argb) => _set(setting.key, argb),
        );

      case SettingKind.globalColor:
        final index = VarioColorSettings.indexForKey(setting.key);
        if (index == null) return const SizedBox.shrink();
        return _GlobalVarioColorSettingEditor(
          key: ValueKey(setting.key),
          label: label,
          colorIndex: index,
        );
    }
  }
}

class _GlobalVarioColorSettingEditor extends StatefulWidget {
  const _GlobalVarioColorSettingEditor({
    super.key,
    required this.label,
    required this.colorIndex,
  });

  final String label;
  final int colorIndex;

  @override
  State<_GlobalVarioColorSettingEditor> createState() =>
      _GlobalVarioColorSettingEditorState();
}

class _GlobalVarioColorSettingEditorState
    extends State<_GlobalVarioColorSettingEditor> {
  @override
  void initState() {
    super.initState();
    VarioColorSettings.instance.addListener(_onSettingsChanged);
    ColorPaletteSettings.instance.addListener(_onSettingsChanged);
    unawaited(VarioColorSettings.instance.load());
    unawaited(ColorPaletteSettings.instance.load());
  }

  void _onSettingsChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    VarioColorSettings.instance.removeListener(_onSettingsChanged);
    ColorPaletteSettings.instance.removeListener(_onSettingsChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = VarioColorSettings.instance;
    final currentColor = settings.colorAt(widget.colorIndex);
    final colors = <int>{
      currentColor,
      VarioColorSettings.defaultColors[widget.colorIndex],
      ...ColorPaletteSettings.instance.visiblePresetColors,
    }.toList(growable: false);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.label),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: colors.map((argb) {
              return _ColorSwatch(
                argb: argb,
                selected: argb == currentColor,
                onTap: () =>
                    unawaited(settings.setColor(widget.colorIndex, argb)),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

class _ColorSettingEditor extends StatefulWidget {
  const _ColorSettingEditor({
    super.key,
    required this.label,
    required this.value,
    required this.onColorSelected,
  });

  final String label;
  final int value;
  final ValueChanged<int> onColorSelected;

  @override
  State<_ColorSettingEditor> createState() => _ColorSettingEditorState();
}

class _ColorSettingEditorState extends State<_ColorSettingEditor> {
  @override
  void initState() {
    super.initState();
    ColorPaletteSettings.instance.addListener(_onPaletteSettingsChanged);
    ColorPaletteSettings.instance.load();
  }

  void _onPaletteSettingsChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    ColorPaletteSettings.instance.removeListener(_onPaletteSettingsChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.label),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: ColorPaletteSettings.instance.pickerColors
                .map(
                  (argb) => _ColorSwatch(
                    argb: argb,
                    selected: argb == widget.value,
                    onTap: () => widget.onColorSelected(argb),
                  ),
                )
                .toList(),
          ),
        ],
      ),
    );
  }
}

/// Small square swatch used by the color picker. Renders a diagonal "auto"
/// glyph for the special sentinel value `0` so the user can revert to the
/// theme default.
class _ColorSwatch extends StatelessWidget {
  final int argb;
  final bool selected;
  final VoidCallback onTap;

  const _ColorSwatch({
    required this.argb,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isAuto = argb == 0;
    final color = isAuto
        ? theme.colorScheme.surfaceContainerHighest
        : Color(argb);
    final ringColor = selected
        ? theme.colorScheme.primary
        : theme.colorScheme.outlineVariant;
    return Semantics(
      button: true,
      selected: selected,
      label: isAuto ? 'Automatic color' : 'Color 0x${argb.toRadixString(16)}',
      child: InkResponse(
        onTap: onTap,
        radius: 24,
        child: Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(color: ringColor, width: selected ? 3 : 1),
          ),
          alignment: Alignment.center,
          child: isAuto
              ? Icon(
                  Icons.auto_awesome,
                  size: 16,
                  color: theme.colorScheme.onSurfaceVariant,
                )
              : null,
        ),
      ),
    );
  }
}
