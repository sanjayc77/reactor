import 'dart:math' as math;

/// Parameters defining a spring simulation.
class Spring {
  final double stiffness;
  final double damping;
  final double mass;

  const Spring({this.stiffness = 100.0, this.damping = 15.0, this.mass = 1.0});

  /// A bouncy, wobbly spring preset.
  static const Spring wobbly = Spring(
    stiffness: 180.0,
    damping: 12.0,
    mass: 1.0,
  );

  /// A gentle, smooth spring preset.
  static const Spring gentle = Spring(
    stiffness: 120.0,
    damping: 14.0,
    mass: 1.0,
  );

  /// A stiff spring preset that snaps quickly.
  static const Spring stiff = Spring(
    stiffness: 210.0,
    damping: 20.0,
    mass: 1.0,
  );

  /// A slow spring preset.
  static const Spring slow = Spring(stiffness: 80.0, damping: 16.0, mass: 1.0);

  /// Computes the next position and velocity for the spring after time step
  /// [dt] (in seconds).
  ///
  /// Uses an analytical solution to the damped harmonic oscillator equation.
  /// This is 100% stable at any step size and requires no integration loops.
  (double position, double velocity) solve({
    required double dt,
    required double current,
    required double velocity,
    required double target,
  }) {
    if (dt <= 0.0) return (current, velocity);

    final x = current - target;
    final v = velocity;

    final omega0 = math.sqrt(stiffness / mass);
    final zeta = damping / (2.0 * math.sqrt(stiffness * mass));

    if (zeta < 1.0) {
      // Underdamped
      final omegaD = omega0 * math.sqrt(1.0 - zeta * zeta);
      final envelope = math.exp(-zeta * omega0 * dt);

      final a = x;
      final b = (v + zeta * omega0 * x) / omegaD;

      final cosTerm = math.cos(omegaD * dt);
      final sinTerm = math.sin(omegaD * dt);

      final nextX = envelope * (a * cosTerm + b * sinTerm);
      final nextV =
          -zeta * omega0 * nextX +
          envelope * (omegaD * (-a * sinTerm + b * cosTerm));

      return (nextX + target, nextV);
    } else if ((zeta - 1.0).abs() < 1e-5) {
      // Critically damped
      final envelope = math.exp(-omega0 * dt);

      final a = x;
      final b = v + omega0 * x;

      final nextX = envelope * (a + b * dt);
      final nextV = envelope * (b - omega0 * (a + b * dt));

      return (nextX + target, nextV);
    } else {
      // Overdamped
      final r1 = -omega0 * (zeta - math.sqrt(zeta * zeta - 1.0));
      final r2 = -omega0 * (zeta + math.sqrt(zeta * zeta - 1.0));

      final c1 = (v - r2 * x) / (r1 - r2);
      final c2 = x - c1;

      final exp1 = math.exp(r1 * dt);
      final exp2 = math.exp(r2 * dt);

      final nextX = c1 * exp1 + c2 * exp2;
      final nextV = c1 * r1 * exp1 + c2 * r2 * exp2;

      return (nextX + target, nextV);
    }
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! Spring) return false;
    return other.stiffness == stiffness &&
        other.damping == damping &&
        other.mass == mass;
  }

  @override
  int get hashCode => Object.hash(stiffness, damping, mass);
}
