import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'ruler_marks.dart';
import 'ruler_scale.dart';
import 'ruler_scrubber_metrics.dart';

/// How many steps of opacity a label may be laid out at as it crosses the
/// fade. Coarse on purpose: the eye cannot tell two neighbouring steps apart,
/// and every step is one more entry to lay out and hold.
const int _kLabelFadeSteps = 8;

/// How many laid-out labels are kept before the cache starts over.
const int _kLabelCacheLimit = 256;

/// The indices of the ticks that can be on screen: those within half of
/// [extent] of [offset], clamped to the `[0, travel]` the ruler really has.
///
/// The cost of a frame follows this range — about `extent / spacing` ticks —
/// and not the length of the ruler.
({int first, int last}) visibleTickRange({
  required double offset,
  required double extent,
  required double travel,
  required double spacing,
}) {
  final half = extent / 2;
  return (
    first: math.max(0, ((offset - half) / spacing).ceil()),
    last: math.min(
      // The nudge keeps 2.9999999999999996 ticks from losing the third.
      (travel / spacing + 1e-9).floor(),
      ((offset + half) / spacing).floor(),
    ),
  );
}

/// The ruler the needle is read against: evenly spaced ticks, every fifth one
/// taller, travelling under the needle as the value changes, and optionally
/// numbered.
///
/// The ticks are painted where they fall rather than laid out inside the
/// scrollable, so a range worth thousands of them costs the same as one worth
/// a dozen — only the handful under the viewport is ever drawn. Repaints come
/// from the scroll position alone, which is why nothing above it rebuilds
/// while a finger is on the ruler.
///
/// They fade out towards both ends, which is what makes the ruler read as a
/// strip passing through the card rather than as a row of marks that stops at
/// its edges. The fade is a gradient on the tick paint itself rather than a
/// mask over the whole strip — a mask would cost a compositing layer on every
/// frame of a scrub, and would take the needle down with it.
class RulerTicks extends StatefulWidget {
  /// Creates the strip of ticks for a ruler running [travel] pixels.
  const RulerTicks({
    super.key,
    required this.scroll,
    required this.travel,
    required this.minorColor,
    required this.majorColor,
    this.labelFormat,
    this.labelEvery = kRulerMajorTickEvery,
    this.majorTickEvery = kRulerMajorTickEvery,
    this.labelStyle,
    this.minValue = 0,
    this.tickStep = 1,
    this.scale = const RulerScale.linear(),
    this.maxValue,
    this.textDirection = TextDirection.ltr,
    this.fadeEdges = true,
    this.axis = Axis.horizontal,
    this.zones = const [],
    this.markers = const [],
    this.tickMetrics = const RulerTickMetrics(),
    this.reverse = false,
    this.mediumTickEvery,
    this.tickColor,
    this.fillFrom,
    this.fillColor,
  });

  /// Where the ruler currently sits. Doubles as the painter's repaint signal.
  final ScrollController scroll;

  /// Distance between the ruler's two ends. Nothing is drawn past either of
  /// them, so a range that has run out looks like one.
  final double travel;

  /// Colour of the short marks.
  final Color minorColor;

  /// Colour of the tall marks.
  final Color majorColor;

  /// Renders the number under a labelled tick. `null` draws no labels, and is
  /// what keeps the ruler the height it was before labels existed.
  final String Function(double value)? labelFormat;

  /// How many ticks apart the labelled ones are.
  final int labelEvery;

  /// How many ticks apart the tall ones are.
  final int majorTickEvery;

  /// Type the labels are drawn in. Falls back to a small label in
  /// [majorColor].
  final TextStyle? labelStyle;

  /// The value the ruler's first tick stands for, and how much each tick after
  /// it adds — between them, what a label says.
  final double minValue;

  /// How much each tick adds to the value. See [minValue].
  final double tickStep;

  /// How values are spread along the ruler, so labels read what the needle
  /// would. Linear labels ignore [maxValue].
  final RulerScale scale;

