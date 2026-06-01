import 'dart:ui' as ui;
import 'package:reactor_ui/reactor_ui.dart';
import '../services/view.dart';

class TestView extends View {
  ui.Picture? lastRenderedPicture;
  Layout? lastRenderedLayout;

  TestView({
    required super.viewId,
    required super.physicalSize,
    required super.devicePixelRatio,
  });

  @override
  void updateLayout(Layout layout, ThemeData theme) {
    lastRenderedLayout = layout;
    super.updateLayout(layout, theme);
  }

  @override
  void renderPicture(ui.Picture picture) {
    lastRenderedPicture = picture;
  }
}
