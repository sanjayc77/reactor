import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:reactor_ui/src/services/host.dart';
import 'package:reactor_ui/src/services/view.dart';

/// A mock implementation of [Host] for tests.
class MockHost extends Host {
  final Map<String, ByteData> assets = {};
  View? mockImplicitView;
  bool frameScheduled = false;
  int scheduleFrameCount = 0;

  MockHost([View? implicitView]) {
    mockImplicitView =
        implicitView ??
        View(
          viewId: 0,
          physicalSize: const ui.Size(800, 600),
          devicePixelRatio: 1.0,
        );
  }

  void registerAssetBytes(String key, ByteData data) {
    assets[key] = data;
  }

  @override
  void scheduleFrame() {
    frameScheduled = true;
    scheduleFrameCount++;
  }

  @override
  View? get implicitView => mockImplicitView;

  @override
  View wrapFlutterView(ui.FlutterView view) {
    return View(
      viewId: view.viewId,
      physicalSize: view.physicalSize,
      devicePixelRatio: view.devicePixelRatio,
      flutterView: view,
    );
  }

  @override
  ui.FrameCallback? onBeginFrame;

  @override
  ui.VoidCallback? onDrawFrame;

  /// Helper to pump a single frame in tests, ticking begin frame and draw
  /// frame.
  void pumpFrame([Duration? duration]) {
    final nextTime =
        duration ?? (lastFrameTime + const Duration(milliseconds: 16));
    onBeginFrame?.call(nextTime);
    onDrawFrame?.call();
  }

  @override
  ui.VoidCallback? onMetricsChanged;

  @override
  ui.PointerDataPacketCallback? onPointerDataPacket;

  @override
  ui.KeyDataCallback? onKeyData;

  @override
  Future<ByteData> loadStaticAsset(String key) async {
    final asset = assets[key];
    if (asset == null) {
      throw ArgumentError("Asset '$key' not found in MockHost.");
    }
    return asset;
  }
}
