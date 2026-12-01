import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:parabeacon/controls/altitude_calibration_dialog.dart';
import 'package:parabeacon/data/altitude/isa_altitude.dart';
import 'package:parabeacon/l10n/app_localizations.dart';

void main() {
  group('IsaAltitude.pressureHpaFor', () {
    test('is the exact inverse of the pressure to altitude model', () {
      for (final qnh in [980.0, 1013.25, 1042.0]) {
        for (final altitude in [-100.0, 0.0, 750.0, 2400.0]) {
          final pressure = IsaAltitude.pressureHpaFor(
            altitudeMeters: altitude,
            qnhHpa: qnh,
          );
          expect(pressure, isNotNull);
          final roundTrip = IsaAltitude.altitudeMeters(
            pressureHpa: pressure!,
            qnhHpa: qnh,
          );
          expect(roundTrip, closeTo(altitude, 1e-6));
        }
      }
    });

    test('rejects impossible input', () {
      expect(
        IsaAltitude.pressureHpaFor(altitudeMeters: 45000, qnhHpa: 1013.25),
        isNull,
      );
      expect(
        IsaAltitude.pressureHpaFor(altitudeMeters: double.nan, qnhHpa: 1013.25),
        isNull,
      );
      expect(
        IsaAltitude.pressureHpaFor(altitudeMeters: 100, qnhHpa: 0),
        isNull,
      );
    });
  });

  group('altitude calibration dialog', () {
    const pressureHpa = 905.0;

    testWidgets('editing one field recalculates the other in real time', (
      tester,
    ) async {
      final currentAltitude = IsaAltitude.altitudeMeters(
        pressureHpa: pressureHpa,
        qnhHpa: 1013.25,
      )!;
      AltitudeCalibration? result;
      await tester.pumpWidget(
        _harness((context) async {
          result = await showAltitudeCalibrationDialog(
            context,
            l10n: AppLocalizations.of(context),
            pressureHpa: pressureHpa,
            qnhHpa: 1013.25,
            altitudeM: currentAltitude,
          );
        }),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      final qnhField = find.byKey(
        const ValueKey<String>('calibration-qnh-field'),
      );
      final altitudeField = find.byKey(
        const ValueKey<String>('calibration-altitude-field'),
      );
      expect(_text(tester, qnhField), '1013.25');
      expect(_text(tester, altitudeField), currentAltitude.toStringAsFixed(0));

      // Typing a QNH derives the altitude at the same live pressure.
      await tester.enterText(qnhField, '1030');
      await tester.pump();
      expect(
        double.parse(_text(tester, altitudeField)),
        closeTo(
          IsaAltitude.altitudeMeters(pressureHpa: pressureHpa, qnhHpa: 1030)!,
          0.6,
        ),
      );

      // Typing an altitude derives the QNH that makes the altimeter read it.
      await tester.enterText(altitudeField, '1200');
      await tester.pump();
      final expectedQnh = IsaAltitude.qnhHpaFor(
        pressureHpa: pressureHpa,
        altitudeMeters: 1200,
      )!;
      final shownQnh = double.parse(_text(tester, qnhField));
      expect(shownQnh, closeTo(expectedQnh, 0.01));

      await tester.tap(find.byKey(const ValueKey<String>('calibration-save')));
      await tester.pumpAndSettle();

      expect(result, isNotNull);
      expect(result!.qnhHpa, closeTo(expectedQnh, 0.01));
      expect(result!.altitudeM, closeTo(1200, 0.01));
    });

    testWidgets('rejects a QNH outside the plausible range', (tester) async {
      AltitudeCalibration? result;
      await tester.pumpWidget(
        _harness((context) async {
          result = await showAltitudeCalibrationDialog(
            context,
            l10n: AppLocalizations.of(context),
            pressureHpa: pressureHpa,
            qnhHpa: 1013.25,
            altitudeM: 900,
          );
        }),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      final qnhField = find.byKey(
        const ValueKey<String>('calibration-qnh-field'),
      );
      await tester.enterText(qnhField, '15');
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey<String>('calibration-save')));
      await tester.pumpAndSettle();

      expect(result, isNull);
      expect(find.text('Enter a QNH between 870 and 1085 hPa'), findsOneWidget);
    });
  });
}

String _text(WidgetTester tester, Finder field) =>
    tester.widget<TextField>(field).controller!.text;

Widget _harness(Future<void> Function(BuildContext context) open) {
  return MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(
      body: Builder(
        builder: (context) => Center(
          child: TextButton(
            onPressed: () => open(context),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
}
