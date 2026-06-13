import 'dart:convert';
import 'dart:io';

import 'package:reactor_core/reactor_core.dart';

// --- Components for Benchmarking ---

class Box extends Component {
  final int index;
  const Box(this.index);

  @override
  Iterable<Component>? render() => null;
}

/// A deep tree component that renders [depth] nested boxes.
class DeepTree extends Component {
  final int depth;
  const DeepTree(this.depth);

  @override
  Iterable<Component>? render() {
    if (depth <= 0) return null;
    return DeepTree(depth - 1);
  }
}

/// A wide tree component that renders [count] siblings.
class WideTree extends Component {
  final int count;
  final bool reverse;
  const WideTree(this.count, {this.reverse = false});

  @override
  Iterable<Component>? render() {
    return List.generate(count, (i) => Box(reverse ? count - i - 1 : i));
  }
}

final testContext = createContext<int>(0, 'testContext');

class ContextConsumer extends Component {
  const ContextConsumer();
  @override
  Iterable<Component>? render() {
    final value = useContext(testContext);
    return Box(value);
  }
}

class ContextProviderBench extends Component {
  final int value;
  final int childCount;
  const ContextProviderBench(this.value, this.childCount);

  @override
  Iterable<Component>? render() {
    return ContextProvider<int>(
      context: testContext,
      value: value,
      child: WideTree(childCount),
    );
  }
}

final testCapture = createContext<int>(0, 'testCapture');

class CaptureEmitter extends Component {
  final int value;
  const CaptureEmitter(this.value);
  @override
  Iterable<Component>? render() {
    useCapture(testCapture, value);
    return null;
  }
}

class CaptureList extends Component {
  final int count;
  const CaptureList(this.count);
  @override
  Iterable<Component>? render() {
    return List.generate(count, (i) => CaptureEmitter(i));
  }
}

class CaptureBoundary extends Component {
  final int emitterCount;
  const CaptureBoundary(this.emitterCount);

  @override
  Iterable<Component>? render() {
    return Capture<int>(
      context: testCapture,
      children: CaptureList(emitterCount),
      then: (values) => Box(values.length),
    );
  }
}

// --- Benchmark Runner ---

class BenchmarkResult {
  final String name;
  final double initialMs;
  final double updateMs;
  final double identicalMs;

  BenchmarkResult(this.name, this.initialMs, this.updateMs, this.identicalMs);

  Map<String, dynamic> toJson() => {
    'name': name,
    'initialMs': initialMs,
    'updateMs': updateMs,
    'identicalMs': identicalMs,
  };

  factory BenchmarkResult.fromJson(Map<String, JSONVariant> json) =>
      BenchmarkResult(
        json['name'] as String,
        (json['initialMs'] as num).toDouble(),
        (json['updateMs'] as num).toDouble(),
        (json['identicalMs'] as num).toDouble(),
      );

  void report() {
    print(
      "${name.padRight(25)} | "
      "Init: ${initialMs.toStringAsFixed(2)}ms | "
      "Upd: ${updateMs.toStringAsFixed(2)}ms | "
      "Id: ${identicalMs.toStringAsFixed(2)}ms",
    );
  }
}

typedef JSONVariant = dynamic;

double measure(void Function() fn, {int iterations = 100}) {
  // Warm up: run at least 10 times to let the JIT compile and optimize
  for (int i = 0; i < 10; i++) {
    fn();
  }

  final sw = Stopwatch()..start();
  int count = 0;
  // Run for at least 15ms or the requested iterations count, whichever
  // is larger, to eliminate clock resolution noise for extremely fast runs.
  while (sw.elapsedMilliseconds < 15 || count < iterations) {
    fn();
    count++;
  }
  sw.stop();
  return sw.elapsedMicroseconds / (count * 1000.0);
}

BenchmarkResult runBenchmark(
  String name,
  Component initial,
  Component update, {
  int iterations = 100,
}) {
  late Reconciler reconciler;

  // Initial render measurement
  // Note: We create a NEW reconciler for each 'initial' iteration to avoid
  // reuse.
  double initialMs = measure(() {
    reconciler = reconcile(initial);
  }, iterations: iterations);

  // Update measurement (on the same reconciler instance)
  reconciler.update(initial); // Reset state
  double updateMs = measure(() {
    reconciler.update(update);
  }, iterations: iterations);

  // Identical measurement (bailouts)
  double identicalMs = measure(() {
    reconciler.update(update);
  }, iterations: iterations);

  return BenchmarkResult(name, initialMs, updateMs, identicalMs);
}

