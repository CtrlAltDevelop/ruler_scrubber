import 'dart:math' as math;

import 'package:flutter/foundation.dart';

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

  /// Uneven spacing in pieces: [breakpoints] are the values where one segment
  /// ends and the next begins, and every segment gets an equal share of the
  /// ruler however wide its value range. `[0, 10, 100, 1000]` gives three
  /// equal stretches. Give them in increasing order, from the range's `min` to
  /// its `max`.
  factory RulerScale.piecewise(List<double> breakpoints) = _PiecewiseScale;

  /// Spacing on a power curve. An [exponent] above 1 gives the low end of the
  /// range more of the ruler; below 1, the high end. Unlike
  /// [RulerScale.logarithmic] it works from zero and below. [exponent] must be
  /// positive; `1` is linear.
  const factory RulerScale.power(double exponent) = _PowerScale;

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

class _PowerScale extends RulerScale {
  const _PowerScale(this.exponent)
    : assert(exponent > 0, 'exponent must be positive');

  final double exponent;

  @override
  double toFraction(double value, double min, double max) => max <= min
      ? 0
      : math
            .pow(((value - min) / (max - min)).clamp(0.0, 1.0), 1 / exponent)
            .toDouble();

  @override
  double fromFraction(double fraction, double min, double max) =>
      min + math.pow(fraction.clamp(0.0, 1.0), exponent) * (max - min);

  @override
  bool operator ==(Object other) =>
      other is _PowerScale && other.exponent == exponent;

  @override
  int get hashCode => exponent.hashCode;
}

class _PiecewiseScale extends RulerScale {
  _PiecewiseScale(List<double> breakpoints)
    : assert(breakpoints.length >= 2, 'needs at least two breakpoints'),
      assert(
        _isIncreasing(breakpoints),
        'breakpoints must be strictly increasing',
      ),
      _breakpoints = List.unmodifiable(breakpoints);

  final List<double> _breakpoints;

  static bool _isIncreasing(List<double> values) {
    for (var i = 1; i < values.length; i++) {
      if (values[i] <= values[i - 1]) return false;
    }
    return true;
  }

  int get _segments => _breakpoints.length - 1;

  @override
  double toFraction(double value, double min, double max) {
    final v = value.clamp(_breakpoints.first, _breakpoints.last);
    var i = 0;
    while (i < _segments - 1 && v > _breakpoints[i + 1]) {
      i++;
    }
    final low = _breakpoints[i];
    final inside = (v - low) / (_breakpoints[i + 1] - low);
    return (i + inside) / _segments;
  }

  @override
  double fromFraction(double fraction, double min, double max) {
    final scaled = fraction.clamp(0.0, 1.0) * _segments;
    final i = math.min(scaled.floor(), _segments - 1);
    final low = _breakpoints[i];
    return low + (scaled - i) * (_breakpoints[i + 1] - low);
  }

  @override
  bool operator ==(Object other) =>
      other is _PiecewiseScale && listEquals(other._breakpoints, _breakpoints);

  @override
  int get hashCode => Object.hashAll(_breakpoints);
}
