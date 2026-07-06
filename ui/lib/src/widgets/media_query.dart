import 'dart:ui' as ui;
import 'package:reactor_ui/reactor_ui.dart';

/// The screen/viewport orientation.
enum Orientation { portrait, landscape }

/// Standard responsive design breakpoints.
enum Breakpoint {
  /// Extra small (phones, < 600px)
  xs,

  /// Small (tablets portrait, >= 600px)
  sm,

  /// Medium (tablets landscape, >= 960px)
  md,

  /// Large (laptops/desktops, >= 1280px)
  lg,

  /// Extra large (large monitors, >= 1920px)
  xl,
}

/// The context key containing the active [MediaQueryData].
final mediaQueryContext = createContext<MediaQueryData?>(
  null,
  'MediaQueryContext',
);

/// Scoped metrics and safe area data for the current viewport/screen.
class MediaQueryData {
  /// The logical size of the screen.
  final ui.Size size;

  /// The device pixel ratio.
  final double devicePixelRatio;

  /// Safe areas (notches, status bars) in logical pixels.
  final EdgeInsets padding;

  /// System overlays (such as the software keyboard) in logical pixels.
  final EdgeInsets viewInsets;

  const MediaQueryData({
    required this.size,
    required this.devicePixelRatio,
    required this.padding,
    required this.viewInsets,
  });

  /// The logical width of the screen.
  double get width => size.width;

  /// The logical height of the screen.
  double get height => size.height;

  /// The viewport orientation.
  Orientation get orientation =>
      size.width > size.height ? Orientation.landscape : Orientation.portrait;

  /// The active responsive design breakpoint.
  Breakpoint get breakpoint {
    final w = size.width;
    if (w < 600) return Breakpoint.xs;
    if (w < 960) return Breakpoint.sm;
    if (w < 1280) return Breakpoint.md;
    if (w < 1920) return Breakpoint.lg;
    return Breakpoint.xl;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! MediaQueryData) return false;
    return other.size == size &&
        other.devicePixelRatio == devicePixelRatio &&
        other.padding == padding &&
        other.viewInsets == viewInsets;
  }

  @override
  int get hashCode => Object.hash(size, devicePixelRatio, padding, viewInsets);

  @override
  String toString() =>
      'MediaQueryData(size: $size, ratio: $devicePixelRatio, pad: $padding)';
}

/// A component that reactively propagates viewport dimensions and system
/// metrics to all descendants.
class MediaQuery extends Component {
  final Component child;

  const MediaQuery({super.key, required this.child});

  @override
  get props => (child,);

  @override
  Iterable<Component>? render() {
    final view = useContext(viewContext);
    if (view == null) return child;

    // Local state tracking the viewport metrics
    final (data, setData) = useState(_getMetrics(view));

    // Reactive subscription to window resize and metrics changes
    useResource((dispose) {
      void listener() => setData(_getMetrics(view));
      view.addListener(listener);
      dispose(() => view.removeListener(listener));
    }, [view]);

    return ContextProvider<MediaQueryData?>(
      context: mediaQueryContext,
      value: data,
      child: child,
    );
  }

  static MediaQueryData _getMetrics(View view) {
    final ratio = view.devicePixelRatio;
    final logicalSize = view.physicalSize / ratio;

    final padding = _fromViewPadding(view.padding, ratio);
    final viewInsets = _fromViewPadding(view.viewInsets, ratio);

    return MediaQueryData(
      size: logicalSize,
      devicePixelRatio: ratio,
      padding: padding,
      viewInsets: viewInsets,
    );
  }

  static EdgeInsets _fromViewPadding(ui.ViewPadding padding, double ratio) {
    return EdgeInsets.fromLTRB(
      padding.left / ratio,
      padding.top / ratio,
      padding.right / ratio,
      padding.bottom / ratio,
    );
  }
}

/// Retrieves the active [MediaQueryData] from the context.
///
/// Throws a [StateError] if no [MediaQuery] provider is found in the ancestry.
MediaQueryData useMediaQuery() {
  final data = useContext(mediaQueryContext);
  if (data == null) {
    throw StateError('No MediaQuery provider found in the component tree.');
  }
  return data;
}

/// Retrieves the active viewport breakpoint.
Breakpoint useBreakpoint() {
  return useMediaQuery().breakpoint;
}

/// Selects a value based on the active viewport breakpoint.
T useBreakpointValue<T>({required T xs, T? sm, T? md, T? lg, T? xl}) {
  final bp = useBreakpoint();
  switch (bp) {
    case Breakpoint.xs:
      return xs;
    case Breakpoint.sm:
      return sm ?? xs;
    case Breakpoint.md:
      return md ?? sm ?? xs;
    case Breakpoint.lg:
      return lg ?? md ?? sm ?? xs;
    case Breakpoint.xl:
      return xl ?? lg ?? md ?? sm ?? xs;
  }
}
