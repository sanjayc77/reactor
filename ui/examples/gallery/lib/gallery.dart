import 'package:reactor_ui/reactor_ui.dart';
import 'src/views/layout_basics.dart';
import 'src/views/typography_specimen.dart';

export 'src/views/layout_basics.dart';
export 'src/views/typography_specimen.dart';

/// The registry of available views in the Gallery.
final Map<String, Component> viewRegistry = {
  'layout_basics': const LayoutBasicsView(),
  'typography_specimen': const TypographySpecimenView(),
};