  /// The value at the ruler's far end. Needed by a non-linear [scale].
  final double? maxValue;

  /// Direction the labels' own text runs in. The ruler itself always runs left
  /// to right, the way a number line does in any locale.
  final TextDirection textDirection;

  /// Whether the ticks fade out towards both ends. Off, they are drawn in a
  /// flat colour, which needs no gradient shader.
  final bool fadeEdges;

  /// The direction the ruler runs in. Vertical runs top to bottom, with the
  /// labels hung to the right.
  final Axis axis;

  /// Coloured bands drawn behind the ticks.
  final List<RulerZone> zones;

  /// Lines drawn over the ticks, with their labels in the label strip.
  final List<RulerMarker> markers;

  /// Size and spacing of the ticks.
  final RulerTickMetrics tickMetrics;

  /// Runs the values right to left, or bottom to top.
  final bool reverse;

  /// How many ticks apart the middle-height ones are.
  final int? mediumTickEvery;

  /// Colours single ticks by value; `null` keeps [minorColor] or [majorColor].
  final Color? Function(double value)? tickColor;

  /// The value a band is filled from, up to the needle.
  final double? fillFrom;

  /// Colour of the [fillFrom] band. No band is drawn without one.
  final Color? fillColor;

  @override
  State<RulerTicks> createState() => _RulerTicksState();
}

class _RulerTicksState extends State<RulerTicks> {
  /// Laid-out labels, keyed by what they say and how faded they are.
  ///
  /// Laying text out is the expensive half of drawing it, and a scrub redraws
  /// the same handful of numbers at the same handful of opacities frame after
  /// frame — so each one is laid out once and then only painted.
  final Map<_LabelKey, TextPainter> _labels = {};

  /// The tick paints, held here because a parent rebuilding on every
  /// `onChanged` makes a new painter each frame of a scrub.
  final _TickPaints _paints = _TickPaints();

  @override
  void didUpdateWidget(RulerTicks oldWidget) {
    super.didUpdateWidget(oldWidget);

    // Labels are keyed by the text they say, so a new format, range or scale
    // needs no flush — and an inline closure, new on every rebuild, must not
    // empty the cache on every frame of a scrub. Only what changes how a label
    // looks makes the ones already laid out worthless.
    if (oldWidget.labelStyle != widget.labelStyle ||
        oldWidget.majorColor != widget.majorColor ||
        oldWidget.textDirection != widget.textDirection) {
      _clearLabels();
    }
  }

  @override
  void dispose() {
    _clearLabels();
    super.dispose();
  }

  void _clearLabels() {
    for (final painter in _labels.values) {
      painter.dispose();
    }
    _labels.clear();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: CustomPaint(
        size: .infinite,
        painter: _RulerTicksPainter(
          scroll: widget.scroll,
          travel: widget.travel,
          minorColor: widget.minorColor,
          majorColor: widget.majorColor,
          labelFormat: widget.labelFormat,
          labelEvery: widget.labelEvery,
          majorTickEvery: widget.majorTickEvery,
          labelStyle: widget.labelStyle,
          minValue: widget.minValue,
          tickStep: widget.tickStep,
          scale: widget.scale,
          maxValue: widget.maxValue,
          textDirection: widget.textDirection,
          fadeEdges: widget.fadeEdges,
          axis: widget.axis,
          zones: widget.zones,
          markers: widget.markers,
          tickMetrics: widget.tickMetrics,
          reverse: widget.reverse,
          mediumTickEvery: widget.mediumTickEvery,
          tickColor: widget.tickColor,
          fillFrom: widget.fillFrom,
          fillColor: widget.fillColor,
          labels: _labels,
          paints: _paints,
        ),
      ),
    );
  }
}

/// What a laid-out label says, how faded it is and its own colour, if any. A
/// record, so looking one up builds no string.
typedef _LabelKey = (String text, int fadeStep, Color? tint);

