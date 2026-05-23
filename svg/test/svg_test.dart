import 'dart:io' as io;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:reactor_ui/reactor_ui.dart';
import 'package:reactor_svg/reactor_svg.dart';
import 'package:vector_graphics_codec/vector_graphics_codec.dart';
import 'package:vector_graphics_compiler/vector_graphics_compiler.dart';
import 'package:reactor_svg/src/listener.dart';
import 'package:test/test.dart';

void main() {

  group('reactor_svg Listener & Decoder tests', () {
    test('Decodes basic SVG rect correctly', () {
      const svg = '''
<svg width="200" height="100">
  <rect x="20" y="10" width="160" height="80" fill="#FF0000" />
</svg>
''';
      final bytes = encodeSvg(
        xml: svg,
        debugName: 'rect_test',
        enableMaskingOptimizer: false,
        enableClippingOptimizer: false,
        enableOverdrawOptimizer: false,
      );
      expect(bytes, isNotEmpty);

      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder);
      final listener = ReactorVectorGraphicsListener(canvas: canvas);
      VectorGraphicsCodec().decode(ByteData.sublistView(bytes), listener);
      final picture = recorder.endRecording();

      expect(listener.size.width, equals(200));
      expect(listener.size.height, equals(100));
      expect(listener.paths, hasLength(1));
      expect(listener.paints, isNotEmpty);

      picture.dispose();
    });

    test('extractVectorPath retrieves exact path bounds', () {
      const svg = '''
<svg width="200" height="200">
    <rect x="50" y="50" width="100" height="100" />
</svg>
''';
      final bytes = encodeSvg(
        xml: svg,
        debugName: 'bounds_test',
        enableMaskingOptimizer: false,
        enableClippingOptimizer: false,
        enableOverdrawOptimizer: false,
      );
      final path = extractVectorPath(bytes);

      expect(path, isNotNull);
      final bounds = path.getBounds();
      expect(bounds.left, equals(50.0));
      expect(bounds.top, equals(50.0));
      expect(bounds.width, equals(100.0));
      expect(bounds.height, equals(100.0));
    });
  });

  group('VectorGraphic & SvgPicture Reconciler Rendering', () {
    test('renders SvgPicture string component successfully', () {
      const svg = '''
<svg width="100" height="100">
  <circle cx="50" cy="50" r="40" fill="#0000FF" />
</svg>
''';

      final widget = SvgPicture(
        svg,
        width: 150,
        height: 150,
        fit: BoxFit.cover,
      );

      int updateCount = 0;
      final reconciler = Reconciler(widget, (_) => updateCount++);
      
      expect(() => reconciler.reconcile(), returnsNormally);
      expect(reconciler.needsReconcile, isFalse);
    });

    test('Decodes compiled tiger.vg asset correctly', () {
      final file = io.File('example/assets/tiger.vg');
      final bytes = file.readAsBytesSync();
      expect(bytes, isNotEmpty);

      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder);
      final listener = ReactorVectorGraphicsListener(canvas: canvas);
      VectorGraphicsCodec().decode(ByteData.sublistView(bytes), listener);
      final picture = recorder.endRecording();

      expect(listener.size, isNotNull);
      expect(listener.paths, isNotEmpty);
      
      final path = extractVectorPath(bytes);
      expect(path, isNotNull);

      picture.dispose();
    });
  });
}
