import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_image_compress/flutter_image_compress.dart';

class ImageDimensions {
  const ImageDimensions({required this.width, required this.height});

  final int width;
  final int height;
}

class CompressedImageResult {
  const CompressedImageResult({
    required this.fullBytes,
    required this.thumbnailBytes,
    required this.fullDimensions,
    required this.thumbnailDimensions,
    required this.mimeType,
    required this.exifStripped,
  });

  final Uint8List fullBytes;
  final Uint8List thumbnailBytes;
  final ImageDimensions fullDimensions;
  final ImageDimensions thumbnailDimensions;
  final String mimeType;
  final bool exifStripped;
}

/// Computes target dimensions preserving aspect ratio so the longest edge is
/// at most [maxLongestEdge]. Never upscales smaller images.
ImageDimensions computeScaledDimensions({
  required int width,
  required int height,
  required int maxLongestEdge,
}) {
  if (width <= 0 || height <= 0 || maxLongestEdge <= 0) {
    throw ArgumentError('Image dimensions and max edge must be positive.');
  }
  final longest = math.max(width, height);
  if (longest <= maxLongestEdge) {
    return ImageDimensions(width: width, height: height);
  }
  final scale = maxLongestEdge / longest;
  return ImageDimensions(
    width: math.max(1, (width * scale).round()),
    height: math.max(1, (height * scale).round()),
  );
}

abstract interface class ImageCompressor {
  static const int maxFullEdgePx = 2048;
  static const int maxThumbnailEdgePx = 480;

  /// Compresses raw image bytes, strips EXIF/GPS metadata, respects EXIF
  /// orientation via [autoCorrectionAngle], and returns full + thumbnail
  /// variants.
  Future<CompressedImageResult> compress({
    required Uint8List sourceBytes,
    required int sourceWidth,
    required int sourceHeight,
    String mimeType = 'image/webp',
    int fullQuality = 84,
    int thumbnailQuality = 78,
  });
}

final class FlutterImageCompressor implements ImageCompressor {
  const FlutterImageCompressor();

  @override
  Future<CompressedImageResult> compress({
    required Uint8List sourceBytes,
    required int sourceWidth,
    required int sourceHeight,
    String mimeType = 'image/webp',
    int fullQuality = 84,
    int thumbnailQuality = 78,
  }) async {
    if (sourceBytes.isEmpty) {
      throw ArgumentError('Source image bytes cannot be empty.');
    }
    final format = mimeType == 'image/jpeg'
        ? CompressFormat.jpeg
        : CompressFormat.webp;
    final fullTarget = computeScaledDimensions(
      width: sourceWidth,
      height: sourceHeight,
      maxLongestEdge: ImageCompressor.maxFullEdgePx,
    );
    final thumbTarget = computeScaledDimensions(
      width: sourceWidth,
      height: sourceHeight,
      maxLongestEdge: ImageCompressor.maxThumbnailEdgePx,
    );

    final fullBytes = await FlutterImageCompress.compressWithList(
      sourceBytes,
      minWidth: fullTarget.width,
      minHeight: fullTarget.height,
      quality: fullQuality,
      format: format,
      keepExif: false,
      autoCorrectionAngle: true,
    );
    final thumbBytes = await FlutterImageCompress.compressWithList(
      sourceBytes,
      minWidth: thumbTarget.width,
      minHeight: thumbTarget.height,
      quality: thumbnailQuality,
      format: format,
      keepExif: false,
      autoCorrectionAngle: true,
    );

    return CompressedImageResult(
      fullBytes: fullBytes,
      thumbnailBytes: thumbBytes,
      fullDimensions: fullTarget,
      thumbnailDimensions: thumbTarget,
      mimeType: format == CompressFormat.jpeg ? 'image/jpeg' : 'image/webp',
      exifStripped: true,
    );
  }
}
