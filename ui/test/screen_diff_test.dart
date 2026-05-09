import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:image/image.dart' as img;
import 'package:reactor_ui/reactor_ui.dart';
import 'package:reactor_ui/src/system/layout_system.dart';
import 'package:gallery/gallery.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final bool update = Platform.environment['UPDATE_GOLDENS'] == 'true';
  final String? singleView = Platform.environment['VIEW'];

  final Map<String, Component> targetScenarios;
  if (singleView != null) {
    if (!viewRegistry.containsKey(singleView)) {
      print('Error: Scenario "$singleView" not found.');
      exit(1);
    }
    targetScenarios = {singleView: viewRegistry[singleView]!};
  } else {
    targetScenarios = viewRegistry;
  }

  // Load system fonts for headless rendering
  setUpAll(() async {
    final fontPaths = [
      'test/assets/fonts/Arial.ttf',
      'test/assets/fonts/Arial Bold.ttf',
      'test/assets/fonts/Arial Italic.ttf',
      'test/assets/fonts/Arial Black.ttf',
    ];

    for (final path in fontPaths) {
      final file = File(path);
      if (file.existsSync()) {
        final bytes = file.readAsBytesSync();
        await FontManager.instance.register(bytes, 'Arial');
      }
    }
  });

  group('Screen Diffs', () {
    for (final entry in targetScenarios.entries) {
      final name = entry.key;
      final component = entry.value;

      test(name, () async {
        final bytes = await _renderScenario(component);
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
          File('test/goldens/failures/${name}_diff.png')
              .writeAsBytesSync(diffBytes);

          fail(
              'Difference detected in $name. See test/goldens/failures/${name}_diff.png');
        }
      });
    }
  });
}

Future<Uint8List> _renderScenario(Component scenario) async {
  const double width = 1024;
  const double height = 1024;

  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);

  late List<Layout> layoutResults;

  final reconciler = reconcile(
    Gather<Layout>(
      children: [
        ContextProvider<BoxConstraints>(
          context: constraintsContext,
          value: const BoxConstraints(
            minWidth: width,
            maxWidth: width,
            minHeight: height,
            maxHeight: height,
          ),
          child: scenario,
        ),
      ],
      then: (results) {
        layoutResults = results;
        return null;
      },
    ),
    (update) {},
  );

  while (reconciler.needsReconcile) {
    reconciler.reconcile();
  }

  for (final layout in layoutResults) {
    print('  Painting layout at ${layout.offset}, size ${layout.size}');
    LayoutSystem.paintNode(canvas, ui.Offset.zero, layout, ThemeData.light());
  }

  final picture = recorder.endRecording();
  final image = await picture.toImage(width.toInt(), height.toInt());
  final byteData = await image.toByteData(format: ui.ImageByteFormat.png);

  return byteData!.buffer.asUint8List();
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
        // Red for difference
        diff.setPixel(x, y, img.ColorRgb8(255, 0, 0));
      } else {
        // Faded original for background
        final luminance = img.getLuminance(p1);
        diff.setPixel(x, y,
            img.ColorRgb8(luminance ~/ 4, luminance ~/ 4, luminance ~/ 4));
      }
    }
  }

  return Uint8List.fromList(img.encodePng(diff));
}