/// The minor and major tick paints, with what their gradients were built for.
class _TickPaints {
  Object? key;
  Paint? minor;
  Paint? major;
}

class _RulerTicksPainter extends CustomPainter {
  _RulerTicksPainter({
    required this.scroll,
    required this.travel,
    required this.minorColor,
    required this.majorColor,
    required this.labelFormat,
    required this.labelEvery,
    required this.majorTickEvery,
    required this.labelStyle,
    required this.minValue,
    required this.tickStep,
    required this.scale,
    required this.maxValue,
    required this.textDirection,
    required this.fadeEdges,
    required this.axis,
    required this.zones,
    required this.markers,
    required this.tickMetrics,
    required this.reverse,
    required this.mediumTickEvery,
    required this.tickColor,
    required this.fillFrom,
    required this.fillColor,
    required this.labels,
    required this.paints,
  }) : super(repaint: scroll);

  final ScrollController scroll;
  final double travel;
  final Color minorColor;
  final Color majorColor;
  final String Function(double value)? labelFormat;
  final int labelEvery;
  final int majorTickEvery;
  final TextStyle? labelStyle;
  final double minValue;
  final double tickStep;
  final RulerScale scale;
  final double? maxValue;
  final TextDirection textDirection;
  final bool fadeEdges;
  final Axis axis;
  final Map<_LabelKey, TextPainter> labels;
  final int? mediumTickEvery;
  final Color? Function(double value)? tickColor;
  final double? fillFrom;
  final Color? fillColor;
  final List<RulerZone> zones;
  final List<RulerMarker> markers;
  final RulerTickMetrics tickMetrics;
  final bool reverse;

  bool get _vertical => axis == Axis.vertical;

  final _TickPaints paints;

  /// Content offset under the needle. Before the ruler is attached that is the
  /// offset it was seeded with, so the very first frame already reads right.
  double get _offset =>
      scroll.hasClients ? scroll.offset : scroll.initialScrollOffset;

  /// How far in from either end of a strip [width] wide the fade reaches.
  ///
  /// Half the strip at most, so a card too narrow to hold both fades ends up
  /// with one continuous falloff rather than two that fight in the middle.
  double _edgeFraction(double width) =>
      width <= 0 ? 0 : math.min(kRulerFadeWidth / width, 0.5);

  /// A tick paint that is at full strength across the middle of [size] and
  /// fades to nothing at either end.
  Paint _fadedPaint(Color color, Size size) {
    final paint = Paint()
      ..strokeWidth = tickMetrics.width
      ..strokeCap = StrokeCap.round
      ..color = color;
    if (!fadeEdges) return paint;

    final along = _vertical ? size.height : size.width;
    final edge = _edgeFraction(along);
    return paint
      ..shader = LinearGradient(
        begin: _vertical ? Alignment.topCenter : Alignment.centerLeft,
        end: _vertical ? Alignment.bottomCenter : Alignment.centerRight,
        colors: [color.withAlpha(0), color, color, color.withAlpha(0)],
        stops: [0, edge, 1 - edge, 1],
      ).createShader(Offset.zero & size);
  }

  /// The falloff the tick gradient applies, sampled at one point — so a label
  /// fades exactly as the tick it hangs under does.
  double _fadeAt(double x, double width) {
    final edge = _edgeFraction(width);
    if (!fadeEdges || edge <= 0) return 1;

    final fraction = x / width;
    if (fraction <= 0 || fraction >= 1) return 0;
    if (fraction < edge) return fraction / edge;
    if (fraction > 1 - edge) return (1 - fraction) / edge;
    return 1;
  }

