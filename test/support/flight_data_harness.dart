import 'package:flutter/material.dart';
import 'package:parabeacon/data/debug_settings.dart';
import 'package:parabeacon/data/flight_data.dart';
import 'package:parabeacon/data/flight_data_provider.dart';
import 'package:parabeacon/data/flight_data_transformer.dart';
import 'package:parabeacon/data/raw_flight_data_source.dart';
import 'package:parabeacon/l10n/app_localizations.dart';

/// Transformer that publishes a fixed snapshot.
///
/// The production transformer smooths vertical speed with a time-weighted
/// trailing average, which makes value assertions depend on real elapsed time
/// and on the zero sample published when the sensor tier switches on. Tests
/// that only care about what a control renders use this instead.
class FixedDataTransformer extends FlightDataTransformer {
  FixedDataTransformer(RawFlightDataSource source, this.snapshot)
    : super(rawSource: source);

  final FlightData snapshot;

  @override
  FlightData get data => snapshot;
}

/// Wraps widgets in a localised [MaterialApp] backed by a fixed flight-data
/// snapshot.
class FlightDataHarness {
  FlightDataHarness(this.snapshot) {
    source = BluetoothSensorFlightDataSource(
      debugSettings: DebugSettings.instance,
    );
    transformer = FixedDataTransformer(source, snapshot);
  }

  final FlightData snapshot;
  late final BluetoothSensorFlightDataSource source;
  late final FixedDataTransformer transformer;

  Widget wrap(
    Widget child, {
    Brightness brightness = Brightness.light,
    Locale locale = const Locale('en'),
  }) {
    return MaterialApp(
      theme: ThemeData(brightness: brightness),
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: FlightDataProvider(
        transformer: transformer,
        child: Scaffold(body: Center(child: child)),
      ),
    );
  }

  void dispose() {
    transformer.dispose();
    source.dispose();
  }
}
