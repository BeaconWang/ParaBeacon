import 'dart:typed_data';
import 'dart:ui' as ui;

/// Rasterizes [picture] into PNG bytes of exactly [width] × [height] pixels.
///
/// Android runs Impeller on Vulkan, and Flutter 3.50.0–3.50.2 ship a readback
/// regression there (flutter/flutter#196627, flutter/flutter#196980): the
/// device-to-host copy behind the first `Image.toByteData()` is not ordered
/// after the snapshot's color-attachment writes, so roughly one read in four
/// returns a fully transparent, partly drawn, or previous raster. A following
/// read is always correct, so the bytes are only accepted once two consecutive
/// reads are byte-identical — the workaround recommended on those issues until
/// the engine fix (transfer-stage barrier, Flutter >= 3.50.3) reaches stable.
/// Skia (desktop, and Android with Impeller disabled) is not affected, but the
/// second read costs one re-encode and keeps every platform on one code path.
Future<Uint8List> rasterizePictureToPng(
  ui.Picture picture, {
  required int width,
  required int height,
}) async {
  if (width <= 0 || height <= 0) {
    throw ArgumentError('Invalid raster size: ${width}x$height.');
  }
  final image = await picture.toImage(width, height);
  try {
    Uint8List? previous;
    for (var attempt = 0; attempt < 4; attempt++) {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) continue;
      final bytes = data.buffer.asUint8List(
        data.offsetInBytes,
        data.lengthInBytes,
      );
      if (previous != null && _sameBytes(previous, bytes)) return bytes;
      previous = bytes;
    }
    if (previous != null) return previous;
    throw StateError('Could not encode the image.');
  } finally {
    image.dispose();
  }
}

bool _sameBytes(Uint8List a, Uint8List b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
