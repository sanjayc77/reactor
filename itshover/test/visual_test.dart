import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:image/image.dart' as img;
import 'package:test/test.dart';
import 'package:itshover/itshover.dart';
import 'package:reactor_ui/reactor_ui.dart';

void main() {
  final bool update = Platform.environment['UPDATE_GOLDENS'] == 'true';

  group('itshover Visual Regression Tests', () {
    final representativeIcons = [
      'angry-icon',
      'copy-icon',
      'refresh-icon',
      'checked-icon',
      'brain-circuit-icon',
      'chart-histogram-icon',
      'chart-pie-icon',
      'gamepad-icon',
      'layout-dashboard-icon',
      'rocket-icon',
      'battery-charging-icon',
      'camera-icon',
      'flame-icon',
      'wifi-icon',
      'brand-google-icon',
      'alarm-clock-plus-icon',
      'double-check-icon',
      'download-icon',
      'eye-off-icon',
      'lock-icon',
      'volume-2-icon',
      'shield-check',
      'terminal-icon',
      'trash-icon',
    ];

    for (final name in representativeIcons) {
      test('$name - start', () async {
        final spec = animatedIconRegistry[name]!;
        final painter = ItshoverStaticPainter(spec: spec);
        final bytes = await _renderPainter(painter);
        await _verifyGolden('$name-start', bytes, update);
      });

      test('$name - mid', () async {
        final spec = animatedIconRegistry[name]!;
        final player = TimelinePlayer<dynamic>();
        player.play(spec.startTimeline);
        player.seek((spec.startTimeline.durationMs * 0.5).round());

        final painter = ItshoverAnimatedPainter(
          spec: spec,
          playerState: player.currentValues,
        );
        final bytes = await _renderPainter(painter);
        await _verifyGolden('$name-mid', bytes, update);
      });

      test('$name - end', () async {
        final spec = animatedIconRegistry[name]!;
        final player = TimelinePlayer<dynamic>();
        player.play(spec.startTimeline);
        player.seek(spec.startTimeline.durationMs);

        final painter = ItshoverAnimatedPainter(
          spec: spec,
          playerState: player.currentValues,
        );
        final bytes = await _renderPainter(painter);
        await _verifyGolden('$name-end', bytes, update);
      });
    }
  });
}

Future<Uint8List> _renderPainter(Painter painter) async {
  const double size = 128.0;
  final view = TestView(
    viewId: 0,
    physicalSize: const ui.Size(size, size),
    devicePixelRatio: 1.0,
  );
  final mockHost = MockHost(view);

  final component = Render(
    constraints: BoxConstraints.tight(const ui.Size(size, size)),
    measure: (children) => Layout(
      size: const ui.Size(size, size),
      painter: painter,
    ),
  );

  view.mount(component, host: mockHost);
  view.renderer.reconcile();

  final picture = view.lastRenderedPicture;
  if (picture == null) {
    throw StateError('No picture rendered.');
  }

  view.renderer.dispose();

  final image = await picture.toImage(size.toInt(), size.toInt());
  final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
  return byteData!.buffer.asUint8List();
}

Future<void> _verifyGolden(String name, Uint8List bytes, bool update) async {
  final File goldenFile = File('test/goldens/$name.png');

  if (update || !goldenFile.existsSync()) {
    goldenFile.parent.createSync(recursive: true);
    goldenFile.writeAsBytesSync(bytes);
    return;
  }

  final goldenBytes = goldenFile.readAsBytesSync();
  final matches = _compareImages(bytes, goldenBytes);

  if (!matches) {
    final failureFile = File('test/goldens/failures/$name.png');
    failureFile.parent.createSync(recursive: true);
    failureFile.writeAsBytesSync(bytes);

    final diffBytes = _createDiff(bytes, goldenBytes);
    File('test/goldens/failures/${name}_diff.png').writeAsBytesSync(diffBytes);

    fail(
        'Difference detected in $name. See test/goldens/failures/${name}_diff.png');
  }
}

bool _compareImages(Uint8List actual, Uint8List golden) {
  final actualImg = img.decodePng(actual);
  final goldenImg = img.decodePng(golden);

  if (actualImg == null || goldenImg == null) return false;
  if (actualImg.width != goldenImg.width ||
      actualImg.height != goldenImg.height) {
    return false;
  }

  for (int y = 0; y < actualImg.height; y++) {
    for (int x = 0; x < actualImg.width; x++) {
      if (actualImg.getPixel(x, y) != goldenImg.getPixel(x, y)) {
        return false;
      }
    }
  }
  return true;
}

Uint8List _createDiff(Uint8List actual, Uint8List golden) {
  final actualImg = img.decodePng(actual)!;
  final goldenImg = img.decodePng(golden)!;

  final diff = img.Image(width: actualImg.width, height: actualImg.height);

  for (int y = 0; y < actualImg.height; y++) {
    for (int x = 0; x < actualImg.width; x++) {
      final p1 = actualImg.getPixel(x, y);
      final p2 = goldenImg.getPixel(x, y);

      if (p1 != p2) {
        diff.setPixel(x, y, img.ColorRgb8(255, 0, 0));
      } else {
        final luminance = img.getLuminance(p1);
        diff.setPixel(x, y,
            img.ColorRgb8(luminance ~/ 4, luminance ~/ 4, luminance ~/ 4));
      }
    }
  }

  return Uint8List.fromList(img.encodePng(diff));
}
