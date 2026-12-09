import 'package:flutter_test/flutter_test.dart';
import 'package:parabeacon/data/flight_data.dart';
import 'package:parabeacon/data/flight_export_service.dart';
import 'package:parabeacon/data/flight_recorder.dart';
import 'package:parabeacon/data/igc_import_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('writes a validator-friendly IGC document', () {
    final start = DateTime.utc(2026, 9, 19, 12);
    final track = FlightTrack(startTime: start)
      ..pilotName = 'Sample Pilot'
      ..aircraftModel = 'Test Wing';
    for (var index = 0; index < 3; index++) {
      track.add(
        FlightSample(
          time: start.add(Duration(seconds: index * 10)),
          data: FlightData(
            latitude: 45.9,
            longitude: 6.1,
            gpsAltitude: 1200.0,
            baroAltitude: 1180.0,
            hasFix: true,
          ),
        ),
      );
    }
    track.endTime = track.samples.last.time;

    final igc = FlightExportService.instance.buildIgc(track);
    final lines = igc.split('\r\n')..removeLast();

    // Records are CRLF-terminated; XContest rejects bare line feeds.
    expect(igc, isNot(contains('\n\n')));
    expect(igc.replaceAll('\r\n', ''), isNot(contains('\n')));

    // The A record is `A` + 3-char manufacturer + short serial, ten chars max.
    expect(lines.first, 'AXXXPB');
    expect(lines.first.length, lessThanOrEqualTo(10));
    expect(lines, contains('HFDTE190926'));
    expect(lines, contains('HFPLTPILOTINCHARGE:Sample Pilot'));
    expect(lines, contains('HFGTYGLIDERTYPE:Test Wing'));

    // No fabricated security record: validators treat a bad signature as a
    // tampered tracklog, which leaves the flight unscored.
    expect(lines.where((line) => line.startsWith('G')), isEmpty);

    final bRecords = lines.where((line) => line.startsWith('B')).toList();
    expect(bRecords, hasLength(3));
    // Fixed-width B record: B + time + lat + lon + validity + 2 altitudes.
    for (final record in bRecords) {
      expect(record, hasLength(35));
    }

    // Our own importer must read the document back unchanged.
    final imported = IgcImportService.instance.parseString(igc);
    expect(imported, isNotNull);
    expect(imported!.startTime.toUtc(), start);
    expect(imported.pointCount, 3);
    expect(imported.pilotName, 'Sample Pilot');
    expect(imported.aircraftLabel, 'Test Wing');
  });
}
