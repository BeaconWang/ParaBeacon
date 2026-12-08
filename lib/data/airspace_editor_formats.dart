import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'airspace_editor_store.dart';

/// OpenAir (`AC`/`AN`/`AL`/`AH`/`AF`/`DP`/`V`/`DC`) and GeoJSON serialisation
/// for the in-app airspace editor.
///
/// Pure functions only: no storage or UI dependencies, so the round-trip can be
/// unit tested without a widget tree.
class AirspaceEditorFormats {
  const AirspaceEditorFormats._();

  // Compiled once: importing a national dataset parses ~10^5 coordinate lines,
  // and building a RegExp per line dominates the import time.
  static final RegExp _whitespacePattern = RegExp(r'\s+');
  static final RegExp _lineBreakPattern = RegExp(r'[\r\n\t]+');
  static final RegExp _numberPattern = RegExp(r'\d+(?:\.\d+)?');
  static final RegExp _signedNumberPattern = RegExp(r'-?\d+(?:\.\d+)?');
  static final RegExp _flightLevelPattern = RegExp(r'^FL\s*(\d+)');
  static final RegExp _metersSuffixPattern = RegExp(r'\d\s*M(?![A-Z])');
  static final RegExp _pointPattern = RegExp(
    r'(\d+(?:[.:]\d+)*)\s*([NS])\s+(\d+(?:[.:]\d+)*)\s*([EW])',
    caseSensitive: false,
  );

  /// Renders the active volumes of [entries] as an OpenAir document.
  ///
  /// Inactive volumes are intentionally omitted (they are disabled in the
  /// library) but counted in the header so the export is self-describing.
  static String openAir(
    Iterable<AirspaceEntry> entries, {
    DateTime? generatedAt,
  }) {
    final all = entries.toList(growable: false);
    final active = all.where((entry) => entry.active).toList(growable: false);
    final stamp = (generatedAt ?? DateTime.now()).toUtc().toIso8601String();

    final buffer = StringBuffer()
      ..writeln('* ParaBeacon airspace export')
      ..writeln('* Generated: $stamp')
      ..writeln('* Active volumes: ${active.length} / ${all.length}');

    if (active.isEmpty) {
      buffer
        ..writeln('*')
        ..writeln('* No enabled airspaces to export.');
      return buffer.toString();
    }

    for (final entry in active) {
      buffer
        ..writeln()
        ..writeln('AC ${entry.airspaceClass.code}')
        ..writeln('AN ${_singleLine(entry.name)}')
        ..writeln('AL ${_altitude(entry.floorRef, entry.floorM)}')
        ..writeln('AH ${_altitude(entry.ceilingRef, entry.ceilingM)}');
      if (entry.frequency.isNotEmpty) {
        buffer.writeln('AF ${_singleLine(entry.frequency)}');
      }
      final center = entry.center;
      if (entry.isCircle && center != null) {
        buffer
          ..writeln(
            'V X=${_coord(center.latitude)} N ${_coord(center.longitude)} E',
          )
          ..writeln('DC ${(entry.radiusKm / 1.852).toStringAsFixed(3)}');
      } else {
        for (final point in entry.points) {
          buffer.writeln(
            'DP ${_coord(point.latitude)} N ${_coord(point.longitude)} E',
          );
        }
      }
    }
    return buffer.toString();
  }

  /// Renders [entries] (active volumes only) as a GeoJSON FeatureCollection.
  static String geoJson(
    Iterable<AirspaceEntry> entries, {
    DateTime? generatedAt,
  }) {
    final features = <Map<String, Object?>>[];
    for (final entry in entries) {
      if (!entry.active) continue;
      final Map<String, Object?> geometry;
      final center = entry.center;
      if (entry.isCircle && center != null) {
        geometry = {
          'type': 'Point',
          'coordinates': [center.longitude, center.latitude],
        };
      } else {
        if (entry.points.length < 3) continue;
        final ring = <List<double>>[
          for (final point in entry.points) [point.longitude, point.latitude],
        ];
        ring.add([entry.points.first.longitude, entry.points.first.latitude]);
        geometry = {
          'type': 'Polygon',
          'coordinates': [ring],
        };
      }
      features.add({
        'type': 'Feature',
        'properties': {
          'name': entry.name,
          'class': entry.airspaceClass.code,
          'shape': entry.shape.name,
          'active': entry.active,
          'lowerRef': entry.floorRef.code,
          'lowerM': entry.floorM,
          'upperRef': entry.ceilingRef.code,
          'upperM': entry.ceilingM,
          if (entry.isCircle) 'radiusKm': entry.radiusKm,
          'frequency': entry.frequency,
          'note': entry.note,
        },
        'geometry': geometry,
      });
    }
    return const JsonEncoder.withIndent('  ').convert({
      'type': 'FeatureCollection',
      'generated': (generatedAt ?? DateTime.now()).toUtc().toIso8601String(),
      'features': features,
    });
  }

