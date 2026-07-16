import 'dart:ui' as ui;
import 'package:reactor_core/reactor_core.dart';
import '../services/view.dart';
import '../widgets/gesture_detector.dart';

/// A lightweight focus node that acts as a stable identifier for a
/// focusable component.
class FocusNode {
  /// Unique stable identity across the tree.
  final int id;

  /// Optional callback invoked when a key event is routed to this node.
  /// Returns true if the event was handled (stops propagation).
  bool Function(ui.KeyData)? onKeyEvent;

  FocusNode() : id = _nextId++;
  static int _nextId = 0;
}

/// Coordinates focus changes across the view.
class FocusManager {
  FocusNode? _focused;

  /// Returns the currently focused [FocusNode], or null if none.
  FocusNode? get focusedNode => _focused;

  /// Requests focus for the given [node].
  void requestFocus(FocusNode node) {
    if (_focused == node) return;
    _focused = node;
    onChanged?.call(node);
  }

  /// Clears the currently focused node.
  void unfocus() {
    if (_focused == null) return;
    _focused = null;
    onChanged?.call(null);
  }

  void Function(FocusNode?)? onChanged;
}

/// Context containing the currently focused [FocusNode], or null.
final focusContext = createContext<FocusNode?>(null, 'FocusContext');

/// Context containing the active [FocusManager].
final focusManagerContext = createContext<FocusManager?>(
  null,
  'FocusManagerContext',
);

/// A root-level system component that manages focus state and coordinates
/// hardware keyboard event routing.
class FocusSystem extends Component {
  final Component child;

  const FocusSystem({super.key, required this.child});

  @override
  get props => (child,);

  @override
  Iterable<Component>? render() {
    final manager = useRef(FocusManager());
    final (focusedNode, setFocusedNode) = useState<FocusNode?>(null);

    useResource((dispose) {
      manager.value.onChanged = (node) => setFocusedNode(node);
      dispose(() {
        manager.value.onChanged = null;
      });
      return null;
    }, [manager]);

    // Route platform key events to the focused node
    final view = useContext(viewContext)!;
    useResource((dispose) {
      view.keyEventDispatcher = (ui.KeyData data) {
        return manager.value.focusedNode?.onKeyEvent?.call(data) ?? false;
      };
      dispose(() {
        view.keyEventDispatcher = null;
      });
      return null;
    }, [view]);

    return ContextProvider<FocusManager?>(
      context: focusManagerContext,
      value: manager.value,
      child: ContextProvider<FocusNode?>(
        context: focusContext,
        value: focusedNode,
        child: GestureDetector(
          onTap: () {
            manager.value.unfocus();
          },
          child: child,
        ),
      ),
    );
  }
}

/// Hook to subscribe to the focused state of a specific [FocusNode].
///
/// Returns true if this node is focused, false otherwise.
bool useFocus(FocusNode node) {
  final focusedNode = useContext(focusContext);
  return focusedNode != null && focusedNode.id == node.id;
}
