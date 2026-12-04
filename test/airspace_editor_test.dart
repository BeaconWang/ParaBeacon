import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:parabeacon/controls/airspace_editor_sheet.dart';
import 'package:parabeacon/controls/airspace_overlay.dart';
import 'package:parabeacon/controls/app_notice.dart';
import 'package:parabeacon/data/airspace_editor_formats.dart';
import 'package:parabeacon/data/airspace_editor_store.dart';
import 'package:parabeacon/data/map_view_source_settings.dart';
import 'package:parabeacon/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

AirspaceEntry _square({
  String name = 'Test square',
  bool active = true,
  AirspaceClass airspaceClass = AirspaceClass.ctr,
}) {
  return AirspaceEntry.create(
    name: name,
    airspaceClass: airspaceClass,
    shape: AirspaceShape.polygon,
    active: active,
    points: const [
      AirspacePoint(latitude: 46.51, longitude: 6.60),
      AirspacePoint(latitude: 46.51, longitude: 6.61),
      AirspacePoint(latitude: 46.50, longitude: 6.61),
      AirspacePoint(latitude: 46.50, longitude: 6.60),
    ],
    ceilingM: 2000,
  )!;
}

AirspaceEntry _circle({String name = 'Test circle', bool active = true}) {
  return AirspaceEntry.create(
    name: name,
    airspaceClass: AirspaceClass.restricted,
    shape: AirspaceShape.circle,
    active: active,
    center: const AirspacePoint(latitude: 46.52, longitude: 6.63),
    radiusKm: 2.5,
    ceilingM: 1200,
  )!;
}

