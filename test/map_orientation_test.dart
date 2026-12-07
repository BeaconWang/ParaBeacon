import 'dart:math' show Point;

import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:parabeacon/data/pilot_course.dart';

/// The north indicator, the wind arrow and the reset-north compass all have to
/// agree with the direction flutter_map actually draws the map in. A positive
/// camera rotation turns the map content clockwise, so a map bearing `b` ends
/// up at the screen angle `b + rotation` (clockwise from "up"). Getting the sign
/// wrong made the "N" arrow point at the mirrored bearing - which is what made
/// "North up" look broken once the map was rotated at all.
void main() {
  test('a positive camera rotation turns the map clockwise on screen', () {
    const center = LatLng(46.0, 7.0);
    final camera = MapCamera(
      crs: const Epsg3857(),
      center: center,
      zoom: 17,
      rotation: 90,
      nonRotatedSize: Point(400.0, 400.0),
    );

    // A point due north of the camera center is drawn to the right of it (and
    // one due east below it), i.e. the content rotated 90° clockwise.
    final north = camera.latLngToScreenPoint(const LatLng(46.001, 7.0));
    final east = camera.latLngToScreenPoint(const LatLng(46.0, 7.001));

    expect(north.x, greaterThan(200.0));
    expect(north.y, closeTo(200.0, 1e-6));
    expect(east.y, greaterThan(200.0));
    expect(east.x, closeTo(200.0, 1e-6));
  });

  test('true north lands on the camera rotation, not its mirror', () {
    // North up: the arrow stays pointing up.
    expect(
      PilotCourse.screenDegrees(courseDegrees: 0, mapRotationDegrees: 0),
      0,
    );
    // Track-up flying east: the camera rotates by -90°, so north is 90° to the
    // left of the screen (counter-clockwise). The mirrored sign would put it on
    // the right instead.
    expect(
      PilotCourse.screenDegrees(courseDegrees: 0, mapRotationDegrees: -90),
      270,
    );
    // Track-up: the heading itself points up.
    expect(
      PilotCourse.screenDegrees(courseDegrees: 90, mapRotationDegrees: -90),
      0,
    );
  });
}
