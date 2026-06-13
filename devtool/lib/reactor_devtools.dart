import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:ui' as ui;
import 'package:reactor_ui/reactor_ui.dart';

/// Service that manages DevTools service extensions and registers active
/// reconcilers.
class ReactorDevTools {
  /// The list of currently active [Reconciler] instances.
  static final List<Reconciler> activeReconcilers = [];
  static bool _extensionsRegistered = false;

  /// Registers a [reconciler] with the developer service.
  static void register(Reconciler reconciler) {
    if (!activeReconcilers.contains(reconciler)) {
      activeReconcilers.add(reconciler);
    }
    _registerServiceExtensions();
  }

  /// Unregisters a [reconciler] from the developer service.
  static void unregister(Reconciler reconciler) {
    activeReconcilers.remove(reconciler);
  }

  /// Finds and returns the [Fiber] matching the given [id] in the tree.
  static Fiber? findFiberById(Reconciler reconciler, int id) {
    return findFiberWithId(reconciler.rootFiber, id);
  }

  /// Finds and returns the [Fiber] matching the given [key] in the tree.
  static Fiber? findComponentByKey(Reconciler reconciler, dynamic key) {
    return findComponentWithKey(reconciler.rootFiber, key);
  }

  /// Retrieves the active [Reconciler] matching the given [reconcilerId]
  /// string.
  ///
  /// Returns the last active reconciler if [reconcilerId] is null or empty.
  static Reconciler? getReconciler(String? reconcilerId) {
    if (activeReconcilers.isEmpty) return null;
    if (reconcilerId == null || reconcilerId.isEmpty) {
      return activeReconcilers.last;
    }
    for (final r in activeReconcilers) {
      if (r.hashCode.toString() == reconcilerId) {
        return r;
      }
    }
    return null;
  }

  static void _registerServiceExtensions() {
    if (_extensionsRegistered) return;
    _extensionsRegistered = true;

    developer.registerExtension('ext.reactor.getReconcilers', (
      method,
      parameters,
    ) async {
      final list = activeReconcilers
          .map(
            (r) => {
              'id': r.hashCode.toString(),
              'name': r.debugName ?? 'Reconciler #${r.hashCode}',
            },
          )
          .toList();
      return developer.ServiceExtensionResponse.result(
        jsonEncode({'reconcilers': list}),
      );
    });

    developer.registerExtension('ext.reactor.inspectTree', (
      method,
      parameters,
    ) async {
      final reconciler = getReconciler(parameters['reconcilerId']);
      if (reconciler == null) {
        return developer.ServiceExtensionResponse.error(
          developer.ServiceExtensionResponse.extensionError,
          'No active Reconciler found.',
        );
      }
      final root = reconciler.rootFiber;
      final jsonMap = snapshotFiberTree(root);
      return developer.ServiceExtensionResponse.result(jsonEncode(jsonMap));
    });

    developer.registerExtension('ext.reactor.printTree', (
      method,
      parameters,
    ) async {
      final reconciler = getReconciler(parameters['reconcilerId']);
      if (reconciler == null) {
        return developer.ServiceExtensionResponse.error(
          developer.ServiceExtensionResponse.extensionError,
          'No active Reconciler found.',
        );
      }
      final root = reconciler.rootFiber;
      final treeText = formatFiberTree(root);
      return developer.ServiceExtensionResponse.result(
        jsonEncode({'text': treeText}),
      );
    });

    developer.registerExtension('ext.reactor.inspectFiber', (
      method,
      parameters,
    ) async {
      final reconciler = getReconciler(parameters['reconcilerId']);
      if (reconciler == null) {
        return developer.ServiceExtensionResponse.error(
          developer.ServiceExtensionResponse.extensionError,
          'No active Reconciler found.',
        );
      }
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
      final fiber = findFiberById(reconciler, id);
      if (fiber == null) {
        return developer.ServiceExtensionResponse.error(
          developer.ServiceExtensionResponse.invalidParams,
          'Fiber with ID $id not found.',
        );
      }
      return developer.ServiceExtensionResponse.result(
        jsonEncode(fiber.toDebugJSON()),
      );
    });

    developer.registerExtension('ext.reactor.inspectComponent', (
      method,
      parameters,
    ) async {
      final reconciler = getReconciler(parameters['reconcilerId']);
      if (reconciler == null) {
        return developer.ServiceExtensionResponse.error(
          developer.ServiceExtensionResponse.extensionError,
          'No active Reconciler found.',
        );
      }
      final keyStr = parameters['key'];
      if (keyStr == null) {
        return developer.ServiceExtensionResponse.error(
          developer.ServiceExtensionResponse.invalidParams,
          'Missing required parameter "key".',
        );
      }
      final fiber = findComponentByKey(reconciler, keyStr);
      if (fiber == null) {
        return developer.ServiceExtensionResponse.error(
          developer.ServiceExtensionResponse.invalidParams,
          'Component with key "$keyStr" not found.',
        );
      }
      return developer.ServiceExtensionResponse.result(
        jsonEncode(fiber.toDebugJSON()),
      );
    });

    developer.registerExtension('ext.reactor.captureComponent', (
      method,
      parameters,
    ) async {
      final reconcilerId = parameters['reconcilerId'];
      final targetReconciler = getReconciler(reconcilerId);

      if (targetReconciler == null) {
        return developer.ServiceExtensionResponse.error(
          developer.ServiceExtensionResponse.extensionError,
          'No active Reconciler found.',
        );
      }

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
      final fiber = findFiberById(targetReconciler, id);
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
        jsonEncode({'pngBase64': base64Png}),
      );
    });
  }
}
