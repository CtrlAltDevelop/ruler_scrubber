import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'ruler_behavior.dart';
import 'ruler_chrome.dart';
import 'ruler_gesture_layer.dart';
import 'ruler_marks.dart';
import 'ruler_scale.dart';
import 'ruler_scrubber_metrics.dart';
import 'ruler_scrubber_style.dart';
import 'ruler_step_button.dart';
import 'ruler_ticks.dart';

part 'ruler_controller.dart';

/// The control the calculator tools scrub their inputs with: a ruler that
/// travels under a needle standing still in the middle of the card.
///
/// Scrubbing a ruler rather than dragging a thumb is what makes a range this
/// wide usable — the value moves at [tickStep] a tick under the finger instead
/// of a whole range being squeezed into one screen width, and a flick carries
/// on scrolling, so reaching a distant value costs a gesture rather than a
/// pixel of travel. The exact number is typed into the stepper beside the
/// label; the ruler is how it is nudged and read.
///
/// The card lights up while it is being scrubbed — border and needle take the
/// primary colour — so the row being edited is obvious in a form of them.
///
/// It is reachable without a finger too: give it focus and the arrow keys nudge
/// it, Page Up and Page Down move it in strides, Home and End run it to either
/// end of the range, and assistive technology sees a slider throughout.
///
/// Presentation only: it reports the value it was scrubbed to and draws the
/// value it is given, and holds no opinion about what that value means.
class RulerScrubber extends StatefulWidget {
  /// Creates a ruler scrubber resting on [value], reporting scrubs through
  /// [onChanged].
  ///
  /// [min] must not exceed [max], and [tickStep], [step], [majorTickEvery] and
  /// [labelEvery] must be positive.
  const RulerScrubber({
    super.key,
    required this.value,
    required this.min,
    required this.max,
    required this.tickStep,
    required this.onChanged,
    required this.semanticLabel,
    this.step,
    this.onChangeStart,
    this.onChangeEnd,
    this.formatValue,
    this.labelFormat,
    this.labelEvery,
    this.majorTickEvery = kRulerMajorTickEvery,
    this.style,
    this.enabled = true,
    this.enableFeedback = true,
    this.focusNode,
    this.autofocus = false,
    this.physics,
    this.fadeEdges = true,
    this.axis = Axis.horizontal,
    this.snapTargets = const [],
    this.snapThreshold,
    this.hapticMode = RulerHapticMode.everyTick,
    this.flingVelocityScale = 1,
    this.unit,
    this.unitOnLabels = false,
    this.scale = const RulerScale.linear(),
    this.needleBuilder,
    this.zones = const [],
    this.markers = const [],
    this.selectableMin,
    this.selectableMax,
    this.tapToSelect = false,
    this.tickMetrics = const RulerTickMetrics(),
    this.enableMouse = false,
    this.reverse = false,
    this.resetValue,
    this.longPressFineScrub = false,
    this.fineScrubFactor = 10,
    this.controller,
    this.onTick,
    this.limitFeedback = false,
    this.allowedValues = const [],
    this.nudgeStep,
    this.pageStep,
    this.showStepButtons = false,
    this.fillFrom,
    this.fillColor,
    this.unselectableColor,
    this.tickColor,
    this.mediumTickEvery,
    this.settleDuration = kRulerSettleDuration,
    this.settleCurve = Curves.easeOutCubic,
  }) : assert(min <= max, 'min must not be greater than max'),
       assert(tickStep > 0, 'tickStep must be positive'),
       assert(step == null || step > 0, 'step must be positive when given'),
       assert(
         labelEvery == null || labelEvery > 0,
         'labelEvery must be positive',
       ),
       assert(majorTickEvery > 0, 'majorTickEvery must be positive'),
       assert(
         snapThreshold == null || snapThreshold >= 0,
         'snapThreshold must not be negative',
       ),
       assert(
         flingVelocityScale >= 0,
         'flingVelocityScale must not be negative',
       ),
       assert(
         (selectableMin ?? min) >= min &&
             (selectableMax ?? max) <= max &&
             (selectableMin ?? min) <= (selectableMax ?? max),
         'the selectable range must lie within [min, max]',
       ),
       assert(fineScrubFactor >= 1, 'fineScrubFactor must be at least 1'),
       assert(
         nudgeStep == null || (nudgeStep > 0 && nudgeStep >= (step ?? 0)),
         'nudgeStep must be positive and at least step',
       ),
       assert(
         pageStep == null || (pageStep > 0 && pageStep >= (step ?? 0)),
         'pageStep must be positive and at least step',
       ),
       assert(
         mediumTickEvery == null || mediumTickEvery > 0,
         'mediumTickEvery must be positive',
       );

  /// Where the ruler sits. Clamped into `[min, max]` before it is drawn, so an
  /// out-of-range value cannot scroll the ruler off its ends.
  final double value;

  /// The lowest value the ruler reaches. Its left end.
  final double min;

  /// The highest value the ruler reaches. Its right end.
  final double max;

  /// How much the value changes over one tick of the ruler, and so how fast it
  /// moves under the finger. Read once while the ruler is still, so a scale
  /// that follows the value cannot change under a scrub in progress.
  final double tickStep;

  /// Reports every value the scrub passes through.
  final ValueChanged<double> onChanged;

