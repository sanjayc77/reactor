import 'package:gpux/gpux.dart';

// Platform-specific surface operations are supplied via conditional imports.
// Native FFI swapchain ops and web canvas ops are resolved independently so
// each real implementation file only contains its own platform's logic; the
// stub branches provide no-op fallbacks for the other platform.
import 'native_swapchain_ops.dart'
    if (dart.library.io) 'native_swapchain_ops_native.dart';
import 'web_canvas_ops.dart'
    if (dart.library.js_interop) 'web_canvas_ops_web.dart';

/// Platform-independent operator for a GPU presentation surface (swapchain).
///
/// A [GpuSurfaceTarget] owns the lifecycle of a presentable surface: it
/// configures (and resizes) the swapchain against a [GpuDevice], acquires the
/// per-frame back-buffer texture view to render into, presents the rendered
/// frame, and disposes the swapchain when released.
///
/// It is a [sealed] type with a closed set of [final] implementations, one per
/// deployment mode (see the package's three-mode architecture):
/// - [NativeSurfaceTarget] — pure-native (no HUD): FFI swapchain bound to a
///   native window; [present] is the **OS swap**.
/// - [WebSurfaceTarget] — web (reactor_dom HUD): browser canvas
///   `GPUCanvasContext`; [present] is a **no-op** (the browser compositor
///   presents the canvas as a DOM layer — genuinely zero-copy).
/// - [TextureSurfaceTarget] — native w/ HUD (reactor_ui + `addTexture`):
///   off-screen render texture; [present] is a **frame-available signal**
///   (the caller composites the texture via `SceneBuilder.addTexture`).
/// - [MockSurfaceTarget] — testing/fallback.
///
/// **The [present] contract:** `present` is platform-defined and is *never* an
/// authored composite — it never draws, blits, or reads back. It is one of: a
/// no-op (browser presents), an OS swap (window present), or a signal (the UI
/// layer composites the texture). This invariant is what keeps `reactor_wgpu`
/// UI-agnostic and enables all three deployment modes: the composite — when one
/// is authored in our code — lives in the UI layer (reactor_ui's `addTexture`),
/// never here.
///
/// Lifecycle is borrowed-and-disposed by the [GpuSurface] component that
/// consumes the target: [configure] is called when the device, format, or
/// dimensions change, and [dispose] is called when the target instance is
/// replaced or the surface unmounts. Implementations must therefore only
/// release resources they themselves create.
sealed class GpuSurfaceTarget {
  /// Configures or resizes the drawing surface against [device].
  ///
  /// Must be idempotent with respect to unchanged arguments and must support
  /// in-place resize without full teardown.
  void configure({
    required GpuDevice device,
    required GpuTextureFormat format,
    required int width,
    required int height,
  });

  /// Acquires the current frame's back-buffer texture view to draw into.
  GpuTextureView acquireTextureView();

  /// Presents the rendered frame.
  ///
  /// **Never an authored composite.** Platform-defined: a no-op (web, browser
  /// presents), an OS swap (native FFI), or a frame-available signal (texture
  /// mode, where the UI layer composites via `SceneBuilder.addTexture`). See
  /// the class doc for the three-mode contract.
  void present();

  /// Releases swapchain resources owned by this target.
  ///
  /// Safe to call for targets whose underlying resources are owned by the
  /// caller (e.g. [TextureSurfaceTarget]); such implementations no-op.
  void dispose();
}

/// Target representation for native window swapchains.
///
/// Owns a native `wgpu` FFI swapchain bound to [windowHandle]. When the bound
/// [GpuDevice] is not a native wgpu device (e.g. a fake device in tests), the
/// target degrades to a mock view mode so render passes can still be encoded
/// without a real swapchain.
///
/// State (surface id, dimensions, mock flag) is plain primitive data kept on
/// this instance; the FFI calls themselves live in the conditionally-imported
/// native ops.
final class NativeSurfaceTarget implements GpuSurfaceTarget {
  /// The native window handle (e.g. HWND, NSView*, X11 window pointer).
  final int windowHandle;

  int _surfaceId = 0;
  int _width = 0;
  int _height = 0;
  bool _isMockMode = false;

  /// Creates a native surface target using [windowHandle].
  NativeSurfaceTarget(this.windowHandle);

