import 'dart:ui' as ui;
import 'package:reactor_ui/src/services/view.dart';
import 'package:reactor_ui/reactor_ui.dart';

class TestView extends View {
  ui.Picture? lastRenderedPicture;
  Layout? lastRenderedLayout;

  TestView({
    required super.viewId,
    required super.physicalSize,
    required super.devicePixelRatio,
  });

  @override
  void render(ui.Picture picture, Layout layout) {
    lastRenderedPicture = picture;
    lastRenderedLayout = layout;
  }
}
