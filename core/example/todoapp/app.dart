import 'package:dart_console/dart_console.dart';
import 'package:reactor_core/reactor_core.dart' hide Key;

import 'terminal.dart';

/// The root component of the Todo application.
///
/// This component:
/// 1. Manages the global state: tasks, selection index, and completed set.
/// 2. Handles user input (arrow keys, enter, quit) to update the state.
/// 3. Renders the [Tasks] component to display the UI.
class App extends Component {
  const App();

  @override
  Iterable<Component>? render() {
    final terminal = useContext(TerminalContext);

    // State
    final (tasks, setTasks) = useState<List<String>>([
      'Buy Milk',
      'Walk Dog',
      'Code Dart',
    ]);
    final (selectedIndex, setSelectedIndex) = useState<int>(0);
    final (completed, setCompleted) = useState<Set<int>>({});

    // Define a handler that processes input keys and updates state closing over
    // correct state.
    void handleInput(Key key) {
      if (key.controlChar == ControlCharacter.arrowDown || key.char == 'j') {
        setSelectedIndex((selectedIndex + 1) % tasks.length);
      } else if (key.controlChar == ControlCharacter.arrowUp ||
          key.char == 'k') {
        setSelectedIndex((selectedIndex - 1 + tasks.length) % tasks.length);
      } else if (key.controlChar == ControlCharacter.enter || key.char == ' ') {
        if (completed.contains(selectedIndex)) {
          setCompleted(completed.difference({selectedIndex}));
        } else {
          setCompleted(completed.union({selectedIndex}));
        }
      }
    }

    // Keep the latest handler in a Ref
    final inputHandlerRef = useLatestRef(handleInput);

    // Input listener resource - stable subscription
    useResource((onDispose) {
      final subscription = terminal.inputStream.listen((key) {
        // Always call the LATEST version from the Ref
        inputHandlerRef.value(key);
      });
      onDispose(subscription.cancel);
      return subscription;
    }, []);

    return Tasks(
      tasks: tasks,
      selectedIndex: selectedIndex,
      completed: completed,
    );
  }
}

/// A component that renders the list of tasks to the terminal.
///
/// This component:
/// 1. Clears the screen and resets the cursor.
/// 2. Iterates through the list of tasks and prints them.
/// 3. Highlights the currently selected task and marks completed tasks.
/// 4. Does not return any children (returns null) as it renders directly to the
/// terminal via side-effects.
class Tasks extends Component {
  final List<String> tasks;
  final int selectedIndex;
  final Set<int> completed;

  const Tasks({
    required this.tasks,
    required this.selectedIndex,
    required this.completed,
  });

  @override
  render() {
    final terminal = useContext(TerminalContext);

    useEffect(() {
      terminal.clear();
      terminal.moveCursor(0, 0);

      terminal.write('Todo List (Press q to quit):\n');
      for (var i = 0; i < tasks.length; i++) {
        final task = tasks[i];
        final isSelected = i == selectedIndex;
        final isCompleted = completed.contains(i);

        final checkbox = isCompleted ? '[x]' : '[ ]';
        final prefix = isSelected ? '> ' : '  ';

        if (isSelected) {
          terminal.setStyle(inverse: true);
        }
        terminal.write('$prefix$checkbox $task\n');
        if (isSelected) {
          terminal.resetStyle();
        }
      }
      return null;
    }, [tasks, selectedIndex, completed]);

    return null;
  }
}