  /// Parses an OpenAir document into editor entries.
  ///
  /// Records that cannot form a usable volume (fewer than three `DP` points and
  /// no `V`/`DC` circle) are counted in [AirspaceOpenAirImportResult.skipped]
  /// rather than aborting the whole import.
  ///
  /// Parsing always mints new ids, so re-importing the same document yields
  /// entries that are equal in content but not by id; compare them with
  /// [sameAirspaceVolume] when de-duplicating.
  static AirspaceOpenAirImportResult parseOpenAir(String content) {
    final entries = <AirspaceEntry>[];
    var skipped = 0;

    String? classCode;
    var name = '';
    var frequency = '';
    var floorRef = AirspaceAltitudeRef.sfc;
    var floorM = 0.0;
    var ceilingRef = AirspaceAltitudeRef.amsl;
    var ceilingM = 1500.0;
    var points = <AirspacePoint>[];
    AirspacePoint? center;
    double? radiusKm;

    bool hasPayload() =>
        classCode != null ||
        name.isNotEmpty ||
        points.isNotEmpty ||
        center != null;

    void flush() {
      if (!hasPayload()) return;
      final resolvedClass =
          AirspaceClass.fromCode(classCode ?? '') ?? AirspaceClass.danger;
      final fallbackName =
          '${resolvedClass.code} airspace ${entries.length + skipped + 1}';
      final resolvedName = name.isEmpty ? fallbackName : name;
      AirspaceEntry? entry;
      if (center != null && radiusKm != null && radiusKm! > 0) {
        entry = AirspaceEntry.create(
          name: resolvedName,
          airspaceClass: resolvedClass,
          shape: AirspaceShape.circle,
          floorRef: floorRef,
          floorM: floorM,
          ceilingRef: ceilingRef,
          ceilingM: ceilingM,
          frequency: frequency,
          center: center,
          radiusKm: radiusKm!,
        );
      } else if (points.length >= 3) {
        entry = AirspaceEntry.create(
          name: resolvedName,
          airspaceClass: resolvedClass,
          shape: AirspaceShape.polygon,
          floorRef: floorRef,
          floorM: floorM,
          ceilingRef: ceilingRef,
          ceilingM: ceilingM,
          frequency: frequency,
          points: points,
        );
      }
      if (entry == null) {
        skipped++;
      } else {
        entries.add(entry);
      }

      classCode = null;
      name = '';
      frequency = '';
      floorRef = AirspaceAltitudeRef.sfc;
      floorM = 0;
      ceilingRef = AirspaceAltitudeRef.amsl;
      ceilingM = 1500;
      points = <AirspacePoint>[];
      center = null;
      radiusKm = null;
    }

    for (final rawLine in const LineSplitter().convert(content)) {
      final line = rawLine.trim();
      if (line.isEmpty || line.startsWith('*') || line.startsWith('#')) {
        continue;
      }
      final separator = line.indexOf(' ');
      final tag = (separator < 0 ? line : line.substring(0, separator))
          .toUpperCase();
      final rest = separator < 0 ? '' : line.substring(separator + 1).trim();

      switch (tag) {
        case 'AC':
          // A new AC always opens a new record.
          flush();
          classCode = rest;
        case 'AN':
          name = rest;
        case 'AF':
          frequency = rest;
        case 'AL':
          final parsed = _parseAltitude(rest);
          if (parsed != null) {
            floorRef = parsed.ref;
            floorM = parsed.meters;
          }
        case 'AH':
          final parsed = _parseAltitude(rest);
          if (parsed != null) {
            ceilingRef = parsed.ref;
            ceilingM = parsed.meters;
          }
        case 'DP':
          final point = _parsePoint(rest);
          if (point != null) points.add(point);
        case 'V':
          final point = _parsePoint(rest);
          if (point != null) center = point;
        case 'DC':
          final value = double.tryParse(
            _numberPattern.firstMatch(rest)?.group(0) ?? '',
          );
          if (value != null && value > 0) radiusKm = value * 1.852;
        default:
          break;
      }
    }
    flush();

    return AirspaceOpenAirImportResult(entries: entries, skipped: skipped);
  }

  static String _altitude(AirspaceAltitudeRef ref, double meters) {
    if (!ref.hasValue) return ref.code;
    if (ref == AirspaceAltitudeRef.flightLevel) {
      return 'FL${(meters / 30.48 / 100).round()}';
    }
    return '${meters.round()}m ${ref.code}';
  }

