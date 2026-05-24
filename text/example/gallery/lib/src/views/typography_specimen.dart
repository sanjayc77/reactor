import 'dart:ui' as ui;
import 'package:reactor_ui/reactor_ui.dart';
import 'package:reactor_text/reactor_text.dart';

/// Scenario: Testing typography, RichText, and styling.
class TypographySpecimenView extends StatelessWidget {
  const TypographySpecimenView({super.key});

  @override
  Component? build() {
    return DecoratedBox(
      decoration: const BoxDecoration(color: ui.Color(0xFFFFFFFF)),
      child: Padding(
        padding: const EdgeInsets.all(40.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'The Typography Specimen.',
              style: TextStyle(
                fontSize: 48.0,
                fontWeight: ui.FontWeight.w900,
                letterSpacing: -1.0,
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'A EXPLORATION OF TRACKING AND LEADING',
              style: TextStyle(
                fontSize: 12.0,
                letterSpacing: 6.0,
                color: ui.Color(0xFF888888),
              ),
            ),
            const SizedBox(height: 40),
            const RichText(
              text: TextSpan(
                style: TextStyle(
                  fontSize: 20.0,
                  height: 1.6,
                  color: ui.Color(0xFF333333),
                ),
                text: 'Reactor supports ',
                children: [
                  TextSpan(
                    text: 'Rich Text composition ',
                    style: TextStyle(
                      fontWeight: ui.FontWeight.bold,
                      color: ui.Color(0xFFFF0000),
                    ),
                  ),
                  TextSpan(
                    text: 'directly in the core engine. This allows for ',
                  ),
                  TextSpan(
                    text: 'nested styles ',
                    style: TextStyle(fontStyle: ui.FontStyle.italic),
                  ),
                  TextSpan(
                    text:
                        'that inherit properties from their parents while overriding specific fields.',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 60),
            // Leading test
            Row(
              children: const [
                SizedBox(
                  width: 200,
                  child: Text(
                    'Tight leading.\nThis text has a height of 0.8 which makes it very cramped.',
                    style: TextStyle(height: 0.8),
                  ),
                ),
                SizedBox(width: 40),
                SizedBox(
                  width: 200,
                  child: Text(
                    'Loose leading.\nThis text has a height of 2.5 which gives it plenty of room to breathe.',
                    style: TextStyle(height: 2.5),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
