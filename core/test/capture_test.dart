import 'package:reactor_core/reactor_core.dart';
import 'package:test/test.dart';

final stringCapture = createContext<String>(null, 'stringCapture');

class Item extends Component {
  final String value;
  const Item(this.value);

  @override
  Iterable<Component>? render() {
    useCapture(stringCapture, value);
    return null;
  }
}

class Parent extends Component {
  final List<String> values;
  const Parent(this.values);

  @override
  Iterable<Component>? render() {
    return values.map((v) => Item(v)).toList();
  }
}

class Layout extends Component {
  final List<String> values;
  const Layout(this.values);

  @override
  Iterable<Component>? render() {
    return null; // A simple leaf node to hold values
  }
}

class App extends Component {
  final List<String> initialValues;
  const App(this.initialValues);

  @override
  Iterable<Component>? render() {
    final (values, setValues) = useState(initialValues);

    // Test specific hook to orchestrate updates from outside
    useResource((onDispose) {
      testSetValues = setValues;
      return null;
    }, []);

    return [
      Capture<String>(
        context: stringCapture,
        then: (captured) {
          testCapturedValues = captured;
          return Layout(captured);
        },
        children: Parent(values),
      ),
    ];
  }
}

// Globals used for verifying renders from outside
void Function(List<String>)? testSetValues;
List<String>? testCapturedValues;

List<String>? testOuterValues;
List<String>? testInnerValues;
void Function(String)? testSetDeepValue;

class NestedStructure extends Component {
  const NestedStructure();

  @override
  Iterable<Component>? render() {
    return [
      const Item('Outer1'),
      Capture<String>(
        context: stringCapture,
        then: (innerValues) {
          testInnerValues = innerValues;
          return null;
        },
        children: const [
          Item('Inner'),
        ], // 'Inner' should not leak to outerValues
      ),
      const Item('Outer2'),
    ];
  }
}

class NestedCaptureApp extends Component {
  const NestedCaptureApp();

  @override
  Iterable<Component>? render() {
    return [
      Capture<String>(
        context: stringCapture,
        then: (outerValues) {
          testOuterValues = outerValues;
          return null;
        },
        children: const NestedStructure(),
      ),
    ];
  }
}

class DeepStateChild extends Component {
  const DeepStateChild();

  @override
  Iterable<Component>? render() {
    final (value, setValue) = useState('Initial');

    // Test specific hook to orchestrate updates from outside
    useResource((onDispose) {
      testSetDeepValue = setValue;
      return null;
    }, []);

    useCapture(stringCapture, value);
    return null;
  }
}

class BailedOutCaptureApp extends Component {
  const BailedOutCaptureApp();

  @override
  Iterable<Component>? render() {
    // This Capture and App both have NO fields that change.
    // They will bail out of the rendering traversal.
    // But Capture MUST still evaluate its 'then' callback
    // when 'propagatedCaptures' changes from the child.
    return [
      Capture<String>(
        context: stringCapture,
        then: (values) {
          testOuterValues = values;
          return null;
        },
        children: const DeepStateChild(),
      ),
    ];
  }
}

class ChildA extends Component {
  const ChildA();
  @override
  Iterable<Component>? render() => null;
}

class ChildB extends Component {
  const ChildB();
  @override
  Iterable<Component>? render() {
    useCapture(stringCapture, 'ValueB');
    return null;
  }
}

class ParentSwapper extends Component {
  const ParentSwapper();
  @override
  Iterable<Component>? render() {
    final (showB, setShowB) = useState(false);
    testSetShowB = setShowB;
    if (showB) {
      return const ChildB();
    } else {
      return const ChildA();
    }
  }
}

class SwapperApp extends Component {
  const SwapperApp();
  @override
  Iterable<Component>? render() {
    return [
      Capture<String>(
        context: stringCapture,
        then: (values) {
          testCapturedValues = values;
          return null;
        },
        children: const ParentSwapper(),
      ),
    ];
  }
}

void Function(bool)? testSetShowB;

void main() {
  setUp(() {
    testSetValues = null;
    testCapturedValues = null;
    testOuterValues = null;
    testInnerValues = null;
    testSetDeepValue = null;
    testSetShowB = null;
  });

  test('Captures string values from descendants correctly', () {
    reconcile(const App(['A', 'B', 'C']));
    expect(testCapturedValues, equals(['A', 'B', 'C']));
  });

  test('Re-evaluates then callback when nested state triggers re-capture', () {
    reconcile(const App(['A', 'B']));
    expect(testCapturedValues, equals(['A', 'B']));

    // Trigger update
    testSetValues!(['A', 'B', 'C', 'D']);
    expect(testCapturedValues, equals(['A', 'B', 'C', 'D']));
  });

  test('Preserves captured values during a full bailout', () {
    reconcile(const App(['A', 'B', 'C']));
    expect(testCapturedValues, equals(['A', 'B', 'C']));

    // Trigger an update with the same state (should cause App to bailout)
    testSetValues!(['A', 'B', 'C']);
    expect(testCapturedValues, equals(['A', 'B', 'C']));
  });

  test('Nested captures prevent values from leaking across boundaries', () {
    reconcile(const NestedCaptureApp());

    expect(testInnerValues, equals(['Inner']));
    expect(testOuterValues, equals(['Outer1', 'Outer2']));
  });

  test('Bailed-out Capture evaluates then callback when deep descendant '
      'changes captures', () {
    reconcile(const BailedOutCaptureApp());
    expect(testOuterValues, equals(['Initial']));

    // Trigger state change deep inside the tree
    testSetDeepValue!('Updated');
    expect(testOuterValues, equals(['Updated']));
  });

  test('Removes captured values when descendant is unmounted', () {
    reconcile(const App(['A', 'B', 'C']));
    expect(testCapturedValues, equals(['A', 'B', 'C']));

    // Trigger update that removes 'B' and 'C', leaving only 'A'
    testSetValues!(['A']);
    expect(testCapturedValues, equals(['A']));
  });

  test(
    'Invalidates capture reductions correctly when subtree topology swaps',
    () {
      reconcile(const SwapperApp());
      expect(testCapturedValues, isEmpty);

      // Trigger swapper to mount ChildB which captures 'ValueB'
      testSetShowB!(true);
      expect(testCapturedValues, equals(['ValueB']));
    },
  );
}
