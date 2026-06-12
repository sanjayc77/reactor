// ignore_for_file: non_constant_identifier_names for Contexts

import 'package:reactor_core/reactor_core.dart';
import 'package:test/test.dart';

// Helper to track renders/values
final List<String> logs = [];

// Define Contexts
final MyContext = createContext<String>('default');
final IntContext = createContext<int>(0);

class Consumer extends Component {
  const Consumer({super.key});

  @override
  Iterable<Component>? render() {
    final value = useContext(MyContext);
    logs.add('Consumer: $value');
    return Text(value);
  }
}

class MultiConsumer extends Component {
  const MultiConsumer({super.key});

  @override
  render() {
    final str = useContext(MyContext);
    final num = useContext(IntContext);

    logs.add('Multi: $str, $num');
    return null;
  }
}

class Text extends Component {
  final String text;
  const Text(this.text);

  @override
  Iterable<Component>? render() => null;
}

void main() {
  setUp(() {
    logs.clear();
  });

  test('useContext finds provider', () {
    final provider = ContextProvider(
      context: MyContext,
      value: 'foo',
      child: const Consumer(key: 'consumer-key'),
    );

    final reconciler = reconcile(provider);
    reconciler.reconcile();
    expect(logs, ['Consumer: foo']);

    // Direct inspect context binding:
    final root = reconciler.rootFiber;
    final consumerFiber = findComponentWithKey(root, 'consumer-key');
    expect(consumerFiber, isNotNull);
    expect(consumerFiber!.context.lookupRef(MyContext)?.value, equals('foo'));
  });

  test('useContext uses default value if no provider', () {
    const consumer = Consumer(key: 'consumer-key');
    final reconciler = reconcile(consumer);
    reconciler.reconcile();
    expect(logs, ['Consumer: default']);

    final root = reconciler.rootFiber;
    final consumerFiber = findComponentWithKey(root, 'consumer-key');
    expect(consumerFiber, isNotNull);
    expect(
      consumerFiber!.context.lookupRef(MyContext)?.value,
      isNull,
    ); // default value lookup falls back in useContext, not lookupRef
  });

  test('nested providers return nearest value', () {
    final reconciler = reconcile(
      ContextProvider(
        context: MyContext,
        value: 'outer',
        child: ContextProvider(
          context: MyContext,
          value: 'inner',
          child: const Consumer(key: 'consumer-key'),
        ),
      ),
    );
    reconciler.reconcile();
    expect(logs, ['Consumer: inner']);

    final root = reconciler.rootFiber;
    final consumerFiber = findComponentWithKey(root, 'consumer-key');
    expect(consumerFiber, isNotNull);
    expect(consumerFiber!.context.lookupRef(MyContext)?.value, equals('inner'));
  });

  test('nested providers - accessing outer', () {
    final reconciler = reconcile(
      ContextProvider(
        context: MyContext,
        value: 'outer',
        child: ContextProvider(
          context: IntContext,
          value: 123,
          child: const Consumer(key: 'consumer-key'),
        ),
      ),
    );
    reconciler.reconcile();
    expect(logs, ['Consumer: outer']);

    final root = reconciler.rootFiber;
    final consumerFiber = findComponentWithKey(root, 'consumer-key');
    expect(consumerFiber, isNotNull);
    expect(consumerFiber!.context.lookupRef(MyContext)?.value, equals('outer'));
    expect(consumerFiber.context.lookupRef(IntContext)?.value, equals(123));
  });

  test('multiple context types', () {
    final reconciler = reconcile(
      ContextProvider(
        context: MyContext,
        value: 'foo',
        child: ContextProvider(
          context: IntContext,
          value: 123,
          child: const MultiConsumer(key: 'multi-consumer-key'),
        ),
      ),
    );
    reconciler.reconcile();
    expect(logs, ['Multi: foo, 123']);

    final root = reconciler.rootFiber;
    final multiFiber = findComponentWithKey(root, 'multi-consumer-key');
    expect(multiFiber, isNotNull);
    expect(multiFiber!.context.lookupRef(MyContext)?.value, equals('foo'));
    expect(multiFiber.context.lookupRef(IntContext)?.value, equals(123));
  });

  test('Intermediate component should NOT render when context changes if '
      'it is const constant', () async {
    logs.clear();

    // 1. Mount
    reconcile(const OptimizedRoot());

    expect(logs, ['Intermediate', 'Consumer', 'Consumer:light']);

    logs.clear();

    // 2. Update Context
    // This triggers a root re-render.
    // We expect Intermediate to be skipped (bailout) because it is const and
    // identical. Consumer should update because it subscribes to the context.
    setGlobalTheme('dark');

    expect(
      logs,
      isNot(contains('Intermediate')),
      reason: 'Intermediate should have bailed out',
    );
    expect(
      logs,
      contains('Consumer:dark'),
      reason: 'Consumer should have updated',
    );
  });
}

// Optimization Test Helpers

void Function(String) setGlobalTheme = (_) {};

class Theme {
  final String color;
  const Theme(this.color);
  @override
  bool operator ==(Object other) => other is Theme && other.color == color;
  @override
  int get hashCode => color.hashCode;
}

final ThemeContext = createContext<Theme>(const Theme('light'));

class OptimizedRoot extends Component {
  const OptimizedRoot();

  @override
  Iterable<Component>? render() {
    final (theme, setTheme) = useState(const Theme('light'));

    useEffect(() {
      setGlobalTheme = (String c) => setTheme(Theme(c));
      return null;
    }, []);

    return ContextProvider(
      context: ThemeContext,
      value: theme,
      child: const OptimizedIntermediate(),
    );
  }
}

class OptimizedIntermediate extends Component {
  const OptimizedIntermediate();

  @override
  Iterable<Component>? render() {
    logs.add('Intermediate');
    return const OptimizedConsumer();
  }
}

class OptimizedConsumer extends Component {
  const OptimizedConsumer();

  @override
  Iterable<Component>? render() {
    logs.add('Consumer');
    final theme = useContext(ThemeContext);
    logs.add('Consumer:${theme.color}');
    return null;
  }
}
