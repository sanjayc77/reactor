import 'package:reactor_core/reactor_core.dart';
import '../services/host.dart';
import '../services/asset_loader.dart';
import '../services/image_cache.dart';

/// Context for accessing the [Host] provider.
final hostContext = createContext<Host>(
  PlatformHost.instance,
  'Host',
);

/// A system that manages and provides a [Host] instance to the component tree.
class HostSystem extends Component {
  final Component child;
  final Host host;

  const HostSystem({super.key, required this.child, required this.host});

  @override
  get props => (child, host);

  @override
  Iterable<Component>? render() {
    return [
      ContextProvider<Host>(
        context: hostContext,
        value: host,
        child: ContextProvider<AssetLoader>(
          context: assetLoaderContext,
          value: host.assetLoader,
          child: ContextProvider<ImageCache?>(
            context: imageCacheContext,
            value: host.imageCache,
            child: child,
          ),
        ),
      ),
    ];
  }
}
