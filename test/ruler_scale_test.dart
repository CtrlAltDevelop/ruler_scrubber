import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ruler_scrubber/ruler_scrubber.dart';

Widget _scaled(RulerScale scale, ValueChanged<double> onChanged) => MaterialApp(
  home: Scaffold(
    body: Center(
      child: SizedBox(
        width: 400,
        child: RulerScrubber(
          value: 1,
          min: 1,
          max: 1000,
          tickStep: 9.99, // 100 ticks, 700px of travel
          scale: scale,
          onChanged: onChanged,
          semanticLabel: 'Log',
        ),
      ),
    ),
  ),
);

void main() {
  group('RulerScale.logarithmic', () {
    const scale = RulerScale.logarithmic();

    test('puts the geometric mean halfway', () {
      expect(scale.toFraction(10, 1, 100), closeTo(0.5, 1e-9));
      expect(scale.fromFraction(0.5, 1, 100), closeTo(10, 1e-9));
    });

    test('maps the ends to 0 and 1 and round-trips', () {
      expect(scale.toFraction(1, 1, 1000), 0);
      expect(scale.toFraction(1000, 1, 1000), 1);
      expect(
        scale.fromFraction(scale.toFraction(42, 1, 1000), 1, 1000),
        closeTo(42, 1e-9),
      );
    });
  });

  group('RulerScale.linear', () {
    test('is the identity over the range', () {
      const scale = RulerScale.linear();
      expect(scale.toFraction(25, 0, 100), 0.25);
      expect(scale.fromFraction(0.25, 0, 100), 25);
    });
  });

  group('RulerScale.piecewise', () {
    final scale = RulerScale.piecewise(const [0, 10, 100, 1000]);

    test('gives each segment an equal share of the ruler', () {
      expect(scale.toFraction(0, 0, 1000), 0);
      expect(scale.toFraction(10, 0, 1000), closeTo(1 / 3, 1e-9));
      expect(scale.toFraction(55, 0, 1000), closeTo(0.5, 1e-9));
      expect(scale.toFraction(1000, 0, 1000), 1);
    });

    test('round-trips values across segments', () {
      for (final v in [0.0, 3.0, 10.0, 42.0, 100.0, 640.0, 1000.0]) {
        expect(
          scale.fromFraction(scale.toFraction(v, 0, 1000), 0, 1000),
          closeTo(v, 1e-9),
        );
      }
    });

    test('is equal to a scale with the same breakpoints', () {
      expect(scale, RulerScale.piecewise(const [0, 10, 100, 1000]));
    });

    test('rejects fewer than two or unordered breakpoints', () {
      expect(() => RulerScale.piecewise(const [1]), throwsAssertionError);
      expect(() => RulerScale.piecewise(const [0, 5, 5]), throwsAssertionError);
    });
  });

  testWidgets('a piecewise ruler spends equal travel on each segment', (
    tester,
  ) async {
    final values = <double>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 400,
              child: RulerScrubber(
                value: 0,
                min: 0,
                max: 1000,
                tickStep: 10, // 100 ticks, 700px of travel
                scale: RulerScale.piecewise(const [0, 10, 100, 1000]),
                onChanged: values.add,
                semanticLabel: 'Pw',
              ),
            ),
          ),
        ),
      ),
    );

    await tester.drag(find.byType(RulerScrubber), const Offset(-350, 0));
    await tester.pumpAndSettle();

    // Halfway along is in the middle segment, near 55; linear would say 500.
    expect(values.last, closeTo(55, 25));
  });

  testWidgets('a log ruler reports geometric values while scrubbing', (
    tester,
  ) async {
    final values = <double>[];
    await tester.pumpWidget(
      _scaled(const RulerScale.logarithmic(), values.add),
    );

    await tester.drag(find.byType(RulerScrubber), const Offset(-350, 0));
    await tester.pumpAndSettle();

    // Half the ruler on a linear scale would be ~500; on a log scale it is
    // the geometric mean, sqrt(1000) ~ 31.6.
    expect(values.last, closeTo(math.sqrt(1000), 12));
    expect(values.last, lessThan(100));
  });
}
