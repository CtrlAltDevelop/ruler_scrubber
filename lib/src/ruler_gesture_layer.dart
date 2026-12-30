import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

/// The scrollable the ruler's position comes from.
///
/// It draws nothing — the ticks are painted behind it from its offset — and
/// exists only so the ruler inherits the platform's own scrolling: its
/// friction, its flick and its bounds.
class RulerGestureLayer extends StatelessWidget {
  const RulerGestureLayer({
    super.key,
    required this.controller,
    required this.travel,
    required this.crossExtent,
    required this.viewportExtent,
    required this.axis,
    required this.physics,
    required this.reverse,
    required this.enableMouse,
  });

  final ScrollController controller;
  final double travel;
  final double crossExtent;
  final double viewportExtent;
  final Axis axis;
  final ScrollPhysics physics;
  final bool reverse;
  final bool enableMouse;

  @override
  Widget build(BuildContext context) {
    final vertical = axis == Axis.vertical;
    // A number line runs from small to large left to right in every locale, so
    // the ruler is pinned to that direction rather than mirrored with the text
    // around it — which also keeps the offsets the painter reads meaning the
    // same thing as the offsets this produces.
    return Directionality(
      textDirection: TextDirection.ltr,
      // The scrubber is one slider to assistive technology: a scroll view's own
      // actions would be a second, unlabelled way to move it.
      child: ExcludeSemantics(
        // Nothing is drawn in here, so a platform's scrollbar or overscroll
        // effect would be drawn over the ruler for no content at all.
        child: ScrollConfiguration(
          behavior: ScrollConfiguration.of(context).copyWith(
            scrollbars: false,
            overscroll: false,
            dragDevices: enableMouse ? PointerDeviceKind.values.toSet() : null,
          ),
          child: SingleChildScrollView(
            controller: controller,
            scrollDirection: axis,
            reverse: reverse,
            physics: physics,
            // Half a viewport of air at each end is what lets the first and
            // last values sit under the needle in the middle rather than at an
            // edge.
            padding: vertical
                ? EdgeInsets.symmetric(vertical: viewportExtent / 2)
                : EdgeInsets.symmetric(horizontal: viewportExtent / 2),
            child: SizedBox(
              width: vertical ? crossExtent : travel,
              height: vertical ? travel : crossExtent,
            ),
          ),
        ),
      ),
    );
  }
}
