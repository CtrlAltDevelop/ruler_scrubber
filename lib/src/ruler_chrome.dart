import 'package:material_ui/material_ui.dart';

import 'ruler_scrubber_metrics.dart';
import 'ruler_scrubber_style.dart';

/// The bordered card the ruler runs inside, which takes the primary border
/// and lifts while it is being scrubbed.
class RulerCard extends StatelessWidget {
  const RulerCard({
    super.key,
    required this.isActive,
    required this.borderColor,
    required this.style,
    required this.vertical,
    required this.child,
  });

  final bool vertical;
  final bool isActive;
  final Color borderColor;
  final RulerScrubberStyle style;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: kRulerActiveDuration,
      curve: Curves.easeOut,
      padding: vertical
          ? const EdgeInsets.symmetric(
              horizontal: kRulerCardPaddingV,
              vertical: kRulerCardPaddingH,
            )
          : const EdgeInsets.symmetric(
              horizontal: kRulerCardPaddingH,
              vertical: kRulerCardPaddingV,
            ),
      decoration: ShapeDecoration(
        color: style.backgroundColor,
        // The caller's shape, drawn in the scrubber's border colour: the
        // corner is theirs, whether it lights up is ours.
        shape: style.shape.copyWith(
          side: style.borderless
              ? BorderSide.none
              : style.shape.side.copyWith(color: borderColor),
        ),
        shadows: isActive ? style.activeShadows : const [],
      ),
      child: child,
    );
  }
}

/// The needle the ruler is read against: a capped bar standing in the middle
/// of the card.
class RulerNeedle extends StatelessWidget {
  const RulerNeedle({
    super.key,
    required this.color,
    required this.isActive,
    required this.activeShadows,
  });

  final Color color;
  final bool isActive;
  final List<BoxShadow> activeShadows;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Column(
        mainAxisSize: .min,
        spacing: kRulerCaretGap,
        children: [
          CustomPaint(
            size: const Size(kRulerCaretWidth, kRulerCaretHeight),
            painter: _CaretPainter(color: color),
          ),
          AnimatedContainer(
            duration: kRulerActiveDuration,
            curve: Curves.easeOut,
            width: kRulerNeedleWidth,
            height: kRulerNeedleHeight,
            decoration: ShapeDecoration(
              color: color,
              shape: const RoundedRectangleBorder(
                borderRadius: BorderRadius.all(
                  Radius.circular(kRulerNeedleRadius),
                ),
              ),
              shadows: isActive ? activeShadows : const [],
            ),
          ),
        ],
      ),
    );
  }
}

/// The triangle that caps the needle, pointing at the value being read.
class _CaretPainter extends CustomPainter {
  const _CaretPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close();

    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_CaretPainter oldDelegate) => oldDelegate.color != color;
}
