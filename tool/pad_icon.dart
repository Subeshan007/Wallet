import 'dart:io';
import 'package:image/image.dart' as img;

/// Pads the app icon foreground to reduce adaptive icon cropping.
///
/// - Reads assets/icons/app_icon_foreground.png
/// - Centers it on a 512x512 transparent canvas
/// - Scales content to fit within a safe area (default 336x336 ~ 66%)
/// - Writes assets/icons/app_icon_foreground_padded.png
Future<void> main(List<String> args) async {
  const inputPath = 'assets/icons/app_icon_foreground.png';
  const outputPath = 'assets/icons/app_icon_foreground_padded.png';

  // Safe area target size (Android recommends keeping key artwork ~66% of full size)
  const int canvasSize = 512;
  const int safeSize = 336; // 512 * 0.65625

  if (!File(inputPath).existsSync()) {
    stderr.writeln('Input icon not found at $inputPath');
    exit(1);
  }

  final bytes = await File(inputPath).readAsBytes();
  final src = img.decodeImage(bytes);
  if (src == null) {
    stderr.writeln('Failed to decode PNG: $inputPath');
    exit(1);
  }

  // Compute target dimensions preserving aspect ratio within safeSize x safeSize
  int newW = src.width;
  int newH = src.height;
  // Use the smaller scale for width/height to guarantee fit
  final double s = [safeSize / src.width, safeSize / src.height].reduce((a, b) => a < b ? a : b);
  newW = (src.width * s).round();
  newH = (src.height * s).round();

  final resized = img.copyResize(src, width: newW, height: newH, interpolation: img.Interpolation.cubic);

  final canvas = img.Image(width: canvasSize, height: canvasSize);
  // Transparent background
  canvas.clear(img.ColorRgba8(0, 0, 0, 0));

  // Center the resized image
  final dx = ((canvasSize - newW) / 2).round();
  final dy = ((canvasSize - newH) / 2).round();
  img.compositeImage(canvas, resized, dstX: dx, dstY: dy);

  final outBytes = img.encodePng(canvas);
  await File(outputPath).writeAsBytes(outBytes);
  // ignore: unnecessary_brace_in_string_interps
  stdout.writeln('Wrote padded icon to $outputPath (content ${newW}x${newH} on ${canvasSize}x$canvasSize).');
}
