import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ruler_scrubber/ruler_scrubber.dart';

const _red = Color(0xFFFF0000);

void main() {
  group('zones', () {
    testWidgets('paints a band between its ends', (tester) async {
      await tester.pumpWidget(
        _app(
          const _Owner(
            zones: [RulerZone(start: 0, end: 0.1, color: _red)],
            fadeEdges: false,
          ),
        ),
      );
      // The needle is 133px in, and 0.1 is ten ticks right of it.
      expect(
        _ticks(tester),
        paints..rect(rect: const Rect.fromLTRB(133, 6, 203, 26)),
      );
    });

    test('compares by value', () {
      const a = RulerZone(start: 0, end: 1, color: _red);
      expect(a, const RulerZone(start: 0, end: 1, color: _red));
      expect(a.hashCode, isNot(0));
    });
  });

  group('markers', () {
    testWidgets('draws a line and makes room for its label', (tester) async {
      await tester.pumpWidget(_app(const _Owner()));
      final plain = tester.getSize(find.byType(RulerScrubber)).height;

      await tester.pumpWidget(
        _app(
          const _Owner(
            markers: [RulerMarker(value: 0.1, color: _red, label: 'max')],
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        tester.getSize(find.byType(RulerScrubber)).height,
        greaterThan(plain),
      );
      expect(_ticks(tester), paints..line(color: _red));
      expect(_ticks(tester), paints..paragraph());
    });
  });

  group('selectable range', () {
    testWidgets('a scrub past the limit reports it and springs back', (
      tester,
    ) async {
      final values = <double>[];
      await tester.pumpWidget(
        _app(_Owner(onValue: values.add, selectableMax: 0.2)),
      );
      await tester.drag(find.byType(RulerScrubber), const Offset(-250, 0));
      await tester.pumpAndSettle();

      expect(values.last, 0.2);
      expect(values.every((v) => v <= 0.2), isTrue);
      expect(_position(tester).pixels, closeTo(140, 0.5));
    });

    testWidgets('End and Home go to the limits', (tester) async {
      final values = <double>[];
      await tester.pumpWidget(
        _app(
          _Owner(onValue: values.add, selectableMin: 0.1, selectableMax: 0.9),
        ),
      );
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.end);
      await tester.sendKeyEvent(LogicalKeyboardKey.home);
      expect(values, [0.9, 0.1]);
    });

    test('must lie within the range', () {
      expect(
        () => RulerScrubber(
          value: 0,
          min: 0,
          max: 1,
          tickStep: 0.1,
          selectableMax: 2,
          semanticLabel: 'x',
          onChanged: (_) {},
        ),
        throwsAssertionError,
      );
    });
  });

  group('tapToSelect', () {
    testWidgets('runs to the tapped tick', (tester) async {
      final values = <double>[];
      await tester.pumpWidget(
        _app(_Owner(onValue: values.add, tapToSelect: true)),
      );
      await tester.tapAt(_center(tester) + const Offset(70, 0));
      await tester.pumpAndSettle();

      expect(values.last, closeTo(0.1, 1e-9));
      expect(_position(tester).pixels, closeTo(70, 0.5));
    });

    testWidgets('is off by default', (tester) async {
      final values = <double>[];
      await tester.pumpWidget(_app(_Owner(onValue: values.add)));
      await tester.tapAt(_center(tester) + const Offset(70, 0));
      await tester.pumpAndSettle();
      expect(values, isEmpty);
    });
  });

  group('tickMetrics', () {
    testWidgets('spaces the ticks and sizes them', (tester) async {
      await tester.pumpWidget(
        _app(
          const _Owner(
            tickMetrics: RulerTickMetrics(spacing: 10, majorHeight: 18),
          ),
        ),
      );
      expect(_position(tester).maxScrollExtent, closeTo(1000, 0.5));
      expect(
        _ticks(tester),
        paints..line(p1: const Offset(133, 7), p2: const Offset(133, 25)),
      );
    });

    testWidgets('re-places the ruler when the spacing changes', (tester) async {
      await tester.pumpWidget(_app(const _Owner(initial: 0.5)));
      await tester.pumpWidget(
        _app(
          const _Owner(
            initial: 0.5,
            tickMetrics: RulerTickMetrics(spacing: 10),
          ),
        ),
      );
      expect(_position(tester).pixels, closeTo(500, 0.5));
    });
  });

  group('mouse', () {
    Future<void> mouseDrag(WidgetTester tester) async {
      await tester.drag(
        find.byType(RulerScrubber),
        const Offset(-100, 0),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pumpAndSettle();
    }

    Future<void> wheel(WidgetTester tester, double dy) async {
      final pointer = TestPointer(1, PointerDeviceKind.mouse);
      pointer.hover(_center(tester));
      await tester.sendEventToBinding(pointer.scroll(Offset(0, dy)));
      await tester.pumpAndSettle();
    }

    testWidgets('neither drags nor wheels by default', (tester) async {
      final values = <double>[];
      await tester.pumpWidget(_app(_Owner(onValue: values.add)));
      await mouseDrag(tester);
      await wheel(tester, 70);
      expect(values, isEmpty);
    });

    testWidgets('drags and wheels when enabled', (tester) async {
      final values = <double>[];
      await tester.pumpWidget(
        _app(_Owner(onValue: values.add, enableMouse: true)),
      );
      await wheel(tester, 70);
      expect(values.last, closeTo(0.1, 1e-9));

      await mouseDrag(tester);
      expect(values.last, greaterThan(0.15));
    });
  });

  group('reverse', () {
    testWidgets('values grow right to left', (tester) async {
      final values = <double>[];
      await tester.pumpWidget(_app(_Owner(onValue: values.add, reverse: true)));
      await tester.drag(find.byType(RulerScrubber), const Offset(100, 0));
      await tester.pumpAndSettle();
      expect(values.last, greaterThan(0));
      // Tick 0 to the needle's right, the rest to its left.
      expect(_ticks(tester), paints..line());

      await tester.pump();
      values.clear();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      expect(values.single, greaterThan(0.1));
    });

    testWidgets('a tap on the left chooses a higher value', (tester) async {
      final values = <double>[];
      await tester.pumpWidget(
        _app(_Owner(onValue: values.add, reverse: true, tapToSelect: true)),
      );
      await tester.tapAt(_center(tester) - const Offset(70, 0));
      await tester.pumpAndSettle();
      expect(values.last, closeTo(0.1, 1e-9));
    });
  });

  group('double-tap reset', () {
    testWidgets('returns to the reset value', (tester) async {
      final values = <double>[];
      await tester.pumpWidget(
        _app(_Owner(initial: 0.8, onValue: values.add, resetValue: 0.25)),
      );
      await tester.tap(find.byType(RulerScrubber));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.byType(RulerScrubber));
      await tester.pumpAndSettle();

      expect(values, [0.25]);
      expect(_position(tester).pixels, closeTo(175, 0.5));
    });
  });

  group('long-press fine scrub', () {
    testWidgets('moves fineScrubFactor times more slowly', (tester) async {
      final values = <double>[];
      final ends = <double>[];
      await tester.pumpWidget(
        _app(
          _Owner(
            initial: 0.5,
            onValue: values.add,
            onEnd: ends.add,
            longPressFineScrub: true,
          ),
        ),
      );
      final gesture = await tester.startGesture(_center(tester));
      await tester.pump(const Duration(milliseconds: 600));
      await gesture.moveBy(const Offset(-140, 0));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();

      // 140px would be 0.2; a tenth of it is 0.02.
      expect(values.last, closeTo(0.52, 1e-9));
      expect(ends, [values.last]);
      expect(_position(tester).pixels, closeTo(364, 0.5));
    });
  });

  group('RulerScrubberFormField', () {
    testWidgets('validates, saves and resets with the form', (tester) async {
      final form = GlobalKey<FormState>();
      double? saved;
      await tester.pumpWidget(
        _app(
          Form(
            key: form,
            child: RulerScrubberFormField(
              initialValue: 0,
              min: 0,
              max: 1,
              tickStep: 0.01,
              semanticLabel: 'x',
              autovalidateMode: AutovalidateMode.always,
              validator: (v) => v! < 0.1 ? 'Too low' : null,
              onSaved: (v) => saved = v,
            ),
          ),
        ),
      );
      expect(find.text('Too low'), findsOneWidget);
      final state = tester.state(find.byType(RulerScrubber));

      await tester.drag(find.byType(RulerScrubber), const Offset(-160, 0));
      await tester.pumpAndSettle();
      expect(find.text('Too low'), findsNothing);
      // The error going away did not replace the ruler.
      expect(tester.state(find.byType(RulerScrubber)), same(state));
      form.currentState!.save();
      expect(saved, greaterThan(0.1));

      form.currentState!.reset();
      await tester.pumpAndSettle();
      expect(_position(tester).pixels, closeTo(0, 0.5));
    });

    testWidgets('lays out vertically', (tester) async {
      await tester.pumpWidget(
        _app(
          SizedBox(
            height: 200,
            child: RulerScrubberFormField(
              initialValue: 0,
              min: 0,
              max: 1,
              tickStep: 0.01,
              axis: Axis.vertical,
              semanticLabel: 'x',
              autovalidateMode: AutovalidateMode.always,
              validator: (_) => 'No',
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    });
  });
}

/// A 300px scrubber over 0 to 1 whose owner accepts every value.
class _Owner extends StatefulWidget {
  const _Owner({
    this.initial = 0,
    this.onValue,
    this.onEnd,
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
    this.fadeEdges = true,
  });

  final double initial;
  final ValueChanged<double>? onValue;
  final ValueChanged<double>? onEnd;
  final List<RulerZone> zones;
  final List<RulerMarker> markers;
  final double? selectableMin;
  final double? selectableMax;
  final bool tapToSelect;
  final RulerTickMetrics tickMetrics;
  final bool enableMouse;
  final bool reverse;
  final double? resetValue;
  final bool longPressFineScrub;
  final bool fadeEdges;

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
    zones: widget.zones,
    markers: widget.markers,
    selectableMin: widget.selectableMin,
    selectableMax: widget.selectableMax,
    tapToSelect: widget.tapToSelect,
    tickMetrics: widget.tickMetrics,
    enableMouse: widget.enableMouse,
    reverse: widget.reverse,
    resetValue: widget.resetValue,
    longPressFineScrub: widget.longPressFineScrub,
    fadeEdges: widget.fadeEdges,
    onChangeEnd: widget.onEnd,
    onChanged: (v) {
      widget.onValue?.call(v);
      setState(() => value = v);
    },
  );
}

ScrollPosition _position(WidgetTester tester) =>
    tester.state<ScrollableState>(find.byType(Scrollable)).position;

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
