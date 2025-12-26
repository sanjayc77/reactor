import 'package:reactor/reactor.dart';
import 'package:test/test.dart';

class SimpleCounter extends Component {
  const SimpleCounter();

  @override
  render() => null;
}

void main() {
  group('Reconciler', () {
    test('Can render a component tree without crashing', () {
      render(const SimpleCounter());
    });
  });
}
