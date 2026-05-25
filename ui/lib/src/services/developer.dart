import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:ui' as ui;
import 'package:reactor_ui/reactor_ui.dart';
import '../system/layout_system.dart';

/// Captures the visual output of any [Fiber] in the tree as a [ui.Image].
///
/// Looks up descendants for the nearest [Render] layout component,
/// extracts the [ThemeData] from context, paints the layout offscreen, and
/// returns a [ui.Image] snapshot.
ui.Image? captureComponentAsImage(Fiber fiber) {
  // 1. Find nearest descendant Render fiber
  Fiber? renderFiber;
  walkFiber(fiber, (f) {
    if (f.component is Render) {
      renderFiber = f;
      return false; // Stop traversal
    }
    return true;
  });

  if (renderFiber == null) return null;

  // 2. Retrieve Layout from yeet state
  var layout = renderFiber!.yeets?.value as Layout?;
  if (layout == null) {
    final reduced = renderFiber!.yeets?.reduced;
    if (reduced is Layout) {
      layout = reduced;
    } else if (reduced is List && reduced.isNotEmpty) {
      final first = reduced.first;
      if (first is Layout) {
        layout = first;
      }
    }
  }
  if (layout == null) {
    final gathered = renderFiber!.gather(self: true);
    if (gathered is Layout) {
      layout = gathered;
    } else if (gathered is List && gathered.isNotEmpty) {
      final first = gathered.first;
      if (first is Layout) {
        layout = first;
      }
    }
  }
  if (layout == null) return null;

  final theme =
      renderFiber!.context.values[themeContext]?.value as ThemeData? ??
          themeContext.defaultValue ??
          ThemeData.dark();

  // 4. Paint to offscreen recorder
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  LayoutSystem.paintNode(canvas, ui.Offset.zero, layout, theme);
  final picture = recorder.endRecording();

  // 5. Convert to ui.Image
  final image =
      picture.toImageSync(layout.size.width.ceil(), layout.size.height.ceil());
  picture.dispose();

  return image;
}

void registerReactorServiceExtensions(Reconciler reconciler) {
  developer.registerExtension('ext.reactor.inspectTree',
      (method, parameters) async {
    final root = reconciler.rootFiber;
    final jsonMap = snapshotFiberTree(root);
    return developer.ServiceExtensionResponse.result(jsonEncode(jsonMap));
  });

  developer.registerExtension('ext.reactor.printTree',
      (method, parameters) async {
    final root = reconciler.rootFiber;
    final treeText = formatFiberTree(root);
    return developer.ServiceExtensionResponse.result(
        jsonEncode({'text': treeText}));
  });

  developer.registerExtension('ext.reactor.inspectFiber',
      (method, parameters) async {
    final idStr = parameters['id'];
    if (idStr == null) {
      return developer.ServiceExtensionResponse.error(
        developer.ServiceExtensionResponse.invalidParams,
        'Missing required parameter "id".',
      );
    }
    final id = int.tryParse(idStr);
    if (id == null) {
      return developer.ServiceExtensionResponse.error(
        developer.ServiceExtensionResponse.invalidParams,
        'Parameter "id" must be an integer.',
      );
    }
    final root = reconciler.rootFiber;
    final fiber = findFiberWithId(root, id);
    if (fiber == null) {
      return developer.ServiceExtensionResponse.error(
        developer.ServiceExtensionResponse.invalidParams,
        'Fiber with ID $id not found.',
      );
    }
    return developer.ServiceExtensionResponse.result(
        jsonEncode(fiber.toDebugJSON()));
  });

  developer.registerExtension('ext.reactor.inspectComponent',
      (method, parameters) async {
    final keyStr = parameters['key'];
    if (keyStr == null) {
      return developer.ServiceExtensionResponse.error(
        developer.ServiceExtensionResponse.invalidParams,
        'Missing required parameter "key".',
      );
    }
    final root = reconciler.rootFiber;
    final fiber = findComponentWithKey(root, keyStr);
    if (fiber == null) {
      return developer.ServiceExtensionResponse.error(
        developer.ServiceExtensionResponse.invalidParams,
        'Component with key "$keyStr" not found.',
      );
    }
    return developer.ServiceExtensionResponse.result(
        jsonEncode(fiber.toDebugJSON()));
  });

  developer.registerExtension('ext.reactor.captureComponent',
      (method, parameters) async {
    final idStr = parameters['id'];
    if (idStr == null) {
      return developer.ServiceExtensionResponse.error(
        developer.ServiceExtensionResponse.invalidParams,
        'Missing required parameter "id".',
      );
    }
    final id = int.tryParse(idStr);
    if (id == null) {
      return developer.ServiceExtensionResponse.error(
        developer.ServiceExtensionResponse.invalidParams,
        'Parameter "id" must be an integer.',
      );
    }
    final root = reconciler.rootFiber;
    final fiber = findFiberWithId(root, id);
    if (fiber == null) {
      return developer.ServiceExtensionResponse.error(
        developer.ServiceExtensionResponse.invalidParams,
        'Fiber with ID $id not found.',
      );
    }
    final image = captureComponentAsImage(fiber);
    if (image == null) {
      return developer.ServiceExtensionResponse.error(
        developer.ServiceExtensionResponse.invalidParams,
        'Could not capture component snapshot.',
      );
    }
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    if (byteData == null) {
      return developer.ServiceExtensionResponse.error(
        developer.ServiceExtensionResponse.invalidParams,
        'Failed to encode snapshot image.',
      );
    }
    final base64Png = base64Encode(byteData.buffer.asUint8List());
    return developer.ServiceExtensionResponse.result(
        jsonEncode({'pngBase64': base64Png}));
  });
}
