import 'package:reactor_core/reactor_core.dart';
import 'package:reactor_core/src/builtins.dart';

/// Represents the active state mapping of a Portal, holding references to the
/// source and target roots as well as the active quotes registry.
class QuoteState {
  /// The ID of the Unquote root hosting the portal exit.
  final int rootId;

  /// The source Unquote fiber.
  final Fiber from;

  /// The target PortalRoot fiber where subtrees are reconciled.
  final Fiber to;

  /// The map containing active subtrees keyed by the quoting component's
  /// fiber ID.
  final Map<int, Iterable<Component>> quotes;

  /// Creates a new [QuoteState] holding routing details.
  const QuoteState({
    required this.rootId,
    required this.from,
    required this.to,
    required this.quotes,
  });
}

/// A context key that identifies a Portal and acts as a registry target.
class Portal extends Context<QuoteState> {
  /// The optional debug name for this Portal.
  final String? name;

  /// Creates a new [Portal] with an optional debug name.
  const Portal([this.name]) : super(debugName: name);
}

/// A component that defines the portal exit boundary where quoted subtrees
/// will be rendered.
final class Unquote extends Component {
  /// The portal registry this exit subscribes to.
  final Portal portal;

  /// The children tree to render normally inside the portal scope.
  final Iterable<Component>? children;

  /// Creates a new [Unquote] exit boundary.
  const Unquote({super.key, required this.portal, this.children});

  @override
  get props => (portal, children);

  @override
  Iterable<Component>? render() {
    final fiber = useFiber() as Fiber;

    // Initialize the portal root on fiber.next if it doesn't exist yet.
    final (quotes, portalRoot) = useResource((dispose) {
      final map = <int, Iterable<Component>>{};
      final root = Fiber(
        id: fiber.reconciler.generateId(),
        component: _PortalRoot(quotes: map),
        reconciler: fiber.reconciler,
        parent: fiber,
      );
      dispose(() {
        root.dispose();
      });
      return (map, root);
    }, [portal]);

    // Keep parent and next continuation pointers correctly aligned
    portalRoot.parent = fiber;
    fiber.next = portalRoot;

    // Provide the QuoteState context down the tree
    final quoteState = QuoteState(
      rootId: fiber.id,
      from: fiber,
      to: portalRoot,
      quotes: quotes,
    );
    fiber.provide(portal, quoteState);

    return children;
  }
}

/// Private internal target component hosting the flattened quoted children.
final class _PortalRoot extends Component {
  final Map<int, Iterable<Component>> quotes;
  const _PortalRoot({required this.quotes});

  @override
  Iterable<Component>? render() {
    return quotes.values.expand((v) => v);
  }
}

/// A component that acts as the entry point of a portal, sending its children
/// to the corresponding [Unquote] exit boundary.
final class Quote extends Component {
  /// The portal this entry quotes to.
  final Portal portal;

  /// The children subtrees to quote.
  final Iterable<Component> children;

  /// Creates a new [Quote] entry.
  const Quote({super.key, required this.portal, required this.children});

  @override
  get props => (portal, children);

  @override
  Iterable<Component>? render() {
    final fiber = useFiber() as Fiber;
    final quoteState = useContext(portal);

    // Register a resource cleanup hook to remove quoted children and mark
    // the portal root dirty when this Quote component unmounts.
    useResource((onDispose) {
      onDispose(() {
        quoteState.quotes.remove(fiber.id);
        quoteState.to.markAsDirty();
      });
      return null;
    }, [quoteState]);

    // Update the portal registry with the new children if they changed.
    final oldChildren = quoteState.quotes[fiber.id];
    if (oldChildren == null || !_areIterablesEqual(oldChildren, children)) {
      quoteState.quotes[fiber.id] = children;
      quoteState.to.markAsDirty();
    }

    return null;
  }

  bool _areIterablesEqual(Iterable<Object?> a, Iterable<Object?> b) {
    if (a.length != b.length) return false;
    final itA = a.iterator;
    final itB = b.iterator;
    while (itA.moveNext() && itB.moveNext()) {
      if (itA.current != itB.current) return false;
    }
    return true;
  }
}

/// An optimization component (a quote containing a yeet) that signals the
/// portal target root to mark it dirty without modifying the main tree.
final class Signal extends Component {
  /// The portal to ping.
  final Portal portal;

  /// Creates a new [Signal] optimizer.
  const Signal({super.key, required this.portal});

  @override
  get props => (portal,);

  @override
  Iterable<Component>? render() {
    final quoteState = useContext(portal);
    quoteState.to.markAsDirty();
    return null;
  }
}
