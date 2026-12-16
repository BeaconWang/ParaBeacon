import 'metar_qnh_parser.dart';

/// Decoded METAR observation fields shown on the weather screen.
class MetarObservation {
  const MetarObservation({
    required this.raw,
    required this.stationCode,
    this.observedAt,
    this.windDirectionDeg,
    this.windSpeedKmh,
    this.windGustKmh,
    this.windVariable = false,
    this.visibilityMeters,
    this.clouds = const [],
    this.weather = const [],
    this.temperatureC,
    this.dewPointC,
    this.qnhHpa,
    this.latitude,
    this.longitude,
    required this.flightCategory,
  });

  final String raw;
  final String stationCode;
  final DateTime? observedAt;
  final double? windDirectionDeg;
  final double? windSpeedKmh;
  final double? windGustKmh;
  final bool windVariable;
  final double? visibilityMeters;
  final List<MetarCloudLayer> clouds;
  final List<String> weather;
  final double? temperatureC;
  final double? dewPointC;
  final double? qnhHpa;
  final double? latitude;
  final double? longitude;
  final MetarFlightCategory flightCategory;

  /// Lowest broken/overcast layer height (feet AGL), or null when clear.
  int? get ceilingFt {
    int? lowest;
    for (final c in clouds) {
      if (c.cover == 'BKN' || c.cover == 'OVC' || c.cover == 'VV') {
        final h = c.heightFt;
        if (h != null && (lowest == null || h < lowest)) lowest = h;
      }
    }
    return lowest;
  }

  /// Decodes the raw METAR text into the structured observation.
  static MetarObservation? tryParse(
    String raw, {
    DateTime? fallbackTime,
    double? latitude,
    double? longitude,
  }) {
    final text = raw.trim();
    if (text.isEmpty) return null;
    final tokens = text.split(RegExp(r'\s+'));
    final station =
        MetarQnhParser.parseStationCode(text) ??
        tokens
            .map((t) => t.toUpperCase())
            .firstWhere(
              (t) => t != 'AUTO' && RegExp(r'^[A-Z][A-Z0-9]{3}$').hasMatch(t),
              orElse: () => '',
            );
    if (station.isEmpty) return null;

    DateTime? time = fallbackTime;
    double? windDir;
    double? windSpeed;
    double? windGust;
    var windVariable = false;
    double? visibility;
    final clouds = <MetarCloudLayer>[];
    final weather = <String>[];
    double? tempC;
    double? dewC;

    final windRe = RegExp(r'^(\d{3}|VRB)(\d{2,3})(?:G(\d{2,3}))?(KT|MPS|KMH)$');
    final cloudRe = RegExp(r'^(FEW|SCT|BKN|OVC|VV)(\d{3}|///)(?:CB|TCU)?$');
    final wxRe = RegExp(
      r'^[+-]?(?:VC)?(?:MI|PR|BC|DR|BL|SH|TS|FZ)?'
      r'(?:DZ|RA|SN|SG|IC|PL|GR|GS|UP|BR|FG|FU|VA|DU|SA|HZ|PY|PO|SQ|FC|SS|DS)+$',
    );
    final tempRe = RegExp(r'^(M?\d{2})/(M?\d{2})$');
    final timeRe = RegExp(r'^(\d{2})(\d{2})(\d{2})Z$');

    for (final token in tokens) {
      final upper = token.toUpperCase();
      final tm = timeRe.firstMatch(upper);
      if (tm != null && time == null) {
        final day = int.parse(tm.group(1)!);
        final hour = int.parse(tm.group(2)!);
        final min = int.parse(tm.group(3)!);
        final now = DateTime.now().toUtc();
        var dt = DateTime.utc(now.year, now.month, day, hour, min);
        if (dt.month == 1 && now.month == 12 && day > 20) {
          dt = DateTime.utc(now.year - 1, 12, day, hour, min);
        } else if (dt.month == 12 && now.month == 1 && day < 10) {
          dt = DateTime.utc(now.year + 1, 1, day, hour, min);
        }
        time = dt;
        continue;
      }
      final wm = windRe.firstMatch(upper);
      if (wm != null) {
        windVariable = wm.group(1) == 'VRB';
        windDir = windVariable ? null : double.tryParse(wm.group(1)!);
        var speed = double.tryParse(wm.group(2)!) ?? 0;
        var gust = wm.group(3) == null ? null : double.tryParse(wm.group(3)!);
        final unit = wm.group(4)!;
        if (unit == 'MPS') {
          speed *= 3.6;
          if (gust != null) gust *= 3.6;
        } else if (unit == 'KT') {
          speed *= 1.852;
          if (gust != null) gust *= 1.852;
        }
        windSpeed = speed;
        windGust = gust;
        continue;
      }
      if (upper == 'CAVOK') {
        visibility = 10000;
        continue;
      }
      final cm = cloudRe.firstMatch(upper);
      if (cm != null) {
        final hStr = cm.group(2)!;
        clouds.add(
          MetarCloudLayer(
            cover: cm.group(1)!,
            heightFt: hStr == '///' ? null : int.tryParse(hStr)! * 100,
          ),
        );
        continue;
      }
      final tdm = tempRe.firstMatch(upper);
      if (tdm != null && tempC == null) {
        tempC = _parseTemp(tdm.group(1)!);
        dewC = _parseTemp(tdm.group(2)!);
        continue;
      }
      if (wxRe.hasMatch(upper) &&
          !upper.contains('KT') &&
          upper != 'AUTO' &&
          upper != 'COR') {
        weather.add(upper);
        continue;
      }
      // Visibility: 4-digit metres (e.g. 9999, 4500) or statute miles.
      if (RegExp(r'^\d{4}$').hasMatch(upper)) {
        final v = int.tryParse(upper);
        if (v != null && visibility == null) {
          // 9999 is the METAR encoding for "10 km or more".
          visibility = upper == '9999' ? 10000 : v.toDouble();
        }
      } else if (RegExp(r'^\d+SM$').hasMatch(upper) ||
          RegExp(r'^\d+/\d+SM$').hasMatch(upper)) {
        final numPart = upper.replaceAll('SM', '');
        if (numPart.contains('/')) {
          final parts = numPart.split('/');
          if (parts.length == 2) {
            final a = double.tryParse(parts[0]);
            final b = double.tryParse(parts[1]);
            if (a != null && b != null && b != 0) {
              visibility ??= a / b * 1609.344;
            }
          }
        } else {
          final v = double.tryParse(numPart);
          if (v != null) visibility ??= v * 1609.344;
        }
      }
    }

    final qnh = MetarQnhParser.parseQnhHpa(text);
    final category = _categoryFor(visibility, _ceilingFtOf(clouds));
    return MetarObservation(
      raw: text,
      stationCode: station,
      observedAt: time?.toLocal(),
      windDirectionDeg: windDir,
      windSpeedKmh: windSpeed,
      windGustKmh: windGust,
      windVariable: windVariable,
      visibilityMeters: visibility,
      clouds: clouds,
      weather: weather,
      temperatureC: tempC,
      dewPointC: dewC,
      qnhHpa: qnh,
      latitude: latitude,
      longitude: longitude,
      flightCategory: category,
    );
  }

