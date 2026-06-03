// Generates assets/icons/logo_padded.png — a 1024×1024 PNG with the
// logo centered on a transparent background. Used as the source for
// flutter_launcher_icons so the on-device icon doesn't fill the whole
// canvas edge-to-edge.
//
// Usage: dart run tool/pad_logo.dart
import 'dart:io';
import 'package:image/image.dart' as img;

Future<void> main() async {
  final src = img.decodePng(await File('assets/images/logo.png').readAsBytes());
  if (src == null) {
    stderr.writeln('Could not decode assets/images/logo.png');
    exit(1);
  }

  // Target a 1024 canvas; scale the logo to occupy ~70 % of the width so
  // there's a comfortable margin around it.
  const canvasSize = 1024;
  const targetWidth = 720; // 1024 * 0.70

  final ratio = targetWidth / src.width;
  final scaledHeight = (src.height * ratio).round();
  final resized = img.copyResize(
    src,
    width: targetWidth,
    height: scaledHeight,
    interpolation: img.Interpolation.cubic,
  );

  final canvas = img.Image(
    width: canvasSize,
    height: canvasSize,
    numChannels: 4,
  );
  // Fill fully transparent.
  img.fill(canvas, color: img.ColorRgba8(0, 0, 0, 0));

  final dx = (canvasSize - resized.width) ~/ 2;
  final dy = (canvasSize - resized.height) ~/ 2;
  img.compositeImage(canvas, resized, dstX: dx, dstY: dy);

  await File('assets/icons/logo_padded.png')
      .writeAsBytes(img.encodePng(canvas));
  stdout.writeln('Wrote assets/icons/logo_padded.png (1024x1024)');
}
