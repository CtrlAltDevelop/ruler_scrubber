import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ruler_scrubber/ruler_scrubber.dart';

Widget _app({RulerNeedleBuilder? builder, Axis axis = Axis.horizontal}) =>
    MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 400,

            child: RulerScrubber(
              value: 0.5,
              min: 0,
              max: 1,
              tickStep: 0.01,
              axis: axis,
              needleBuilder: builder,
              onChanged: (_) {},
              semanticLabel: 'N',
            ),
          ),
        ),
      ),
    );

void main() {
  testWidgets('builds the custom needle instead of the default', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        builder: (context, {required isScrubbing, required color}) =>
            SizedBox(key: const Key('mine'), width: 4, height: 20),
      ),
    );
    expect(find.byKey(const Key('mine')), findsOneWidget);
  });

  testWidgets('tells the builder when the ruler is scrubbed', (tester) async {
    final states = <bool>[];
    await tester.pumpWidget(
      _app(
        builder: (context, {required isScrubbing, required color}) {
          states.add(isScrubbing);
          return const SizedBox(width: 4, height: 20);
        },
      ),
    );
    expect(states.last, isFalse);

    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(RulerScrubber)),
    );
    await gesture.moveBy(const Offset(-40, 0));
    await tester.pump();
    await gesture.moveBy(const Offset(-40, 0));
    await tester.pump();
    expect(states.last, isTrue);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(states.last, isFalse);
  });

  testWidgets('the custom needle never takes the touches', (tester) async {
    await tester.pumpWidget(
      _app(
        builder: (context, {required isScrubbing, required color}) =>
            GestureDetector(
              onTap: () {},
              child: const SizedBox(width: 40, height: 40),
            ),
      ),
    );
    final ignore = find.ancestor(
      of: find.byType(GestureDetector),
      matching: find.byType(IgnorePointer),
    );
    expect(ignore, findsWidgets);
  });
}
