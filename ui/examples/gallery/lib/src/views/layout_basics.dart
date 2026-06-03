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
                const _HoverBox(),
                Stack(
                  children: [
                    const _Box(color: ui.Color(0xFF5555FF), size: 120),
                    const Positioned(
                      top: 20,
                      left: 20,
                      child: _PressBox(),
                    ),
                  ],
                ),
                const _CycleBox(),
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

class _HoverBox extends Component {
  const _HoverBox();

  @override
  Iterable<Component>? render() {
    final hover = useHover();
    return [
      GestureDetector(
        child: _Box(
          color: hover ? const ui.Color(0xFFFF8888) : const ui.Color(0xFFFF5555),
          size: 100,
        ),
      )
    ];
  }
}

class _PressBox extends Component {
  const _PressBox();

  @override
  Iterable<Component>? render() {
    final pressed = usePressed();
    final (showOverlay, setShowOverlay) = useState(false);

    if (showOverlay) {
      useOverlay(
        GestureDetector(
          onTap: () => setShowOverlay(false),
          child: const _OverlayCard(),
        ),
      );
    }

    return [
      GestureDetector(
        onTap: () {
          setShowOverlay(!showOverlay);
        },
        child: _Box(
          color: pressed ? const ui.Color(0xFFFFCC00) : const ui.Color(0xFFFFFFFF),
          size: 40,
        ),
      )
    ];
  }
}

class _OverlayCard extends StatelessWidget {
  const _OverlayCard();

  @override
  Component? build() {
    return Center(
      child: DecoratedBox(
        decoration: const BoxDecoration(
          color: ui.Color(0xEE111111),
          borderRadius: BorderRadius.all(12.0),
          boxShadow: [
            BoxShadow(
              color: ui.Color(0x88000000),
              offset: ui.Offset(0, 8),
              blurRadius: 16,
            ),
          ],
        ),
        child: SizedBox(
          width: 180,
          height: 100,
          child: Center(
            child: Text(
              'OVERLAY ACTIVE\n(Tap to dismiss)',
              style: TextStyle(
                color: const ui.Color(0xFFFFFFFF),
                fontSize: 14.0,
                height: 1.5,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CycleBox extends Component {
  const _CycleBox();

  @override
  Iterable<Component>? render() {
    final (index, setIndex) = useState(0);
    final colors = const [
      ui.Color(0xFF55FF55),
      ui.Color(0xFF00FFFF),
      ui.Color(0xFFFF00FF),
    ];

    return [
      GestureDetector(
        onTap: () {
          setIndex((index + 1) % colors.length);
        },
        child: _Box(
          color: colors[index],
          size: 80,
        ),
      )
    ];
  }
}
