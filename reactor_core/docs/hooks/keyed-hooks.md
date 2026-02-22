# Keyed Hooks

Keyed Hooks allow you to bypass the traditional "Rules of Hooks" (no hooks in loops or conditionals) by providing an explicit identity for a hook call.

## The Concept

Standard hooks use **Positional Identity**. Their state is tied to the order in which they are called during a component's `render()` method.

**Keyed Hooks** use **Explicit Identity**. By providing a unique `id`, the hook's state is tied to that specific object, regardless of where it appears in the execution flow.

## API Signatures

All hooks in Reactor support an optional `id` parameter.

```dart
(T, void Function(T)) useState<T>(T initialState, {Object? id});
void useEffect(EffectCallback effect, {List<Object?>? dependencies, Object? id});
T useContext<T>(Context<T> context, {Object? id});
```

## Use Cases

### 1. Stable State in Loops
You can map state to a dynamic list without creating individual components for every item.

```dart
for (final fruit in ['apple', 'banana']) {
  // Each fruit maintains its own 'checked' state even if the list reorders.
  final (checked, setChecked) = useState(false, id: 'checked_$fruit');
  Checkbox(value: checked, label: fruit);
}
```

### 2. Conditional Hooks
You can safely put keyed hooks inside `if` statements without shifting the indices of subsequent positional hooks.

```dart
if (isAdvanced) {
  // This hook exists independently of the positional index.
  useState(true, id: 'advanced-opt');
}

// This remains HookIndex 0, regardless of the 'if' above.
final (name, _) = useState('Guest'); 
```

## Rules and Constraints

1. **Positional Stability**: Using a keyed hook **does not** increment the internal `hookIndex`.
2. **Uniqueness**: Each `id` must be unique within a single component's render.
3. **Collision Detection**: If you use the same `id` twice, or if a manual `id` (like `0` or `1`) conflicts with an auto-generated positional index, Reactor will throw a `StateError`.
4. **Cleanup**: Keyed hooks are automatically cleaned up (unmounted) if they are not called ("claimed") during a render pass.
