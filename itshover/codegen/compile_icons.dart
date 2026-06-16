import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:path/path.dart' as p;
import 'package:vector_graphics_compiler/vector_graphics_compiler.dart';

void main() async {
  final isLocal = Directory('icon-specs').existsSync();
  final inputDir =
      isLocal ? Directory('icon-specs') : Directory('itshover/icon-specs');
  final outputDir =
      isLocal ? Directory('lib/src') : Directory('itshover/lib/src');
  if (!outputDir.existsSync()) {
    outputDir.createSync(recursive: true);
  }

  final files = inputDir
      .listSync()
      .whereType<File>()
      .where((f) => f.path.endsWith('.json'))
      .toList();

  files.sort((a, b) => a.path.compareTo(b.path));

  final buffer = StringBuffer();
  buffer.writeln('// Generated file. Do not edit.');
  buffer.writeln('import \'dart:convert\';');
  buffer.writeln('import \'dart:typed_data\';');
  buffer.writeln('import \'package:reactor_ui/reactor_ui.dart\';');
  buffer.writeln('import \'package:itshover/src/spec.dart\';');
  buffer.writeln();

  final List<String> iconNames = [];

  for (final file in files) {
    final name = p.basenameWithoutExtension(file.path);
    print('Processing $name...');
    final camelName = _toCamelCase(name);
    iconNames.add(name);

    final json = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
    final viewBox = json['viewBox'] as String;
    final elements = json['elements'] as List<dynamic>;

    // 1. Gather all element IDs to generate the enum
    final List<String> elementIds = ['root'];
    void gatherIds(List<dynamic> list) {
      for (final el in list) {
        elementIds.add(el['id'] as String);
        if (el['children'] != null) {
          gatherIds(el['children'] as List<dynamic>);
        }
      }
    }

    gatherIds(elements);

    // Write Enum
    final enumName = '${camelName}IconKeys';
    buffer.writeln('enum $enumName {');
    for (final id in elementIds) {
      buffer.writeln('  $id,');
    }
    buffer.writeln('}');
    buffer.writeln();

    // 2. Generate ElementSpec tree
    String writeElementSpec(Map<String, dynamic> el) {
      final id = el['id'] as String;
      final type = el['type'] as String;
      final className =
          el['className'] != null ? '\'${el['className']}\'' : 'null';
      final origin = el['transformOrigin'] != null
          ? '\'${el['transformOrigin']}\''
          : 'null';
      var originX = el['originX']?.toString();
      var originY = el['originY']?.toString();
      if (originX == null && originY == null) {
        if (type == 'circle') {
          originX = el['cx']?.toString();
          originY = el['cy']?.toString();
        } else if (type == 'rect') {
          final x = double.tryParse(el['x']?.toString() ?? '0') ?? 0.0;
          final y = double.tryParse(el['y']?.toString() ?? '0') ?? 0.0;
          final w = double.tryParse(el['width']?.toString() ?? '0') ?? 0.0;
          final h = double.tryParse(el['height']?.toString() ?? '0') ?? 0.0;
          originX = (x + w / 2.0).toString();
          originY = (y + h / 2.0).toString();
        }
      }
      final originXVal = originX ?? 'null';
      final originYVal = originY ?? 'null';
      final clipPath =
          el['clipPath'] != null ? '$enumName.${el['clipPath']}' : 'null';
      final typeVal = type == 'g' ? 'group' : type;

      if (el['children'] != null) {
        final children = el['children'] as List<dynamic>;
        final childSpecs = children
            .map((c) => writeElementSpec(c as Map<String, dynamic>))
            .join(',\n      ');
        return '''GroupSpec<$enumName>(
      id: $enumName.$id,
      type: ElementType.$typeVal,
      className: $className,
      transformOrigin: $origin,
      originX: $originXVal,
      originY: $originYVal,
      clipPath: $clipPath,
      children: [
        $childSpecs
      ],
    )''';
      } else {
        // Compile to SVG bytecode and base64 encode
        final bytecodeBytes = _compileElementToBytecode(el, viewBox);
        final base64Bytecode = base64Encode(bytecodeBytes);

        return '''LeafElementSpec<$enumName>(
      id: $enumName.$id,
      type: ElementType.$typeVal,
      className: $className,
      transformOrigin: $origin,
      originX: $originXVal,
      originY: $originYVal,
      clipPath: $clipPath,
      bytecode: _b64(\'$base64Bytecode\'),
    )''';
      }
    }

    // 3. Generate Timelines
    final animations = json['animations'] as Map<String, dynamic>? ?? {};
    final startSteps = animations['start'] as List<dynamic>? ?? [];
    final stopSteps = animations['stop'] as List<dynamic>? ?? [];

    String writeTimelineSpec(List<dynamic> steps) {
      // Group steps by target and property
      final Map<String, Map<String, List<Map<String, dynamic>>>> grouped = {};
      int maxDurationMs = 0;

      for (final step in steps) {
        final target = step['target'] as String? ?? 'root';
        final props = step['properties'] as Map<String, dynamic>;
        final transition = step['transition'] as Map<String, dynamic>? ?? {};

        final delay = transition['delay'] as int? ?? 0;
        final isSpring = transition['type'] == 'spring';
        final duration =
            isSpring ? 1000 : (transition['duration'] as int? ?? 300);

        for (final propEntry in props.entries) {
          final propName = propEntry.key;
          final propVal = propEntry.value;

          final List<Map<String, dynamic>> resolvedSteps = [];
          if (propVal is List) {
            final keyframes = propVal;
            final numKeyframes = keyframes.length;
            if (numKeyframes >= 2) {
              final times = transition['times'] as List<dynamic>?;
              final easeVal = transition['ease'];

              for (int k = 0; k < numKeyframes - 1; k++) {
                final startPct = times != null
                    ? (times[k] as num).toDouble()
                    : k / (numKeyframes - 1);
                final endPct = times != null
                    ? (times[k + 1] as num).toDouble()
                    : (k + 1) / (numKeyframes - 1);

                final int stepDelay = delay + (startPct * duration).round();
                final int stepDuration =
                    ((endPct - startPct) * duration).round();

                resolvedSteps.add({
                  'startVal': (keyframes[k] as num).toDouble(),
                  'targetVal': (keyframes[k + 1] as num).toDouble(),
                  'delay': stepDelay,
                  'duration': stepDuration,
                  'isSpring': isSpring,
                  'stiffness': transition['stiffness'],
                  'damping': transition['damping'],
                  'easingCode': _mapEasingCode(easeVal, k),
                });
              }
            }
          } else {
            if (propVal is! num) {
              continue;
            }
            final easeVal = transition['ease'];
            resolvedSteps.add({
              'startVal': null,
              'targetVal': propVal.toDouble(),
              'delay': delay,
              'duration': duration,
              'isSpring': isSpring,
              'stiffness': transition['stiffness'],
              'damping': transition['damping'],
              'easingCode': _mapEasingCode(easeVal),
            });
          }

          for (final rStep in resolvedSteps) {
            final int endTime =
                (rStep['delay'] as int) + (rStep['duration'] as int);
            if (endTime > maxDurationMs) {
              maxDurationMs = endTime;
            }

            grouped
                .putIfAbsent(target, () => {})
                .putIfAbsent(propName, () => [])
                .add(rStep);
          }
        }
      }

      final animBuffer = StringBuffer();
      animBuffer.writeln('TimelineSpec<$enumName>(');
      animBuffer.writeln('    durationMs: $maxDurationMs,');
      animBuffer.writeln('    keyAnimations: {');

      for (final targetEntry in grouped.entries) {
        final target = targetEntry.key;
        animBuffer.writeln('      $enumName.$target: {');

        for (final propEntry in targetEntry.value.entries) {
          final propName = propEntry.key;
          animBuffer.writeln('        \'$propName\': [');

          final propSteps = propEntry.value;
          // Sort by delay
          propSteps
              .sort((a, b) => (a['delay'] as int).compareTo(b['delay'] as int));

          for (final pStep in propSteps) {
            final double val = (pStep['targetVal'] as num).toDouble();
            final int delay = pStep['delay'] as int;
            final int duration = pStep['duration'] as int;
            final isSpring = pStep['isSpring'] as bool;

            final String transitionCode;
            if (isSpring) {
              transitionCode =
                  'Transition.spring(preset: Spring(stiffness: ${(pStep['stiffness'] ?? 100.0).toDouble()}, damping: ${(pStep['damping'] ?? 15.0).toDouble()}))';
            } else {
              final easingCode = pStep['easingCode'] as String;
              transitionCode =
                  'Transition(duration: Duration(milliseconds: $duration), easing: $easingCode)';
            }

            final startValStr =
                pStep['startVal'] != null ? '${pStep['startVal']}' : 'null';
            animBuffer.writeln('''          ScheduledPropAnimation(
            startVal: $startValStr,
            targetVal: $val,
            startTimeMs: $delay,
            endTimeMs: ${delay + duration},
            transition: $transitionCode,
          ),''');
          }
          animBuffer.writeln('        ],');
        }
        animBuffer.writeln('      },');
      }

      animBuffer.writeln('    },');
      animBuffer.write('  )');
      return animBuffer.toString();
    }

    final elementSpecsCode = elements
        .map((e) => writeElementSpec(e as Map<String, dynamic>))
        .join(',\n    ');
    final startTimelineCode = writeTimelineSpec(startSteps);
    final stopTimelineCode = writeTimelineSpec(stopSteps);

    bool hasLoop = false;
    for (final step in startSteps) {
      final transition = step['transition'] as Map<String, dynamic>?;
      if (transition != null &&
          (transition['repeat'] == 'Infinity' ||
              transition['repeat'] == double.infinity)) {
        hasLoop = true;
        break;
      }
    }

    buffer.writeln('final ${camelName}IconSpec = AnimatedIconSpec<$enumName>(');
    buffer.writeln('  name: \'$name\',');
    buffer.writeln('  viewBox: \'$viewBox\',');
    buffer.writeln('  elements: [');
    buffer.writeln('    $elementSpecsCode');
    buffer.writeln('  ],');
    buffer.writeln('  startTimeline: $startTimelineCode,');
    buffer.writeln('  stopTimeline: $stopTimelineCode,');
    buffer.writeln('  looping: $hasLoop,');
    buffer.writeln(');');
    buffer.writeln();
  }

  // Generate Global Registry Map
  buffer.writeln(
      'final animatedIconRegistry = <String, AnimatedIconSpec<dynamic>>{');
  for (final name in iconNames) {
    final camelName = _toCamelCase(name);
    buffer.writeln('  \'$name\': ${camelName}IconSpec,');
  }
  buffer.writeln('};');
  buffer.writeln();

  // Helper function to decode base64 compactly
  buffer.writeln('Uint8List _b64(String s) => base64Decode(s);');

  final outputFile =
      File(p.join(outputDir.path, 'animated_icon_registry.g.dart'));
  outputFile.writeAsStringSync(buffer.toString(), flush: true);
  print(
      'Codegen completed successfully! Generated animated_icon_registry.g.dart');
}

