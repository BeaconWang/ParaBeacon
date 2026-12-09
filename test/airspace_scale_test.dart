import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:parabeacon/data/airspace_editor_store.dart';
import 'package:parabeacon/data/airspace_index.dart' as geo;
import 'package:parabeacon/data/airspace_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Builds an OpenAir document holding a dense grid of square sectors, the way a
/// national dataset arrives in the field: 50 × 60 = 3 000 volumes, each 0.01°
/// wide and 0.05° apart.
String _openAirGrid({
  int latCount = 50,
  int lonCount = 60,
  double stepDeg = 0.05,
  double originLat = 46.0,
  double originLon = 7.0,
  double sizeDeg = 0.01,
}) {
  final out = StringBuffer();
  for (var i = 0; i < latCount; i++) {
    for (var j = 0; j < lonCount; j++) {
      final lat = originLat + i * stepDeg;
      final lon = originLon + j * stepDeg;
      out
        ..writeln('AC C')
        ..writeln('AN Grid-${i.toString()}-${j.toString()}')
        ..writeln('AL SFC')
        ..writeln('AH 3000 M')
        ..writeln('DP ${lat.toStringAsFixed(5)} N ${lon.toStringAsFixed(5)} E')
        ..writeln(
          'DP ${(lat + sizeDeg).toStringAsFixed(5)} N '
          '${lon.toStringAsFixed(5)} E',
        )
        ..writeln(
          'DP ${(lat + sizeDeg).toStringAsFixed(5)} N '
          '${(lon + sizeDeg).toStringAsFixed(5)} E',
        )
        ..writeln(
          'DP ${lat.toStringAsFixed(5)} N '
          '${(lon + sizeDeg).toStringAsFixed(5)} E',
        );
    }
  }
  return out.toString();
}

AirspaceEntry _entryAt({
  required String name,
  required double lat,
  required double lon,
  bool active = true,
}) {
  return AirspaceEntry.create(
    name: name,
    airspaceClass: AirspaceClass.ctr,
    shape: AirspaceShape.polygon,
    active: active,
    points: [
      AirspacePoint(latitude: lat, longitude: lon),
      AirspacePoint(latitude: lat + 0.01, longitude: lon),
      AirspacePoint(latitude: lat + 0.01, longitude: lon + 0.01),
      AirspacePoint(latitude: lat, longitude: lon + 0.01),
    ],
    ceilingM: 3000,
  )!;
}

