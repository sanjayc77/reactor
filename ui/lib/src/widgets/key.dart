/// A sealed class representing component keys in Reactor.
/// Inherits from Object to integrate seamlessly with the reconciler's key
/// system.
sealed class Key<T> {
  final T value;
  const Key(this.value);

  @override
  String toString() => value.toString();
}

/// A key that designates identity relative to sibling widgets.
class LocalKey<T> extends Key<T> {
  const LocalKey(super.value);

  @override
  bool operator ==(Object other) =>
      other is LocalKey<T> && other.value == value;

  @override
  int get hashCode => value.hashCode;
}

/// A key that is globally unique across the entire application tree.
class GlobalKey extends Key<String> {
  const GlobalKey(super.value);

  @override
  bool operator ==(Object other) => other is GlobalKey && other.value == value;

  @override
  int get hashCode => value.hashCode;
}
