import 'package:reactor_ui/reactor_ui.dart';
import 'package:gallery/gallery.dart';
import 'package:reactor_devtools/reactor_devtools.dart';

void main() {
  final renderer = render(const GalleryApp());
  assert(() {
    ReactorDevTools.register(renderer.reconciler);
    return true;
  }());
}
