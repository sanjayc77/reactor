import 'package:reactor_core/reactor_core.dart';
import 'package:test/test.dart';

final List<String> cpuLogs = [];
final List<String> gpuLogs = [];

class CpuLeaf extends Component {
  final String id;
  const CpuLeaf(this.id);

  @override
  get props => (id,);

  @override
  Iterable<Component>? render() {
    cpuLogs.add('CpuLeaf: $id');
    return null;
  }
}

class CpuCanvasSubtree extends Component {
  final Portal portal;
  const CpuCanvasSubtree(this.portal);

  @override
  Iterable<Component>? render() {
    final signalValue = useSignal<String>(portal);
    cpuLogs.add('CpuCanvasSubtree: signalValue=$signalValue');
    return null;
  }
}

class CpuApp extends Component {
  final Portal portal;
  final void Function(QuoteState) onQuoteState;
  const CpuApp({required this.portal, required this.onQuoteState});

  @override
  Iterable<Component>? render() {
    cpuLogs.add('CpuApp');
    return [
      const CpuLeaf('sibling'),
      Unquote(
        portal: portal,
        children: [
          QuoteStateGrabber(portal: portal, onQuoteState: onQuoteState),
          CpuCanvasSubtree(portal),
        ],
      )
    ];
  }
}

class QuoteStateGrabber extends Component {
  final Portal portal;
  final void Function(QuoteState) onQuoteState;
  const QuoteStateGrabber({required this.portal, required this.onQuoteState});

  @override
  Iterable<Component>? render() {
    final state = useContext(portal);
    onQuoteState(state);
    return null;
  }
}

class GpuApp extends Component {
  final Portal portal;
  final String? signalValue;
  const GpuApp({required this.portal, this.signalValue});

  @override
  Iterable<Component>? render() {
    gpuLogs.add('GpuApp: signalValue=$signalValue');
    return [
      Signal<String>(portal: portal, value: signalValue),
    ];
  }
}

void main() {
  setUp(() {
    cpuLogs.clear();
    gpuLogs.clear();
  });

  group('Cross-Reconciler Portals', () {
    test(
        'subscribes, signals, and updates CPU tree selectively',
        () {
      const testPortal = Portal('testPortal');
      QuoteState? capturedQuoteState;

      // 1. Initialize CPU Reconciler
      final cpuReconciler = Reconciler(
        CpuApp(
          portal: testPortal,
          onQuoteState: (state) {
            capturedQuoteState = state;
          },
        ),
        (reconciler) {},
      );

      cpuReconciler.reconcile();
      expect(capturedQuoteState, isNotNull);
      expect(cpuLogs, [
        'CpuApp',
        'CpuLeaf: sibling',
        'CpuCanvasSubtree: signalValue=null',
      ]);
      cpuLogs.clear();

      // 2. Initialize GPU Reconciler with the captured QuoteState
      final gpuReconciler = Reconciler(
        ContextProvider<QuoteState>(
          context: testPortal,
          value: capturedQuoteState!,
          child: const GpuApp(portal: testPortal, signalValue: 'frame_1'),
        ),
        (reconciler) {},
      );

      // Verify no changes to CPU tree before GPU runs
      expect(cpuReconciler.needsReconcile, isFalse);

      // Run GPU reconciler
      gpuReconciler.reconcile();
      expect(gpuLogs, ['GpuApp: signalValue=frame_1']);
      gpuLogs.clear();

      // 3. Verify CPU reconciler is marked dirty by the Signal
      expect(cpuReconciler.needsReconcile, isTrue);

      // 4. Run CPU Reconciler and verify selective re-rendering (O(1) bailout)
      cpuReconciler.reconcile();
      expect(cpuReconciler.needsReconcile, isFalse);
      
      // CpuLeaf must NOT re-render (it's a static sibling).
      // CpuApp must NOT re-render (it wasn't dirtied).
      expect(cpuLogs, [
        'CpuCanvasSubtree: signalValue=frame_1',
      ]);
      cpuLogs.clear();

      // 5. Verify quiescence (running reconcile again does nothing)
      cpuReconciler.reconcile();
      gpuReconciler.reconcile();
      expect(cpuLogs, isEmpty);
      expect(gpuLogs, isEmpty);

      // 6. Send a second signal from GPU
      gpuReconciler.update(
        ContextProvider<QuoteState>(
          context: testPortal,
          value: capturedQuoteState!,
          child: const GpuApp(portal: testPortal, signalValue: 'frame_2'),
        ),
      );
      gpuReconciler.reconcile();
      expect(gpuLogs, ['GpuApp: signalValue=frame_2']);
      gpuLogs.clear();

      expect(cpuReconciler.needsReconcile, isTrue);
      cpuReconciler.reconcile();
      expect(cpuLogs, [
        'CpuCanvasSubtree: signalValue=frame_2',
      ]);
    });
  });
}