String _toCamelCase(String text) {
  final parts = text.split(RegExp(r'[-_]'));
  final buffer = StringBuffer(parts[0].toLowerCase());
  for (int i = 1; i < parts.length; i++) {
    final p = parts[i];
    if (p.isNotEmpty) {
      buffer.write(p[0].toUpperCase() + p.substring(1).toLowerCase());
    }
  }
  return buffer.toString();
}

Uint8List _compileElementToBytecode(Map<String, dynamic> el, String viewBox) {
  final xml = StringBuffer();
  xml.write(
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="$viewBox" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">');

  void writeNode(Map<String, dynamic> node) {
    final type = node['type'] as String;
    xml.write('<$type');

    if (type == 'path') {
      xml.write(' d="${node['d']}"');
    } else if (type == 'circle') {
      xml.write(' cx="${node['cx']}" cy="${node['cy']}" r="${node['r']}"');
    } else if (type == 'rect') {
      xml.write(
          ' x="${node['x'] ?? 0}" y="${node['y'] ?? 0}" width="${node['width']}" height="${node['height']}"');
      if (node['rx'] != null) xml.write(' rx="${node['rx']}"');
      if (node['ry'] != null) xml.write(' ry="${node['ry']}"');
    }

    final stroke = node['stroke'] ?? 'currentColor';
    final fill = node['fill'] ?? 'none';
    xml.write(' stroke="$stroke" fill="$fill"');

    final strokeWidth = node['strokeWidth'] ?? node['stroke-width'];
    if (strokeWidth != null) {
      xml.write(' stroke-width="$strokeWidth"');
    }

    xml.write(' />');
  }

  writeNode(el);
  xml.write('</svg>');

  return encodeSvg(
    xml: xml.toString(),
    debugName: 'element_${el['id']}',
    enableMaskingOptimizer: false,
    enableClippingOptimizer: false,
    enableOverdrawOptimizer: false,
  );
}

String _mapEasingCode(dynamic easeVal, [int? keyframeIndex]) {
  if (easeVal == null) {
    return 'Easing.cubicOut';
  }

  if (easeVal is List) {
    if (easeVal.length == 4 && easeVal.every((e) => e is num)) {
      final x1 = (easeVal[0] as num).toDouble();
      final y1 = (easeVal[1] as num).toDouble();
      final x2 = (easeVal[2] as num).toDouble();
      final y2 = (easeVal[3] as num).toDouble();
      return 'Easing.cubic($x1, $y1, $x2, $y2)';
    }

    if (keyframeIndex != null && keyframeIndex < easeVal.length) {
      return _mapEasingCode(easeVal[keyframeIndex]);
    } else if (easeVal.isNotEmpty) {
      return _mapEasingCode(easeVal.last);
    }
  }

  if (easeVal is String) {
    return switch (easeVal) {
      'linear' => 'Easing.linear',
      'easeIn' => 'Easing.cubicIn',
      'easeOut' => 'Easing.cubicOut',
      'easeInOut' => 'Easing.cubicInOut',
      'circIn' => 'Easing.sineIn',
      'circOut' => 'Easing.sineOut',
      'circInOut' => 'Easing.sineInOut',
      'backIn' => 'Easing.back()',
      'backOut' => 'Easing.back()',
      'backInOut' => 'Easing.back()',
      'anticipate' => 'Easing.back()',
      _ => 'Easing.cubicOut',
    };
  }

  return 'Easing.cubicOut';
}
