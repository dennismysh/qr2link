import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:qr2link/services/qr_decoder.dart';
import 'package:zxing2/qrcode.dart' as zx;

final _white = img.ColorRgb8(255, 255, 255);
final _black = img.ColorRgb8(0, 0, 0);

img.Image _canvas(int width, int height, [img.Color? color]) => img.fill(
  img.Image(width: width, height: height),
  color: color ?? _white,
);

/// Draws a QR code for [text], with its quiet zone, at ([left], [top]).
void _drawQr(
  img.Image image,
  String text, {
  int left = 0,
  int top = 0,
  int module = 6,
  img.Color? dark,
  img.Color? light,
}) {
  final hints = zx.EncodeHints()
    ..put(zx.EncodeHintType.characterSet, zx.CharacterSetECI.UTF8);
  final matrix = zx.Encoder.encode(
    text,
    zx.ErrorCorrectionLevel.m,
    hints: hints,
  ).matrix!;
  for (var y = -4; y < matrix.height + 4; y++) {
    for (var x = -4; x < matrix.width + 4; x++) {
      final isDark =
          x >= 0 &&
          y >= 0 &&
          x < matrix.width &&
          y < matrix.height &&
          matrix.get(x, y) == 1;
      final x1 = left + (x + 4) * module;
      final y1 = top + (y + 4) * module;
      img.fillRect(
        image,
        x1: x1,
        y1: y1,
        x2: x1 + module - 1,
        y2: y1 + module - 1,
        color: isDark ? dark ?? _black : light ?? _white,
        alphaBlend: false,
      );
    }
  }
}

Future<List<String>> _decode(img.Image image) async {
  final results = await const QrDecoder().decode(img.encodePng(image));
  return [for (final r in results) r.raw];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const decoder = QrDecoder();
  const url = 'https://example.com/a';

  test('decodes a QR code PNG into a URL', () async {
    final bytes = File('test/fixtures/sample_qr.png').readAsBytesSync();
    final results = await decoder.decode(bytes);

    expect(results, hasLength(1));
    expect(results.first.raw, 'https://example.com/qr2link');
    expect(results.first.isUrl, isTrue);
    expect(results.first.uri?.host, 'example.com');
  });

  test('returns an empty list when no QR is present', () async {
    expect(await _decode(_canvas(64, 64)), isEmpty);
  });

  test('throws QrDecodeException on non-image bytes', () {
    final junk = Uint8List.fromList(List<int>.generate(64, (i) => i));
    expect(decoder.decode(junk), throwsA(isA<QrDecodeException>()));
  });

  test('reads a light code on a dark page', () async {
    final page = _canvas(600, 400, img.ColorRgb8(18, 18, 18));
    _drawQr(page, url, left: 200, top: 100, dark: _white, light: _black);
    expect(await _decode(page), [url]);
  });

  for (final (name, dark) in [('black', 0), ('white', 255)]) {
    test('reads a $name code on a transparent background', () async {
      final page = img.Image(width: 300, height: 300, numChannels: 4);
      _drawQr(
        page,
        url,
        dark: img.ColorRgba8(dark, dark, dark, 255),
        light: img.ColorRgba8(0, 0, 0, 0),
      );
      expect(await _decode(page), [url]);
    });
  }

  for (final (name, encode) in [
    ('PNG', img.encodePng),
    ('TIFF', img.encodeTiff),
  ]) {
    test('reads a 16-bit $name', () async {
      final page = img.Image(
        width: 300,
        height: 300,
        format: img.Format.uint16,
      );
      img.fill(page, color: img.ColorUint16.rgb(0xF100, 0xF100, 0xF100));
      _drawQr(
        page,
        url,
        dark: img.ColorUint16.rgb(0x1080, 0x1080, 0x1080),
        light: img.ColorUint16.rgb(0xF100, 0xF100, 0xF100),
      );
      final results = await decoder.decode(encode(page));
      expect(results.map((r) => r.raw), [url]);
    });
  }

  test('reads every code in an image', () async {
    final page = _canvas(1200, 800);
    final urls = [for (var i = 0; i < 6; i++) 'https://example.com/$i'];
    for (final (i, text) in urls.indexed) {
      _drawQr(page, text, left: 60 + (i % 3) * 380, top: 80 + (i ~/ 3) * 360);
    }
    expect(await _decode(page), unorderedEquals(urls));
  });

  test('lists a code that appears twice only once', () async {
    final page = _canvas(900, 400);
    _drawQr(page, url, left: 40, top: 60);
    _drawQr(page, url, left: 520, top: 60);
    expect(await _decode(page), [url]);
  });

  test('reads a small code in a very large image', () async {
    final page = _canvas(5000, 4000);
    _drawQr(page, url, left: 3500, top: 2700, module: 3);
    expect(await _decode(page), [url]);
  });

  for (final text in [
    'https://example.com/é',
    'https://例え.jp/パス',
    'Привет 👋',
  ]) {
    test('keeps non-ASCII text intact: $text', () async {
      final page = _canvas(400, 400);
      _drawQr(page, text);
      expect(await _decode(page), [text]);
    });
  }

  test('keeps UTF-8 text intact when the code names no charset', () async {
    // Encoding the UTF-8 bytes as Latin-1 leaves out the charset marker, as
    // most QR generators do.
    const text = 'https://example.com/é';
    final page = _canvas(400, 400);
    final matrix = zx.Encoder.encode(
      latin1.decode(utf8.encode(text)),
      zx.ErrorCorrectionLevel.m,
    ).matrix!;
    for (var y = 0; y < matrix.height * 8; y++) {
      for (var x = 0; x < matrix.width * 8; x++) {
        if (matrix.get(x ~/ 8, y ~/ 8) == 1) {
          page.setPixel(x + 40, y + 40, _black);
        }
      }
    }
    expect(await _decode(page), [text]);
  });
}
