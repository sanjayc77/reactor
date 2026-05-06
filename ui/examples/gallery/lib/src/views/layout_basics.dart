import 'dart:ui' as ui;
import 'package:reactor_ui/reactor_ui.dart';

/// Scenario: Testing fundamental layout primitives (Stack, Flex, Padding, Align).
class LayoutBasicsView extends StatelessWidget {
  const LayoutBasicsView({super.key});

  @override
  Component? build() {
    return DecoratedBox(
      decoration: const BoxDecoration(color: ui.Color(0xFFF0F0F0)),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            // Header
            const DecoratedBox(
              decoration: BoxDecoration(
                color: ui.Color(0xFF333333),
                borderRadius: BorderRadius.all(8.0),
              ),
              child: SizedBox(
                height: 60,
                child: Center(
                  child: Text(
                    'LAYOUT BASICS',
                    style: TextStyle(
                      color: ui.Color(0xFFFFFFFF),
                      letterSpacing: 4.0,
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
                _box(ui.Color(0xFFFF5555), 100),
                Stack(
                  children: [
                    _box(ui.Color(0xFF5555FF), 120),
                    Positioned(
                      top: 20,
                      left: 20,
                      child: _box(ui.Color(0xFFFFFFFF), 40),
                    ),
                  ],
                ),
                _box(ui.Color(0xFF55FF55), 80),
              ],
            ),

            // Alignment Grid
            SizedBox(
              height: 200,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: ui.Color(0xFFFFFFFF),
                  border: Border.all(color: ui.Color(0xFFCCCCCC), width: 2.0),
                ),
                child: Stack(
                  children: const [
                    Align(
                      alignment: Alignment.topLeft,
                      child: Padding(
                        padding: EdgeInsets.all(10),
                        child: Text('TL',
                            style: TextStyle(color: ui.Color(0xFF000000))),
                      ),
                    ),
                    Align(
                      alignment: Alignment.center,
                      child: Text('CENTER',
                          style: TextStyle(color: ui.Color(0xFF000000))),
                    ),
                    Align(
                      alignment: Alignment.bottomRight,
                      child: Padding(
                        padding: EdgeInsets.all(10),
                        child: Text('BR',
                            style: TextStyle(color: ui.Color(0xFF000000))),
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

  Component _box(ui.Color color, double size) {
    return SizedBox(
      width: size,
      height: size,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: color,
          borderRadius: const BorderRadius.all(4.0),
          boxShadow: [
            BoxShadow(
              color: ui.Color(0x44000000),
              offset: const ui.Offset(0, 4),
              blurRadius: 8,
            ),
          ],
        ),
      ),
    );
  }
}
