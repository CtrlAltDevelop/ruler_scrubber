import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ruler_scrubber/ruler_scrubber.dart';

void main() {
  group('snapToTargets', () {
    test('pulls a value within the threshold onto the target', () {
      expect(snapToTargets(0.48, const [0.5], 0.05), 0.5);
    });

    test('leaves a value outside the threshold alone', () {
      expect(snapToTargets(0.4, const [0.5], 0.05), 0.4);
    });

    test('picks the nearest of several targets', () {
      expect(snapToTargets(0.62, const [0.5, 0.6, 0.7], 0.2), 0.6);
    });

    test('is a no-op without targets', () {
      expect(snapToTargets(0.3, const [], 0.1), 0.3);
    });
  });

  group('crossedMajorTick', () {
    test('is true when a multiple of the interval lies in the move', () {
      expect(crossedMajorTick(3, 6, 5), isTrue);
      expect(crossedMajorTick(6, 3, 5), isTrue);
    });

    test('is false when only minor ticks were crossed', () {
      expect(crossedMajorTick(6, 9, 5), isFalse);
    });

    test('is false when the tick did not change', () {
      expect(crossedMajorTick(5, 5, 5), isFalse);
    });
  });

  group('visibleTickRange', () {
    test('covers only the viewport on a very long ruler', () {
      final range = visibleTickRange(
        offset: 350000,
        extent: 300,
        travel: 700000,
        spacing: 7,
      );
      expect(range.last - range.first, lessThanOrEqualTo(300 ~/ 7 + 1));
      expect(range.first, greaterThan(49000));
    });

    test('clamps to the ends of the ruler', () {
      final range = visibleTickRange(
        offset: 0,
        extent: 300,
        travel: 70,
        spacing: 7,
      );
      expect(range.first, 0);
      expect(range.last, 10);
    });
  });

  group('magnetic snap', () {
    testWidgets('scrub ending near a target reports the target', (
      tester,
    ) async {
      final values = <double>[];
      await tester.pumpWidget(
        _host(
          RulerScrubber(
            value: 0,
            min: 0,
            max: 1,
            tickStep: 0.01,
            snapTargets: const [0.5],
            snapThreshold: 0.03,
            semanticLabel: 'x',
            onChanged: values.add,
          ),
        ),
      );

      // 0.49 worth of ruler: one tick short of the target.
      await _scrub(tester, const Offset(-343, 0));

      expect(values.last, 0.5);
    });

    testWidgets('a scrub far from every target is untouched', (tester) async {
      final values = <double>[];
      await tester.pumpWidget(
        _host(
          RulerScrubber(
            value: 0,
            min: 0,
            max: 1,
            tickStep: 0.01,
            snapTargets: const [0.5],
            snapThreshold: 0.01,
            semanticLabel: 'x',
            onChanged: values.add,
          ),
        ),
      );

      await _scrub(tester, const Offset(-140, 0));

      expect(values.last, closeTo(0.2, 0.011));
      expect(values.last, isNot(0.5));
    });
  });

  group('haptics', () {
    testWidgets('major-ticks mode stays silent over minor ticks', (
      tester,
    ) async {
      final calls = _recordHaptics(tester);
      await tester.pumpWidget(
        _host(
          RulerScrubber(
            value: 0,
            min: 0,
            max: 1,
            tickStep: 0.01,
            hapticMode: RulerHapticMode.majorTicks,
            semanticLabel: 'x',
            onChanged: (_) {},
          ),
        ),
      );

      // Two ticks in: only minor ones crossed.
      await _scrub(tester, const Offset(-14, 0));
      expect(calls, isEmpty);
    });

    testWidgets('major-ticks mode fires once per major tick', (tester) async {
      final calls = _recordHaptics(tester);
      await tester.pumpWidget(
        _host(
          RulerScrubber(
            value: 0,
            min: 0,
            max: 1,
            tickStep: 0.01,
            hapticMode: RulerHapticMode.majorTicks,
            semanticLabel: 'x',
            onChanged: (_) {},
          ),
        ),
      );

      // Ten ticks: major ticks at 5 and 10.
      await _scrub(tester, const Offset(-70, 0));
      expect(calls.length, inInclusiveRange(1, 3));
    });

    testWidgets('default mode still clicks on every tick', (tester) async {
      final calls = _recordHaptics(tester);
      await tester.pumpWidget(
        _host(
          RulerScrubber(
            value: 0,
            min: 0,
            max: 1,
            tickStep: 0.01,
            semanticLabel: 'x',
            onChanged: (_) {},
          ),
        ),
      );

      await _scrub(tester, const Offset(-70, 0));
      expect(calls.length, greaterThan(5));
    });
  });

  group('fling', () {
    Future<double> flingTo(WidgetTester tester, double scale) async {
      double last = 0;
      await tester.pumpWidget(
        _host(
          RulerScrubber(
            value: 0,
            min: 0,
            max: 100,
            tickStep: 0.1,
            flingVelocityScale: scale,
            semanticLabel: 'x',
            onChanged: (v) => last = v,
          ),
        ),
      );
      await tester.fling(
        find.byType(RulerScrubber),
        const Offset(-100, 0),
        1500,
      );
      await tester.pumpAndSettle();
      return last;
    }

    testWidgets('scale 0 disables the coast', (tester) async {
      final still = await flingTo(tester, 0);
      // Only the 100px (about 1.4 value) the finger actually travelled.
      expect(still, lessThan(2.5));
    });

    testWidgets('a larger scale coasts further', (tester) async {
      final normal = await flingTo(tester, 1);
      await tester.pumpWidget(const SizedBox());
      final fast = await flingTo(tester, 3);
      expect(fast, greaterThan(normal));
    });
  });

  group('unit', () {
    testWidgets('is appended to the default spoken value', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _host(
          RulerScrubber(
            value: 5,
            min: 0,
            max: 10,
            tickStep: 1,
            unit: 'kg',
            semanticLabel: 'Weight',
            onChanged: (_) {},
          ),
        ),
      );

      expect(tester.getSemantics(find.byType(RulerScrubber)).value, '5.00 kg');
      handle.dispose();
    });

    testWidgets('formatValue wins over unit', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _host(
          RulerScrubber(
            value: 5,
            min: 0,
            max: 10,
            tickStep: 1,
            unit: 'kg',
            formatValue: (v) => 'five',
            semanticLabel: 'Weight',
            onChanged: (_) {},
          ),
        ),
      );

      expect(tester.getSemantics(find.byType(RulerScrubber)).value, 'five');
      handle.dispose();
    });

    testWidgets('unitOnLabels builds with labels carrying the unit', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          RulerScrubber(
            value: 5,
            min: 0,
            max: 10,
            tickStep: 1,
            unit: 'kg',
            unitOnLabels: true,
            labelFormat: (v) => v.toStringAsFixed(0),
            semanticLabel: 'Weight',
            onChanged: (_) {},
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('vertical axis', () {
    testWidgets('scrubbing up and down reports values', (tester) async {
      final values = <double>[];
      await tester.pumpWidget(
        _host(
          RulerScrubber(
            value: 0,
            min: 0,
            max: 1,
            tickStep: 0.01,
            axis: Axis.vertical,
            semanticLabel: 'x',
            onChanged: values.add,
          ),
          vertical: true,
        ),
      );

      await _scrub(tester, const Offset(0, -70));
      // Dragging up moves towards larger values? Min sits at the top, so a
      // drag up scrolls forward.
      expect(values, isNotEmpty);
      expect(values.last, closeTo(0.1, 0.02));
    });

    testWidgets('horizontal drags do nothing', (tester) async {
      final values = <double>[];
      await tester.pumpWidget(
        _host(
          RulerScrubber(
            value: 0,
            min: 0,
            max: 1,
            tickStep: 0.01,
            axis: Axis.vertical,
            semanticLabel: 'x',
            onChanged: values.add,
          ),
          vertical: true,
        ),
      );

      await _scrub(tester, const Offset(-70, 0));
      expect(values, isEmpty);
    });

    testWidgets('is taller than wide and builds with labels', (tester) async {
      await tester.pumpWidget(
        _host(
          RulerScrubber(
            value: 5,
            min: 0,
            max: 10,
            tickStep: 1,
            axis: Axis.vertical,
            labelFormat: (v) => v.toStringAsFixed(0),
            semanticLabel: 'x',
            onChanged: (_) {},
          ),
          vertical: true,
        ),
      );
      expect(tester.takeException(), isNull);
      final size = tester.getSize(find.byType(RulerScrubber));
      expect(size.height, greaterThan(size.width));
    });
  });
}

Widget _host(Widget child, {bool vertical = false}) => MaterialApp(
  home: Scaffold(
    body: Center(
      child: SizedBox(
        width: vertical ? null : 300,
        height: vertical ? 300 : null,
        child: child,
      ),
    ),
  ),
);

List<String> _recordHaptics(WidgetTester tester) {
  final calls = <String>[];
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async {
      if (call.method == 'HapticFeedback.vibrate') {
        calls.add('${call.arguments}');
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
  return calls;
}

Future<void> _scrub(
  WidgetTester tester,
  Offset offset, {
  int steps = 12,
}) async {
  final gesture = await tester.startGesture(
    tester.getCenter(find.byType(RulerScrubber)),
  );
  for (var i = 0; i < steps; i++) {
    await gesture.moveBy(offset / steps.toDouble());
    await tester.pump(const Duration(milliseconds: 16));
  }
  await gesture.up();
  await tester.pumpAndSettle();
}
