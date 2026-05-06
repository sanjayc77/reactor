import 'dart:typed_data';
import 'dart:ui' as ui;

/// A service to register custom fonts with the underlying engine.
class FontManager {
  static final FontManager instance = FontManager();

  /// Registers a font from a byte list.
  /// 
  /// The [familyName] will be used in [TextStyle] to reference this font.
  Future<void> register(Uint8List bytes, String familyName) async {
    await ui.loadFontFromList(bytes, fontFamily: familyName);
  }
}
