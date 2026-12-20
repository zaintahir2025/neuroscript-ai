import 'dart:io';

import 'package:image/image.dart' as img;

/// Builds branding and platform icons from a 1024x1024 master image.
/// Run after replacing assets/branding/app_icon_master.png with a new master.
void main() {
  final master = img.decodeImage(
    File('assets/branding/app_icon_master.png').readAsBytesSync(),
  )!;
  final corner = master.getPixel(0, 0);
  final hex =
      '#${corner.r.toInt().toRadixString(16).padLeft(2, '0')}'
              '${corner.g.toInt().toRadixString(16).padLeft(2, '0')}'
              '${corner.b.toInt().toRadixString(16).padLeft(2, '0')}'
          .toUpperCase();
  stdout.writeln('Sampled background color: $hex');

  // App branding assets.
  final icon512 = img.copyResize(
    master,
    width: 512,
    interpolation: img.Interpolation.average,
  );
  File('assets/branding/app_icon_512.png')
      .writeAsBytesSync(img.encodePng(icon512));
  final logo = rounded(master, 1024, (1024 * 0.22).round());
  File('assets/branding/app_logo.png').writeAsBytesSync(img.encodePng(logo));

  // Android launcher icons.
  const densities = {
    'mdpi': 1.0,
    'hdpi': 1.5,
    'xhdpi': 2.0,
    'xxhdpi': 3.0,
    'xxxhdpi': 4.0,
  };
  for (final entry in densities.entries) {
    final dir = 'android/app/src/main/res/mipmap-${entry.key}';
    final launcherSize = (48 * entry.value).round();
    final square = img.copyResize(
      master,
      width: launcherSize,
      interpolation: img.Interpolation.average,
    );
    File('$dir/ic_launcher.png').writeAsBytesSync(img.encodePng(square));
    File('$dir/ic_launcher_round.png').writeAsBytesSync(
      img.encodePng(rounded(master, launcherSize, launcherSize ~/ 2)),
    );

    // Adaptive foreground: transparent canvas, emblem scaled into the safe zone.
    final fgSize = (108 * entry.value).round();
    final canvas = img.Image(width: fgSize, height: fgSize, numChannels: 4);
    img.fill(canvas, color: img.ColorRgba8(0, 0, 0, 0));
    final inner = (fgSize * 0.78).round();
    final scaled = img.copyResize(
      master,
      width: inner,
      interpolation: img.Interpolation.average,
    );
    img.compositeImage(
      canvas,
      scaled,
      dstX: (fgSize - inner) ~/ 2,
      dstY: (fgSize - inner) ~/ 2,
    );
    File('$dir/ic_launcher_foreground.png')
        .writeAsBytesSync(img.encodePng(canvas));
  }

  // iOS app icons (square, no alpha).
  final iosDir = 'ios/Runner/Assets.xcassets/AppIcon.appiconset';
  for (final file in Directory(iosDir).listSync().whereType<File>()) {
    final name = file.uri.pathSegments.last;
    final size = int.tryParse(name.replaceAll('.png', ''));
    if (size == null || !name.endsWith('.png')) continue;
    final resized = img.copyResize(
      master,
      width: size,
      height: size,
      interpolation: img.Interpolation.average,
    );
    file.writeAsBytesSync(img.encodePng(resized));
  }

  // iOS launch images: rounded logo tile on transparent background.
  for (final entry in {
    'LaunchImage.png': 128,
    'LaunchImage@2x.png': 256,
    'LaunchImage@3x.png': 384,
  }.entries) {
    final resized = img.copyResize(
      logo,
      width: entry.value,
      height: entry.value,
      interpolation: img.Interpolation.average,
    );
    File('ios/Runner/Assets.xcassets/LaunchImage.imageset/${entry.key}')
        .writeAsBytesSync(img.encodePng(resized));
  }
}

img.Image rounded(img.Image source, int size, int radius) {
  final resized = img.copyResize(
    source,
    width: size,
    height: size,
    interpolation: img.Interpolation.average,
  );
  final out = img.Image(width: size, height: size, numChannels: 4);
  img.fill(out, color: img.ColorRgba8(0, 0, 0, 0));
  for (var y = 0; y < size; y++) {
    for (var x = 0; x < size; x++) {
      if (!_insideRounded(x, y, size, radius)) continue;
      final p = resized.getPixel(x, y);
      out.setPixelRgba(x, y, p.r.toInt(), p.g.toInt(), p.b.toInt(), 255);
    }
  }
  return out;
}

bool _insideRounded(int x, int y, int size, int radius) {
  final cx = x < radius ? radius : (x >= size - radius ? size - radius - 1 : x);
  final cy = y < radius ? radius : (y >= size - radius ? size - radius - 1 : y);
  final dx = x - cx;
  final dy = y - cy;
  return dx * dx + dy * dy <= radius * radius;
}
