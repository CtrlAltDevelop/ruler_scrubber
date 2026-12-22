import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ruler_scrubber/ruler_scrubber.dart';

void main() {
  testWidgets('keeps the tick shaders across a rebuild', (tester) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);

    Future<Set<Shader?>> shaders(double travel, Color color) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: SizedBox(
              width: 300,
              height: 40,
              child: RulerTicks(
                scroll: scroll,
                travel: travel,
                minorColor: color,
                majorColor: color,
              ),
            ),
          ),
        ),
      );
      final canvas = _Recorder();
      tester
          .widget<CustomPaint>(
            find.descendant(
              of: find.byType(RulerTicks),
              matching: find.byType(CustomPaint),
            ),
          )
          .painter!
          .paint(canvas, const Size(300, 40));
      return canvas.shaders;
    }

    final first = await shaders(700, const Color(0xFF000000));
    // A new travel is a new painter, as a parent rebuilding mid-scrub is.
    expect(await shaders(707, const Color(0xFF000000)), first);
    expect(await shaders(707, const Color(0xFFFF0000)), isNot(first));
  });
}

class _Recorder extends Fake implements Canvas {
  final shaders = <Shader?>{};

  @override
  void drawLine(Offset p1, Offset p2, Paint paint) => shaders.add(paint.shader);
}
