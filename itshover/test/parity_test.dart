import 'dart:convert';
import 'dart:io';
import 'package:test/test.dart';
import 'package:itshover/itshover.dart';
import 'package:reactor_ui/reactor_ui.dart';

void main() {
  group('itshover Mathematical Parity Tests', () {
    final specsDir = Directory('icon-specs');
    if (!specsDir.existsSync()) {
      fail('icon-specs directory not found at ${specsDir.absolute.path}');
    }

    final files = specsDir
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.json'))
        .toList();

    files.sort((a, b) => a.path.compareTo(b.path));

    for (final file in files) {
      final name = file.path.split('/').last.replaceAll('.json', '');

      test('Parity check for $name', () {
        final content = file.readAsStringSync();
        final json = jsonDecode(content) as Map<String, dynamic>;

        final spec = animatedIconRegistry[name];
        expect(spec, isNotNull,
            reason: 'Icon spec not found in registry for $name');

        final baselines = json['baselines'] as Map<String, dynamic>?;
        if (baselines == null) {
          // Skip if baseline is missing
          return;
        }

        final startTimeline = spec!.startTimeline;
        final stopTimeline = spec.stopTimeline;

        void verifyTimeline(TimelineSpec<dynamic> timelineSpec,
            Map<String, dynamic> timelineBaselines) {
          final duration = timelineSpec.durationMs;

          for (final fractionKey in timelineBaselines.keys) {
            final double fraction = double.parse(fractionKey);
            final int playheadMs = (duration * fraction).round();

            final player = TimelinePlayer<dynamic>();
            player.play(timelineSpec);
            player.seek(playheadMs);

            final playerValues = player.currentValues;
            final targetBaselines =
                timelineBaselines[fractionKey] as Map<String, dynamic>;

            for (final targetName in targetBaselines.keys) {
              final dynamic targetKey = _findKeyForTarget(spec, targetName);
              expect(targetKey, isNotNull,
                  reason:
                      'Could not find enum key for target $targetName in $name');

              final expectedProps =
                  targetBaselines[targetName] as Map<String, dynamic>;
              final actualProps = playerValues[targetKey];
              expect(actualProps, isNotNull,
                  reason:
                      'No values resolved for $targetName at playhead $playheadMs ms in $name');

              for (final propName in expectedProps.keys) {
                final double expectedVal =
                    (expectedProps[propName] as num).toDouble();
                final double? actualVal = _getPropValue(actualProps!, propName);

                expect(actualVal, isNotNull,
                    reason:
                        'Property $propName is missing in player values for target $targetName in $name at playhead $playheadMs');

                expect(actualVal, closeTo(expectedVal, 1e-4),
                    reason:
                        'Mismatch on $targetName.$propName at playhead $playheadMs ms in $name. Expected: $expectedVal, Actual: $actualVal');
              }
            }
          }
        }

        if (baselines['start'] != null) {
          verifyTimeline(
              startTimeline, baselines['start'] as Map<String, dynamic>);
        }
        if (baselines['stop'] != null) {
          verifyTimeline(
              stopTimeline, baselines['stop'] as Map<String, dynamic>);
        }
      });
    }
  });
}

dynamic _findKeyForTarget(AnimatedIconSpec spec, String targetName) {
  if (targetName == 'root') {
    for (final key in spec.startTimeline.keyAnimations.keys) {
      if (key is Enum && key.name == 'root') {
        return key;
      }
    }
    for (final key in spec.stopTimeline.keyAnimations.keys) {
      if (key is Enum && key.name == 'root') {
        return key;
      }
    }
    for (final el in spec.elements) {
      if (el.id is Enum && (el.id as Enum).name == 'root') {
        return el.id;
      }
    }
    return null;
  }

  dynamic search(ElementSpec el) {
    if (el.id is Enum && (el.id as Enum).name == targetName) {
      return el.id;
    }
    if (el is GroupSpec) {
      for (final child in el.children) {
        final found = search(child);
        if (found != null) return found;
      }
    }
    return null;
  }

  for (final el in spec.elements) {
    final found = search(el);
    if (found != null) return found;
  }
  return null;
}

double? _getPropValue(MotionProps props, String propName) {
  switch (propName) {
    case 'x':
      return props.x;
    case 'y':
      return props.y;
    case 'z':
      return props.z;
    case 'scale':
      return props.scale;
    case 'scaleX':
      return props.scaleX;
    case 'scaleY':
      return props.scaleY;
    case 'rotate':
      return props.rotate;
    case 'rotateX':
      return props.rotateX;
    case 'rotateY':
      return props.rotateY;
    case 'rotateZ':
      return props.rotateZ;
    case 'opacity':
      return props.opacity;
    case 'width':
      return props.width;
    case 'height':
      return props.height;
    case 'pathLength':
      return props.pathLength;
    default:
      return null;
  }
}