  /// A label laid out at one of [_kLabelFadeSteps] opacities, reused across
  /// frames whenever the same number comes round at the same fade.
  TextPainter _label(String text, int fadeStep, [Color? tint]) {
    final key = (text, fadeStep, tint);
    final cached = labels[key];
    if (cached != null) return cached;

    final base =
        labelStyle ??
        const TextStyle(
          fontSize: kRulerLabelFontSize,
          fontWeight: FontWeight.w500,
        );
    final color = tint ?? base.color ?? majorColor;

    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: base.copyWith(
          color: color.withValues(alpha: color.a * fadeStep / _kLabelFadeSteps),
        ),
      ),
      textDirection: textDirection,
      maxLines: 1,
    )..layout();

    // A ruler shows a handful of numbers at a handful of opacities, so this
    // stays small — but a format that returns something new for every tick
    // would grow it without bound, and a cache that occasionally starts over
    // costs less than one that never stops.
    if (labels.length >= _kLabelCacheLimit) {
      for (final stale in labels.values) {
        stale.dispose();
      }
      labels.clear();
    }

    return labels[key] = painter;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final key = (
      size,
      minorColor,
      majorColor,
      fadeEdges,
      axis,
      tickMetrics.width,
    );
    if (paints.key != key) {
      paints
        ..key = key
        ..minor = _fadedPaint(minorColor, size)
        ..major = _fadedPaint(majorColor, size);
    }
    final minor = paints.minor!;
    final major = paints.major!;
    final format = labelFormat;

    // The needle stands in the middle of the ruler strip, and the ticks are
    // read against it, so they are centred on it rather than on the canvas.
    // The labels hang below the whole of that strip, which is why asking for
    // them grows the scrubber downwards instead of shifting the ruler.
    const center = kRulerCaretHeight + kRulerCaretGap + kRulerNeedleHeight / 2;
    const labelTop = kRulerStripHeight + kRulerLabelGap;
    final along = _vertical ? size.height : size.width;
    final half = along / 2;

    // Content position of a tick is its index times the spacing, and content
    // position sits at the needle when it equals the offset — so the tick
    // lands half a viewport further along than the distance between the two.
    final range = visibleTickRange(
      offset: _offset,
      extent: along,
      travel: travel,
      spacing: tickMetrics.spacing,
    );

    // Where a point [content] pixels along the ruler lands on the canvas.
    double place(double content) {
      final forward = half - _offset + content;
      return reverse ? along - forward : forward;
    }

    Offset point(double position, double cross) =>
        _vertical ? Offset(cross, position) : Offset(position, cross);

    // One paint for everything drawn in a colour of its own; the canvas copies
    // it on every call.
    final own = Paint();

    void band(double a, double b, Color color) {
      final from = math.max(0.0, math.min(a, b));
      final to = math.min(along, math.max(a, b));
      if (to <= from) return;
      canvas.drawRect(
        Rect.fromPoints(
          point(from, center - kRulerNeedleHeight / 2),
          point(to, center + kRulerNeedleHeight / 2),
        ),
        own..color = _faded(color, (from + to) / 2, along),
      );
    }

    for (final zone in zones) {
      band(
        place(_contentOf(zone.start)),
        place(_contentOf(zone.end)),
        zone.color,
      );
    }
    final origin = fillFrom;
    final fill = fillColor;
    // The needle stands at the middle whichever way the values run.
    if (origin != null && fill != null) {
      band(place(_contentOf(origin)), half, fill);
    }

    // Marker labels are placed first, so tick labels can keep out of them.
    final taken = <({double from, double to})>[];
    for (final marker in markers) {
      final position = place(_contentOf(marker.value));
      final fadeStep = (_fadeAt(position, along) * _kLabelFadeSteps).round();
      if (fadeStep <= 0) continue;

      canvas.drawLine(
        point(position, center - kRulerNeedleHeight / 2),
        point(position, center + kRulerNeedleHeight / 2),
        Paint()
          ..strokeWidth = kRulerNeedleWidth
          ..color = _faded(marker.color, position, along),
      );
      final text = marker.label;
      if (text == null) continue;
      final label = _label(text, fadeStep, marker.color);
      taken.add(_paintLabel(canvas, label, position, labelTop));
    }

    for (var i = range.first; i <= range.last; i++) {
      final position = place(i * tickMetrics.spacing);
      final isMajor = i % majorTickEvery == 0;
      final medium = mediumTickEvery;
      final length = isMajor
          ? tickMetrics.majorHeight
          : medium != null && i % medium == 0
          ? (tickMetrics.minorHeight + tickMetrics.majorHeight) / 2
          : tickMetrics.minorHeight;
      final color = tickColor?.call(_valueAt(i));

      canvas.drawLine(
        _vertical
            ? Offset(center - length / 2, position)
            : Offset(position, center - length / 2),
        _vertical
            ? Offset(center + length / 2, position)
            : Offset(position, center + length / 2),
        color == null
            ? (isMajor ? major : minor)
            : (own
                ..strokeWidth = tickMetrics.width
                ..strokeCap = StrokeCap.round
                ..color = _faded(color, position, along)),
      );

      if (format == null || labelEvery <= 0 || i % labelEvery != 0) continue;

      final fadeStep = (_fadeAt(position, along) * _kLabelFadeSteps).round();
      if (fadeStep <= 0) continue;

      final label = _label(format(_valueAt(i)), fadeStep);
      final extent = _vertical ? label.height : label.width;
      final from = position - extent / 2;
      if (taken.any((t) => from < t.to && from + extent > t.from)) continue;
      _paintLabel(canvas, label, position, labelTop);
    }
  }

  /// Centres [label] on [position] in the label strip, and says how much of
  /// the ruler's length it took.
  ({double from, double to}) _paintLabel(
    Canvas canvas,
    TextPainter label,
    double position,
    double labelTop,
  ) {
    final extent = _vertical ? label.height : label.width;
    label.paint(
      canvas,
      _vertical
          ? Offset(labelTop, position - label.height / 2)
          : Offset(
              position - label.width / 2,
              labelTop + (kRulerLabelHeight - label.height) / 2,
            ),
    );
    return (from: position - extent / 2, to: position + extent / 2);
  }

  Color _faded(Color color, double position, double along) =>
      color.withValues(alpha: color.a * _fadeAt(position, along));

  /// How far along the ruler [value] sits, in pixels.
  double _contentOf(double value) {
    final max = maxValue ?? minValue + travel / tickMetrics.spacing * tickStep;
    return scale.toFraction(value, minValue, max).clamp(0.0, 1.0) * travel;
  }

  /// What tick [i] stands for: even steps on a linear scale, otherwise where
  /// the tick falls along the ruler run through [scale].
  double _valueAt(int i) {
    final max = maxValue;
    if (scale == const RulerScale.linear() || max == null || travel <= 0) {
      return minValue + i * tickStep;
    }
    return scale.fromFraction(i * tickMetrics.spacing / travel, minValue, max);
  }

  @override
  bool shouldRepaint(_RulerTicksPainter oldDelegate) =>
      oldDelegate.scroll != scroll ||
      oldDelegate.travel != travel ||
      oldDelegate.minorColor != minorColor ||
      oldDelegate.majorColor != majorColor ||
      oldDelegate.labelFormat != labelFormat ||
      oldDelegate.labelEvery != labelEvery ||
      oldDelegate.majorTickEvery != majorTickEvery ||
      oldDelegate.labelStyle != labelStyle ||
      oldDelegate.minValue != minValue ||
      oldDelegate.tickStep != tickStep ||
      oldDelegate.scale != scale ||
      oldDelegate.maxValue != maxValue ||
      oldDelegate.textDirection != textDirection ||
      oldDelegate.fadeEdges != fadeEdges ||
      oldDelegate.axis != axis ||
      !listEquals(oldDelegate.zones, zones) ||
      !listEquals(oldDelegate.markers, markers) ||
      oldDelegate.tickMetrics != tickMetrics ||
      oldDelegate.reverse != reverse ||
      oldDelegate.mediumTickEvery != mediumTickEvery ||
      // The same function may answer differently after a rebuild.
      tickColor != null ||
      oldDelegate.fillFrom != fillFrom ||
      oldDelegate.fillColor != fillColor;
}