  @override
  void configure({
    required GpuDevice device,
    required GpuTextureFormat format,
    required int width,
    required int height,
  }) {
    final deviceHandle = nativeDeviceHandle(device);
    if (deviceHandle == null) {
      _isMockMode = true;
      _width = width;
      _height = height;
      return;
    }

    _isMockMode = false;
    if (_surfaceId == 0) {
      _surfaceId = nativeCreateSwapchain(
        deviceHandle,
        windowHandle,
        width,
        height,
      );
      if (_surfaceId == 0) {
        throw StateError(
          'Failed to create native swapchain surface: $nativeLastError()',
        );
      }
      _width = width;
      _height = height;
    } else if (_width != width || _height != height) {
      if (!nativeResizeSwapchain(_surfaceId, width, height)) {
        throw StateError(
          'Failed to resize native swapchain surface: $nativeLastError()',
        );
      }
      _width = width;
      _height = height;
    }
  }

  @override
  GpuTextureView acquireTextureView() {
    if (_isMockMode) {
      return MockGpuTextureView();
    }
    if (_surfaceId == 0) {
      throw StateError('Surface target has not been configured.');
    }
    return nativeAcquireTextureView(_surfaceId);
  }

  @override
  void present() {
    if (!_isMockMode && _surfaceId != 0) {
      nativePresent(_surfaceId);
    }
  }

  @override
  void dispose() {
    if (!_isMockMode && _surfaceId != 0) {
      nativeDestroySwapchain(_surfaceId);
      _surfaceId = 0;
    }
  }
}

/// Target representation for browser canvas swapchains.
///
/// Owns a `GPUCanvasContext` configured against [canvas]. The canvas texture is
/// transient, so [acquireTextureView] returns a dynamic view that resolves the
/// current texture on demand. The platform-only context object is held as an
/// opaque [Object?] and operated on via the conditionally-imported web ops.
final class WebSurfaceTarget implements GpuSurfaceTarget {
  /// The HTMLCanvasElement JS interop object.
  final Object canvas;

  Object? _context;

  /// Creates a web surface target using [canvas].
  WebSurfaceTarget(this.canvas);

  @override
  void configure({
    required GpuDevice device,
    required GpuTextureFormat format,
    required int width,
    required int height,
  }) {
    _context = webConfigureCanvas(_context, device, canvas, format);
  }

  @override
  GpuTextureView acquireTextureView() => webAcquireTextureView(_context);

  @override
  void present() {
    // The browser presents/swaps swapchain frames automatically.
  }

  @override
  void dispose() {
    webUnconfigureCanvas(_context);
    _context = null;
  }
}

/// Target representation for texture-backed rendering (e.g. Flutter/dart:ui
/// textures).
///
/// Delegates [acquireTextureView] and [present] to caller-supplied callbacks.
/// The caller owns the underlying texture controller, so [configure] and
/// [dispose] are no-ops.
final class TextureSurfaceTarget implements GpuSurfaceTarget {
  final GpuTextureView Function() _getTextureView;
  final void Function() _present;

  /// Creates a texture surface target.
  ///
  /// [getTextureView] acquires the current frame's texture view and [present]
  /// presents the rendered frame. Both are delegated verbatim.
  const TextureSurfaceTarget({
    required GpuTextureView Function() getTextureView,
    required void Function() present,
  }) : _getTextureView = getTextureView, // ignore: prefer_initializing_formals
       _present = present; // ignore: prefer_initializing_formals

  @override
  void configure({
    required GpuDevice device,
    required GpuTextureFormat format,
    required int width,
    required int height,
  }) {
    // No-op: the caller owns the underlying texture controller.
  }

  @override
  GpuTextureView acquireTextureView() => _getTextureView();

  @override
  void present() => _present();

  @override
  void dispose() {
    // No-op: the caller owns the underlying texture controller.
  }
}

/// Target representation for testing or fallback environments.
final class MockSurfaceTarget implements GpuSurfaceTarget {
  /// Description or identifier of the mock target.
  final String label;

  /// Creates a mock surface target for testing with an optional [label].
  const MockSurfaceTarget([this.label = 'mock']);

  @override
  void configure({
    required GpuDevice device,
    required GpuTextureFormat format,
    required int width,
    required int height,
  }) {
    // No-op mock configuration.
  }

  @override
  GpuTextureView acquireTextureView() => MockGpuTextureView();

  @override
  void present() {
    // No-op mock presentation.
  }

  @override
  void dispose() {
    // No-op mock cleanup.
  }
}

/// A mock texture view returned by [MockSurfaceTarget].
class MockGpuTextureView implements GpuTextureView {
  @override
  String label = 'MockGpuTextureView';
}
