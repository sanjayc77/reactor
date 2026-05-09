import 'package:reactor_core/reactor_core.dart';
import '../services/image_cache.dart';

/// A system that manages and provides an [ImageCache] to the component tree.
class ImageCacheSystem extends Component {
  final Component child;
  final ImageCache? cache;

  const ImageCacheSystem({super.key, required this.child, this.cache});

  @override
  get props => (child, cache);

  @override
  Iterable<Component>? render() {
    final effectiveCache = useResource((dispose) {
      final inputCache = cache;
      final c = inputCache ?? ImageCache();

      dispose(() {
        // Use the captured variable to ensure we correctly
        // identify if THIS specific instance was internal.
        if (inputCache == null) {
          c.dispose();
        }
      });
      return c;
    }, [cache]);

    return [
      ContextProvider<ImageCache>(
        context: imageCacheContext,
        value: effectiveCache,
        child: child,
      ),
    ];
  }
}
