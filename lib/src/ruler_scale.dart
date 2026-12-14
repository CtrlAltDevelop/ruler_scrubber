import 'dart:math' as math;

/// How a ruler's travel maps onto its value range.
///
/// The default [RulerScale.linear] spaces values evenly. A scale only changes
/// where a value sits along the ruler; `tickStep` still sets how many ticks
/// the ruler has, so on a non-linear scale it is the average step per tick.
abstract class RulerScale {
  /// Const constructor for subclasses.
  const RulerScale();

  /// Even spacing: the same value change under every tick.
  const factory RulerScale.linear() = _LinearScale;

  /// Even spacing in the logarithm of the value, so each tick multiplies the
  /// value by the same factor. Needs a range whose `min` is above zero.
  const factory RulerScale.logarithmic() = _LogarithmicScale;

  /// Where [value] sits along the ruler, from `0` at [min] to `1` at [max].
  double toFraction(double value, double min, double max);

  /// The value at [fraction] of the way along the ruler. Inverse of
  /// [toFraction].
  double fromFraction(double fraction, double min, double max);
}

class _LinearScale extends RulerScale {
  const _LinearScale();

  @override
  double toFraction(double value, double min, double max) =>
      max <= min ? 0 : (value - min) / (max - min);

  @override
  double fromFraction(double fraction, double min, double max) =>
      min + fraction * (max - min);

  @override
  bool operator ==(Object other) => other is _LinearScale;

  @override
  int get hashCode => 0;
}

class _LogarithmicScale extends RulerScale {
  const _LogarithmicScale();

  @override
  double toFraction(double value, double min, double max) {
    assert(min > 0, 'a logarithmic ruler needs min > 0');
    if (max <= min) return 0;
    return math.log(value / min) / math.log(max / min);
  }

  @override
  double fromFraction(double fraction, double min, double max) {
    assert(min > 0, 'a logarithmic ruler needs min > 0');
    return min * math.pow(max / min, fraction);
  }

  @override
  bool operator ==(Object other) => other is _LogarithmicScale;

  @override
  int get hashCode => 1;
}