  /// Reports the value the ruler was resting on when it started moving.
  final ValueChanged<double>? onChangeStart;

  /// Reports the value the ruler came to rest on. Use it for work too
  /// expensive to run on every frame of a scrub.
  final ValueChanged<double>? onChangeEnd;

  /// Granularity of the scrub. `null` scrubs continuously.
  final double? step;

  /// Spoken name of the control.
  final String semanticLabel;

  /// Spoken form of the value. Falls back to the plain number.
  final String Function(double value)? formatValue;

  /// Renders the number printed under a labelled tick. `null` — the default —
  /// draws a ruler of bare marks, and is the only setting that leaves the
  /// scrubber the height it has always been.
  ///
  /// Labels are laid out once per number per step of the end fade and then
  /// reused, so numbering a ruler does not put text layout on the path of a
  /// scrub. Keep the format cheap and stable all the same: one that returns
  /// something different for every tick has nothing to reuse.
  final String Function(double value)? labelFormat;

  /// How many ticks apart the labelled ones are. `null` — the default —
  /// numbers every major tick; a multiple of [majorTickEvery] keeps the numbers
  /// on the tall marks, and a larger one thins them out on a crowded ruler.
  final int? labelEvery;

  /// How many ticks apart the tall marks are. Five by default; ten makes a
  /// ruler that reads in tens, and `1` draws every tick tall.
  final int majorTickEvery;

  /// Visual treatment for the scrubber. Falls back to the nearest
  /// [RulerScrubberTheme], and then to the surrounding Material theme.
  final RulerScrubberStyle? style;

  /// Whether the ruler can be scrubbed. A disabled scrubber still draws its
  /// value and still reads as a slider, dimmed and inert.
  final bool enabled;

  /// Whether crossing a tick under the finger clicks. Turn it off for a
  /// scrubber that is one of many on a screen, or in a form where the haptics
  /// would pile up.
  final bool enableFeedback;

  /// Focus node for keyboard control. The scrubber makes and disposes of its
  /// own when none is given.
  final FocusNode? focusNode;

  /// Whether the scrubber takes focus as soon as it is built.
  final bool autofocus;

  /// Scroll physics for the ruler. Defaults to [ClampingScrollPhysics] on
  /// every platform: a ruler that bounced off its ends would report values it
  /// does not have, and a range that has run out should feel like one.
  final ScrollPhysics? physics;

  /// Whether the ticks fade out towards both ends of the card. On by default;
  /// turn it off for a flat ruler that runs to the edges at full strength.
  final bool fadeEdges;

  /// The direction the ruler runs in. Vertical runs top to bottom — [min] at
  /// the top — with the needle on the left and labels on the right. It fills
  /// the height its parent gives it, or [kRulerVerticalFallbackExtent] when
  /// that is unbounded.
  final Axis axis;

  /// Values the ruler is drawn towards like a magnet: a scrub that comes
  /// within [snapThreshold] of one reports and rests on it exactly.
  final List<double> snapTargets;

  /// How close, in value units, a scrub must come to a snap target to be
  /// pulled onto it. Defaults to one [tickStep].
  final double? snapThreshold;

  /// Which ticks click under the finger. Only matters while [enableFeedback]
  /// is on.
  final RulerHapticMode hapticMode;

  /// Scales how far a flick coasts: `1` is the platform's own feel, `0` stops
  /// the ruler when the finger lifts, above `1` coasts further. Ignored for
  /// the part of [physics] it cannot wrap — it is applied on top of it.
  final double flingVelocityScale;

  /// Unit the value is measured in, such as `kg`. Appended to the spoken value
  /// when [formatValue] is not given, and to every tick label when
  /// [unitOnLabels] is set.
  final String? unit;

  /// Whether [unit] is appended to each number printed by [labelFormat].
  final bool unitOnLabels;

  /// How values are spread along the ruler. Linear by default;
  /// [RulerScale.logarithmic] suits ranges spanning orders of magnitude.
  final RulerScale scale;

  /// Builds the needle in place of the default capped bar. See
  /// [RulerNeedleBuilder].
  final RulerNeedleBuilder? needleBuilder;

  /// Coloured bands drawn behind the ticks.
  final List<RulerZone> zones;

  /// Labelled lines standing at particular values.
  final List<RulerMarker> markers;

  /// The lowest value that can be chosen, when higher than [min]. The ruler
  /// still shows the whole range, and springs back from beyond the limit.
  final double? selectableMin;

  /// The highest value that can be chosen. See [selectableMin].
  final double? selectableMax;

  /// Whether tapping a tick runs the ruler to its value.
  final bool tapToSelect;

  /// Size and spacing of the ticks.
  final RulerTickMetrics tickMetrics;

  /// Whether a mouse can drag the ruler and its wheel can move it, as desktop
  /// and web users expect. Flutter leaves mouse drags off by default.
  final bool enableMouse;

  /// Runs the values right to left, or bottom to top when [axis] is vertical.
  final bool reverse;

  /// The value a double tap sets. `null` — the default — ignores double taps.
  ///
  /// Together with [tapToSelect], a single tap waits to see whether a second
  /// one follows.
  final double? resetValue;

  /// Whether holding still and then dragging moves the value
  /// [fineScrubFactor] times more slowly.
  final bool longPressFineScrub;

