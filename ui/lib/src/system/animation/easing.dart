import 'dart:math' as math;

/// A sealed class representing an easing curve.
sealed class Easing {
  const Easing();

  /// Solves the easing curve for the given progress [t] (from 0.0 to 1.0).
  double solve(double t);

  static const Easing linear = LinearEasing();
  static const Easing quadIn = QuadInEasing();
  static const Easing quadOut = QuadOutEasing();
  static const Easing quadInOut = QuadInOutEasing();
  static const Easing cubicIn = CubicInEasing();
  static const Easing cubicOut = CubicOutEasing();
  static const Easing cubicInOut = CubicInOutEasing();
  static const Easing sineIn = SineInEasing();
  static const Easing sineOut = SineOutEasing();
  static const Easing sineInOut = SineInOutEasing();
  static const Easing backOut = BackOutEasing();
  static const Easing elasticOut = ElasticOutEasing();

  /// Creates a custom back easing curve.
  const factory Easing.back([double s]) = BackOutEasing;

  /// Creates a custom elastic easing curve.
  const factory Easing.elastic([double period]) = ElasticOutEasing;

  /// Creates a custom cubic bezier easing curve.
  const factory Easing.cubic(
    double x1,
    double y1,
    double x2,
    double y2,
  ) = CubicBezierEasing;
}

class LinearEasing extends Easing {
  const LinearEasing();
  @override
  double solve(double t) => t;
}

class QuadInEasing extends Easing {
  const QuadInEasing();
  @override
  double solve(double t) => t * t;
}

class QuadOutEasing extends Easing {
  const QuadOutEasing();
  @override
  double solve(double t) => t * (2.0 - t);
}

class QuadInOutEasing extends Easing {
  const QuadInOutEasing();
  @override
  double solve(double t) {
    t *= 2.0;
    if (t < 1.0) return 0.5 * t * t;
    t -= 1.0;
    return -0.5 * (t * (t - 2.0) - 1.0);
  }
}

class CubicInEasing extends Easing {
  const CubicInEasing();
  @override
  double solve(double t) => t * t * t;
}

class CubicOutEasing extends Easing {
  const CubicOutEasing();
  @override
  double solve(double t) => --t * t * t + 1.0;
}

class CubicInOutEasing extends Easing {
  const CubicInOutEasing();
  @override
  double solve(double t) {
    t *= 2.0;
    if (t < 1.0) return 0.5 * t * t * t;
    t -= 2.0;
    return 0.5 * (t * t * t + 2.0);
  }
}

class SineInEasing extends Easing {
  const SineInEasing();
  @override
  double solve(double t) => 1.0 - math.cos(t * math.pi / 2.0);
}

class SineOutEasing extends Easing {
  const SineOutEasing();
  @override
  double solve(double t) => math.sin(t * math.pi / 2.0);
}

class SineInOutEasing extends Easing {
  const SineInOutEasing();
  @override
  double solve(double t) => -0.5 * (math.cos(math.pi * t) - 1.0);
}

class BackOutEasing extends Easing {
  final double s;
  const BackOutEasing([this.s = 1.70158]);
  @override
  double solve(double t) {
    t -= 1.0;
    return t * t * ((s + 1.0) * t + s) + 1.0;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! BackOutEasing) return false;
    return other.s == s;
  }

  @override
  int get hashCode => s.hashCode;
}

class ElasticOutEasing extends Easing {
  final double period;
  const ElasticOutEasing([this.period = 0.3]);
  @override
  double solve(double t) {
    if (t == 0.0 || t == 1.0) return t;
    final s = period / 4.0;
    final sinTerm = math.sin((t - s) * (2.0 * math.pi) / period);
    return math.pow(2.0, -10.0 * t) * sinTerm + 1.0;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! ElasticOutEasing) return false;
    return other.period == period;
  }

  @override
  int get hashCode => period.hashCode;
}

class CubicBezierEasing extends Easing {
  final double x1;
  final double y1;
  final double x2;
  final double y2;

  const CubicBezierEasing(this.x1, this.y1, this.x2, this.y2);

  double _evaluateCubic(double a, double b, double m) {
    return 3.0 * a * (1.0 - m) * (1.0 - m) * m +
        3.0 * b * (1.0 - m) * m * m +
        m * m * m;
  }

  @override
  double solve(double t) {
    if (t <= 0.0) return 0.0;
    if (t >= 1.0) return 1.0;

    double start = 0.0;
    double end = 1.0;
    for (int i = 0; i < 30; i++) {
      final double midpoint = (start + end) / 2.0;
      final double x = _evaluateCubic(x1, x2, midpoint);
      if ((t - x).abs() < 1e-4) {
        return _evaluateCubic(y1, y2, midpoint);
      }
      if (x < t) {
        start = midpoint;
      } else {
        end = midpoint;
      }
    }
    return _evaluateCubic(y1, y2, (start + end) / 2.0);
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! CubicBezierEasing) return false;
    return other.x1 == x1 && other.y1 == y1 && other.x2 == x2 && other.y2 == y2;
  }

  @override
  int get hashCode => Object.hash(x1, y1, x2, y2);
}

extension DurationNumExtension on num {
  /// Converts this number of seconds into a [Duration].
  Duration get seconds => Duration(microseconds: (this * 1000000).toInt());

  /// Converts this number of milliseconds into a [Duration].
  Duration get milliseconds => Duration(microseconds: (this * 1000).toInt());

  /// Converts this number of milliseconds into a [Duration] (shorthand).
  Duration get ms => Duration(microseconds: (this * 1000).toInt());
}
