import 'dart:ui' as ui;
import 'package:reactor_ui/reactor_ui.dart';
import 'package:gallery/gallery.dart';

void main() {
  // Read view from environment: --dart-define=VIEW=layout_basics
  const String viewName = String.fromEnvironment('VIEW', defaultValue: 'layout_basics');
  
  final component = viewRegistry[viewName] ?? _NotFoundView(viewName);
  
  // Wrap in Theme for global design tokens
  final app = Theme(
    data: ThemeData.light(), 
    child: component,
  );

  render(app);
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
          const Text('404', style: TextStyle(fontSize: 64, fontWeight: ui.FontWeight.bold)),
          const SizedBox(height: 20),
          Text('View "$name" not found', style: const TextStyle(fontSize: 20)),
          const SizedBox(height: 40),
          Text('Available: ${viewRegistry.keys.join(", ")}', style: const TextStyle(color: ui.Color(0xFF888888))),
        ],
      ),
    );
  }
}
