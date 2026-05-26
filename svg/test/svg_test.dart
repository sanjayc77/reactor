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

  group('SvgPicture and VectorGraphic Reconciler Bailouts', () {
    test('SvgPicture bails out of reconciliation when props are equal', () {
      LoggingSvgPicture.renderCount = 0;
      late void Function() triggerUpdate;
      
      const svg = '<svg width="100" height="100"></svg>';
      
      final parent = ParentTestWidget(
        registerTrigger: (trigger) => triggerUpdate = trigger,
        childBuilder: () => const LoggingSvgPicture(
          svg,
          width: 100,
          height: 100,
        ),
      );

      final reconciler = Reconciler(parent, (_) {});
      reconciler.reconcile();
      
      // Initially renders once
      expect(LoggingSvgPicture.renderCount, equals(1));

      // Trigger update on parent, which builds an identical SvgPicture
      triggerUpdate();
      reconciler.reconcile();

      // SvgPicture has props and is const/identical, so it should NOT render again
      expect(LoggingSvgPicture.renderCount, equals(1));
    });

    test('SvgPicture re-renders when props change', () {
      LoggingSvgPicture.renderCount = 0;
      late void Function() triggerUpdate;
      
      const svg1 = '<svg width="100" height="100"></svg>';
      const svg2 = '<svg width="200" height="200"></svg>';
      
      var currentSvg = svg1;
      
      final parent = ParentTestWidget(
        registerTrigger: (trigger) => triggerUpdate = trigger,
        childBuilder: () => LoggingSvgPicture(
          currentSvg,
          width: 100,
          height: 100,
        ),
      );

      final reconciler = Reconciler(parent, (_) {});
      reconciler.reconcile();
      
      expect(LoggingSvgPicture.renderCount, equals(1));

      // Change props and trigger parent update
      currentSvg = svg2;
      triggerUpdate();
      reconciler.reconcile();

      // Should render again since props changed
      expect(LoggingSvgPicture.renderCount, equals(2));
    });

    test('VectorGraphic bails out of reconciliation when props are equal (stable bytes)', () {
      LoggingVectorGraphic.renderCount = 0;
      late void Function() triggerUpdate;
      
      final bytes = encodeSvg(
        xml: '<svg width="100" height="100"></svg>',
        debugName: 'test_bail',
        enableMaskingOptimizer: false,
        enableClippingOptimizer: false,
        enableOverdrawOptimizer: false,
      );
      
      final parent = ParentTestWidget(
        registerTrigger: (trigger) => triggerUpdate = trigger,
        childBuilder: () => LoggingVectorGraphic(
          bytes: bytes,
          width: 100,
          height: 100,
        ),
      );

      final reconciler = Reconciler(parent, (_) {});
      reconciler.reconcile();
      
      expect(LoggingVectorGraphic.renderCount, equals(1));

      // Trigger parent update with same bytes reference and other identical props
      triggerUpdate();
      reconciler.reconcile();

      // Should bail out and NOT render again
      expect(LoggingVectorGraphic.renderCount, equals(1));
    });

    test('VectorGraphic re-renders when other props change', () {
      LoggingVectorGraphic.renderCount = 0;
      late void Function() triggerUpdate;
      
      final bytes = encodeSvg(
        xml: '<svg width="100" height="100"></svg>',
        debugName: 'test_rerender',
        enableMaskingOptimizer: false,
        enableClippingOptimizer: false,
        enableOverdrawOptimizer: false,
      );
      var width = 100.0;
      
      final parent = ParentTestWidget(
        registerTrigger: (trigger) => triggerUpdate = trigger,
        childBuilder: () => LoggingVectorGraphic(
          bytes: bytes,
          width: width,
          height: 100,
        ),
      );

      final reconciler = Reconciler(parent, (_) {});
      reconciler.reconcile();
      
      expect(LoggingVectorGraphic.renderCount, equals(1));

      // Change width property and trigger update
      width = 200.0;
      triggerUpdate();
      reconciler.reconcile();

      // Should render again since width changed
      expect(LoggingVectorGraphic.renderCount, equals(2));
    });
  });
}

typedef TriggerCallback = void Function(void Function());

class ParentTestWidget extends Component {
  final TriggerCallback registerTrigger;
  final Component Function() childBuilder;

  const ParentTestWidget({
    required this.registerTrigger,
    required this.childBuilder,
  });

  @override
  Iterable<Component>? render() {
    final (count, setCount) = useState(0);
    registerTrigger(() => setCount(count + 1));
    return [childBuilder()];
  }
}

class LoggingSvgPicture extends SvgPicture {
  static int renderCount = 0;

  const LoggingSvgPicture(
    super.source, {
    super.key,
    super.width,
    super.height,
    super.fit,
    super.alignment,
    super.color,
    super.colorBlendMode,
  });

  @override
  Iterable<Component>? render() {
    renderCount++;
    return super.render();
  }
}

class LoggingVectorGraphic extends VectorGraphic {
  static int renderCount = 0;

  const LoggingVectorGraphic({
    super.key,
    required super.bytes,
    super.width,
    super.height,
    super.fit,
    super.alignment,
    super.color,
    super.colorBlendMode,
  });

  @override
  Iterable<Component>? render() {
    renderCount++;
    return super.render();
  }
}
