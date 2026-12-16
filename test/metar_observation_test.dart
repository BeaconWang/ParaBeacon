import 'package:flutter_test/flutter_test.dart';
import 'package:parabeacon/data/sensors/metar_observation.dart';
import 'package:parabeacon/data/sensors/metar_observation_service.dart';
import 'package:parabeacon/data/sensors/qnh_report.dart';
import 'package:parabeacon/data/sensors/qnh_service.dart';

class _FakeQnhService extends QnhService {
  _FakeQnhService(this._byPoint);

  final Map<String, QnhReport?> _byPoint;
  int calls = 0;

  @override
  Future<QnhReport> fetchNearest({
    required double latitude,
    required double longitude,
    QnhSource preferred = QnhSource.metar,
  }) async {
    calls++;
    final key =
        '${latitude.toStringAsFixed(2)},${longitude.toStringAsFixed(2)}';
    final report = _byPoint[key];
    if (report == null) {
      throw const QnhFetchException(QnhFailure.noStation);
    }
    return report;
  }
}

QnhReport _report({
  required String raw,
  required double lat,
  required double lon,
  QnhSource source = QnhSource.metar,
}) => QnhReport(
  qnhHpa: 1028,
  station: raw,
  stationCode: 'LSGS',
  source: source,
  observedAt: DateTime.utc(2026, 11, 30, 3, 20),
  latitude: lat,
  longitude: lon,
  rawMetar: raw,
);

void main() {
  group('MetarObservation.tryParse', () {
    test('decodes a VFR observation with clouds and variable wind', () {
      final obs = MetarObservation.tryParse(
        'METAR LSGS 300320Z AUTO VRB01KT 9999 SCT065 OVC085 03/00 Q1028',
        fallbackTime: DateTime.utc(2026, 11, 30, 3, 49),
      )!;

      expect(obs.stationCode, 'LSGS');
      expect(obs.windVariable, isTrue);
      expect(obs.windDirectionDeg, isNull);
      expect(obs.windSpeedKmh, closeTo(1.852, 0.01));
      expect(obs.visibilityMeters, 10000);
      expect(obs.clouds.map((c) => c.label), ['SCT 6500 ft', 'OVC 8500 ft']);
      expect(obs.ceilingFt, 8500);
      expect(obs.temperatureC, 3);
      expect(obs.dewPointC, 0);
      expect(obs.qnhHpa, 1028);
      expect(obs.flightCategory, MetarFlightCategory.vfr);
    });

    test('decodes LIFR visibility, weather and ceiling', () {
      final obs = MetarObservation.tryParse(
        'METAR EGLL 121150Z 24012KT 0400 FG BKN002 OVC005 12/11 Q1013',
      )!;

      expect(obs.windDirectionDeg, 240);
      expect(obs.windSpeedKmh, closeTo(12 * 1.852, 0.01));
      expect(obs.visibilityMeters, 400);
      expect(obs.weather, ['FG']);
      expect(obs.ceilingFt, 200);
      expect(obs.flightCategory, MetarFlightCategory.lifr);
    });

    test('converts MPS wind, negative temperatures and inches QNH', () {
      final mps = MetarObservation.tryParse(
        'METAR ENGM 121150Z 25007MPS 6000 -SN BKN020 M05/M08 Q0998',
      )!;
      expect(mps.windSpeedKmh, closeTo(25.2, 0.01));
      expect(mps.temperatureC, -5);
      expect(mps.dewPointC, -8);
      expect(mps.qnhHpa, 998);
      expect(mps.flightCategory, MetarFlightCategory.mvfr);

      final inches = MetarObservation.tryParse(
        'KJFK 121151Z 18010KT 10SM FEW050 12/08 A2992',
      )!;
      expect(inches.qnhHpa, closeTo(1013.2, 0.2));
      expect(inches.visibilityMeters, closeTo(16093.44, 0.01));
      expect(inches.flightCategory, MetarFlightCategory.vfr);
    });

    test('rejects empty or station-less text', () {
      expect(MetarObservation.tryParse('   '), isNull);
      expect(MetarObservation.tryParse('12345 9999'), isNull);
    });
  });

  group('MetarObservationService', () {
    test('fetches, dedupes, filters and sorts nearby stations', () async {
      const centerRaw = 'METAR LSGS 300320Z 22005KT 9999 SCT065 03/00 Q1028';
      const dupRaw = 'METAR LSGS 300250Z 21004KT 9999 FEW020 03/00 Q1028';
      const eastRaw = 'METAR LSZH 300320Z 27010KT 8000 BKN040 05/01 Q1025';
      const placeRaw = 'Place analysis';

      final fake = _FakeQnhService({
        '46.00,7.00': _report(raw: centerRaw, lat: 46.0, lon: 7.0),
        '46.45,7.00': _report(raw: dupRaw, lat: 46.4, lon: 7.0),
        '45.55,7.00': _report(
          raw: placeRaw,
          lat: 45.6,
          lon: 7.0,
          source: QnhSource.place,
        ),
        '46.00,7.65': _report(raw: eastRaw, lat: 46.0, lon: 7.65),
        '46.00,6.35': null,
      });
      final service = MetarObservationService(qnhService: fake);

      final results = await service.fetchNearby(lat: 46.0, lon: 7.0);

      expect(fake.calls, 5);
      expect(results.map((o) => o.stationCode).toList(), ['LSGS', 'LSZH']);
      expect(results.first.windDirectionDeg, 220);
      expect(results.last.windDirectionDeg, 270);

      // A second call within the TTL is served from the cache.
      await service.fetchNearby(lat: 46.0, lon: 7.0);
      expect(fake.calls, 5);
    });
  });
}