void main(List<String> args) {
  String? savePath;
  String? comparePath;
  double threshold = 10.0; // 10% default to avoid noise

  for (int i = 0; i < args.length; i++) {
    if (args[i] == '--save' && i + 1 < args.length) savePath = args[++i];
    if (args[i] == '--compare' && i + 1 < args.length) comparePath = args[++i];
    if (args[i] == '--threshold' && i + 1 < args.length) {
      threshold = double.tryParse(args[++i]) ?? 5.0;
    }
  }

  print("Reactor Reconciler Benchmark");
  print("-" * 70);

  final results = <BenchmarkResult>[];

  results.add(
    runBenchmark(
      "Wide Tree (10k)",
      const WideTree(10000),
      const WideTree(10000, reverse: true),
    ),
  );
  results.add(
    runBenchmark("Deep Tree (1k)", const DeepTree(1000), const DeepTree(1001)),
  );
  results.add(
    runBenchmark(
      "Context (1k)",
      const ContextProviderBench(1, 1000),
      const ContextProviderBench(2, 1000),
    ),
  );
  results.add(
    runBenchmark(
      "Capture (1k)",
      const CaptureBoundary(1000),
      const CaptureBoundary(1000),
    ),
  );

  // Load baseline if comparing
  Map<String, BenchmarkResult>? baseline;
  if (comparePath != null) {
    final file = File(comparePath);
    if (file.existsSync()) {
      final json = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
      final baselineList = (json['results'] as List).map(
        (e) => BenchmarkResult.fromJson(e as Map<String, dynamic>),
      );
      baseline = {for (var r in baselineList) r.name: r};
    } else {
      print("Warning: Baseline file not found at $comparePath");
    }
  }

  // Print Header
  if (baseline != null) {
    print(
      "Benchmark Name            | Initial    | Update     | "
      "Bailout    | Delta (Avg)",
    );
    print("-" * 82);
  } else {
    print("Benchmark Name            | Initial    | Update     | Bailout");
    print("-" * 62);
  }

  bool hasRegression = false;

  for (final result in results) {
    final nameCol = result.name.padRight(25);
    final initCol = "${result.initialMs.toStringAsFixed(2)}ms".padLeft(10);
    final updCol = "${result.updateMs.toStringAsFixed(2)}ms".padLeft(10);
    final identicalCol =
        "${result.identicalMs.toStringAsFixed(2)}ms".padLeft(10);

    if (baseline != null) {
      final b = baseline[result.name];
      String deltaStr = "N/A";
      if (b != null) {
        // Apply a noise floor of 0.005 ms (5 microseconds) to avoid flagging
        // negligible microsecond-level/nanosecond-level differences.
        final diffInitial = result.initialMs - b.initialMs;
        final diffUpdate = result.updateMs - b.updateMs;

        final dInitial = diffInitial.abs() < 0.005
            ? 0.0
            : diffInitial / b.initialMs;
        final dUpdate = diffUpdate.abs() < 0.005
            ? 0.0
            : diffUpdate / b.updateMs;
        final avgDelta = (dInitial + dUpdate) / 2 * 100;

        final color = avgDelta > threshold ? "\x1B[31m" : "\x1B[32m";
        // adjust for ANSI escape sequence lengths
        deltaStr =
            "$color${avgDelta.toStringAsFixed(1)}%\x1B[0m".padLeft(17);

        if (avgDelta > threshold) hasRegression = true;
      } else {
        deltaStr = deltaStr.padLeft(10);
      }
      print("$nameCol | $initCol | $updCol | $identicalCol | $deltaStr");
    } else {
      print("$nameCol | $initCol | $updCol | $identicalCol");
    }
  }

  print("-" * (baseline != null ? 82 : 62));

  if (savePath != null) {
    final file = File(savePath);
    final output = {
      'timestamp': DateTime.now().toIso8601String(),
      'results': results.map((r) => r.toJson()).toList(),
    };
    file.writeAsStringSync(const JsonEncoder.withIndent('  ').convert(output));
    print("Results saved to $savePath");
  }

  if (hasRegression) {
    print(
      "\x1B[31mPerformance regression detected! "
      "(Threshold: $threshold%)\x1B[0m",
    );
    exit(1);
  } else if (comparePath != null) {
    print("\x1B[32mPerformance check passed!\x1B[0m");
  }
}
