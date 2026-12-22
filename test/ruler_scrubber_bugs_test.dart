import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ruler_scrubber/ruler_scrubber.dart';

void main() {
  test('float rounding does not drop the last tick', () {
    // 0.3 / 0.1 is 2.9999999999999996.
    final range = visibleTickRange(
      offset: 0,
      extent: 300,
      travel: 0.3 / 0.1 * 7,
      spacing: 7,
    );
    expect(range.last, 3);
  });

  testWidgets('a tap during a programmatic run does not strand the ruler', (
    tester,
  ) async {
    Widget ruler(double value) => _app(
      RulerScrubber(
        value: value,
        min: 0,
        max: 1,
        tickStep: 0.01,
        semanticLabel: 'x',
        onChanged: (_) {},
      ),
    );
    await tester.pumpWidget(ruler(0));
    await tester.pumpWidget(ruler(1));
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tap(find.byType(RulerScrubber));
    await tester.pumpAndSettle();

    expect(_position(tester).pixels, closeTo(700, 0.5));
  });

  test('a major tick is crossed on arrival in both directions', () {
    expect(crossedMajorTick(6, 5, 5), isTrue);
    expect(crossedMajorTick(5, 4, 5), isFalse);
    expect(crossedMajorTick(4, 5, 5), isTrue);
    expect(crossedMajorTick(5, 6, 5), isFalse);
  });

  testWidgets('rests on the value when the parent rejects the scrub', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        RulerScrubber(
          value: 0.5,
          min: 0,
          max: 1,
          tickStep: 0.01,
          semanticLabel: 'x',
          onChanged: (_) {},
        ),
      ),
    );
    await tester.drag(find.byType(RulerScrubber), const Offset(-100, 0));
    await tester.pumpAndSettle();

    expect(_position(tester).pixels, closeTo(350, 0.5));
  });

  testWidgets('rests on the value the parent clamped the scrub to', (
    tester,
  ) async {
    var value = 0.0;
    await tester.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (context, setState) => RulerScrubber(
            value: value,
            min: 0,
            max: 1,
            tickStep: 0.01,
            semanticLabel: 'x',
            onChanged: (v) => setState(() => value = v.clamp(0.0, 0.1)),
          ),
        ),
      ),
    );
    await tester.drag(find.byType(RulerScrubber), const Offset(-200, 0));
    await tester.pumpAndSettle();

    expect(_position(tester).pixels, closeTo(70, 0.5));
  });

  group('keyboard nudges honour snapTargets', () {
    Future<List<double>> press(
      WidgetTester tester,
      double value,
      LogicalKeyboardKey key,
    ) async {
      final values = <double>[];
      await tester.pumpWidget(
        _app(
          RulerScrubber(
            value: value,
            min: 0,
            max: 100,
            step: 1,
            tickStep: 1,
            snapTargets: const [50],
            snapThreshold: 3,
            autofocus: true,
            semanticLabel: 'x',
            onChanged: values.add,
          ),
        ),
      );
      await tester.pump();
      await tester.sendKeyEvent(key);
      return values;
    }

    testWidgets('a nudge into the magnet lands on the target', (tester) async {
      expect(await press(tester, 46, LogicalKeyboardKey.arrowRight), [50]);
    });

    testWidgets('a nudge off a target leaves the magnet', (tester) async {
      expect(await press(tester, 50, LogicalKeyboardKey.arrowRight), [54]);
    });

    testWidgets('and leaves it downwards too', (tester) async {
      expect(await press(tester, 50, LogicalKeyboardKey.arrowLeft), [46]);
    });
  });
}

ScrollPosition _position(WidgetTester tester) =>
    tester.state<ScrollableState>(find.byType(Scrollable)).position;

Widget _app(Widget child) => MaterialApp(
  home: Scaffold(
    body: Center(child: SizedBox(width: 300, child: child)),
  ),
);
