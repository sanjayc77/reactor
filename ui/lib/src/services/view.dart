import 'dart:ui' as ui;
import 'package:reactor_ui/reactor_ui.dart';

/// A wrapper around [ui.FlutterView] that provides testability and manages
/// layout metrics.
class View {
  final int viewId;
  final ui.FlutterView? _flutterView;
  ui.Size _physicalSize;
  double _devicePixelRatio;
  final Set<void Function()> _listeners = {};

  View({
    required this.viewId,
    required ui.Size physicalSize,
    required double devicePixelRatio,
    ui.FlutterView? flutterView,
  })  : _physicalSize = physicalSize,
        _devicePixelRatio = devicePixelRatio,
        _flutterView = flutterView;

  ui.Size get physicalSize =>
      _flutterView?.physicalSize ?? _physicalSize;

  double get devicePixelRatio =>
      _flutterView?.devicePixelRatio ?? _devicePixelRatio;

  BoxConstraints get constraints =>
      BoxConstraints.tight(physicalSize / devicePixelRatio);

  void addListener(void Function() listener) => _listeners.add(listener);
  void removeListener(void Function() listener) => _listeners.remove(listener);

  void update({
    required ui.Size physicalSize,
    required double devicePixelRatio,
  }) {
    if (physicalSize != _physicalSize ||
        devicePixelRatio != _devicePixelRatio) {
      _physicalSize = physicalSize;
      _devicePixelRatio = devicePixelRatio;

      for (final listener in List.from(_listeners)) {
        listener();
      }
    }
  }

  void render(ui.Picture picture, Layout layout) {
    if (_flutterView != null) {
      final sceneBuilder = ui.SceneBuilder()
        ..addPicture(ui.Offset.zero, picture);
      final scene = sceneBuilder.build();
      _flutterView!.render(scene);
    }
  }
}