  /// How much slower a fine scrub is than an ordinary one.
  final double fineScrubFactor;

  /// Moves the scrubber from code and reports whether it is being scrubbed.
  final RulerScrubberController? controller;

  /// Called with the value each time a scrub brings the needle onto another
  /// tick, for a sound or an effect of your own. Independent of
  /// [enableFeedback].
  final ValueChanged<double>? onTick;

  /// Whether a scrub that reaches either end of the selectable range thumps
  /// once. Silent when [enableFeedback] is off.
  final bool limitFeedback;

  /// When not empty, the only values that can be chosen, such as ISO speeds.
  /// A scrub reports the nearest of them and rests on it, and each nudge moves
  /// to the next one. Values outside the selectable range are ignored (if none
  /// is inside it, the whole list is), and [step] and [snapTargets] do not
  /// apply.
  final List<double> allowedValues;

  /// How far one arrow key press, accessibility action, step button or
  /// controller nudge moves. Defaults to [step], or a twentieth of the range.
  final double? nudgeStep;

  /// How far Page Up and Page Down move. Defaults to ten nudges.
  final double? pageStep;

  /// Whether to put minus and plus buttons at the two ends of the card. Each
  /// press is one nudge, and holding one repeats it.
  final bool showStepButtons;

  /// When given, a band is filled between this value and the needle, as on a
  /// balance or exposure control that reads from zero.
  final double? fillFrom;

  /// Colour of the [fillFrom] band. Defaults to a translucent
  /// [RulerScrubberStyle.activeBorderColor].
  final Color? fillColor;

  /// When given, shades the parts of the ruler outside [selectableMin] and
  /// [selectableMax].
  final Color? unselectableColor;

  /// Colours single ticks by the value they stand for. Return `null` to keep
  /// the style's colour. Called for every visible tick on every frame, so keep
  /// it cheap.
  final Color? Function(double value)? tickColor;

  /// How many ticks apart the middle-height ones are, for a ruler with three
  /// sizes of mark. A major tick wins where the two meet.
  final int? mediumTickEvery;

  /// How long the ruler takes to run to a value set from outside.
  /// [Duration.zero] jumps, as does the platform's reduce-motion setting.
  final Duration settleDuration;

  /// Easing of that run.
  final Curve settleCurve;

  @override
  State<RulerScrubber> createState() => _RulerScrubberState();
}

class _RulerScrubberState extends State<RulerScrubber> {
  /// The scale the ruler is currently drawn at. Held rather than read from the
  /// widget, so a value that crosses into a coarser scale mid-scrub does not
  /// rescale the ruler under the finger.
  late double _tickStep = widget.tickStep;

  late final ScrollController _controller = ScrollController(
    initialScrollOffset: _offsetOf(widget.value),
  );

  /// Moves the scroll view, position and all, when what wraps it changes —
  /// `enabled`, or an optional gesture — instead of building a second one.
  final GlobalKey _layerKey = GlobalKey();

  FocusNode? _internalFocusNode;
  FocusNode get _focusNode =>
      widget.focusNode ?? (_internalFocusNode ??= FocusNode());

  /// True from the moment the ruler starts moving until it comes to rest,
  /// including the coast after a flick.
  bool _isScrubbing = false;

  /// True while the ruler is running to a value set somewhere else. What that
  /// run reports is the parent's own change coming back, so it is kept apart
  /// from a scrub.
  bool _isSettling = false;

  /// Which run the ruler is currently on.
  ///
  /// Interrupting an animation completes its future, so without this a second
  /// value arriving mid-run would let the first run's completion declare the
  /// second one over — and the rest of it would be echoed back at whoever set
  /// it.
  int _settleToken = 0;

  bool _isFocused = false;

  /// Tick the needle last crossed, so a scrub clicks once per tick rather than
  /// once per frame.
  int _lastTick = 0;

  /// Set when a finger lands on a ruler running to a value: that stops the run,
  /// and if the finger never scrubs it has to be started again.
  bool _interruptedRun = false;

  /// True while a long press is moving the ruler finely.
  bool _isFineScrubbing = false;

  /// Where the ruler was when the fine scrub began.
  double _fineOrigin = 0;

  /// Whether the last finger down landed on a moving ruler, to stop it.
  bool _caughtMoving = false;

  /// Whether the scrub is at an end of the selectable range.
  bool _isAtLimit = false;

  /// [RulerScrubber.allowedValues] within the selectable range, in order.
  late List<double> _allowed = _sortedAllowed();

  List<double> _sortedAllowed() => [
    for (final value in widget.allowedValues)
      if (value >= _lowest && value <= _highest) value,
  ]..sort();

  /// The allowed value closest to [value], or [value] when there is no list.
  double _nearestAllowed(double value) => _allowed.isEmpty
      ? value
      : _allowed.reduce(
          (a, b) => (b - value).abs() < (a - value).abs() ? b : a,
        );

