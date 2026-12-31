import 'dart:math' as math;
import 'dart:typed_data';

import 'package:zxing2/qrcode.dart';

/// An 8-bit grayscale image.
class GrayImage {
  GrayImage(this.width, this.height, this.pixels)
    : assert(pixels.length == width * height);

  final int width;
  final int height;
  final Uint8List pixels;

  /// Averages blocks of pixels until neither side is longer than [maxSide].
  /// Returns this image if it already fits.
  GrayImage shrinkToFit(int maxSide) {
    final factor = (math.max(width, height) / maxSide).ceil();
    if (factor <= 1) return this;
    final w = math.max(1, width ~/ factor);
    final h = math.max(1, height ~/ factor);
    final xSpan = math.min(factor, width);
    final ySpan = math.min(factor, height);
    final out = Uint8List(w * h);
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        var sum = 0;
        for (var dy = 0; dy < ySpan; dy++) {
          final row = (y * factor + dy) * width + x * factor;
          for (var dx = 0; dx < xSpan; dx++) {
            sum += pixels[row + dx];
          }
        }
        out[y * w + x] = sum ~/ (xSpan * ySpan);
      }
    }
    return GrayImage(w, h, out);
  }

  /// Copies of overlapping squares, up to [side] wide, that cover the image.
  Iterable<GrayImage> tiles(int side, {required int overlap}) sync* {
    for (final top in _starts(height, side, overlap)) {
      for (final left in _starts(width, side, overlap)) {
        final w = math.min(side, width - left);
        final h = math.min(side, height - top);
        final out = Uint8List(w * h);
        for (var y = 0; y < h; y++) {
          out.setRange(y * w, (y + 1) * w, pixels, (top + y) * width + left);
        }
        yield GrayImage(w, h, out);
      }
    }
  }

  static List<int> _starts(int length, int side, int overlap) {
    if (length <= side) return const [0];
    final count = ((length - side) / (side - overlap)).ceil() + 1;
    return [for (var i = 0; i < count; i++) (length - side) * i ~/ (count - 1)];
  }

  /// Fills the parallelogram spanned by [cornerA] and [cornerB] from [origin],
  /// grown on every side by [margin] (a fraction of its size).
  void fillParallelogram({
    required (double, double) origin,
    required (double, double) cornerA,
    required (double, double) cornerB,
    required double margin,
    required int shade,
  }) {
    final (ox, oy) = origin;
    final (ax, ay) = (cornerA.$1 - ox, cornerA.$2 - oy);
    final (bx, by) = (cornerB.$1 - ox, cornerB.$2 - oy);
    final det = ax * by - ay * bx;
    if (det == 0) return;

    // Bounding box of the grown parallelogram.
    final reach = 1 + 2 * margin;
    final startX = ox - margin * (ax + bx);
    final startY = oy - margin * (ay + by);
    final left = startX + reach * (math.min(ax, 0) + math.min(bx, 0));
    final right = startX + reach * (math.max(ax, 0) + math.max(bx, 0));
    final top = startY + reach * (math.min(ay, 0) + math.min(by, 0));
    final bottom = startY + reach * (math.max(ay, 0) + math.max(by, 0));

    final x0 = math.max(0, left.floor());
    final x1 = math.min(width - 1, right.ceil());
    final y0 = math.max(0, top.floor());
    final y1 = math.min(height - 1, bottom.ceil());
    for (var y = y0; y <= y1; y++) {
      for (var x = x0; x <= x1; x++) {
        final (px, py) = (x - ox, y - oy);
        final a = (px * by - py * bx) / det;
        final b = (ax * py - ay * px) / det;
        if (a >= -margin &&
            a <= 1 + margin &&
            b >= -margin &&
            b <= 1 + margin) {
          pixels[y * width + x] = shade;
        }
      }
    }
  }

  LuminanceSource toLuminanceSource({bool inverted = false}) {
    final Uint8List source;
    if (inverted) {
      source = Uint8List(pixels.length);
      for (var i = 0; i < source.length; i++) {
        source[i] = 255 - pixels[i];
      }
    } else {
      source = pixels;
    }
    return RGBLuminanceSource.crop(
      Int8List.sublistView(source),
      width,
      height,
      0,
      0,
      width,
      height,
    );
  }
}
