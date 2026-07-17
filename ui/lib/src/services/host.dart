import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;

import '../renderer.dart';
import '../binding/binding.dart' as binding;
import 'view.dart';
import 'asset_loader.dart';
import 'package:flutter/services.dart';
import 'image_cache.dart';

/// An abstraction over the platform dispatcher, allowing Reactor to run
/// in both real Flutter environments and headless tests.
abstract class Host {
  final Map<int, Renderer> _renderers = {};

  /// Gets the registered renderers.
  Iterable<Renderer> get renderers => _renderers.values;

  /// Registers a new [Renderer] session.
  void register(Renderer renderer) {
    final first = _renderers.isEmpty;
    _renderers[renderer.view.viewId] = renderer;

    if (first) {
      _setupListeners();
    }
  }

  /// Unregisters a [Renderer] session by its [viewId].
  void unregister(int viewId) {
    _renderers.remove(viewId);

    if (_renderers.isEmpty) {
      _teardownListeners();
    }
  }

  /// Requests the platform to schedule a frame.
  void scheduleFrame();

  /// Requests a frame update (called by renderers when dirty).
  void requestUpdate() {
    scheduleFrame();
  }

  final List<void Function(Duration)> _frameCallbacks = [];
  final List<void Function()> _postFrameCallbacks = [];

  /// Registers a callback to be run during `onBeginFrame`.
  void addFrameCallback(void Function(Duration) callback) {
    _frameCallbacks.add(callback);
  }

  /// Removes a registered frame callback.
  void removeFrameCallback(void Function(Duration) callback) {
    _frameCallbacks.remove(callback);
  }

  /// Registers a one-shot callback to run after the next paint/draw pass.
  void addPostFrameCallback(void Function() callback) {
    _postFrameCallbacks.add(callback);
  }

  bool _beginFrameCalled = false;
  final Stopwatch _stopwatch = Stopwatch()..start();
  Duration _timeOffset = Duration.zero;

  Duration _lastFrameTime = Duration.zero;

  /// The timestamp of the last frame received in [onBeginFrame].
  Duration get lastFrameTime => _lastFrameTime;

  void _setupListeners() {
    onBeginFrame = _handleBeginFrame;
    onDrawFrame = _handleDrawFrame;
    onMetricsChanged = _handleMetricsChanged;
    onPointerDataPacket = _handlePointerDataPacket;

    if (binding.kDebugMode) {
      binding.addReassembleListener(_handleReassemble);
    }
  }

  void _teardownListeners() {
    onBeginFrame = null;
    onDrawFrame = null;
    onMetricsChanged = null;
    onPointerDataPacket = null;
  }

  void _handleBeginFrame(Duration duration) {
    _beginFrameCalled = true;
    _timeOffset = duration - _stopwatch.elapsed;
    _lastFrameTime = duration;
    final callbacks = List<void Function(Duration)>.from(_frameCallbacks);
    for (final callback in callbacks) {
      callback(duration);
    }
  }

  void _handleDrawFrame() {
    if (!_beginFrameCalled) {
      // Draw-only frame (e.g. window resize). Tick the animation driver using
      // the current time.
      final duration = _stopwatch.elapsed + _timeOffset;
      _lastFrameTime = duration;
      final callbacks = List<void Function(Duration)>.from(_frameCallbacks);
      for (final callback in callbacks) {
        callback(duration);
      }
    }
    _beginFrameCalled = false;

    for (final renderer in List<Renderer>.from(_renderers.values)) {
      if (renderer.reconciler.needsReconcile) {
        renderer.reconcile();
      }
    }
    // Trigger post-frame callbacks
    final callbacks = List<void Function()>.from(_postFrameCallbacks);
    _postFrameCallbacks.clear();
    for (final callback in callbacks) {
      callback();
    }
  }

  void _handleMetricsChanged() {
    for (final renderer in _renderers.values) {
      renderer.view.update(
        physicalSize: renderer.view.physicalSize,
        devicePixelRatio: renderer.view.devicePixelRatio,
      );
    }
  }

  void _handlePointerDataPacket(ui.PointerDataPacket packet) {
    for (final data in packet.data) {
      final renderer = _renderers[data.viewId];
      if (renderer != null) {
        renderer.view.dispatchPointerData(data);
      }
    }
  }

  bool _handleKeyData(ui.KeyData data) {
    for (final renderer in _renderers.values) {
      if (renderer.view.dispatchKeyData(data)) {
        return true;
      }
    }
    return false;
  }

  bool _handleHardwareKeyEvent(KeyEvent event) {
    final ui.KeyEventType type;
    if (event is KeyDownEvent) {
      type = ui.KeyEventType.down;
    } else if (event is KeyRepeatEvent) {
      type = ui.KeyEventType.repeat;
    } else if (event is KeyUpEvent) {
      type = ui.KeyEventType.up;
    } else {
      return false;
    }

    final keyData = ui.KeyData(
      type: type,
      logical: event.logicalKey.keyId,
      physical: event.physicalKey.usbHidUsage,
      timeStamp: event.timeStamp,
      character: event is KeyUpEvent ? '' : (event.character ?? ''),
      synthesized: event.synthesized,
    );

    return _handleKeyData(keyData);
  }

