import 'dart:ui' as ui;
import 'package:reactor_ui/reactor_ui.dart';

/// Scenario: Testing fundamental layout primitives (Stack, Flex, Padding, Align).
class LayoutBasicsView extends StatelessWidget {
  const LayoutBasicsView({super.key});

  @override
  Component? build() {
    return DecoratedBox(
      decoration: BoxDecoration(color: ThemeColor.background),
      child: Padding(
        padding: EdgeInsets.all(20.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            // Header
            DecoratedBox(
              decoration: BoxDecoration(
                color: ThemeColor.primary,
                borderRadius: BorderRadius.all(8.0),
              ),
              child: SizedBox(
                height: 60,
                child: Center(
                  child: Text(
                    'LAYOUT BASICS',
                    style: TextStyle(
                      color: ThemeColor.onPrimary,
                      letterSpacing: 4.0,
                      fontSize: 24.0,
                      fontWeight: ui.FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ),

            // Mixed Layouts
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _Box(color: ui.Color(0xFFFF5555), size: 100),
                Stack(
                  children: [
                    _Box(color: ui.Color(0xFF5555FF), size: 120),
                    Positioned(
                      top: 20,
                      left: 20,
                      child: _Box(color: ui.Color(0xFFFFFFFF), size: 40),
                    ),
                  ],
                ),
                _Box(color: ui.Color(0xFF55FF55), size: 80),
              ],
            ),

            // Alignment Grid
            SizedBox(
              height: 200,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: ThemeColor.surface,
                  border: Border.all(color: ThemeColor.onSurface, width: 2.0),
                ),
                child: Stack(
                  children: [
                    Align(
                      alignment: Alignment.topLeft,
                      child: Padding(
                        padding: const EdgeInsets.all(10),
                        child: Text('TL',
                            style: TextStyle(color: ThemeColor.onSurface)),
                      ),
                    ),
                    const Align(
                      alignment: Alignment.center,
                      child: Text('CENTER',
                          style: TextStyle(color: ThemeColor.onSurface)),
                    ),
                    Align(
                      alignment: Alignment.bottomRight,
                      child: Padding(
                        padding: const EdgeInsets.all(10),
                        child: Text('BR',
                            style: TextStyle(color: ThemeColor.onSurface)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Box extends StatelessWidget {
  final ui.Color color;
  final double size;

  const _Box({required this.color, required this.size});

  @override
  Component? build() {
    return SizedBox(
      width: size,
      height: size,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: color,
          borderRadius: const BorderRadius.all(4.0),
          boxShadow: const [
            BoxShadow(
              color: ui.Color(0x44000000),
              offset: ui.Offset(0, 4),
              blurRadius: 8,
            ),
          ],
        ),
      ),
    );
  }
}
