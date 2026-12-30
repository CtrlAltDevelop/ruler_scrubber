import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ruler_scrubber/ruler_scrubber.dart';

const _red = Color(0xFFFF0000);

void main() {
  group('RulerScrubberController', () {
    testWidgets('moves and nudges through onChanged', (tester) async {
      final controller = RulerScrubberController();
      final values = <double>[];
      final ends = <double>[];
      await tester.pumpWidget(
        _app(
          _Owner(controller: controller, onValue: values.add, onEnd: ends.add),
        ),
      );
      expect(controller.isAttached, isTrue);

      controller.moveTo(0.5);
      await tester.pumpAndSettle();
      controller.nudge(2);
      await tester.pumpAndSettle();
      FocusManager.instance.primaryFocus!.unfocus();
      await tester.pump();
      final unfocused = FocusManager.instance.primaryFocus;
      controller.focus();
      await tester.pump();
      expect(FocusManager.instance.primaryFocus, isNot(unfocused));

      expect(values, [0.5, closeTo(0.6, 1e-9)]);
      expect(ends, values);
      expect(_position(tester).pixels, closeTo(420, 0.5));
      await tester.pumpWidget(const SizedBox());
      expect(controller.isAttached, isFalse);
      controller.moveTo(1);
      expect(values, hasLength(2));
      controller.dispose();
    });

    testWidgets('notifies when scrubbing starts and stops', (tester) async {
      final controller = RulerScrubberController();
      final states = <bool>[];
      controller.addListener(() => states.add(controller.isScrubbing));
      await tester.pumpWidget(_app(_Owner(controller: controller)));

      await tester.drag(find.byType(RulerScrubber), const Offset(-100, 0));
      await tester.pumpAndSettle();

      expect(states, [true, false]);
      controller.dispose();
    });

    testWidgets('does nothing while disabled', (tester) async {
      final controller = RulerScrubberController();
      final values = <double>[];
      await tester.pumpWidget(
        _app(
          _Owner(controller: controller, onValue: values.add, enabled: false),
        ),
      );
      controller
        ..moveTo(0.5)
        ..nudge();
      expect(values, isEmpty);
      controller.dispose();
    });
  });

  testWidgets('a move during a coast wins', (tester) async {
    final controller = RulerScrubberController();
    final values = <double>[];
    await tester.pumpWidget(
      _app(_Owner(controller: controller, onValue: values.add)),
    );
    await tester.fling(find.byType(RulerScrubber), const Offset(-60, 0), 800);
    await tester.pump(const Duration(milliseconds: 16));
    expect(controller.isScrubbing, isTrue);
    controller.moveTo(0.9);
    await tester.pumpAndSettle();
    expect(controller.isScrubbing, isFalse);
    expect(values.last, closeTo(0.9, 1e-9));
    expect(_position(tester).pixels, closeTo(630, 0.5));
    controller.dispose();
  });

  testWidgets('removal mid-scrub tells the controller listeners', (
    tester,
  ) async {
    final controller = RulerScrubberController();
    final states = <bool>[];
    controller.addListener(() => states.add(controller.isScrubbing));
    await tester.pumpWidget(_app(_Owner(controller: controller)));
    final gesture = await tester.startGesture(_center(tester));
    await gesture.moveBy(const Offset(-60, 0));
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    await gesture.up();
    expect(states, [true, false]);
    controller.dispose();
  });

  testWidgets('onTick fires as the needle moves onto ticks', (tester) async {
    final ticks = <double>[];
    await tester.pumpWidget(_app(_Owner(onTick: ticks.add)));
    final gesture = await tester.startGesture(_center(tester));
    for (var i = 0; i < 4; i++) {
      await gesture.moveBy(const Offset(-14, 0));
    }
    await gesture.up();
    await tester.pumpAndSettle();
    expect(ticks, isNotEmpty);

    ticks.clear();
    await tester.sendKeyEvent(LogicalKeyboardKey.home);
    await tester.pumpAndSettle();
    expect(ticks, isEmpty);
  });

  testWidgets('limitFeedback thumps once on reaching an end', (tester) async {
    final haptics = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') {
          haptics.add(call.arguments);
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await tester.pumpWidget(
      _app(const _Owner(initial: 0.9, limitFeedback: true)),
    );
    await tester.drag(find.byType(RulerScrubber), const Offset(-250, 0));
    await tester.pumpAndSettle();

    expect(
      haptics.where((h) => h == 'HapticFeedbackType.heavyImpact'),
      hasLength(1),
    );
  });

  group('allowedValues', () {
    const allowed = [0.8, 0.1, 0.5];

    testWidgets('a scrub reports and rests on them', (tester) async {
      final values = <double>[];
      await tester.pumpWidget(
        _app(_Owner(initial: 0.1, allowed: allowed, onValue: values.add)),
      );
      await tester.drag(find.byType(RulerScrubber), const Offset(-200, 0));
      await tester.pumpAndSettle();

      expect(values.toSet(), {0.5});
      expect(_position(tester).pixels, closeTo(350, 0.5));
    });

    testWidgets('keys step through them', (tester) async {
      final values = <double>[];
      await tester.pumpWidget(
        _app(_Owner(initial: 0.1, allowed: allowed, onValue: values.add)),
      );
      await tester.pump();
      for (final key in [
        LogicalKeyboardKey.arrowRight,
        LogicalKeyboardKey.arrowRight,
        LogicalKeyboardKey.arrowRight,
        LogicalKeyboardKey.arrowLeft,
        LogicalKeyboardKey.home,
        LogicalKeyboardKey.pageUp,
      ]) {
        await tester.sendKeyEvent(key);
        await tester.pumpAndSettle();
      }
      expect(values, [0.5, 0.8, 0.5, 0.1, 0.8]);
    });

    testWidgets('increase past the last one does not go back', (tester) async {
      final values = <double>[];
      await tester.pumpWidget(
        _app(_Owner(initial: 0.9, allowed: allowed, onValue: values.add)),
      );
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      expect(values, isEmpty);
    });

    testWidgets('a double-tap reset lands on one', (tester) async {
      double? reset;
      await tester.pumpWidget(
        _app(
          RulerScrubber(
            value: 0.1,
            min: 0,
            max: 1,
            tickStep: 0.01,
            semanticLabel: 'x',
            allowedValues: allowed,
            resetValue: 0.7,
            onChanged: (v) => reset = v,
          ),
        ),
      );
      await tester.tap(find.byType(RulerScrubber));
      await tester.pump(kDoubleTapMinTime);
      await tester.tap(find.byType(RulerScrubber));
      await tester.pumpAndSettle();
      expect(reset, 0.8);
    });
  });

  testWidgets('nudgeStep and pageStep set the key strides', (tester) async {
    final values = <double>[];
    await tester.pumpWidget(
      _app(_Owner(nudgeStep: 0.02, pageStep: 0.3, onValue: values.add)),
    );
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.pageUp);
    expect(values, [closeTo(0.02, 1e-9), closeTo(0.32, 1e-9)]);
  });

  group('step buttons', () {
    testWidgets('a tap nudges once', (tester) async {
      final values = <double>[];
      final ends = <double>[];
      await tester.pumpWidget(
        _app(
          _Owner(
            initial: 0.5,
            buttons: true,
            onValue: values.add,
            onEnd: ends.add,
          ),
        ),
      );
      await tester.tap(find.byIcon(Icons.add));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.remove));
      await tester.pumpAndSettle();

      expect(values, [closeTo(0.55, 1e-9), closeTo(0.5, 1e-9)]);
      expect(ends, values);
    });

    testWidgets('holding repeats and ends once', (tester) async {
      final values = <double>[];
      final ends = <double>[];
      await tester.pumpWidget(
        _app(_Owner(buttons: true, onValue: values.add, onEnd: ends.add)),
      );
      final gesture = await tester.startGesture(
        tester.getCenter(find.byIcon(Icons.add)),
      );
      await tester.pump(kLongPressTimeout);
      for (var i = 0; i < 3; i++) {
        await tester.pump(kRulerRepeatInterval);
      }
      await gesture.up();
      await tester.pumpAndSettle();

      expect(values.length, greaterThanOrEqualTo(4));
      expect(ends, [values.last]);
    });

    testWidgets('a scroll starting on one moves nothing', (tester) async {
      final values = <double>[];
      await tester.pumpWidget(
        _app(
          SingleChildScrollView(
            child: Column(
              children: [
                _Owner(initial: 0.5, buttons: true, onValue: values.add),
                const SizedBox(height: 2000),
              ],
            ),
          ),
        ),
      );
      final gesture = await tester.startGesture(
        tester.getCenter(find.byIcon(Icons.add)),
      );
      await tester.pump(const Duration(milliseconds: 200));
      await gesture.moveBy(const Offset(0, -100));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(values, isEmpty);
    });

    testWidgets('a cancelled hold stops repeating', (tester) async {
      final values = <double>[];
      final ends = <double>[];
      await tester.pumpWidget(
        _app(_Owner(buttons: true, onValue: values.add, onEnd: ends.add)),
      );
      final gesture = await tester.startGesture(
        tester.getCenter(find.byIcon(Icons.add)),
      );
      await tester.pump(kLongPressTimeout);
      await gesture.cancel();
      final count = values.length;
      await tester.pump(kRulerRepeatInterval * 3);
      expect(values, hasLength(count));
      expect(ends, [values.last]);
    });

    testWidgets('a press during a coast is not overwritten', (tester) async {
      final values = <double>[];
      await tester.pumpWidget(
        _app(_Owner(initial: 0.2, buttons: true, onValue: values.add)),
      );
      await tester.fling(find.byType(RulerTicks), const Offset(-60, 0), 800);
      await tester.pump(const Duration(milliseconds: 16));
      await tester.tap(find.byIcon(Icons.add));
      final pressed = values.last;
      await tester.pumpAndSettle();
      expect(values.last, pressed);
      expect(_position(tester).pixels, closeTo(pressed * 700, 0.5));
    });

    testWidgets('a press at an end reports nothing', (tester) async {
      final ends = <double>[];
      await tester.pumpWidget(_app(_Owner(buttons: true, onEnd: ends.add)));
      await tester.tap(find.byIcon(Icons.remove));
      await tester.pumpAndSettle();
      expect(ends, isEmpty);
    });

    testWidgets('low is on the left in RTL, and right when reversed', (
      tester,
    ) async {
      Future<bool> minusFirst({required bool reverse}) async {
        await tester.pumpWidget(
          _app(
            Directionality(
              textDirection: TextDirection.rtl,
              child: _Owner(buttons: true, reverse: reverse),
            ),
          ),
        );
        return tester.getCenter(find.byIcon(Icons.remove)).dx <
            tester.getCenter(find.byIcon(Icons.add)).dx;
      }

      expect(await minusFirst(reverse: false), isTrue);
      expect(await minusFirst(reverse: true), isFalse);
    });

    testWidgets('fit a vertical ruler with no height to fill', (tester) async {
      await tester.pumpWidget(
        _app(
          const SingleChildScrollView(
            child: _Owner(buttons: true, axis: Axis.vertical),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('painting', () {
    testWidgets('fillFrom fills from the value to the needle', (tester) async {
      await tester.pumpWidget(
        _app(const _Owner(initial: 0.1, fillFrom: 0, fillColor: _red)),
      );
      // The needle is at 133, value 0 is 70px to its left.
      expect(
        _ticks(tester),
        paints..rect(rect: const Rect.fromLTRB(63, 6, 133, 26)),
      );
    });

    testWidgets('unselectableColor shades past the limits', (tester) async {
      await tester.pumpWidget(
        _app(const _Owner(selectableMax: 0.1, unselectableColor: _red)),
      );
      expect(
        _ticks(tester),
        paints..rect(rect: const Rect.fromLTRB(203, 6, 266, 26)),
      );
    });

    testWidgets('tickColor colours single ticks', (tester) async {
      await tester.pumpWidget(
        _app(_Owner(tickColor: (v) => (v - 0.1).abs() < 1e-9 ? _red : null)),
      );
      expect(
        _ticks(tester),
        paints..something(
          (method, args) =>
              method == #drawLine &&
              (args[0] as Offset).dx == 203 &&
              (args[2] as Paint).color.r == 1 &&
              (args[2] as Paint).color.g == 0,
        ),
      );
    });

    testWidgets('tickColor is asked again after a rebuild', (tester) async {
      var calls = 0;
      Color? colour(double value) {
        calls++;
        return null;
      }

      await tester.pumpWidget(_app(_Owner(tickColor: colour)));
      calls = 0;
      await tester.pumpWidget(_app(_Owner(tickColor: colour)));
      expect(calls, greaterThan(0));
    });

    testWidgets('mediumTickEvery draws a third height', (tester) async {
      await tester.pumpWidget(
        _app(const _Owner(mediumTickEvery: 1, initial: 0)),
      );
      // The tick after the needle: 11px tall, between 8 and 14.
      expect(
        _ticks(tester),
        paints..something(
          (method, args) =>
              method == #drawLine &&
              args[0] == const Offset(140, 10.5) &&
              args[1] == const Offset(140, 21.5),
        ),
      );
    });
  });

  group('settling', () {
    Widget ruler(double value, Duration duration) => _app(
      RulerScrubber(
        value: value,
        min: 0,
        max: 1,
        tickStep: 0.01,
        settleDuration: duration,
        semanticLabel: 'x',
        onChanged: (_) => fail('a jump is not a scrub'),
        onChangeStart: (_) => fail('a jump is not a scrub'),
      ),
    );

    testWidgets('zero duration jumps', (tester) async {
      await tester.pumpWidget(ruler(0, Duration.zero));
      await tester.pumpWidget(ruler(1, Duration.zero));
      expect(_position(tester).pixels, closeTo(700, 0.5));
    });

    testWidgets('settleCurve eases the run', (tester) async {
      Widget eased(double value) => _app(
        RulerScrubber(
          value: value,
          min: 0,
          max: 1,
          tickStep: 0.01,
          semanticLabel: 'x',
          settleDuration: const Duration(seconds: 1),
          settleCurve: const Threshold(0.75),
          onChanged: (_) {},
        ),
      );
      await tester.pumpWidget(eased(0));
      await tester.pumpWidget(eased(1));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(_position(tester).pixels, 0);
      await tester.pumpAndSettle();
      expect(_position(tester).pixels, closeTo(700, 0.5));
    });

    testWidgets('reduced motion jumps', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await tester.pumpWidget(ruler(0, const Duration(seconds: 1)));
      await tester.pumpWidget(ruler(1, const Duration(seconds: 1)));
      expect(_position(tester).pixels, closeTo(700, 0.5));
    });
  });

  testWidgets('RulerScrubberFormField forwards the options', (tester) async {
    final controller = RulerScrubberController();
    double? changed;
    await tester.pumpWidget(
      _app(
        RulerScrubberFormField(
          initialValue: 0,
          min: 0,
          max: 1,
          tickStep: 0.01,
          semanticLabel: 'x',
          controller: controller,
          showStepButtons: true,
          allowedValues: const [0, 0.5],
          onChanged: (v) => changed = v,
        ),
      ),
    );
    controller.nudge();
    expect(changed, 0.5);
    expect(find.byIcon(Icons.add), findsOneWidget);
    controller.dispose();
  });

  test('RulerScale.power curves and inverts', () {
    const scale = RulerScale.power(2);
    expect(scale.toFraction(25, 0, 100), closeTo(0.5, 1e-9));
    expect(scale.fromFraction(0.5, 0, 100), closeTo(25, 1e-9));
    expect(scale.toFraction(-5, -5, 5), 0);
    expect(scale, const RulerScale.power(2));
  });
}

class _Owner extends StatefulWidget {
  const _Owner({
    this.initial = 0,
    this.onValue,
    this.onEnd,
    this.onTick,
    this.controller,
    this.enabled = true,
    this.limitFeedback = false,
    this.allowed = const [],
    this.nudgeStep,
    this.pageStep,
    this.buttons = false,
    this.reverse = false,
    this.axis = Axis.horizontal,
    this.fillFrom,
    this.fillColor,
    this.selectableMax,
    this.unselectableColor,
    this.tickColor,
    this.mediumTickEvery,
  });

  final double initial;
  final ValueChanged<double>? onValue;
  final ValueChanged<double>? onEnd;
  final ValueChanged<double>? onTick;
  final RulerScrubberController? controller;
  final bool enabled;
  final bool limitFeedback;
  final List<double> allowed;
  final double? nudgeStep;
  final double? pageStep;
  final bool buttons;
  final bool reverse;
  final Axis axis;
  final double? fillFrom;
  final Color? fillColor;
  final double? selectableMax;
  final Color? unselectableColor;
  final Color? Function(double value)? tickColor;
  final int? mediumTickEvery;

  @override
  State<_Owner> createState() => _OwnerState();
}

class _OwnerState extends State<_Owner> {
  late double value = widget.initial;

  @override
  Widget build(BuildContext context) => RulerScrubber(
    value: value,
    min: 0,
    max: 1,
    tickStep: 0.01,
    semanticLabel: 'x',
    autofocus: true,
    controller: widget.controller,
    enabled: widget.enabled,
    onTick: widget.onTick,
    limitFeedback: widget.limitFeedback,
    allowedValues: widget.allowed,
    nudgeStep: widget.nudgeStep,
    pageStep: widget.pageStep,
    showStepButtons: widget.buttons,
    reverse: widget.reverse,
    axis: widget.axis,
    fillFrom: widget.fillFrom,
    fillColor: widget.fillColor,
    selectableMax: widget.selectableMax,
    unselectableColor: widget.unselectableColor,
    tickColor: widget.tickColor,
    mediumTickEvery: widget.mediumTickEvery,
    onChangeEnd: widget.onEnd,
    onChanged: (v) {
      widget.onValue?.call(v);
      setState(() => value = v);
    },
  );
}

ScrollPosition _position(WidgetTester tester) =>
    tester.state<ScrollableState>(find.byType(Scrollable).last).position;

Offset _center(WidgetTester tester) =>
    tester.getCenter(find.byType(RulerScrubber));

RenderObject _ticks(WidgetTester tester) => tester.renderObject(
  find.descendant(
    of: find.byType(RulerTicks),
    matching: find.byType(CustomPaint),
  ),
);

Widget _app(Widget child) => MaterialApp(
  home: Scaffold(
    body: Center(child: SizedBox(width: 300, child: child)),
  ),
);