  void _handleReassemble() {
    for (final renderer in _renderers.values) {
      renderer.reassemble();
    }
  }

  /// Resets the host state. Internal use only for tests.
  void reset() {
    _teardownListeners();
    _renderers.clear();
  }

  /// Gets the implicit primary view, if available.
  View? get implicitView;

  /// Wraps a [ui.FlutterView] in a [View] instance.
  View wrapFlutterView(ui.FlutterView view);

  /// Callback invoked when a frame begins.
  ui.FrameCallback? get onBeginFrame;
  set onBeginFrame(ui.FrameCallback? callback);

  /// Callback invoked when a frame draws.
  ui.VoidCallback? get onDrawFrame;
  set onDrawFrame(ui.VoidCallback? callback);

  /// Callback invoked when system metrics change.
  ui.VoidCallback? get onMetricsChanged;
  set onMetricsChanged(ui.VoidCallback? callback);

  /// Callback invoked when pointer event packets are received.
  ui.PointerDataPacketCallback? get onPointerDataPacket;
  set onPointerDataPacket(ui.PointerDataPacketCallback? callback);

  /// Callback invoked when key events are received.
  ui.KeyDataCallback? get onKeyData;
  set onKeyData(ui.KeyDataCallback? callback);

  /// Loads a static asset by key.
  Future<ByteData> loadStaticAsset(String key);

  AssetLoader? _assetLoader;
  ImageCache? _imageCache;

  /// The asset loader provided by this host.
  AssetLoader get assetLoader =>
      _assetLoader ??= DefaultAssetLoader(host: this);
  set assetLoader(AssetLoader value) => _assetLoader = value;

  /// The image cache provided by this host.
  ImageCache get imageCache => _imageCache ??= ImageCache(assetLoader);
  set imageCache(ImageCache value) => _imageCache = value;
}

/// The default implementation of [Host] that delegates to
/// [ui.PlatformDispatcher].
class PlatformHost extends Host {
  /// The global active host instance.
  static Host instance = PlatformHost();

  final Map<int, View> _views = {};

  @override
  View wrapFlutterView(ui.FlutterView view) {
    return _views.putIfAbsent(
      view.viewId,
      () => View(
        viewId: view.viewId,
        physicalSize: view.physicalSize,
        devicePixelRatio: view.devicePixelRatio,
        flutterView: view,
      ),
    );
  }

  @override
  void scheduleFrame() {
    ui.PlatformDispatcher.instance.scheduleFrame();
  }

  @override
  View? get implicitView {
    final view = ui.PlatformDispatcher.instance.implicitView;
    if (view == null) return null;
    return wrapFlutterView(view);
  }

  @override
  ui.FrameCallback? get onBeginFrame =>
      ui.PlatformDispatcher.instance.onBeginFrame;
  @override
  set onBeginFrame(ui.FrameCallback? callback) {
    ui.PlatformDispatcher.instance.onBeginFrame = callback;
  }

  @override
  ui.VoidCallback? get onDrawFrame =>
      ui.PlatformDispatcher.instance.onDrawFrame;
  @override
  set onDrawFrame(ui.VoidCallback? callback) {
    ui.PlatformDispatcher.instance.onDrawFrame = callback;
  }

  @override
  ui.VoidCallback? get onMetricsChanged =>
      ui.PlatformDispatcher.instance.onMetricsChanged;
  @override
  set onMetricsChanged(ui.VoidCallback? callback) {
    ui.PlatformDispatcher.instance.onMetricsChanged = callback;
  }

  @override
  ui.PointerDataPacketCallback? get onPointerDataPacket =>
      ui.PlatformDispatcher.instance.onPointerDataPacket;
  @override
  set onPointerDataPacket(ui.PointerDataPacketCallback? callback) {
    ui.PlatformDispatcher.instance.onPointerDataPacket = callback;
  }

  @override
  ui.KeyDataCallback? get onKeyData => ui.PlatformDispatcher.instance.onKeyData;
  @override
  set onKeyData(ui.KeyDataCallback? callback) {
    ui.PlatformDispatcher.instance.onKeyData = callback;
  }

  @override
  Future<ByteData> loadStaticAsset(String key) {
    final Uint8List encodedKey = utf8.encode(
      Uri(path: Uri.encodeFull(key)).path,
    );
    final ByteData messagePayload = ByteData.sublistView(encodedKey);
    final Completer<ByteData> completer = Completer<ByteData>();

    ui.PlatformDispatcher.instance.sendPlatformMessage(
      'flutter/assets',
      messagePayload,
      (ByteData? reply) {
        if (reply == null) {
          completer.completeError(
            Exception("Asset '$key' not found or empty."),
          );
        } else {
          completer.complete(reply);
        }
      },
    );
    return completer.future;
  }

  @override
  void _setupListeners() {
    super._setupListeners();
    HardwareKeyboard.instance.addHandler(_handleHardwareKeyEvent);
  }

  @override
  void _teardownListeners() {
    super._teardownListeners();
    HardwareKeyboard.instance.removeHandler(_handleHardwareKeyEvent);
  }
}
