import 'package:reactor_ui/reactor_ui.dart';
import 'package:test/test.dart';

final List<String> logs = [];

late void Function() appSetState;
late void Function() counterSetState;

class GreetingWidget extends StatelessWidget {
  final String name;

  const GreetingWidget({required this.name});

  @override
  Component? build(BuildContext context) {
    logs.add('Greeting: $name');
    return null;
  }
}

class CounterWidget extends StatefulWidget {
  final int step;

  const CounterWidget({this.step = 1});

  @override
  State<CounterWidget> createState() => _CounterWidgetState();
}

class _CounterWidgetState extends State<CounterWidget> {
  int _count = 0;

  @override
  void initState() {
    super.initState();
    logs.add('Counter widget created!');
  }

  @override
  void didUpdateWidget(CounterWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.step != widget.step) {
      logs.add('Step changed from ${oldWidget.step} to ${widget.step}');
    }
  }

  @override
  void dispose() {
    logs.add('Counter widget destroyed!');
    super.dispose();
  }

  @override
  Component? build(BuildContext context) {
    logs.add('Count: $_count');

    // We expose a way to trigger setState for testing
    counterSetState = () {
      setState(() {
        _count += widget.step;
      });
    };

    return null;
  }
}

class App extends Component {
  const App();

  @override
  Iterable<Component>? render() {
    logs.add('App render started');
    final (step, setStep) = useState(1);
    final (showCounter, setShowCounter) = useState(true);

    appSetState = () {
      logs.add('appSetState called with step=$step');
      if (step == 1) {
        setStep(5);
      } else {
        setShowCounter(false);
      }
      logs.add('appSetState done');
    };

    if (!showCounter) {
      return [const GreetingWidget(name: 'Cleanup')];
    }

    return [CounterWidget(step: step)];
  }
}

void main() {
  setUp(() {
    logs.clear();
  });

  test('StatelessWidget builds correctly', () {
    reconcile(const GreetingWidget(name: 'Sanjay'));
    expect(logs, ['Greeting: Sanjay']);
  });

  test('StatefulWidget manages state, lifecycle, and property updates', () {
    reconcile(const App());

    // 1. Initial render mounts App and CounterWidget
    expect(logs, ['App render started', 'Counter widget created!', 'Count: 0']);
    logs.clear();

    // 2. Trigger an update in App to change the step prop
    appSetState();
    expect(logs, [
      'appSetState called with step=1',
      'App render started',
      'Step changed from 1 to 5',
      'Count: 0',
      'appSetState done'
    ]);
    logs.clear();

    // 3. Call internal setState on counter to use new step
    counterSetState();
    expect(logs, ['Count: 5']); // 0 + 5 = 5
    logs.clear();

    // 4. Trigger an update in App to unmount the counter and mount greeting
    appSetState();
    expect(logs, [
      'appSetState called with step=5',
      'App render started',
      'Counter widget destroyed!',
      'Greeting: Cleanup',
      'appSetState done'
    ]);
  });
}
