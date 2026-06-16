import 'package:test/test.dart';
import 'package:itshover/itshover.dart';
import 'package:reactor_ui/reactor_ui.dart';

void main() {
  group('itshover Registry Tests', () {
    test('Registry contains compiled specs', () {
      expect(animatedIconRegistry, isNotEmpty);
      expect(animatedIconRegistry.containsKey('angry-icon'), isTrue);
      expect(animatedIconRegistry.containsKey('banana-icon'), isTrue);
    });

    test('Specs have valid viewboxes and elements', () {
      for (final entry in animatedIconRegistry.entries) {
        final spec = entry.value;
        expect(spec.name, equals(entry.key));
        expect(spec.viewBox, isNotEmpty);
        expect(spec.elements, isNotEmpty);
      }
    });

    test('TimelinePlayer plays and seeks specs correctly', () {
      final angrySpec = animatedIconRegistry['angry-icon']!;
      final player = TimelinePlayer<dynamic>();
      
      // Initially empty
      expect(player.currentValues, isEmpty);

      // Play start timeline
      player.play(angrySpec.startTimeline);
      expect(player.playheadMs, equals(0));
      expect(player.currentValues, isNotEmpty);

      // Seek to midpoint of transition (angry start timeline is 300ms)
      player.seek(150);
      expect(player.playheadMs, equals(150));
      final midpointValues = player.currentValues;
      
      // Seek to completion
      player.seek(300);
      expect(player.playheadMs, equals(300));
      final finalValues = player.currentValues;

      expect(midpointValues, isNot(equals(finalValues)));
    });

    test('TimelinePlayer supports interruption transition spec generation', () {
      final angrySpec = animatedIconRegistry['angry-icon']!;
      final player = TimelinePlayer<dynamic>();

      // Play start
      player.play(angrySpec.startTimeline);
      player.seek(150);

      // Interrupt and animate to stop timeline
      player.animateTo(angrySpec.stopTimeline, transitionDurationMs: 100);
      
      // Active spec should be the transitionSpec
      expect(player.playheadMs, equals(0));
      expect(player.activeSpec, isNot(equals(angrySpec.stopTimeline)));

      // Tick 50ms (midway of 100ms transition)
      player.tick(const Duration(milliseconds: 50));
      expect(player.playheadMs, equals(50));

      // Tick another 50ms (transition completes, queued spec should start)
      player.tick(const Duration(milliseconds: 50));
      expect(player.playheadMs, equals(0));
      expect(player.activeSpec, equals(angrySpec.stopTimeline));
    });
  });
}
