import 'dart:ui' as ui;

import 'package:reactor_ui/reactor_ui.dart';
import 'src/views/layout_basics.dart';
import 'src/views/typography_specimen.dart';
import 'src/views/pretext_gallery_views.dart';

export 'src/views/layout_basics.dart';
export 'src/views/typography_specimen.dart';
export 'src/views/pretext_gallery_views.dart';

/// The registry of available views in the Gallery.
final Map<String, Component> viewRegistry = {
  'layout_basics': const LayoutBasicsView(),
  'typography_specimen': const TypographySpecimenView(),
  'pretext_drop_cap': const PretextDropCapView(),
  'pretext_dragon_flow': const PretextDragonFlowView(),
  'pretext_rich_note': const PretextRichNoteView(),
};

class GalleryApp extends StatelessWidget {
  const GalleryApp({super.key});

  @override
  Component? build() {
    // Read view from environment: --dart-define=VIEW=layout_basics
    final viewName =
        const String.fromEnvironment('VIEW', defaultValue: 'pretext_drop_cap');

    final component = viewRegistry[viewName] ?? _NotFoundView(viewName);

    return Theme(
      data: ThemeData.dark(),
      child: component,
    );
  }
}

class _NotFoundView extends StatelessWidget {
  final String name;
  const _NotFoundView(this.name);

  @override
  Component? build() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text('404',
              style: TextStyle(fontSize: 64, fontWeight: ui.FontWeight.bold)),
          const SizedBox(height: 20),
          Text('View "$name" not found', style: const TextStyle(fontSize: 20)),
          const SizedBox(height: 40),
          Text('Available: ${viewRegistry.keys.join(", ")}',
              style: const TextStyle(color: ui.Color(0xFF888888))),
        ],
      ),
    );
  }
}
