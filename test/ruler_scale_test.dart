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
