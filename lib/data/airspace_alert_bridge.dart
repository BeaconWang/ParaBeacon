import 'dart:async';

import 'airspace_alert/airspace_alert_engine.dart';
import 'airspace_alert/airspace_alert_zone.dart';
import 'airspace_alert_store.dart';
import 'airspace_editor_store.dart';
import 'airspace_store.dart';
import 'flight_data.dart';

/// Feeds the live flight-data stream into the airspace alert pipeline.
///
/// Kept separate from [AirspaceAlertStore] so the store stays storage/UI-facing
/// and the engine stays pure: this class only knows "here is a telemetry
/// snapshot, here are the currently loaded volumes".
///
/// Both airspace sources are supported — the OpenAir file (`AirspaceStore`) and
/// the pilot's editor library (`AirspaceEditorStore`) — and both are converted
/// once per revision, not per sample.
class AirspaceAlertBridge {
  AirspaceAlertBridge({
    required this.source,
    AirspaceAlertStore? store,
    AirspaceStore? airspaceStore,
    AirspaceEditorStore? editorStore,
  }) : _store = store ?? AirspaceAlertStore.instance,
       _airspaceStore = airspaceStore ?? AirspaceStore.instance,
       _editorStore = editorStore ?? AirspaceEditorStore.instance;

  final FlightDataView source;
  final AirspaceAlertStore _store;
  final AirspaceStore _airspaceStore;
  final AirspaceEditorStore _editorStore;

  List<AirspaceZone> _zones = const [];
  int _airspaceRevision = -1;
  int _editorRevision = -1;
  bool _attached = false;

  AirspaceAlertStore get store => _store;

  /// Volumes last handed to the engine (read-only, for diagnostics/tests).
  List<AirspaceZone> get zones => _zones;

  void attach() {
    if (_attached) return;
    _attached = true;
    _airspaceStore.addListener(_onZonesChanged);
    _editorStore.addListener(_onZonesChanged);
    source.addListener(_onData);
    unawaited(_store.load());
    _refreshZones();
    _onData();
  }

  void dispose() {
    if (!_attached) return;
    _attached = false;
    _airspaceStore.removeListener(_onZonesChanged);
    _editorStore.removeListener(_onZonesChanged);
    source.removeListener(_onData);
    _store.reset();
  }

  void _onZonesChanged() {
    _refreshZones();
    _evaluate(_store.settings, force: true);
  }

  void _onData() {
    if (!_attached) return;
    _evaluate(_store.settings);
  }

  /// Rebounds the zone list after a settings change (the altitude reference
  /// affects how the next sample is interpreted, not the volumes themselves).
  void refresh() => _onData();

  void _refreshZones() {
    if (_airspaceRevision == _airspaceStore.revision &&
        _editorRevision == _editorStore.revision) {
      return;
    }
    _airspaceRevision = _airspaceStore.revision;
    _editorRevision = _editorStore.revision;

    final zones = <AirspaceZone>[];
    for (final airspace in _airspaceStore.all) {
      if (airspace.polygon.length < 3) continue;
      zones.add(AirspaceZone.fromAirspace(airspace));
    }
    for (final entry in _editorStore.entries) {
      if (!entry.active) continue;
      zones.add(AirspaceZone.fromEntry(entry));
    }
    _zones = List<AirspaceZone>.unmodifiable(zones);
  }

  void _evaluate(AirspaceAlertSettings settings, {bool force = false}) {
    final data = source.data;
    final input = AirspaceAlertStore.inputFromFlightData(
      data,
      settings: settings,
    );
    _store.evaluate(input: input, zones: _zones, force: force);
  }
}