void main() {
  group('airspace geometry helpers', () {
    test('bounding-box distance is zero inside the box', () {
      expect(
        geo.boundingBoxDistanceM(
          47.0,
          8.0,
          minLat: 46.9,
          maxLat: 47.1,
          minLon: 7.9,
          maxLon: 8.1,
        ),
        0,
      );
      expect(
        geo.boundingBoxDistanceM(
          47.0,
          8.0,
          minLat: 47.1,
          maxLat: 47.2,
          minLon: 8.0,
          maxLon: 8.1,
        ),
        closeTo(0.1 * 111320, 1),
      );
    });

    test('selectNearestIndices matches a full sort', () {
      final random = math.Random(7);
      final values = [for (var i = 0; i < 500; i++) random.nextDouble() * 1000];
      final reference = List<int>.generate(500, (i) => i)
        ..sort((a, b) => values[a].compareTo(values[b]));
      expect(
        geo.selectNearestIndices(
          length: values.length,
          count: 20,
          metric: (index) => values[index],
        ),
        reference.take(20).toList(),
      );
      // NaN metrics are skipped rather than sorted to the front.
      expect(
        geo.selectNearestIndices(
          length: 3,
          count: 3,
          metric: (index) => index == 0 ? double.nan : index.toDouble(),
        ),
        [1, 2],
      );
      expect(
        geo.selectNearestIndices(length: 5, count: 0, metric: (i) => i * 1.0),
        isEmpty,
      );
    });

    test('BoundingBoxGrid returns boxes around the query point', () {
      final grid = geo.BoundingBoxGrid(cellDeg: 0.25, maxCellsPerEntry: 4);
      // 0 sits near (47, 8); 1 is a sprawler that must always be considered;
      // 2 is far away.
      grid.build(3, (index) {
        return switch (index) {
          0 => (46.9, 47.1, 7.9, 8.1),
          1 => (40.0, 55.0, 0.0, 20.0),
          _ => (-10.0, -9.9, -20.0, -19.9),
        };
      });
      final hits = grid.query(47.0, 8.0, 1);
      expect(hits, containsAll(<int>[0, 1]));
      expect(hits, isNot(contains(2)));
      expect(grid.query(-9.95, -19.95, 1), contains(2));
    });
  });

  group('AirspaceStore at scale', () {
    final store = AirspaceStore.instance;

    tearDown(() {
      store.loadOpenAirString('');
    });

    test('nearest(N) ranks correctly across thousands of volumes', () {
      store.loadOpenAirString(_openAirGrid());
      expect(store.all, hasLength(3000));

      // Inside the grid the fix has thousands of volumes around it; the 20
      // plotted ones must be the 20 closest of the whole dataset.
      const fixLat = 46.5;
      const fixLon = 7.5;
      store.updatePosition(fixLat, fixLon, 1000);
      final nearest = store.nearest(20);
      expect(nearest, hasLength(20));

      // Ground truth: brute-force bounding-box ranking of every volume.
      final truth = [
        for (final airspace in store.all)
          airspace.boundingBoxDistanceM(fixLat, fixLon),
      ]..sort();
      final cutoff = truth[19];
      expect(cutoff, lessThan(30_000));
      for (final airspace in nearest) {
        expect(
          airspace.boundingBoxDistanceM(fixLat, fixLon),
          lessThanOrEqualTo(cutoff + 1e-6),
        );
      }

      // The result is memoised between rebuilds and invalidated by a new fix.
      expect(identical(store.nearest(20), nearest), isTrue);
      store.updatePosition(47.0, 9.0, 1000);
      expect(identical(store.nearest(20), nearest), isFalse);
      expect(store.nearest(20), hasLength(20));
      expect(store.nearest(0), isEmpty);
    });

    test('proximity walks only the local neighbourhood', () {
      store.loadOpenAirString(_openAirGrid());
      store.updatePosition(47.0, 8.5, 1000);

      expect(store.lastProximity, isNotEmpty);
      // Far fewer than the 3 000 loaded volumes: only the polygons around the
      // fix are walked vertex-by-vertex.
      expect(store.lastProximity.length, lessThan(1200));
      for (final proximity in store.lastProximity) {
        // The candidate ring is at most a couple of 0.25° buckets wide.
        expect(
          proximity.airspace.boundingBoxDistanceM(47.0, 8.5),
          lessThan(90_000),
        );
      }
    });

    test('all is a live view, not a copy per call', () {
      store.loadOpenAirString(_openAirGrid(latCount: 2, lonCount: 2));
      final view = store.all;
      expect(view, hasLength(4));
      store.loadOpenAirString(_openAirGrid(latCount: 3, lonCount: 3));
      expect(view, hasLength(9));
    });
  });

  group('AirspaceEditorStore at scale', () {
    final store = AirspaceEditorStore.instance;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await store.replaceAll(const []);
    });

    tearDown(() async {
      await store.replaceAll(const []);
    });

    test(
      'nearestActive ranks by distance and skips disabled volumes',
      () async {
        final entries = <AirspaceEntry>[
          for (var i = 0; i < 50; i++)
            for (var j = 0; j < 40; j++)
              _entryAt(
                name: 'E-$i-$j',
                lat: 46.0 + i * 0.05,
                lon: 7.0 + j * 0.05,
              ),
        ];
        entries
          ..add(
            _entryAt(
              name: 'Disabled needle',
              lat: 46.03,
              lon: 7.03,
              active: false,
            ),
          )
          ..add(_entryAt(name: 'Needle', lat: 46.03, lon: 7.03));
        await store.replaceAll(entries);
        expect(store.activeCount, 2001);

        // The fix sits between grid nodes, on the needle's north-west corner.
        const fixLat = 46.03;
        const fixLon = 7.03;
        final nearest = store.nearestActive(10, lat: fixLat, lon: fixLon);
        expect(nearest, hasLength(10));
        expect(nearest.first.name, 'Needle');
        expect(
          nearest.map((entry) => entry.name),
          isNot(contains('Disabled needle')),
        );

        // Memoised until the library changes.
        expect(
          identical(store.nearestActive(10, lat: fixLat, lon: fixLon), nearest),
          isTrue,
        );
        final revision = store.revision;
        await store.upsert(_entryAt(name: 'Extra', lat: 46.0301, lon: 7.0301));
        expect(store.revision, greaterThan(revision));
        final refreshed = store.nearestActive(10, lat: fixLat, lon: fixLon);
        expect(identical(refreshed, nearest), isFalse);
        expect(refreshed.map((entry) => entry.name), contains('Extra'));
      },
    );

    test('entries expose a cached bounding box', () {
      final polygon = _entryAt(name: 'Box', lat: 46.0, lon: 7.0);
      expect(polygon.minLat, closeTo(46.0, 1e-9));
      expect(polygon.maxLat, closeTo(46.01, 1e-9));
      expect(polygon.minLon, closeTo(7.0, 1e-9));
      expect(polygon.maxLon, closeTo(7.01, 1e-9));
      expect(polygon.boundingBoxDistanceM(46.005, 7.005), 0);
      expect(polygon.boundingBoxDistanceM(46.02, 7.005), greaterThan(1000));

      final circle = AirspaceEntry.create(
        name: 'Circle',
        airspaceClass: AirspaceClass.restricted,
        shape: AirspaceShape.circle,
        center: const AirspacePoint(latitude: 46.5, longitude: 7.5),
        radiusKm: 2,
      )!;
      expect(circle.minLat, lessThan(46.5));
      expect(circle.maxLat, greaterThan(46.5));
      expect(circle.boundingBoxDistanceM(46.5, 7.5), 0);
    });
  });
}
