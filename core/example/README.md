# Reactor Core Examples

This directory contains examples demonstrating how to use the `reactor_core` library.

## Examples

### 1. Terminal Todo App (`todoapp`)
A complete, interactive terminal-based Todo application demonstrating:
* Reactive local state management with hooks (`useState`).
* Structured component tree composition (`Component`).
* Console rendering integration.

To run the Todo application:

```bash
cd example/todoapp
dart pub get
dart run main.dart
```

---

## Quick Reference: Simplest Setup

For a minimal example of mounting and reconciling a tree, use the following structure:

```dart
import 'package:reactor_core/reactor_core.dart';

class SimpleText extends Component {
  final String text;
  const SimpleText(this.text);

  @override
  Iterable<Component>? render() => null; // Leaf node

  @override
  String toString() => 'SimpleText($text)';
}

void main() {
  // Mount the root component and perform the initial reconciliation
  reconcile(const SimpleText('Hello, World!'));
}
```
