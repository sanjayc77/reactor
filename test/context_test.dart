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
}
