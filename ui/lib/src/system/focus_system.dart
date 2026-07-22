import 'dart:ui' as ui;
import 'package:flutter/services.dart';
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

  /// Whether this node should be skipped during tab traversal.
  bool skipTraversal;

  /// Whether this node should automatically request focus when mounted.
  final bool autofocus;

  FocusNode({this.skipTraversal = false, this.autofocus = false})
    : id = _nextId++;
  static int _nextId = 0;
}

/// Coordinates focus changes across the view.
class FocusManager {
  FocusNode? _focused;
  List<FocusNode> _rawFocusNodes = const [];
  final Map<FocusNode, IFiber> _nodeFibers = {};
  final Set<int> _pressedKeys = {};

  /// Returns the currently focused [FocusNode], or null if none.
  FocusNode? get focusedNode => _focused;

  /// Sets the raw topologically sorted list of active [FocusNode]s.
  set rawFocusNodes(List<FocusNode> value) {
    _rawFocusNodes = value;
  }

  /// Returns the list of active [FocusNode]s that are not skipped during
  /// traversal.
  List<FocusNode> get focusNodes =>
      _rawFocusNodes.where((node) => !node.skipTraversal).toList();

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

  /// Registers a [FocusNode]'s associated fiber.
  void registerFiber(FocusNode node, IFiber fiber) {
    _nodeFibers[node] = fiber;
  }

  /// Unregisters a [FocusNode] and its associated fiber.
  void unregisterFiber(FocusNode node) {
    _nodeFibers.remove(node);
    if (_focused == node) {
      _focused = null;
      onChanged?.call(null);
    }
  }

  /// Updates the internal tracking of pressed hardware keyboard keys.
  void updateKeyState(ui.KeyData data) {
    if (data.type == ui.KeyEventType.down ||
        data.type == ui.KeyEventType.repeat) {
      _pressedKeys.add(data.logical);
    } else if (data.type == ui.KeyEventType.up) {
      _pressedKeys.remove(data.logical);
    }
  }

  /// Returns whether a specific logical key is currently pressed.
  bool isKeyPressed(int logicalKeyId) => _pressedKeys.contains(logicalKeyId);

  bool get _safeHardwareShiftPressed {
    try {
      return HardwareKeyboard.instance.isShiftPressed;
    } catch (_) {
      return false;
    }
  }

  bool get _safeHardwareMetaPressed {
    try {
      return HardwareKeyboard.instance.isMetaPressed;
    } catch (_) {
      return false;
    }
  }

  bool get _safeHardwareControlPressed {
    try {
      return HardwareKeyboard.instance.isControlPressed;
    } catch (_) {
      return false;
    }
  }

  bool get _safeHardwareAltPressed {
    try {
      return HardwareKeyboard.instance.isAltPressed;
    } catch (_) {
      return false;
    }
  }

  /// Returns whether the Shift key is currently pressed.
  bool get isShiftPressed =>
      isKeyPressed(LogicalKeyboardKey.shiftLeft.keyId) ||
      isKeyPressed(LogicalKeyboardKey.shiftRight.keyId) ||
      _safeHardwareShiftPressed;

  /// Returns whether the Alt/Option key is currently pressed.
  bool get isAltPressed =>
      isKeyPressed(LogicalKeyboardKey.altLeft.keyId) ||
      isKeyPressed(LogicalKeyboardKey.altRight.keyId) ||
      _safeHardwareAltPressed;

  /// Returns whether Meta (Cmd) or Control key is currently pressed.
  bool get isMetaOrControlPressed =>
      isKeyPressed(LogicalKeyboardKey.metaLeft.keyId) ||
      isKeyPressed(LogicalKeyboardKey.metaRight.keyId) ||
      isKeyPressed(LogicalKeyboardKey.controlLeft.keyId) ||
      isKeyPressed(LogicalKeyboardKey.controlRight.keyId) ||
      _safeHardwareMetaPressed ||
      _safeHardwareControlPressed;

  /// Returns whether the word modifier key (Alt/Option or Control/Meta) is pressed.
  bool get isWordModifierPressed => isAltPressed || isMetaOrControlPressed;

  /// Processes global/fallback key events such as Tab cycling and Escape dismissal.
  bool handleKeyEvent(ui.KeyData data) {
    if (data.type != ui.KeyEventType.down &&
        data.type != ui.KeyEventType.repeat) {
      return false;
    }

    // 1. Escape key dismissal: unfocus active node
    if (data.logical == 0x10000001b) {
      if (_focused != null) {
        unfocus();
        return true;
      }
      return false;
    }

    // 2. Tab cycling
    if (data.logical == 0x100000009) {
      final nodes = focusNodes;
      if (nodes.isEmpty) return false;

      final current = _focused;
      if (current == null) {
        requestFocus(nodes.first);
        return true;
      }

      final index = nodes.indexOf(current);
      if (index == -1) {
        // Current focused node is not in the active tree/list
        requestFocus(nodes.first);
        return true;
      }

      if (isShiftPressed) {
        // Shift+Tab: cycle backward
        final nextIndex = (index - 1 + nodes.length) % nodes.length;
        requestFocus(nodes[nextIndex]);
      } else {
        // Tab: cycle forward
        final nextIndex = (index + 1) % nodes.length;
        requestFocus(nodes[nextIndex]);
      }
      return true;
    }

    return false;
  }

  /// Formats and returns the active focus chain as a clean ASCII
  /// representation.
  String formatFocusChain() {
    final buffer = StringBuffer();
    buffer.writeln('=== Focus Chain ===');
    for (int i = 0; i < _rawFocusNodes.length; i++) {
      final node = _rawFocusNodes[i];
      final isFocused = _focused == node;
      final fiber = _nodeFibers[node];
      final componentType =
          fiber?.component.runtimeType.toString() ?? 'Unknown';

      final focusedIndicator = isFocused ? '➔ ' : '  ';
      final skipIndicator = node.skipTraversal ? ' (skipTraversal)' : '';
      buffer.writeln(
        '$focusedIndicator[$i] FocusNode(id: ${node.id}) on '
        '$componentType$skipIndicator',
      );
    }
    buffer.writeln('===================');
    return buffer.toString();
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

/// Context containing the registered focus nodes registry.
final focusCaptureContext = createContext<FocusNode>(
  null,
  'FocusCaptureContext',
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
        manager.value.updateKeyState(data);
        final handled =
            manager.value.focusedNode?.onKeyEvent?.call(data) ?? false;
        if (handled) return true;
        return manager.value.handleKeyEvent(data);
      };
      dispose(() {
        view.keyEventDispatcher = null;
      });
      return null;
    }, [view]);

    return Capture<FocusNode>(
      context: focusCaptureContext,
      then: (nodes) {
        manager.value.rawFocusNodes = nodes;
        return null;
      },
      children: ContextProvider<FocusManager?>(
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
      ),
    );
  }
}

/// Hook to subscribe to the focused state of a specific [FocusNode].
///
/// Returns true if this node is focused, false otherwise.
bool useFocus(FocusNode node, {bool autofocus = false}) {
  final manager = useContext(focusManagerContext);
  final fiber = useFiber() as Fiber;

  useEffect(() {
    if (manager != null) {
      manager.registerFiber(node, fiber);
      if (autofocus || node.autofocus) {
        manager.requestFocus(node);
      }
      return () => manager.unregisterFiber(node);
    }
    return null;
  }, [manager, node, fiber]);

  useCapture(focusCaptureContext, node);

  final focusedNode = useContext(focusContext);
  return focusedNode != null && focusedNode.id == node.id;
}
