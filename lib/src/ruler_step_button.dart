import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'ruler_scrubber_metrics.dart';

/// A button beside the ruler that nudges once when pressed and keeps nudging
/// while held.
class RulerStepButton extends StatefulWidget {
  const RulerStepButton({
    super.key,
    required this.icon,
    required this.color,
    required this.enabled,
    required this.onStart,
    required this.onStep,
    required this.onEnd,
  });

  final IconData icon;
  final Color color;
  final bool enabled;

  /// A press began.
  final VoidCallback onStart;

  /// Move once.
  final VoidCallback onStep;

  /// The press is over.
  final VoidCallback onEnd;

  @override
  State<RulerStepButton> createState() => _RulerStepButtonState();
}

class _RulerStepButtonState extends State<RulerStepButton> {
  Timer? _timer;

  // A tap or a long press, not the pointer going down: a finger that goes on to
  // scroll the page from here must not move the value.
  void _tap() {
    widget.onStart();
    widget.onStep();
    widget.onEnd();
  }

  void _hold(LongPressStartDetails details) {
    widget.onStart();
    widget.onStep();
    _timer?.cancel();
    _timer = Timer.periodic(kRulerRepeatInterval, (_) {
      if (widget.enabled) widget.onStep();
    });
  }

  void _release() {
    if (_timer == null) return;
    _timer?.cancel();
    _timer = null;
    widget.onEnd();
  }

  @override
  void didUpdateWidget(RulerStepButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A press the button can no longer hear the end of stops here.
    if (!widget.enabled && _timer != null) {
      // After the frame: the callback's owner may not rebuild during this one.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _release();
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // The pointer itself ends a hold: a long press recognizer says nothing
    // when an accepted one is cancelled, which would leave it repeating.
    return Listener(
      onPointerUp: (_) => _release(),
      onPointerCancel: (_) => _release(),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        // The slider around it already has increase and decrease actions.
        excludeFromSemantics: true,
        onTap: widget.enabled ? _tap : null,
        onLongPressStart: widget.enabled ? _hold : null,
        child: SizedBox.square(
          dimension: kRulerStepButtonSize,
          child: Icon(widget.icon, color: widget.color),
        ),
      ),
    );
  }
}