  static String _coord(double value) => value.toStringAsFixed(5);

  static String _singleLine(String value) =>
      value.replaceAll(_lineBreakPattern, ' ').trim();

  static ({AirspaceAltitudeRef ref, double meters})? _parseAltitude(
    String raw,
  ) {
    final token = raw.toUpperCase().replaceAll(_whitespacePattern, ' ').trim();
    if (token.isEmpty) return null;
    if (token.startsWith('GND')) {
      return (ref: AirspaceAltitudeRef.gnd, meters: 0.0);
    }
    if (token.startsWith('SFC') || token.startsWith('SURFACE')) {
      return (ref: AirspaceAltitudeRef.sfc, meters: 0.0);
    }
    if (token.startsWith('UNL')) {
      return (ref: AirspaceAltitudeRef.unlimited, meters: 0.0);
    }
    final flightLevel = _flightLevelPattern.firstMatch(token);
    if (flightLevel != null) {
      final hundredsFeet = int.parse(flightLevel.group(1)!);
      return (
        ref: AirspaceAltitudeRef.flightLevel,
        meters: hundredsFeet * 100 * 0.3048,
      );
    }
    final value = double.tryParse(
      _signedNumberPattern.firstMatch(token)?.group(0) ?? '',
    );
    if (value == null) return null;
    // OpenAir altitudes are feet unless a metres suffix is written explicitly.
    final metersExplicit = _metersSuffixPattern.hasMatch(token);
    final meters = metersExplicit ? value : value * 0.3048;
    final ref = token.contains('AGL')
        ? AirspaceAltitudeRef.agl
        : AirspaceAltitudeRef.amsl;
    return (ref: ref, meters: meters);
  }

  static AirspacePoint? _parsePoint(String raw) {
    final match = _pointPattern.firstMatch(raw);
    if (match == null) return null;
    final latitude =
        _degrees(match.group(1)!) *
        (match.group(2)!.toUpperCase() == 'S' ? -1 : 1);
    final longitude =
        _degrees(match.group(3)!) *
        (match.group(4)!.toUpperCase() == 'W' ? -1 : 1);
    final point = AirspacePoint(latitude: latitude, longitude: longitude);
    return point.isValid ? point : null;
  }

  /// Parses `DD:MM:SS` (RFC 5545/OpenAir style) or decimal degrees.
  static double _degrees(String token) {
    final parts = token.split(':');
    final degrees = double.tryParse(parts[0]) ?? 0;
    if (parts.length == 1) return degrees;
    final minutes = double.tryParse(parts[1]) ?? 0;
    final seconds = parts.length > 2 ? double.tryParse(parts[2]) ?? 0 : 0;
    return degrees + minutes / 60 + seconds / 3600;
  }
}

/// Outcome of [AirspaceEditorFormats.parseOpenAir].
@immutable
class AirspaceOpenAirImportResult {
  const AirspaceOpenAirImportResult({
    required this.entries,
    required this.skipped,
  });

  final List<AirspaceEntry> entries;

  /// Records skipped because they had no usable geometry.
  final int skipped;

  bool get isEmpty => entries.isEmpty;
}

/// True when [a] and [b] describe the same volume.
///
/// Ids are deliberately ignored: both the OpenAir parser and the server
/// download mint fresh ids, so "already in my library" has to be decided from
/// the content. Class and name must match (names are compared case-insensitively
/// after trimming) and the geometry must agree within roughly ten centimetres,
/// or one metre of radius for circles.
bool sameAirspaceVolume(AirspaceEntry a, AirspaceEntry b) {
  if (a.airspaceClass != b.airspaceClass) return false;
  if (a.name.trim().toLowerCase() != b.name.trim().toLowerCase()) return false;
  if (a.isCircle || b.isCircle) {
    if (!a.isCircle || !b.isCircle) return false;
    final centerA = a.center;
    final centerB = b.center;
    if (centerA == null || centerB == null) return false;
    return _nearCoordinate(centerA.latitude, centerB.latitude) &&
        _nearCoordinate(centerA.longitude, centerB.longitude) &&
        (a.radiusKm - b.radiusKm).abs() < 0.001;
  }
  if (a.points.length != b.points.length) return false;
  for (var index = 0; index < a.points.length; index++) {
    if (!_nearCoordinate(a.points[index].latitude, b.points[index].latitude) ||
        !_nearCoordinate(
          a.points[index].longitude,
          b.points[index].longitude,
        )) {
      return false;
    }
  }
  return true;
}

bool _nearCoordinate(double a, double b) => (a - b).abs() < 1e-6;