  void _setScrubbing(bool value) {
    setState(() => _isScrubbing = value);
    widget.controller?._changed();
  }

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onScroll);
    widget.controller?._state = this;
    _lastTick = (_controller.initialScrollOffset / widget.tickMetrics.spacing)
        .round();
  }

  @override
  void didUpdateWidget(RulerScrubber oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.controller != widget.controller) {
      if (oldWidget.controller?._state == this) {
        oldWidget.controller?._state = null;
      }
      widget.controller?._state = this;
    }
    if (!listEquals(oldWidget.allowedValues, widget.allowedValues) ||
        oldWidget.selectableMin != widget.selectableMin ||
        oldWidget.selectableMax != widget.selectableMax ||
        oldWidget.min != widget.min ||
        oldWidget.max != widget.max) {
      _allowed = _sortedAllowed();
    }
    // The long press that would end a fine scrub goes with its recognizer.
    if (_isFineScrubbing && (!widget.enabled || !widget.longPressFineScrub)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _endFine();
      });
    }

    // A scrub owns the ruler until it stops: running towards the value the
    // parent echoes back would fight the finger.
    if (_isScrubbing || !_controller.hasClients) return;

    // A new scale or a new range is a new ruler, so the value is placed on it
    // rather than travelled to: the offset it sits at means something else
    // now, and animating between the two would sweep through values that were
    // never asked for.
    if (widget.tickStep != _tickStep ||
        widget.min != oldWidget.min ||
        widget.max != oldWidget.max ||
        widget.scale != oldWidget.scale ||
        widget.tickMetrics.spacing != oldWidget.tickMetrics.spacing) {
      if (widget.tickStep != _tickStep) {
        setState(() => _tickStep = widget.tickStep);
      }
      _jumpTo(_offsetOf(widget.value));
      return;
    }

    final target = _offsetOf(widget.value);
    // Half a pixel of ruler is below what the eye or the value can tell
    // apart, and chasing it would restart the animation on every rebuild.
    if ((target - _controller.offset).abs() < kRulerSettleTolerance) return;

    _settleTo(target);
  }

  @override
  void dispose() {
    final controller = widget.controller;
    if (controller?._state == this) {
      controller!._state = null;
      // Listeners were last told it was scrubbing. Told after the frame, as
      // one may rebuild and the tree is locked here.
      if (_isScrubbing) {
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => controller._changed(),
        );
      }
    }
    _controller.removeListener(_onScroll);
    _controller.dispose();
    _internalFocusNode?.dispose();
    super.dispose();
  }

  // ── Value ↔ offset ─────────────────────────────────────────────────────

  double get _span => widget.max - widget.min;

  /// Distance between the ruler's two ends: one tick of spacing for every
  /// [_tickStep] the range covers.
  double get _travel =>
      _span <= 0 ? 0 : (_span / _tickStep) * widget.tickMetrics.spacing;

  double _offsetOf(double value) {
    if (_travel <= 0) return 0;
    final fraction = widget.scale.toFraction(value, widget.min, widget.max);
    return fraction.clamp(0.0, 1.0) * _travel;
  }

  double get _lowest => widget.selectableMin ?? widget.min;
  double get _highest => widget.selectableMax ?? widget.max;

  /// The value an offset along the ruler stands for, snapped to [widget.step].
  double _valueOf(double offset) {
    if (_travel <= 0) return _lowest;

    final fraction = (offset / _travel).clamp(0.0, 1.0);
    final raw = widget.scale.fromFraction(fraction, widget.min, widget.max);
    final step = widget.step;
    final onGrid = step == null || step <= 0
        ? raw
        : widget.min + ((raw - widget.min) / step).round() * step;

    if (_allowed.isNotEmpty) return _nearestAllowed(raw);

    return snapToTargets(
      onGrid.clamp(widget.min, widget.max),
      widget.snapTargets,
      widget.snapThreshold ?? _tickStep,
    ).clamp(_lowest, _highest);
  }

  /// Puts the ruler at an offset without reporting the frames of the move: a
  /// jump is a re-placement, not a scrub.
  void _jumpTo(double offset) {
    _settleToken++;
    _isSettling = true;
    _controller.jumpTo(offset);
    _isSettling = false;
  }

  /// Runs the ruler to an offset it was sent to from somewhere other than the
  /// finger, keeping the run off [RulerScrubber.onChanged].
  void _settleTo(double offset) {
    if (widget.settleDuration == Duration.zero ||
        (MediaQuery.maybeDisableAnimationsOf(context) ?? false)) {
      _jumpTo(offset);
      return;
    }
    final token = ++_settleToken;
    _isSettling = true;
    _controller
        .animateTo(
          offset,
          duration: widget.settleDuration,
          curve: widget.settleCurve,
        )
        .whenComplete(() {
          // A run that was interrupted is not the run that is under way.
          if (_settleToken == token) _isSettling = false;
        });
  }

  // ── Scrubbing ──────────────────────────────────────────────────────────

  void _onScroll() {
    // Tracked even through a run the ruler was sent on, so the first tick of
    // the next scrub is measured from where the ruler actually is.
    final tick = (_controller.offset / widget.tickMetrics.spacing).round();
    final previousTick = _lastTick;
    _lastTick = tick;

    // A ruler running to a value it was given has nothing to report: echoing
    // the frames of that run back would fight whatever set it.
    if (_isSettling) return;

    // Only under a finger: a ruler running to a value the stepper set should
    // not buzz its way there.
    if (_isScrubbing && widget.enableFeedback) {
      _tickFeedback(previousTick, tick);
    }

    final value = _valueOf(_controller.offset);
    if (_isScrubbing) {
      if (tick != previousTick) widget.onTick?.call(value);
      _checkLimit(value);
    }
    if (value == widget.value) return;

    widget.onChanged(value);
  }

  bool _atLimit(double value) => _allowed.isEmpty
      ? value == _lowest || value == _highest
      : value == _allowed.first || value == _allowed.last;

  void _checkLimit(double value) {
    final atLimit = _atLimit(value);
    if (atLimit &&
        !_isAtLimit &&
        widget.limitFeedback &&
        widget.enableFeedback) {
      HapticFeedback.heavyImpact();
    }
    _isAtLimit = atLimit;
  }

  void _tickFeedback(int from, int to) {
    if (from == to) return;
    switch (widget.hapticMode) {
      case RulerHapticMode.everyTick:
        HapticFeedback.selectionClick();
      case RulerHapticMode.majorTicks:
        if (crossedMajorTick(from, to, widget.majorTickEvery)) {
          HapticFeedback.mediumImpact();
        }
    }
  }

  /// Whether [notification] means the ruler has started or stopped moving. The
  /// coast after a flick still counts as scrubbing, so the card stays lit
  /// until the ruler is actually still.
  void _onScrollNotification(ScrollNotification notification) {
    // Physics swapped mid-scrub (`enabled`) ends it from inside layout, where
    // neither this widget nor a callback's owner may rebuild.
    if (!_isSettling &&
        SchedulerBinding.instance.schedulerPhase ==
            SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _onScrollNotification(notification);
      });
      return;
    }

    // A finger landing on a ruler still running to a value takes it over.
    if (notification is ScrollStartNotification &&
        notification.dragDetails != null) {
      _settleToken++;
      _isSettling = false;
      if (widget.enabled) _focusNode.requestFocus();
    }
    // A fine scrub moves by jumps, and says itself when it starts and ends.
    if (_isSettling || _isFineScrubbing) return;

    final isScrubbing = switch (notification) {
      ScrollStartNotification() => true,
      ScrollEndNotification() => false,
      _ => _isScrubbing,
    };

    if (_isScrubbing && notification is ScrollEndNotification) {
      widget.onChangeEnd?.call(_valueOf(_controller.offset));
    }

    if (isScrubbing == _isScrubbing) return;
    if (isScrubbing) {
      final value = _valueOf(_controller.offset);
      _isAtLimit = _atLimit(value);
      widget.onChangeStart?.call(value);
    }
    _setScrubbing(isScrubbing);
    // Not from inside the notification: the scroll position is still in the
    // middle of going idle, and a run begun there is cancelled by it.
    if (!isScrubbing) _scheduleRest();
  }

  /// After the next frame, so a parent has had the chance to answer the last
  /// [RulerScrubber.onChanged] or [RulerScrubber.onChangeEnd].
  void _scheduleRest() {
    WidgetsBinding.instance
      ..addPostFrameCallback((_) => _restOnValue())
      ..ensureVisualUpdate();
  }

  void _onPointerUp(PointerEvent event) {
    if (!_interruptedRun) return;
    _interruptedRun = false;
    _scheduleRest();
  }

  /// Brings a ruler that has just stopped to rest on [RulerScrubber.value].
  ///
  /// A scrub is free of the grid until it stops — the finger lands wherever it
  /// lands, and only the reported value is snapped to [RulerScrubber.step] — so
  /// without this the needle would rest between ticks reading a different
  /// number from the one it reported, and a parent that rejected or clamped the
  /// scrub would be left with a ruler reading something else. It also adopts a scale the parent moved
  /// to mid-scrub, which [didUpdateWidget] had to leave alone until now.
  void _restOnValue() {
    // A finger that landed in the meantime owns the ruler again.
    if (!mounted || _isScrubbing || !_controller.hasClients) return;

    if (widget.tickStep != _tickStep) {
      setState(() => _tickStep = widget.tickStep);
      _jumpTo(_offsetOf(widget.value));
      return;
    }

    final target = _offsetOf(widget.value);
    if ((target - _controller.offset).abs() >= kRulerSettleTolerance) {
      _settleTo(target);
    }
  }

  // ── Keyboard and semantics ─────────────────────────────────────────────

  String _spoken(double value) {
    final format = widget.formatValue;
    if (format != null) return format(value);
    final unit = widget.unit;
    return unit == null
        ? value.toStringAsFixed(2)
        : '${value.toStringAsFixed(2)} $unit';
  }

  /// One press of an arrow key, or of the accessibility increase/decrease
  /// action.
  double get _nudge =>
      widget.nudgeStep ?? widget.step ?? (_span * kRulerKeyNudgeFraction);

  double get _pageStride => widget.pageStep ?? _nudge * kRulerPageNudgeMultiple;

  void _nudgeBy(double delta) => _commit(_nudged(delta));

  /// Where a nudge of [delta] lands: on the grid, and pulled by the snap
  /// targets as a scrub is — except by the one it is leaving, which would
  /// otherwise hold the keyboard on it for good.
  double _nudged(double delta) {
    final current = widget.value.clamp(widget.min, widget.max);
    if (_allowed.isNotEmpty) return _nudgedAllowed(current, delta);
    final threshold = widget.snapThreshold ?? _tickStep;
    final next = snapToTargets(
      _snap(current + delta).clamp(_lowest, _highest),
      widget.snapTargets,
      threshold,
    );
    if ((next - current) * delta > 0) return next;
    if (!widget.snapTargets.contains(current)) return _snap(current + delta);

    // The first value past the magnet's reach.
    final step = widget.step;
    final reach = step == null
        ? threshold * (1 + 1e-9)
        : ((threshold / step + 1e-9).floor() + 1) * step;
    return _snap(current + delta.sign * math.max(delta.abs(), reach));
  }

  /// A nudge along [RulerScrubber.allowedValues]: one entry per nudge.
  double _nudgedAllowed(double current, double delta) {
    final beyond = delta > 0
        ? _allowed.where((v) => v > current).toList()
        : _allowed.reversed.where((v) => v < current).toList();
    // Past the last one there is nowhere to go; the nearest would be backwards.
    if (beyond.isEmpty) return current;
    final count = _nudge > 0 ? math.max(1, (delta.abs() / _nudge).round()) : 1;
    return beyond[math.min(count, beyond.length) - 1];
  }

  /// Stops a coast, which would otherwise overwrite a move made during it.
  void _stopCoast() {
    if (_isScrubbing && !_isFineScrubbing) {
      _controller.jumpTo(_controller.offset);
    }
  }

  void _moveTo(double target) =>
      _commit(_allowed.isEmpty ? _snap(target) : _nearestAllowed(target));

  void _commit(double target) {
    final value = target.clamp(_lowest, _highest);
    if (value == widget.value) return;

    widget.onChanged(value);
    widget.onChangeEnd?.call(value);
  }

  // ── Step buttons ───────────────────────────────────────────────────────

  /// What the current press of a step button last reported.
  double? _buttonValue;

  void _buttonStart() {
    _focusNode.requestFocus();
    _stopCoast();
    _buttonValue = null;
  }

  void _buttonStep(double direction) {
    final value = _nudged(_nudge * direction).clamp(_lowest, _highest);
    if (value == widget.value) return;
    // Started by the first move, so a press at an end reports nothing at all.
    if (_buttonValue == null) {
      widget.onChangeStart?.call(widget.value.clamp(_lowest, _highest));
    }
    _buttonValue = value;
    if (widget.enableFeedback) HapticFeedback.selectionClick();
    widget.onChanged(value);
  }

  void _buttonEnd() {
    final value = _buttonValue;
    if (value != null) widget.onChangeEnd?.call(value);
  }

  /// The card between its two buttons. The one that lowers the value is on the
  /// side the ruler's low end is on, whatever the text direction.
  Widget _withStepButtons(Widget card, Color color) {
    Widget button(double direction) => RulerStepButton(
      icon: direction < 0 ? Icons.remove : Icons.add,
      color: color,
      enabled: widget.enabled,
      onStart: _buttonStart,
      onStep: () => _buttonStep(direction),
      onEnd: _buttonEnd,
    );
    final ends = [button(-1), button(1)];
    final ordered = widget.reverse ? ends.reversed.toList() : ends;
    final children = [
      ordered.first,
      Flexible(fit: _vertical ? FlexFit.loose : FlexFit.tight, child: card),
      ordered.last,
    ];
    return _vertical
        ? Column(mainAxisSize: MainAxisSize.min, children: children)
        : Row(textDirection: TextDirection.ltr, children: children);
  }

  /// Puts a value the keyboard asked for onto the grid the scrub reports on,
  /// so a nudge cannot land somewhere a drag never could.
  double _snap(double value) {
    final step = widget.step;
    if (step == null || step <= 0) return value;
    return widget.min + ((value - widget.min) / step).round() * step;
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (!widget.enabled) return KeyEventResult.ignored;
    final keyboard = HardwareKeyboard.instance;
    // Ctrl, Alt and Meta chords are shortcuts, such as the browser's own back.
    if ((event is! KeyDownEvent && event is! KeyRepeatEvent) ||
        keyboard.isControlPressed ||
        keyboard.isAltPressed ||
        keyboard.isMetaPressed) {
      return KeyEventResult.ignored;
    }

    final stride = _pageStride;
    // Left and right follow what is on screen; up and down keep their sense.
    final across = widget.reverse && !_vertical ? -_nudge : _nudge;
    switch (event.logicalKey) {
      case LogicalKeyboardKey.arrowLeft:
        _nudgeBy(-across);
      case LogicalKeyboardKey.arrowRight:
        _nudgeBy(across);
      case LogicalKeyboardKey.arrowDown:
        _nudgeBy(-_nudge);
      case LogicalKeyboardKey.arrowUp:
        _nudgeBy(_nudge);
      case LogicalKeyboardKey.pageDown:
        _nudgeBy(-stride);
      case LogicalKeyboardKey.pageUp:
        _nudgeBy(stride);
      case LogicalKeyboardKey.home:
        _moveTo(widget.min);
      case LogicalKeyboardKey.end:
        _moveTo(widget.max);
      default:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  // ── Pointer extras ─────────────────────────────────────────────────────

  /// +1 when values grow the way the screen's coordinates do, -1 when not.
  double get _direction => widget.reverse ? -1 : 1;

  double _along(Offset offset) => _vertical ? offset.dy : offset.dx;

  void _onPointerDown(PointerDownEvent event) {
    _interruptedRun = _isSettling;
    _caughtMoving = _isScrubbing;
  }

  void _onTapUp(TapUpDetails details, double extent) {
    // A tap that stops a coasting ruler means stop, not go there.
    if (_caughtMoving || _travel <= 0 || !_controller.hasClients) return;

    _focusNode.requestFocus();
    final fromNeedle =
        (_along(details.localPosition) - extent / 2) * _direction;
    final spacing = widget.tickMetrics.spacing;
    final tick = ((_controller.offset + fromNeedle) / spacing).round();
    _commit(_valueOf(tick * spacing));
  }

  void _reset() {
    _focusNode.requestFocus();
    _commit(_nearestAllowed(widget.resetValue!));
  }

  void _startFine(LongPressStartDetails details) {
    if (!_controller.hasClients) return;
    _focusNode.requestFocus();
    _settleToken++;
    _isSettling = false;
    _isFineScrubbing = true;
    _fineOrigin = _controller.offset;
    if (widget.enableFeedback) HapticFeedback.selectionClick();
    final value = _valueOf(_fineOrigin);
    _isAtLimit = _atLimit(value);
    widget.onChangeStart?.call(value);
    _setScrubbing(true);
  }

  void _moveFine(LongPressMoveUpdateDetails details) {
    if (!_isFineScrubbing) return;
    final moved = _along(details.offsetFromOrigin) * _direction;
    _controller.jumpTo(
      (_fineOrigin - moved / widget.fineScrubFactor).clamp(0.0, _travel),
    );
  }

  void _endFine() {
    if (!_isFineScrubbing) return;
    _isFineScrubbing = false;
    widget.onChangeEnd?.call(_valueOf(_controller.offset));
    _setScrubbing(false);
    _scheduleRest();
  }

  /// A wheel notch scrolls the ruler by its own distance. A horizontal ruler
  /// takes the vertical wheel too, which is the only one most mice have.
  // shortcut: a delta smaller than half a `step` springs back; accumulate
  // deltas here if fine-grained wheels need to work with a coarse step.
  void _onPointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent || !_controller.hasClients) return;
    final delta = event.scrollDelta.dy != 0
        ? event.scrollDelta.dy
        : event.scrollDelta.dx;
    final target = (_controller.offset + delta).clamp(0.0, _travel);
    // At an end, the wheel is left for the page around the ruler.
    if (target == _controller.offset) return;

    GestureBinding.instance.pointerSignalResolver.register(event, (_) {
      _settleToken++;
      _isSettling = false;
      _controller.position.pointerScroll(delta);
    });
  }

  /// The gesture layer, wrapped in whatever extra gestures were asked for.
  Widget _gestures(BuildContext context, double extent) {
    Widget layer = RulerGestureLayer(
      key: _layerKey,
      controller: _controller,
      travel: _travel,
      crossExtent: _stripHeight,
      viewportExtent: extent,
      axis: widget.axis,
      reverse: widget.reverse,
      enableMouse: widget.enableMouse,
      physics: widget.enabled ? _physics : const NeverScrollableScrollPhysics(),
    );
    final tap = widget.tapToSelect;
    final reset = widget.resetValue != null;
    final fine = widget.longPressFineScrub;
    if (tap || reset || fine) {
      layer = GestureDetector(
        behavior: HitTestBehavior.opaque,
        // The scrubber already presents itself as a slider.
        excludeFromSemantics: true,
        onTapUp: tap ? (details) => _onTapUp(details, extent) : null,
        onDoubleTap: reset ? _reset : null,
        onLongPressStart: fine ? _startFine : null,
        onLongPressMoveUpdate: fine ? _moveFine : null,
        onLongPressEnd: fine ? (_) => _endFine() : null,
        child: layer,
      );
    }
    if (widget.enableMouse) {
      layer = Listener(onPointerSignal: _onPointerSignal, child: layer);
    }
    return layer;
  }

  // ── Build ──────────────────────────────────────────────────────────────

  /// How tall the ruler strip is. Numbering it hangs a row of labels below the
  /// ruler rather than moving the ruler up, so the needle stays where it was.
  bool get _vertical => widget.axis == Axis.vertical;

  double get _stripHeight {
    final marked = widget.markers.any((marker) => marker.label != null);
    if (widget.labelFormat == null && !marked) return kRulerStripHeight;
    final labels = _vertical ? kRulerVerticalLabelWidth : kRulerLabelHeight;
    return kRulerStripHeight + kRulerLabelGap + labels;
  }

  /// The label format with the unit appended, when asked for.
  String Function(double)? get _labelFormat {
    final format = widget.labelFormat;
    final unit = widget.unit;
    if (format == null || unit == null || !widget.unitOnLabels) return format;
    return (value) => '${format(value)}$unit';
  }

  ScrollPhysics get _physics {
    final base = widget.physics ?? const ClampingScrollPhysics();
    if (widget.flingVelocityScale == 1) return base;
    return RulerFlingPhysics(
      parent: base,
      velocityScale: widget.flingVelocityScale,
    );
  }

  List<RulerZone> get _zones {
    final color = widget.unselectableColor;
    if (color == null) return widget.zones;
    return [
      ...widget.zones,
      if (_lowest > widget.min)
        RulerZone(start: widget.min, end: _lowest, color: color),
      if (_highest < widget.max)
        RulerZone(start: _highest, end: widget.max, color: color),
    ];
  }

  Widget _needle(RulerScrubberStyle style) {
    final color = _isScrubbing ? style.activeBorderColor : style.needleColor;
    final builder = widget.needleBuilder;
    if (builder != null) {
      return IgnorePointer(
        child: builder(context, isScrubbing: _isScrubbing, color: color),
      );
    }
    return RulerNeedle(
      color: color,
      isActive: _isScrubbing,
      activeShadows: style.activeNeedleShadows,
    );
  }

  @override
  Widget build(BuildContext context) {
    final value = widget.value.clamp(widget.min, widget.max);
    final style =
        widget.style ??
        RulerScrubberTheme.maybeOf(context) ??
        RulerScrubberStyle.fromTheme(Theme.of(context));

    final borderColor = switch ((_isScrubbing, _isFocused)) {
      (true, _) => style.activeBorderColor,
      (_, true) => style.focusedBorderColor ?? style.activeBorderColor,
      _ => style.borderColor,
    };

    Widget scrubber = RulerCard(
      isActive: _isScrubbing,
      borderColor: borderColor,
      style: style,
      vertical: _vertical,
      child: SizedBox(
        height: _vertical ? null : _stripHeight,
        width: _vertical ? _stripHeight : null,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final unbounded = _vertical && !constraints.hasBoundedHeight;
            final extent = _vertical
                ? (unbounded
                      ? kRulerVerticalFallbackExtent
                      : constraints.maxHeight)
                : constraints.maxWidth;
            final strip = Stack(
              // Top (or left, vertically) rather than centre: the labels grow
              // the strip away from the needle, which should not drift with them.
              alignment: _vertical ? Alignment.centerLeft : Alignment.topCenter,
              children: [
                RulerTicks(
                  scroll: _controller,
                  travel: _travel,
                  minorColor: style.minorTickColor,
                  majorColor: style.majorTickColor,
                  labelFormat: _labelFormat,
                  majorTickEvery: widget.majorTickEvery,
                  mediumTickEvery: widget.mediumTickEvery,
                  tickColor: widget.tickColor,
                  fillFrom: widget.fillFrom,
                  fillColor:
                      widget.fillColor ??
                      style.activeBorderColor.withValues(
                        alpha: kRulerFillOpacity,
                      ),
                  labelEvery: widget.labelEvery ?? widget.majorTickEvery,
                  labelStyle: style.labelStyle,
                  minValue: widget.min,
                  tickStep: _tickStep,
                  scale: widget.scale,
                  maxValue: widget.max,
                  textDirection: Directionality.of(context),
                  fadeEdges: widget.fadeEdges,
                  axis: widget.axis,
                  zones: _zones,
                  markers: widget.markers,
                  tickMetrics: widget.tickMetrics,
                  reverse: widget.reverse,
                ),
                RotatedBox(
                  quarterTurns: _vertical ? 3 : 0,
                  child: _needle(style),
                ),
                // Last, so it takes the touches: the ruler is scrubbed by
                // dragging anywhere across the card.
                IgnorePointer(
                  ignoring: !widget.enabled,
                  child: _gestures(context, extent),
                ),
              ],
            );
            // Always wrapped, so that a parent going from unbounded to bounded
            // does not rebuild the scroll view from scratch.
            return SizedBox(height: unbounded ? extent : null, child: strip);
          },
        ),
      ),
    );

    if (widget.showStepButtons) {
      scrubber = _withStepButtons(scrubber, style.majorTickColor);
    }

    // Only when it is off, so the ordinary case costs no saved layer.
    if (!widget.enabled) {
      scrubber = Opacity(opacity: kRulerDisabledOpacity, child: scrubber);
    }

    return Semantics(
      slider: true,
      enabled: widget.enabled,
      label: widget.semanticLabel,
      value: _spoken(value),
      increasedValue: _spoken(_nudged(_nudge).clamp(_lowest, _highest)),
      decreasedValue: _spoken(_nudged(-_nudge).clamp(_lowest, _highest)),
      onIncrease: widget.enabled ? () => _nudgeBy(_nudge) : null,
      onDecrease: widget.enabled ? () => _nudgeBy(-_nudge) : null,
      child: Focus(
        focusNode: _focusNode,
        autofocus: widget.autofocus,
        canRequestFocus: widget.enabled,
        onKeyEvent: _onKey,
        onFocusChange: (hasFocus) => setState(() => _isFocused = hasFocus),
        // The ruler's own scrolling is its business: let through, it would
        // tint an app bar or pull a refresh indicator above it.
        child: NotificationListener<ScrollMetricsNotification>(
          onNotification: (_) => true,
          child: NotificationListener<ScrollNotification>(
            onNotification: (notification) {
              _onScrollNotification(notification);
              return true;
            },
            child: Listener(
              onPointerDown: _onPointerDown,
              onPointerUp: _onPointerUp,
              onPointerCancel: (event) {
                _endFine();
                _onPointerUp(event);
              },
              child: scrubber,
            ),
          ),
        ),
      ),
    );
  }
}
