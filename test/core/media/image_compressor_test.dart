import 'package:beauty/core/media/image_compressor.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('computeScaledDimensions caps longest edge to 2048px full size', () {
    final scaled = computeScaledDimensions(
      width: 4096,
      height: 3072,
      maxLongestEdge: ImageCompressor.maxFullEdgePx,
    );
    expect(scaled.width, 2048);
    expect(scaled.height, 1536);
  });

  test('computeScaledDimensions caps portrait longest edge to 480px thumb', () {
    final scaled = computeScaledDimensions(
      width: 1200,
      height: 2400,
      maxLongestEdge: ImageCompressor.maxThumbnailEdgePx,
    );
    expect(scaled.width, 240);
    expect(scaled.height, 480);
  });

  test('computeScaledDimensions does not upscale small images', () {
    final scaled = computeScaledDimensions(
      width: 300,
      height: 200,
      maxLongestEdge: ImageCompressor.maxThumbnailEdgePx,
    );
    expect(scaled.width, 300);
    expect(scaled.height, 200);
  });

  test('computeScaledDimensions rejects non-positive dimensions', () {
    expect(
      () => computeScaledDimensions(width: 0, height: 100, maxLongestEdge: 480),
      throwsArgumentError,
    );
  });
}
