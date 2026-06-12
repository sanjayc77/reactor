import 'package:reactor_core/reactor_core.dart';
import 'package:reactor_core/src/builtins.dart'
    show Context, ContextProvider, Capture;
import 'package:test/test.dart';

class TestLeaf extends Component {
  const TestLeaf({super.key});

  @override
  Map<String, dynamic> toDebugJSON() => {
    ...super.toDebugJSON(),
    'leafProp': 'hello',
  };

  @override
  Iterable<Component>? render() => null;
}

class TestParent extends Component {
  final Component child;
  const TestParent({super.key, required this.child});

  @override
  Iterable<Component>? render() {
    useState(10, 'myState');
    useEffect(
      () {
        return null;
      },
      [],
      'myEffect',
    );
    return child;
  }
}

void main() {
  group('Reactor Inspection and Traversal', () {
    test('walkFiber early termination and inspection', () {
      final reconciler = reconcile(
        const TestParent(
          key: 'parent',
          child: TestParent(
            key: 'middle',
            child: TestLeaf(key: 'leaf'),
          ),
        ),
      );
      reconciler.reconcile();

      final root = reconciler.rootFiber;

      // 1. Test walkFiber early termination
      int count = 0;
      walkFiber(root, (fiber) {
        count++;
        if (fiber.component.key == 'middle') {
          return false; // Stop at middle
        }
        return true;
      });
      expect(count, equals(2)); // Only visited root and middle

      // 2. Test findFiberWithId and findComponentWithKey
      final leafFiber = findComponentWithKey(root, 'leaf');
      expect(leafFiber, isNotNull);
      expect(leafFiber!.component, isA<TestLeaf>());

      final middleFiber = findComponentWithKey(root, 'middle');
      expect(middleFiber, isNotNull);
      expect(findFiberWithId(root, middleFiber!.id), equals(middleFiber));

      // 3. Test hook tagging
      expect(middleFiber.hooks, hasLength(2));
      expect(middleFiber.hooks[0].debugType, equals('myState'));
      expect(middleFiber.hooks[1].debugType, equals('myEffect'));

      // 4. Test snapshot serialization
      final snapshot = snapshotFiberTree(root);
      expect(snapshot['id'], equals(root.id));
      expect(snapshot['component']['type'], equals('TestParent'));
      expect(snapshot['component']['key'], equals('parent'));

      // Check context is populated in snapshot
      expect(snapshot['context'], isA<String>());

      // Check children IDs are correctly mapped in JSON
      expect(snapshot['children'], isA<List>());
      expect(snapshot['children'], hasLength(1));

      // 5. Test printFiberTree outputs cleanly without crashing
      expect(() => printFiberTree(root), returnsNormally);
    });

    test('useContext and useCapture hook tagging', () {
      final myDataContext = createContext<String>('defaultVal', 'myDataCtx');
      final myCaptureContext = createContext<String>(
        'defaultVal',
        'myCaptureCtx',
      );

      final reconciler = reconcile(
        ContextProvider<String>(
          context: myDataContext,
          value: 'providedVal',
          child: Capture<String>(
            context: myCaptureContext,
            then: (capturedValues) => null,
            children: [
              ContextTestComponent(
                dataContext: myDataContext,
                captureContext: myCaptureContext,
              ),
            ],
          ),
        ),
      );
      reconciler.reconcile();

      final root = reconciler.rootFiber;

      Fiber? captureNode;
      Fiber? consumerNode;
      walkFiber(root, (fiber) {
        if (fiber.component is Capture) {
          captureNode = fiber;
        }
        if (fiber.component is ContextTestComponent) {
          consumerNode = fiber;
        }
        return true;
      });

      expect(captureNode, isNotNull);
      expect(consumerNode, isNotNull);

      // Capture node registry hook tagged with context debugName
      expect(captureNode!.hooks, hasLength(1));
      expect(captureNode!.hooks[0].debugType, equals('myCaptureCtx'));

      // ContextTestComponent hooks:
      // 1. useContext: calls useResource -> dataContext.debugName
      // 2. useCapture: calls useContext -> captureContext.debugName
      // 3. useCapture: calls useResource -> captureContext.debugName
      expect(consumerNode!.hooks, hasLength(3));
      expect(consumerNode!.hooks[0].debugType, equals('myDataCtx'));
      expect(consumerNode!.hooks[1].debugType, equals('myCaptureCtx'));
      expect(consumerNode!.hooks[2].debugType, equals('myCaptureCtx'));
    });
  });
}

class ContextTestComponent extends Component {
  final Context<String> dataContext;
  final Context<String> captureContext;
  const ContextTestComponent({
    super.key,
    required this.dataContext,
    required this.captureContext,
  });

  @override
  Iterable<Component>? render() {
    useContext(dataContext);
    useCapture(captureContext, 'hello');
    return null;
  }
}
