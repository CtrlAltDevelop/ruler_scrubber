/// Things drawn along a [RulerScrubber], and the size of its ticks.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import 'ruler_scrubber_metrics.dart';

/// A coloured band behind the ticks from [start] to [end], such as a
/// recommended or a dangerous range.
@immutable
class RulerZone {
  /// Creates a band of [color] from [start] to [end], in value units.
  const RulerZone({required this.start, required this.end, required this.color})
    : assert(start <= end, 'start must not be greater than end');

  /// The value the band begins at.
  final double start;

  /// The value the band ends at.
  final double end;

  /// Fill of the band. A translucent colour keeps the ticks readable.
  final Color color;

  @override
  bool operator ==(Object other) =>
      other is RulerZone &&
      other.start == start &&
      other.end == end &&
      other.color == color;

  @override
  int get hashCode => Object.hash(start, end, color);
}

/// A line across the ruler at [value], with an optional [label] under it.
@immutable
class RulerMarker {
  /// Creates a marker of [color] at [value].
  const RulerMarker({required this.value, required this.color, this.label});

  /// Where the marker stands, in value units.
  final double value;

  /// Colour of the line and of its label.
  final Color color;

  /// Short text under the marker. Any tick label it would overlap is left out.
  final String? label;

  @override
  bool operator ==(Object other) =>
      other is RulerMarker &&
      other.value == value &&
      other.color == color &&
      other.label == label;

  @override
  int get hashCode => Object.hash(value, color, label);
}

/// The size of a ruler's ticks and the space between them.
@immutable
class RulerTickMetrics {
  /// Creates tick metrics; every default is the package's own design.
  const RulerTickMetrics({
    this.spacing = kRulerTickSpacing,
    this.width = kRulerTickWidth,
    this.minorHeight = kRulerMinorTickHeight,
    this.majorHeight = kRulerMajorTickHeight,
  }) : assert(spacing > 0, 'spacing must be positive'),
       assert(width > 0, 'width must be positive'),
       assert(minorHeight > 0, 'minorHeight must be positive'),
       assert(majorHeight > 0, 'majorHeight must be positive');

  /// Distance between two ticks, in logical pixels.
  final double spacing;

  /// Stroke width of a tick.
  final double width;

  /// Height of a plain tick.
  final double minorHeight;

  /// Height of a tall tick. The strip is made for up to
  /// [kRulerNeedleHeight].
  final double majorHeight;

  @override
  bool operator ==(Object other) =>
      other is RulerTickMetrics &&
      other.spacing == spacing &&
      other.width == width &&
      other.minorHeight == minorHeight &&
      other.majorHeight == majorHeight;

  @override
  int get hashCode => Object.hash(spacing, width, minorHeight, majorHeight);
}
