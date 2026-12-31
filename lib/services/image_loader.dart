import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:image/image.dart' as img;

import 'gray_image.dart';

/// A decoded image in grayscale, flattened onto a background.
class LoadedImage {
  LoadedImage(this.onWhite, this.onBlack);

  final GrayImage onWhite;

  /// Null when the image is fully opaque, as it would equal [onWhite].
  final GrayImage? onBlack;
}

/// Decodes [bytes], or returns null if they are not a supported image.
///
/// The browser's own decoder is much faster than Dart code and doesn't block
/// the page. The `image` package covers formats it can't read, such as TIFF.
Future<LoadedImage?> loadImage(Uint8List bytes) async =>
    await _loadNative(bytes) ?? _loadWithDart(bytes);

Future<LoadedImage?> _loadNative(Uint8List bytes) async {
  ui.Codec? codec;
  ui.Image? image;
  try {
    codec = await ui.instantiateImageCodec(bytes);
    image = (await codec.getNextFrame()).image;
    final data = await image.toByteData();
    if (data == null) return null;
    return _flatten(image.width, image.height, Uint8List.sublistView(data));
  } catch (_) {
    // The engine reports unreadable images with different types per platform.
    return null;
  } finally {
    image?.dispose();
    codec?.dispose();
  }
}

LoadedImage? _loadWithDart(Uint8List bytes) {
  final img.Image? decoded;
  try {
    decoded = img.decodeImage(bytes);
  } catch (_) {
    // Truncated files make some decoders throw instead of returning null.
    return null;
  }
  if (decoded == null) return null;
  final rgba = Uint8List(decoded.width * decoded.height * 4);
  var i = 0;
  for (final pixel in decoded) {
    // Normalized values, because channels may be 1 to 32 bits deep.
    final alpha = pixel.aNormalized;
    rgba[i++] = (pixel.rNormalized * alpha * 255).round();
    rgba[i++] = (pixel.gNormalized * alpha * 255).round();
    rgba[i++] = (pixel.bNormalized * alpha * 255).round();
    rgba[i++] = (alpha * 255).round();
  }
  return _flatten(decoded.width, decoded.height, rgba);
}

/// Converts RGBA pixels, premultiplied by alpha, to grayscale.
LoadedImage _flatten(int width, int height, Uint8List rgba) {
  final onBlack = Uint8List(width * height);
  final onWhite = Uint8List(width * height);
  var opaque = true;
  for (var i = 0, p = 0; i < onBlack.length; i++, p += 4) {
    final gray = (rgba[p] + 2 * rgba[p + 1] + rgba[p + 2]) >> 2;
    final alpha = rgba[p + 3];
    if (alpha != 255) opaque = false;
    onBlack[i] = gray;
    onWhite[i] = gray + 255 - alpha;
  }
  return LoadedImage(
    GrayImage(width, height, onWhite),
    opaque ? null : GrayImage(width, height, onBlack),
  );
}
