import 'package:reactor/reactor.dart';
import 'package:test/test.dart';

// Helper to track renders/values
final List<String> logs = [];

class MyContext {
  final String value;
  MyContext(this.value);
}

class Consumer extends Component {
  const Consumer();

  @override
  Iterable<Component>? render() {
    final ctx = useContext<MyContext>();
    logs.add('Consumer: ${ctx.value}');
    return Text(ctx.value);
  }
}

class MultiConsumer extends Component {
  const MultiConsumer();

  @override
  render() {
    final str = useContext<MyContext>().value;
    final num = useContext<int>();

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
      value: MyContext('foo'),
      child: const Consumer(),
    );

    render(provider);
    expect(logs, ['Consumer: foo']);
  });

  test('useContext throws if no provider', () {
    const consumer = Consumer();
    expect(() => render(consumer), throwsStateError);
  });

  test('nested providers return nearest value', () {
    render(ContextProvider(
      value: MyContext('outer'),
      child: ContextProvider(
        value: MyContext('inner'),
        child: const Consumer(),
      ),
    ));
    expect(logs, ['Consumer: inner']);
  });

  test('nested providers - accessing outer', () {
    render(ContextProvider(
      value: MyContext('outer'),
      child: const ContextProvider(
        value: 123, // Different type, acts as passthrough for MyContext
        child: Consumer(),
      ),
    ));
    expect(logs, ['Consumer: outer']);
  });

  test('multiple context types', () {
    render(ContextProvider(
      value: MyContext('foo'),
      child: const ContextProvider(
        value: 123,
        child: MultiConsumer(),
      ),
    ));
    expect(logs, ['Multi: foo, 123']);
  });

  test(
      'Intermediate component should NOT render when context changes if it is const constant',
      () async {
    logs.clear();

    // 1. Mount
    render(const OptimizedRoot());

    expect(logs, ['Intermediate', 'Consumer', 'Consumer:light']);

    logs.clear();

    // 2. Update Context
    // This triggers a root re-render.
    // We expect Intermediate to be skipped (bailout) because it is const and identical.
    // Consumer should update because it subscribes to the context.
    setGlobalTheme('dark');

    expect(logs, isNot(contains('Intermediate')),
        reason: 'Intermediate should have bailed out');
    expect(logs, contains('Consumer:dark'),
        reason: 'Consumer should have updated');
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
    final theme = useContext<Theme>();
    logs.add('Consumer:${theme.color}');
    return null;
  }
}
