import 'dart:ui' as ui;
import 'package:reactor_ui/reactor_ui.dart';

class TestView extends View {
  ui.Scene? lastRenderedScene;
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
  void renderScene(ui.Scene scene) {
    lastRenderedScene = scene;
  }
}
