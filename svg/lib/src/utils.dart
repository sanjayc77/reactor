import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:vector_graphics_codec/vector_graphics_codec.dart';
import 'listener.dart';

/// Decodes the precompiled vector graphics [bytes] and extracts its contours
/// as a single merged [ui.Path].
ui.Path extractVectorPath(Uint8List bytes) {
  final listener = ReactorVectorGraphicsListener();
  VectorGraphicsCodec().decode(ByteData.sublistView(bytes), listener);

  final merged = ui.Path();
  for (final path in listener.paths.values) {
    merged.addPath(path, ui.Offset.zero);
  }
  return merged;
}
