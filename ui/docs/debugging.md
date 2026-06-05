# Reactor UI Debugging & Tree Inspection

This document outlines the architecture for inspectability and debugging tools in Reactor UI, specifically focusing on how to extract runtime state (such as cached pictures from `RepaintBoundary` boundaries) without modifying user component code.

## The Fiber Inspection Architecture

Unlike traditional React-like frameworks that hide the fiber/virtual DOM structures behind private runtime abstractions, Reactor makes the fiber tree traversable and inspectable post-render.

Because `Component` instances are immutable blueprints, all runtime state (states, effects, refs) lives on the corresponding `Fiber` instance.

### Traversal with `walkFiber`

The `reactor_core` package provides a utility called `walkFiber` in [utils.dart](file:///Users/sanjay/work/dart-projects/reactor/core/lib/src/utils.dart#L8) to traverse the fiber tree. By passing the root fiber of the application, we can inspect every node's type, parentage, child nodes, and internal hook states.

```dart
void walkFiber(Fiber root, void Function(Fiber) visitor)
```

---

## Inspecting cached pictures in `RepaintBoundary`

The `RepaintBoundary` component caches pre-recorded `ui.Picture` drawings to bypass layout/paint walk recursion. For visual debugging tools, it is highly useful to display these cached textures to see what is currently rasterized.

### Hook Positional Index Stability

In Reactor, positional hooks are stored sequentially in the fiber's `hooks` list. Because hooks cannot be called conditionally, their array indices are guaranteed to be stable and predictable across every render pass.

For `RepaintBoundary`, the hooks are initialized in this exact order:
1. `final pictureRef = useRef<ui.Picture?>(null);` -> **Index 0**
2. `final lastLayoutRef = useRef<Layout?>(null);` -> **Index 1**

### Extraction Code Example

An inspection tool can query and render these cached pictures by matching on the component type:

```dart
import 'dart:ui' as ui;
import 'package:reactor_core/reactor_core.dart';
import 'package:reactor_core/src/utils.dart'; // walkFiber
import 'package:reactor_ui/reactor_ui.dart';   // RepaintBoundary

/// Traverses the fiber tree starting from [rootFiber] and finds all cached
/// paint pictures inside active [RepaintBoundary] components.
void inspectRepaintBoundaryCache(Fiber rootFiber) {
  walkFiber(rootFiber, (fiber) {
    if (fiber.component is RepaintBoundary) {
      // 1. Retrieve the HookState at index 0 (pictureRef)
      final pictureHook = fiber.hooks[0];
      final pictureRef = pictureHook.memoizedState as Ref<ui.Picture?>;
      
      // 2. Retrieve the HookState at index 1 (lastLayoutRef)
      final layoutHook = fiber.hooks[1];
      final layoutRef = layoutHook.memoizedState as Ref<Layout?>;

      final ui.Picture? cachedPicture = pictureRef.value;
      final Layout? lastLayout = layoutRef.value;

      print("Found RepaintBoundary Fiber (ID: ${fiber.id})");
      print("  - Cached Picture: $cachedPicture");
      print("  - Last Measured Size: ${lastLayout?.size}");
      
      if (cachedPicture != null) {
        // Debugging tools can draw this picture onto an inspector overlay canvas:
        // canvas.drawPicture(cachedPicture);
      }
    }
  });
}
```

---

## Targeting a Specific `RepaintBoundary` Component Using Keys

If your application has multiple `RepaintBoundary` widgets, but you only want to extract the cached picture of a specific one, you can assign a unique `Key` to the `RepaintBoundary` constructor.

Since every `Component` stores its `Key` on `component.key`, you can retrieve it via `fiber.component.key` during tree traversal:

```dart
// Assign a key when building
const myBakeKey = 'main-map-layer';
RepaintBoundary(
  key: myBakeKey,
  child: MapContent(),
)

// Extract the picture for that specific key:
ui.Picture? findRepaintBoundaryPictureByKey(Fiber rootFiber, Key targetKey) {
  ui.Picture? foundPicture;
  
  walkFiber(rootFiber, (fiber) {
    if (fiber.component is RepaintBoundary && fiber.component.key == targetKey) {
      final pictureRef = fiber.hooks[0].memoizedState as Ref<ui.Picture?>;
      foundPicture = pictureRef.value;
    }
  });
  
  return foundPicture;
}
```

---

## VM Service Extensions

Reactor UI automatically registers several VM Service extensions in non-release builds when `debug: true` is passed to `render()`. These allow external tools (like DevTools or custom IDE plugins) to inspect the live fiber tree and capture snapshots.

The registered extensions are:
* **`ext.reactor.inspectTree`**: Returns a JSON representation of the entire fiber tree.
* **`ext.reactor.printTree`**: Returns an ASCII-art representation of the fiber tree.
* **`ext.reactor.inspectFiber`**: Returns details for a specific fiber by ID.
* **`ext.reactor.inspectComponent`**: Returns details for a component by Key.
* **`ext.reactor.captureComponent`**: Captures a visual offscreen paint snapshot of the component as a base64-encoded PNG image.

### Invoking Extensions via JSON-RPC (e.g. `curl`)

Every time a Flutter app runs in debug mode, it starts a VM Service server (e.g., `http://127.0.0.1:64696/X0ly5ofKNqw=/`). You can query the extensions directly using HTTP POST JSON-RPC requests:

#### 1. Print the Fiber Tree
```bash
curl -X POST http://127.0.0.1:64696/X0ly5ofKNqw=/ \
  -H "Content-Type: application/json" \
  -d '{
    "jsonrpc": "2.0",
    "method": "ext.reactor.printTree",
    "params": {},
    "id": 1
  }'
```

#### 2. Inspect a Component by Key
```bash
curl -X POST http://127.0.0.1:64696/X0ly5ofKNqw=/ \
  -H "Content-Type: application/json" \
  -d '{
    "jsonrpc": "2.0",
    "method": "ext.reactor.inspectComponent",
    "params": {"key": "my-box-key"},
    "id": 1
  }'
```

#### 3. Capture Visual Paint Snapshot of a Fiber
```bash
curl -X POST http://127.0.0.1:64696/X0ly5ofKNqw=/ \
  -H "Content-Type: application/json" \
  -d '{
    "jsonrpc": "2.0",
    "method": "ext.reactor.captureComponent",
    "params": {"id": "14"},
    "id": 1
  }'
```

### Invoking Extensions from Flutter DevTools Console

When you have DevTools open, you can access the underlying service connection by opening your browser's Developer Tools (F12) *on the DevTools tab itself*. In the browser's JavaScript Console, you can invoke the extensions directly:

```javascript
// 1. Get the active Isolate ID
const isolateId = serviceManager.isolateManager.selectedIsolate.id;

// 2. Call the custom VM service extension
const response = await serviceManager.service.callMethod('ext.reactor.printTree', {
  isolateId: isolateId
});
console.log(response.json.text);
```
