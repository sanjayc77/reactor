import 'dart:convert';
import 'dart:developer' as developer;
import 'reconciler.dart';
import 'utils.dart';
import 'fiber.dart';

class ReactorDeveloperService {
  static final List<Reconciler> activeReconcilers = [];
  static bool _extensionsRegistered = false;

  static void register(Reconciler reconciler) {
    if (!activeReconcilers.contains(reconciler)) {
      activeReconcilers.add(reconciler);
    }
    _registerServiceExtensions();
  }

  static void unregister(Reconciler reconciler) {
    activeReconcilers.remove(reconciler);
  }

  static Fiber? findFiberById(Reconciler reconciler, int id) {
    return findFiberWithId(reconciler.rootFiber, id);
  }

  static Fiber? findComponentByKey(Reconciler reconciler, dynamic key) {
    return findComponentWithKey(reconciler.rootFiber, key);
  }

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

    developer.registerExtension('ext.reactor.getReconcilers',
        (method, parameters) async {
      final list = activeReconcilers.map((r) => {
        'id': r.hashCode.toString(),
        'name': r.debugName ?? 'Reconciler #${r.hashCode}',
      }).toList();
      return developer.ServiceExtensionResponse.result(
          jsonEncode({'reconcilers': list}));
    });

    developer.registerExtension('ext.reactor.inspectTree',
        (method, parameters) async {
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

    developer.registerExtension('ext.reactor.printTree',
        (method, parameters) async {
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
          jsonEncode({'text': treeText}));
    });

    developer.registerExtension('ext.reactor.inspectFiber',
        (method, parameters) async {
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
          jsonEncode(fiber.toDebugJSON()));
    });

    developer.registerExtension('ext.reactor.inspectComponent',
        (method, parameters) async {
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
          jsonEncode(fiber.toDebugJSON()));
    });
  }
}