  static double? _parseTemp(String s) {
    final neg = s.startsWith('M');
    final v = double.tryParse(neg ? s.substring(1) : s);
    if (v == null) return null;
    return neg ? -v : v;
  }

  static int? _ceilingFtOf(List<MetarCloudLayer> clouds) {
    int? lowest;
    for (final c in clouds) {
      if (c.cover == 'BKN' || c.cover == 'OVC' || c.cover == 'VV') {
        final h = c.heightFt;
        if (h != null && (lowest == null || h < lowest)) lowest = h;
      }
    }
    return lowest;
  }

  static MetarFlightCategory _categoryFor(double? visibilityM, int? ceilingFt) {
    final vis = visibilityM ?? 10000;
    final ceil = ceilingFt ?? 100000;
    if (vis < 1600 || ceil < 500) return MetarFlightCategory.lifr;
    if (vis < 5000 || ceil < 1000) return MetarFlightCategory.ifr;
    if (vis < 8000 || ceil < 1500) return MetarFlightCategory.mvfr;
    return MetarFlightCategory.vfr;
  }
}

class MetarCloudLayer {
  const MetarCloudLayer({required this.cover, this.heightFt});
  final String cover;
  final int? heightFt;

  String get label {
    if (heightFt == null) return cover;
    return '$cover ${(heightFt! / 100).round()}00 ft';
  }
}

enum MetarFlightCategory {
  vfr('VFR'),
  mvfr('MVFR'),
  ifr('IFR'),
  lifr('LIFR');

  const MetarFlightCategory(this.label);
  final String label;
}