void main() {
  group('AirspaceEntry', () {
    test('rejects unusable geometry and blank names', () {
      expect(
        AirspaceEntry.create(
          name: 'x',
          airspaceClass: AirspaceClass.ctr,
          shape: AirspaceShape.polygon,
          points: const [
            AirspacePoint(latitude: 1, longitude: 1),
            AirspacePoint(latitude: 1, longitude: 2),
          ],
        ),
        isNull,
      );
      expect(
        AirspaceEntry.create(
          name: '   ',
          airspaceClass: AirspaceClass.ctr,
          shape: AirspaceShape.polygon,
          points: const [
            AirspacePoint(latitude: 1, longitude: 1),
            AirspacePoint(latitude: 1, longitude: 2),
            AirspacePoint(latitude: 2, longitude: 2),
          ],
        ),
        isNull,
      );
      expect(
        AirspaceEntry.create(
          name: 'bad point',
          airspaceClass: AirspaceClass.ctr,
          shape: AirspaceShape.polygon,
          points: const [
            AirspacePoint(latitude: 1, longitude: 1),
            AirspacePoint(latitude: 95, longitude: 2),
            AirspacePoint(latitude: 2, longitude: 2),
          ],
        ),
        isNull,
      );
      expect(
        AirspaceEntry.create(
          name: 'circle',
          airspaceClass: AirspaceClass.restricted,
          shape: AirspaceShape.circle,
          center: const AirspacePoint(latitude: 46.5, longitude: 6.6),
          radiusKm: 0,
        ),
        isNull,
      );
    });

    test('derives area and perimeter from the ring', () {
      final square = _square();
      expect(square.areaKm2, closeTo(0.85, 0.05));
      expect(square.perimeterKm, closeTo(3.76, 0.1));
      expect(square.altitudeBand(feet: false), 'SFC – 2000 m AMSL');
      expect(square.altitudeBandCompact(feet: false), 'SFC–2000 m');
    });

    test('sanitizes names and survives a JSON round trip', () {
      final entry = AirspaceEntry.create(
        name: '  Danger\u0000 zone  ',
        airspaceClass: AirspaceClass.danger,
        shape: AirspaceShape.polygon,
        points: const [
          AirspacePoint(latitude: 46.51, longitude: 6.60),
          AirspacePoint(latitude: 46.51, longitude: 6.61),
          AirspacePoint(latitude: 46.50, longitude: 6.61),
        ],
        note: 'Temporary',
        frequency: '123.50',
        floorM: 300,
        ceilingRef: AirspaceAltitudeRef.unlimited,
      )!;
      final restored = AirspaceEntry.tryParse(
        jsonDecode(jsonEncode(entry.toJson())),
      );
      expect(restored, entry);
      expect(restored?.name, 'Danger zone');
      expect(restored?.ceilingRef, AirspaceAltitudeRef.unlimited);
    });

    test('rejects malformed persisted records', () {
      expect(AirspaceEntry.tryParse('nope'), isNull);
      expect(
        AirspaceEntry.tryParse({
          'id': 'a',
          'name': 'x',
          'class': 'ZZ',
          'shape': 'polygon',
        }),
        isNull,
      );
      expect(
        AirspaceEntry.tryParse({
          'id': 'a',
          'name': 'x',
          'class': 'CTR',
          'shape': 'polygon',
          'floorRef': 'SFC',
          'floorM': 0,
          'ceilingRef': 'AMSL',
          'ceilingM': 100,
          'points': [
            {'lat': 1, 'lon': 1},
            {'lat': 1, 'lon': 2},
          ],
        }),
        isNull,
      );
    });
  });

  group('AirspaceEditorFormats', () {
    test('OpenAir export only includes enabled volumes', () {
      final text = AirspaceEditorFormats.openAir([
        _square(),
        _square(
          name: 'Disabled',
          active: false,
          airspaceClass: AirspaceClass.danger,
        ),
      ], generatedAt: DateTime.utc(2026, 12, 4));
      expect(text, contains('Active volumes: 1 / 2'));
      expect(text, contains('AC CTR'));
      expect(text, contains('AN Test square'));
      expect(text, isNot(contains('Disabled')));
      expect(text, contains('AL SFC'));
      expect(text, contains('AH 2000m AMSL'));
      expect(text, contains('DP 46.51000 N 6.60000 E'));
    });

    test('OpenAir import round-trips class, altitude band, and vertices', () {
      final text = AirspaceEditorFormats.openAir([_square()]);
      final result = AirspaceEditorFormats.parseOpenAir(text);
      expect(result.skipped, 0);
      expect(result.entries, hasLength(1));
      final entry = result.entries.single;
      expect(entry.airspaceClass, AirspaceClass.ctr);
      expect(entry.floorRef, AirspaceAltitudeRef.sfc);
      expect(entry.ceilingRef, AirspaceAltitudeRef.amsl);
      expect(entry.ceilingM, closeTo(2000, 1));
      expect(entry.points, hasLength(4));
      expect(entry.points.first.latitude, closeTo(46.51, 1e-4));
    });

    test('OpenAir import understands DMS, circles, and FL', () {
      final result = AirspaceEditorFormats.parseOpenAir('''
AC R
AN Circle zone
AL FL45
AH UNLIM
V X=46:31:12 N 6:37:48 E
DC 2.000
''');
      expect(result.skipped, 0);
      final entry = result.entries.single;
      expect(entry.isCircle, isTrue);
      expect(entry.shape, AirspaceShape.circle);
      expect(entry.radiusKm, closeTo(3.704, 0.01));
      expect(entry.center!.latitude, closeTo(46.52, 1e-6));
      expect(entry.floorRef, AirspaceAltitudeRef.flightLevel);
      expect(entry.ceilingRef, AirspaceAltitudeRef.unlimited);
      expect(entry.floorM, closeTo(1371.6, 0.5));
    });

    test('OpenAir import counts unparsable records instead of failing', () {
      final result = AirspaceEditorFormats.parseOpenAir('''
AC D
AN Too few points
DP 46.5 N 6.6 E
DP 46.5 N 6.7 E
''');
      expect(result.entries, isEmpty);
      expect(result.skipped, 1);
    });

    test('GeoJSON export is valid and closes the polygon ring', () {
      final decoded =
          jsonDecode(AirspaceEditorFormats.geoJson([_square()]))
              as Map<String, Object?>;
      expect(decoded['type'], 'FeatureCollection');
      final features = decoded['features']! as List<Object?>;
      expect(features, hasLength(1));
      final feature = features.single! as Map<String, Object?>;
      final geometry = feature['geometry']! as Map<String, Object?>;
      expect(geometry['type'], 'Polygon');
      final rings = geometry['coordinates']! as List<Object?>;
      final ring = rings.single! as List<Object?>;
      expect(ring, hasLength(5));
      expect(ring.first, ring.last);
    });
  });

  group('AirspaceEditorStore', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('persists, updates, and removes entries', () async {
      final store = AirspaceEditorStore.instance;
      await store.load();
      final entry = _square();
      await store.upsert(entry);
      expect(AirspaceEditorStore.instance.entries, hasLength(1));
      expect(store.activeCount, 1);

      await store.upsert(entry.copyWith(active: false));
      expect(store.activeCount, 0);
      expect(store.entryById(entry.id)?.active, isFalse);

      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('pb.airspaceEditor.v1');
      expect(raw, isNotNull);
      final decoded = jsonDecode(raw!) as Map<String, Object?>;
      expect(decoded['entries'], hasLength(1));

      await store.remove(entry.id);
      expect(store.entries, isEmpty);
      expect(store.entryById(entry.id), isNull);
    });

    test('keeps the whole library instead of capping it', () async {
      final store = AirspaceEditorStore.instance;
      await store.load();
      await store.replaceAll([
        for (var index = 0; index < 300; index++)
          _square(name: 'Volume $index'),
      ]);
      expect(store.entries, hasLength(300));

      await store.upsert(_square(name: 'One more'));
      expect(store.entries, hasLength(301));

      // Replacing the library (the editor's save path) keeps every entry, so a
      // full server dataset round-trips through storage intact.
      await store.replaceAll(store.entries);
      expect(store.entries, hasLength(301));

      // Leave the singleton empty for the widget tests that follow.
      await store.replaceAll(const []);
    });
  });

  group('Airspace map overlay', () {
    test('only enabled entries become shapes, with class colours', () {
      final polygons = buildEditorAirspacePolygons(
        entries: [
          _square(),
          _circle(),
          _square(name: 'Off', active: false),
        ],
      );
      expect(polygons, hasLength(1));
      expect(polygons.single.points, hasLength(4));
      expect(
        polygons.single.borderColor,
        airspaceClassColor(AirspaceClass.ctr),
      );

      final circles = buildEditorAirspaceCircles(
        entries: [
          _square(),
          _circle(),
          _circle(name: 'Off', active: false),
        ],
      );
      expect(circles, hasLength(1));
      expect(circles.single.radius, 2500);
      expect(circles.single.useRadiusInMeter, isTrue);
      expect(
        circles.single.borderColor,
        airspaceClassColor(AirspaceClass.restricted),
      );
    });

    test('applies the tile-coordinate shift to vertices and centres', () {
      LatLng shift(LatLng point) =>
          LatLng(point.latitude + 0.01, point.longitude + 0.02);

      final polygon = buildEditorAirspacePolygons(
        entries: [_square()],
        shift: shift,
      ).single;
      expect(polygon.points.first.latitude, closeTo(46.52, 1e-9));
      expect(polygon.points.first.longitude, closeTo(6.62, 1e-9));

      final circle = buildEditorAirspaceCircles(
        entries: [_circle()],
        shift: shift,
      ).single;
      expect(circle.point.latitude, closeTo(46.53, 1e-9));
      expect(circle.point.longitude, closeTo(6.65, 1e-9));
    });
  });

  group('sameAirspaceVolume', () {
    test('matches identical volumes regardless of ids and name case', () {
      final saved = _square();
      final reimported = _square(name: '  TEST square  ');

      expect(reimported.id, isNot(saved.id));
      expect(sameAirspaceVolume(saved, reimported), isTrue);
      expect(sameAirspaceVolume(_circle(), _circle()), isTrue);
    });

    test('separates class, name, geometry, and shape', () {
      final saved = _square();

      expect(
        sameAirspaceVolume(
          saved,
          _square(airspaceClass: AirspaceClass.restricted),
        ),
        isFalse,
      );
      expect(sameAirspaceVolume(saved, _square(name: 'Other')), isFalse);
      expect(sameAirspaceVolume(saved, _circle()), isFalse);

      final moved = AirspaceEntry.create(
        name: 'Test square',
        airspaceClass: AirspaceClass.ctr,
        shape: AirspaceShape.polygon,
        points: const [
          AirspacePoint(latitude: 46.52, longitude: 6.60),
          AirspacePoint(latitude: 46.52, longitude: 6.61),
          AirspacePoint(latitude: 46.51, longitude: 6.61),
          AirspacePoint(latitude: 46.51, longitude: 6.60),
        ],
        ceilingM: 2000,
      )!;
      expect(sameAirspaceVolume(saved, moved), isFalse);
    });
  });

  group('AirspaceEditorSheet', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    testWidgets('draws a polygon, opens the drawer, and switches tabs', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await AirspaceEditorStore.instance.load();
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const AirspaceEditorSheet(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Airspace editor'), findsOneWidget);
      expect(find.text('Airspace library'), findsNothing);

      // Basemap selector: tactical grid plus the shared raster catalog.
      await tester.tap(find.byIcon(Icons.layers_outlined));
      await tester.pumpAndSettle();
      expect(find.text('Tactical grid (no basemap)'), findsWidgets);
      expect(find.text('OpenStreetMap'), findsOneWidget);
      expect(find.text('Google Satellite'), findsOneWidget);
      await tester.tap(find.text('OpenStreetMap'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(FlutterMap), findsOneWidget);
      expect(find.text('© OpenStreetMap'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.layers_outlined));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tactical grid (no basemap)').last);
      await tester.pumpAndSettle();
      expect(find.byType(FlutterMap), findsNothing);

      await tester.tap(find.text('Draw polygon'));
      await tester.pumpAndSettle();
      expect(find.text('Drawing polygon airspace'), findsOneWidget);

      await tester.tapAt(const Offset(140, 360));
      await tester.pump();
      await tester.tapAt(const Offset(250, 360));
      await tester.pump();
      await tester.tapAt(const Offset(200, 460));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Finish drawing'));
      await tester.pumpAndSettle();
      expect(find.text('Airspace properties and vertices'), findsOneWidget);
      expect(find.text('Save changes'), findsOneWidget);

      await tester.tap(find.textContaining('Vertices (').last);
      await tester.pumpAndSettle();
      expect(find.text('Insert vertex'), findsOneWidget);

      await tester.tap(find.text('Library'));
      await tester.pumpAndSettle();
      expect(find.text('Airspace library'), findsOneWidget);
      expect(find.text('New polygon airspace #1'), findsOneWidget);

      await tester.tap(find.text('Import/export'));
      await tester.pumpAndSettle();
      expect(find.text('OpenAir / GeoJSON'), findsOneWidget);
      expect(find.text('Parse OpenAir text'), findsOneWidget);

      // Drain the in-app notice queue so no timer outlives the widget tree.
      AppNotice.clear();
      await tester.pumpAndSettle();
    });

    testWidgets('renders the Chinese layout without overflow', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await AirspaceEditorStore.instance.load();
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const AirspaceEditorSheet(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('空域编辑'), findsWidgets);
      await tester.tap(find.text('画多边形'));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(120, 380));
      await tester.pump();
      await tester.tapAt(const Offset(260, 380));
      await tester.pump();
      await tester.tapAt(const Offset(190, 470));
      await tester.pumpAndSettle();
      await tester.tap(find.text('完成绘制'));
      await tester.pumpAndSettle();
      expect(find.text('空域属性与顶点坐标编辑'), findsOneWidget);

      await tester.tap(find.text('空域库'));
      await tester.pumpAndSettle();
      expect(find.text('空域库管理'), findsOneWidget);

      // The batch bar has to fit the longer Chinese action labels.
      await tester.tap(find.text('批量操作'));
      await tester.pumpAndSettle();
      expect(find.text('全选'), findsOneWidget);
      expect(find.text('删除所选'), findsOneWidget);
      await tester.tap(find.text('退出批量'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('导入/导出'));
      await tester.pumpAndSettle();
      expect(find.text('OpenAir 文本解析导入'), findsOneWidget);

      AppNotice.clear();
      await tester.pumpAndSettle();
    });

    testWidgets('selects every visible volume and deletes them in one batch', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await AirspaceEditorStore.instance.load();
      await AirspaceEditorStore.instance.replaceAll([
        _square(name: 'Alpha'),
        _circle(name: 'Bravo'),
        _square(name: 'Charlie'),
      ]);

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const AirspaceEditorSheet(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Library'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Batch'));
      await tester.pumpAndSettle();

      // Select all picks up every visible volume, then flips to clearing them.
      await tester.tap(find.text('Select all'));
      await tester.pumpAndSettle();
      expect(find.text('3 selected'), findsOneWidget);
      expect(find.text('Select none'), findsOneWidget);

      await tester.tap(find.text('Select none'));
      await tester.pumpAndSettle();
      expect(find.text('0 selected'), findsOneWidget);
      expect(find.text('Select all'), findsOneWidget);

      await tester.tap(find.text('Select all'));
      await tester.pumpAndSettle();

      AppNotice.clear();
      await tester.tap(find.text('Delete selected'));
      await tester.pumpAndSettle();
      expect(find.text('Delete airspaces'), findsOneWidget);
      expect(
        find.text(
          'Delete 3 selected airspaces from this device? '
          'This cannot be undone.',
        ),
        findsOneWidget,
      );

      // Cancelling keeps the library intact.
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(AirspaceEditorStore.instance.entries, hasLength(3));

      await tester.tap(find.text('Delete selected'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
      await tester.pumpAndSettle();

      expect(AirspaceEditorStore.instance.entries, isEmpty);
      expect(AppNotice.instance.current?.message, 'Deleted 3 airspaces.');
      expect(
        find.text(
          'No airspaces yet. Tap New and draw your first volume on the map.',
        ),
        findsOneWidget,
      );

      AppNotice.clear();
      await tester.pumpAndSettle();
    });

    testWidgets('offers applying the library from the ParaBeacon server', (
      tester,
    ) async {
      // Tall enough that every card of the Import/export tab is built.
      tester.view.physicalSize = const Size(390, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await AirspaceEditorStore.instance.load();
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const AirspaceEditorSheet(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Import/export'));
      await tester.pumpAndSettle();

      expect(find.text('ParaBeacon Server'), findsOneWidget);
      expect(
        find.textContaining('Download the airspace file ParaBeacon Server'),
        findsOneWidget,
      );
      expect(find.text('Apply from server'), findsOneWidget);

      AppNotice.clear();
      await tester.pump(const Duration(milliseconds: 100));
    });
  });

  group('Airspace basemap preference', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test(
      'defaults to the tactical grid and persists a chosen source',
      () async {
        await MapViewSourceSettings.instance.load();
        expect(
          MapViewSourceSettings.instance.airspaceSourceId,
          MapViewSourceSettings.gridSourceId,
        );

        await MapViewSourceSettings.instance.setAirspaceSourceId('osm');
        expect(MapViewSourceSettings.instance.airspaceSourceId, 'osm');
        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getString('pb.map.lastSource.airspace'), 'osm');

        // Unknown ids are ignored so a removed source can't become a dangling
        // selection, and the last valid choice stays active.
        await MapViewSourceSettings.instance.setAirspaceSourceId(
          'does-not-exist',
        );
        expect(MapViewSourceSettings.instance.airspaceSourceId, 'osm');

        await MapViewSourceSettings.instance.setAirspaceSourceId(
          MapViewSourceSettings.gridSourceId,
        );
        expect(
          MapViewSourceSettings.instance.airspaceSourceId,
          MapViewSourceSettings.gridSourceId,
        );
      },
    );
  });
}
