import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:zxing2/qrcode.dart';

import '../models/decoded_qr.dart';
import 'gray_image.dart';
import 'image_loader.dart';

/// Finds every QR code in an image.
///
/// zxing2 only reads one dark-on-light code per call, so this scans the image
/// several ways and blanks out each code it finds before looking for the next.
/// It yields to the event loop between scans so the page stays responsive.
class QrDecoder {
  const QrDecoder();

  /// Longest side, in pixels, that is scanned in one go.
  static const _maxScanSide = 2048;
  static const _maxCodes = 20;

  Future<List<DecodedQr>> decode(Uint8List bytes) async {
    final image = await loadImage(bytes);
    if (image == null) {
      throw const QrDecodeException('Unsupported or corrupt image.');
    }

    final found = <String>{};
    await _scanWithTiles(image.onWhite.shrinkToFit(_maxScanSide), found);

    // Light codes on a transparent background vanish on white.
    final onBlack = image.onBlack;
    if (found.isEmpty && onBlack != null) {
      await _scanWithTiles(onBlack.shrinkToFit(_maxScanSide), found);
    }

    // A small code in a big image may only be readable at full size.
    final full = image.onWhite;
    if (found.isEmpty && math.max(full.width, full.height) > _maxScanSide) {
      for (final tile in full.tiles(_maxScanSide, overlap: 512)) {
        await _scan(tile, found);
      }
    }
    return [for (final text in found) DecodedQr(text)];
  }

  Future<void> _scanWithTiles(GrayImage image, Set<String> found) async {
    await _scan(image, found);
    // With several codes in view zxing2 can mix up their corners and see none
    // of them, so look again at overlapping quarters.
    final side = (math.max(image.width, image.height) * 0.6).ceil();
    for (final tile in image.tiles(side, overlap: side ~/ 3)) {
      await _scan(tile, found);
    }
  }

  /// Adds every code readable in [image] to [found], blanking each one.
  Future<void> _scan(GrayImage image, Set<String> found) async {
    for (final inverted in const [false, true]) {
      for (var i = 0; i < _maxCodes; i++) {
        await Future<void>.delayed(Duration.zero);
        final result = _tryRead(image, inverted: inverted);
        if (result == null) break;
        found.add(_textOf(result));
        if (!_blank(image, result, inverted ? 0 : 255)) break;
      }
    }
  }

  Result? _tryRead(GrayImage image, {required bool inverted}) {
    final source = image.toLuminanceSource(inverted: inverted);
    try {
      return QRCodeReader().decode(BinaryBitmap(HybridBinarizer(source)));
    } on ReaderException {
      return null;
    }
  }

  /// Paints over the code at [result]. Returns false if its position is unknown.
  bool _blank(GrayImage image, Result result, int shade) {
    final points = result.resultPoints;
    final version = result.version;
    if (points.length < 3 || version == null) return false;
    // The points are the centres of the three corner squares, each 3.5 modules
    // in from the edge. Allow two modules more for distortion.
    final span = 17 + 4 * version - 7;
    image.fillParallelogram(
      origin: (points[1].x, points[1].y),
      cornerA: (points[2].x, points[2].y),
      cornerB: (points[0].x, points[0].y),
      margin: 5.5 / span,
      shade: shade,
    );
    return true;
  }

  /// zxing2 0.2.4 hands signed bytes to Dart's text codecs, which garbles every
  /// non-ASCII character. Decode those segments again from their raw bytes.
  String _textOf(Result result) {
    var text = result.text;
    final segments = result.resultMetadata[ResultMetadataType.byteSegments];
    if (segments is! List<Int8List>) return text;
    var from = 0;
    for (final segment in segments) {
      if (segment.every((b) => b >= 0)) continue;
      for (final garble in _garblers) {
        final garbled = garble(segment);
        final at = text.indexOf(garbled, from);
        if (at < 0) continue;
        final fixed = _decodeText(Uint8List.fromList(segment));
        text = text.replaceRange(at, at + garbled.length, fixed);
        from = at + fixed.length;
        break;
      }
    }
    return text;
  }

  static final _garblers = <String Function(List<int>)>[
    const Utf8Codec(allowMalformed: true).decode,
    const Latin1Codec(allowInvalid: true).decode,
    const AsciiCodec(allowInvalid: true).decode,
  ];

  static String _decodeText(Uint8List bytes) {
    try {
      return utf8.decode(bytes);
    } on FormatException {
      return latin1.decode(bytes);
    }
  }
}

class QrDecodeException implements Exception {
  const QrDecodeException(this.message);
  final String message;

  @override
  String toString() => message;
}
