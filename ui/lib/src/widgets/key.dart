/// A sealed class representing component keys in Reactor.
/// Inherits from Object to integrate seamlessly with the reconciler's key
/// system.
sealed class Key {
  const Key();

  /// Creates a local value-based key.
  const factory Key.local(String value) = ValueKey<String>;

  /// Creates a globally unique key for Shared Element Transitions.
  const factory Key.global(String value) = GlobalKey;
}

/// A key that designates identity relative to sibling widgets.
sealed class LocalKey extends Key {
  const LocalKey();
}

/// A key that uses a value of type [T] for local identity.
class ValueKey<T> extends LocalKey {
  final T value;
  const ValueKey(this.value);

  @override
  bool operator ==(Object other) =>
      other is ValueKey<T> && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => 'ValueKey($value)';
}

/// A key that is globally unique across the entire application tree.
class GlobalKey extends Key {
  final String value;
  const GlobalKey(this.value);

  @override
  bool operator ==(Object other) => other is GlobalKey && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => 'GlobalKey($value)';
}
