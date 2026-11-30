import 'package:flutter_test/flutter_test.dart';
import 'package:parabeacon/data/altitude/isa_altitude.dart';
import 'package:parabeacon/data/sensors/metar_qnh_parser.dart';

void main() {
  group('MetarQnhParser.parseQnhHpa', () {
    test('reads the Q group from a real METAR', () {
      const metar =
          'METAR LSGS 300320Z AUTO VRB01KT 9999 SCT065 OVC085 03/00 Q1028';
      expect(MetarQnhParser.parseQnhHpa(metar), 1028);
    });

    test('accepts the QNH-prefixed group used in Oceania', () {
      expect(
        MetarQnhParser.parseQnhHpa('YSSY 121130Z 36008KT 9999 SCT030 QNH1015'),
        1015,
      );
    });

    test('converts an inches-of-mercury altimeter setting', () {
      final qnh = MetarQnhParser.parseQnhHpa(
        'KJFK 121151Z 24012KT 10SM FEW250 12/03 A2992',
      );
      expect(qnh, isNotNull);
      expect(qnh!, closeTo(1013.2, 0.5));
    });

    test('prefers the metric group when both are present', () {
      expect(
        MetarQnhParser.parseQnhHpa('EGLL 121150Z 24012KT 9999 Q1013 A2992'),
        1013,
      );
    });

    test('returns null when the group is missing or masked', () {
      expect(MetarQnhParser.parseQnhHpa('EGLL 121150Z 24012KT 9999'), isNull);
      expect(MetarQnhParser.parseQnhHpa('EGLL 121150Z Q////'), isNull);
      expect(MetarQnhParser.parseQnhHpa(null), isNull);
      expect(MetarQnhParser.parseQnhHpa(''), isNull);
    });

    test('rejects an implausible pressure', () {
      expect(MetarQnhParser.parseQnhHpa('XXXX 121150Z Q0000'), isNull);
      expect(MetarQnhParser.parseQnhHpa('XXXX 121150Z Q9999'), isNull);
    });
  });

  group('MetarQnhParser.parseStationCode', () {
    test('skips the METAR prefix', () {
      expect(
        MetarQnhParser.parseStationCode(
          'METAR LSGS 300320Z AUTO VRB01KT 9999 Q1028',
        ),
        'LSGS',
      );
    });

    test('reads a station that starts the report', () {
      expect(
        MetarQnhParser.parseStationCode('EGLL 121150Z 24012KT Q1013'),
        'EGLL',
      );
    });

    test('returns null for a bare timestamp', () {
      expect(MetarQnhParser.parseStationCode('121150Z 24012KT Q1013'), isNull);
      expect(MetarQnhParser.parseStationCode(null), isNull);
    });

    test('returns null for a place name', () {
      expect(MetarQnhParser.parseStationCode('Interlaken'), isNull);
    });
  });

  group('IsaAltitude', () {
    test('zero altitude at the reference pressure', () {
      final h = IsaAltitude.altitudeMeters(
        pressureHpa: 1013.25,
        qnhHpa: 1013.25,
      );
      expect(h, isNotNull);
      expect(h!.abs(), lessThan(0.001));
    });

    test('850 hPa under 1013.25 hPa is about 1458 m', () {
      final h = IsaAltitude.altitudeMeters(pressureHpa: 850, qnhHpa: 1013.25);
      expect(h, isNotNull);
      expect(h!, closeTo(1458, 5));
    });

    test('inverse recovers the QNH', () {
      final qnh = IsaAltitude.qnhHpaFor(
        pressureHpa: 850,
        altitudeMeters: 1457.7,
      );
      expect(qnh, isNotNull);
      expect(qnh!, closeTo(1013.25, 0.5));
    });

    test('rejects invalid input', () {
      expect(IsaAltitude.altitudeMeters(pressureHpa: 0, qnhHpa: 1013), isNull);
      expect(
        IsaAltitude.altitudeMeters(pressureHpa: 900, qnhHpa: double.nan),
        isNull,
      );
    });

    test('plausibility range matches the manual entry range', () {
      expect(IsaAltitude.isPlausibleQnh(870), isTrue);
      expect(IsaAltitude.isPlausibleQnh(1085), isTrue);
      expect(IsaAltitude.isPlausibleQnh(869.9), isFalse);
      expect(IsaAltitude.isPlausibleQnh(1085.1), isFalse);
    });
  });
}
