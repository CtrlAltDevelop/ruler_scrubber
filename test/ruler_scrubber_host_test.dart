/// Regressions in how the scrubber lives inside the tree around it.
library;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ruler_scrubber/ruler_scrubber.dart';

void main() {
  testWidgets('toggling enabled keeps the ruler on its value', (tester) async {
    await tester.pumpWidget(_app(_ruler(value: 0.2)));
    await tester.pumpWidget(_app(_ruler(value: 0.5)));
    await tester.pumpAndSettle();

    await tester.pumpWidget(_app(_ruler(value: 0.5, enabled: false)));
    expect(tester.takeException(), isNull);
    expect(_position(tester).pixels, closeTo(350, 0.5));

    await tester.pumpWidget(_app(_ruler(value: 0.5)));
    expect(tester.takeException(), isNull);
    expect(_position(tester).pixels, closeTo(350, 0.5));
  });

  testWidgets('turning gestures on and off keeps the ruler', (tester) async {
    Widget ruler(bool on) =>
        _app(_ruler(value: 0.2, tapToSelect: on, enableMouse: on));
    await tester.pumpWidget(ruler(false));
    await tester.pumpWidget(ruler(true));
    await tester.pumpWidget(ruler(false));
    expect(tester.takeException(), isNull);
    expect(_position(tester).pixels, closeTo(140, 0.5));
  });

  testWidgets('toggling step buttons keeps the ruler', (tester) async {
    for (final axis in Axis.values) {
      for (final buttons in [false, true, false]) {
        await tester.pumpWidget(
          _app(
            SizedBox(
              height: 200,
              child: _ruler(value: 0.5, axis: axis, buttons: buttons),
            ),
          ),
        );
        expect(tester.takeException(), isNull);
        expect(_position(tester).pixels, closeTo(350, 0.5));
      }
    }
  });

  testWidgets('disabling mid-scrub ends the scrub cleanly', (tester) async {
    final ends = <double>[];
    Widget ruler({bool enabled = true}) =>
        _app(_ruler(value: 0.5, enabled: enabled, onEnd: ends.add));
    await tester.pumpWidget(ruler());
    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(RulerScrubber)),
    );
    await gesture.moveBy(const Offset(-50, 0));
    await gesture.moveBy(const Offset(-50, 0));
    await tester.pumpWidget(ruler(enabled: false));
    await gesture.up();
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(ends, hasLength(1));
    expect(_position(tester).pixels, closeTo(350, 0.5));
  });

  testWidgets('its scroll notifications stay inside it', (tester) async {
    var heard = 0;
    await tester.pumpWidget(
      _app(
        NotificationListener<ScrollMetricsNotification>(
          onNotification: (_) {
            heard++;
            return false;
          },
          child: NotificationListener<ScrollNotification>(
            onNotification: (_) {
              heard++;
              return false;
            },
            child: _ruler(value: 0.5),
          ),
        ),
      ),
    );
    await tester.drag(find.byType(RulerScrubber), const Offset(-100, 0));
    await tester.pumpAndSettle();
    expect(heard, 0);
  });

  testWidgets('is one semantics node, without scroll actions', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_app(_ruler(value: 0.5)));
    expect(tester.getSemantics(find.byType(RulerScrubber)).childrenCount, 0);
    handle.dispose();
  });

  testWidgets('leaves Ctrl, Alt and Meta chords to the app', (tester) async {
    final values = <double>[];
    await tester.pumpWidget(
      _app(_ruler(value: 0.5, autofocus: true, onChanged: values.add)),
    );
    await tester.pump();
    for (final modifier in [
      LogicalKeyboardKey.altLeft,
      LogicalKeyboardKey.controlLeft,
      LogicalKeyboardKey.metaLeft,
    ]) {
      await tester.sendKeyDownEvent(modifier);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.sendKeyUpEvent(modifier);
    }
    expect(values, isEmpty);
  });

  testWidgets('a vertical ruler gets no desktop scrollbar', (tester) async {
    await tester.pumpWidget(_app(_ruler(value: 0.5, axis: Axis.vertical)));
    await tester.pumpAndSettle();
    expect(find.byType(RawScrollbar), findsNothing);
    expect(find.byType(Scrollbar), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));
}

RulerScrubber _ruler({
  required double value,
  bool enabled = true,
  bool tapToSelect = false,
  bool enableMouse = false,
  bool autofocus = false,
  bool buttons = false,
  Axis axis = Axis.horizontal,
  ValueChanged<double>? onChanged,
  ValueChanged<double>? onEnd,
}) => RulerScrubber(
  value: value,
  min: 0,
  max: 1,
  tickStep: 0.01,
  semanticLabel: 'x',
  enabled: enabled,
  tapToSelect: tapToSelect,
  enableMouse: enableMouse,
  showStepButtons: buttons,
  autofocus: autofocus,
  axis: axis,
  onChanged: onChanged ?? (_) {},
  onChangeEnd: onEnd,
);

ScrollPosition _position(WidgetTester tester) =>
    tester.state<ScrollableState>(find.byType(Scrollable)).position;

Widget _app(Widget child) => MaterialApp(
  home: Scaffold(
    body: Center(child: SizedBox(width: 300, child: child)),
  ),
);
