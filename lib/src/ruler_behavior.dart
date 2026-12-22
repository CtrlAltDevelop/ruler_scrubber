/// Pure helpers behind [RulerScrubber]'s snapping, haptics and fling, kept
/// apart from the widget so each can be tested without a gesture.
library;

import 'package:flutter/widgets.dart';

/// Which ticks [RulerScrubber] clicks on while a finger is scrubbing.
enum RulerHapticMode {
  /// A light click on every tick. The behaviour before this option existed.
  everyTick,

  /// A firmer click on the tall ticks only, and silence in between.
  majorTicks,
}

/// Builds a custom needle for [RulerScrubber.needleBuilder].
///
/// Draw it upright as for a horizontal ruler; a vertical ruler turns it for
/// you. [color] is the needle colour for the current state and [isScrubbing]
/// is true while the ruler is moving. The needle is centred on the ruler and
/// never takes touches.
typedef RulerNeedleBuilder =
    Widget Function(
      BuildContext context, {
      required bool isScrubbing,
      required Color color,
    });

/// Pulls [value] onto the nearest of [targets] when it lies within [threshold]
/// of it, otherwise returns [value] unchanged.
///
/// This is the "magnet": a scrub passing close to a meaningful value (zero,
/// a recommended setting) lands exactly on it.
double snapToTargets(double value, List<double> targets, double threshold) {
  var best = value;
  var bestDistance = threshold;
  for (final target in targets) {
    final distance = (target - value).abs();
    if (distance <= bestDistance) {
      best = target;
      bestDistance = distance;
    }
  }
  return best;
}

/// Whether moving from tick [from] to tick [to] passed over or arrived on a
/// multiple of [majorEvery]. Leaving one does not count.
bool crossedMajorTick(int from, int to, int majorEvery) {
  if (from == to) return false;
  return from < to
      ? (to / majorEvery).floor() != (from / majorEvery).floor()
      : (to / majorEvery).ceil() != (from / majorEvery).ceil();
}

/// Scales the velocity a flick hands to the ruler's own [ScrollPhysics].
///
/// `0` stops the ruler dead when the finger lifts, below `1` shortens the
/// coast and above `1` lengthens it. Everything else — friction curve,
/// clamping at the ends — comes from [parent].
class RulerFlingPhysics extends ScrollPhysics {
  /// Creates physics that multiplies fling velocity by [velocityScale].
  const RulerFlingPhysics({super.parent, this.velocityScale = 1})
    : assert(velocityScale >= 0, 'velocityScale must not be negative');

  /// Multiplier applied to the fling velocity.
  final double velocityScale;

  @override
  RulerFlingPhysics applyTo(ScrollPhysics? ancestor) => RulerFlingPhysics(
    parent: buildParent(ancestor),
    velocityScale: velocityScale,
  );

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) => super.createBallisticSimulation(position, velocity * velocityScale);
}
