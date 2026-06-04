import 'dart:ui' as ui;
import 'package:reactor_ui/reactor_ui.dart';

/// Context key used to lookup the active OverlayRegistry.
final overlayRegistryContext =
    createContext<OverlayRegistry?>(null, 'overlayRegistryContext');

/// Hook to reactively spawn an overlay child.
///
/// Under the hood, this registers the overlay entry on the nearest
/// [OverlaySystem] boundary.
void useOverlay(Component overlayChild) {
  final fiber = useFiber();
  final registry = useContext(overlayRegistryContext);

  if (registry == null) {
    throw StateError('No OverlaySystem found in the component tree.');
  }

  useResource((dispose) {
    dispose(() {
      registry.remove(fiber);
    });
    return null;
  }, [registry], 'useOverlay');

  registry.add(
    fiber,
    OverlayEntry(anchorFiber: fiber, child: overlayChild),
  );
}

/// A system component that manages and coordinates overlay rendering.
class OverlaySystem extends Component {
  final Component child;

  const OverlaySystem({
    super.key,
    required this.child,
  });

  @override
  get props => (child,);

  @override
  Iterable<Component>? render() {
    final (entries, setEntries) = useState<List<OverlayEntry>>([]);

    final registry = useResource(
      (dispose) => OverlayRegistry(setEntries),
      [],
      'OverlaySystemRegistry',
    );

    return [
      ContextProvider<OverlayRegistry?>(
        context: overlayRegistryContext,
        value: registry,
        child: _OverlayCoordinator(
          app: child,
          entries: entries,
        ),
      ),
    ];
  }
}

/// An internal entry representing an active overlay child paired with the
/// fiber reference of its trigger/anchor.
class OverlayEntry {
  final IFiber anchorFiber;
  final Component child;

  const OverlayEntry({
    required this.anchorFiber,
    required this.child,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is OverlayEntry &&
          anchorFiber == other.anchorFiber &&
          child == other.child;

  @override
  int get hashCode => Object.hash(anchorFiber, child);
}

/// The registry manager that holds the state of active overlays.
class OverlayRegistry {
  final Map<IFiber, OverlayEntry> _map = {};
  final void Function(List<OverlayEntry>) _onChanged;

  OverlayRegistry(this._onChanged);

  void add(IFiber fiber, OverlayEntry entry) {
    if (_map[fiber] != entry) {
      _map[fiber] = entry;
      _onChanged(_map.values.toList());
    }
  }

  void remove(IFiber fiber) {
    if (_map.containsKey(fiber)) {
      _map.remove(fiber);
      _onChanged(_map.values.toList());
    }
  }
}

/// Computes the global offset of the [anchorFiber] within [rootLayout]
/// using a single top-down layout tree walk with upward fiber propagation.
ui.Offset getAnchorOffset(Layout rootLayout, IFiber anchorFiber) {
  final anchorOffsets = <IFiber, ui.Offset>{};

  void walk(Layout node, ui.Offset accumulatedOffset) {
    final globalOffset = accumulatedOffset + node.offset;
    final fiber = node.fiber;

    if (fiber != null) {
      bubbleFiber(fiber, (current) {
        if (anchorOffsets.containsKey(current)) {
          return false; // Stop bubbling when we hit an already-mapped ancestor
        }
        anchorOffsets[current] = globalOffset;
        return true;
      });
    }

    final children = node.children;
    if (children != null) {
      for (final child in children) {
        walk(child, globalOffset);
      }
    }
  }

  walk(rootLayout, ui.Offset.zero);
  return anchorOffsets[anchorFiber] ?? ui.Offset.zero;
}

/// Coordinates layout positioning for the application and all active overlays.
class _OverlayCoordinator extends Component {
  final Component app;
  final List<OverlayEntry> entries;

  const _OverlayCoordinator({
    required this.app,
    required this.entries,
  });

  @override
  get props => (app, entries);

  @override
  Iterable<Component>? render() {
    return [
      Render(
        child: _OverlayGroup(
          app: app,
          entries: entries,
        ),
        measure: (results) {
          if (results.isEmpty) return const Layout(size: ui.Size.zero);

          final appLayout = results.first;
          final overlayLayouts = results.skip(1).toList();

          final positionedOverlays = <Layout>[];
          if (overlayLayouts.isNotEmpty) {
            final anchorOffsets = <IFiber, ui.Offset>{};
            void walk(Layout node, ui.Offset accumulatedOffset) {
              final globalOffset = accumulatedOffset + node.offset;
              final fiber = node.fiber;
              if (fiber != null) {
                bubbleFiber(fiber, (current) {
                  if (anchorOffsets.containsKey(current)) {
                    return false;
                  }
                  anchorOffsets[current] = globalOffset;
                  return true;
                });
              }
              final children = node.children;
              if (children != null) {
                for (final child in children) {
                  walk(child, globalOffset);
                }
              }
            }

            walk(appLayout, ui.Offset.zero);

            for (int i = 0; i < overlayLayouts.length; i++) {
              final entry = entries[i];
              final layout = overlayLayouts[i];
              final globalOffset =
                  anchorOffsets[entry.anchorFiber] ?? ui.Offset.zero;
              // Phase 2: Compute globalOffset but still stack at Offset.zero.
              // Phase 3 will implement anchored positioning.
              assert(globalOffset != ui.Offset.infinite);
              positionedOverlays.add(layout.copyWith(offset: ui.Offset.zero));
            }
          }

          return Layout(
            size: appLayout.size,
            children: [
              appLayout,
              ...positionedOverlays,
            ],
          );
        },
      ),
    ];
  }
}

/// Renders the app subtree and active overlays side-by-side.
class _OverlayGroup extends Component {
  final Component app;
  final List<OverlayEntry> entries;

  const _OverlayGroup({
    required this.app,
    required this.entries,
  });

  @override
  get props => (app, entries);

  @override
  Iterable<Component>? render() {
    return [
      app,
      ...entries.map((entry) => entry.child),
    ];
  }
}
