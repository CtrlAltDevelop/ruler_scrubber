part of 'ruler_scrubber.dart';

/// Drives a [RulerScrubber] from code, such as a toolbar button or a shortcut,
/// and says when it is being scrubbed.
///
/// Every move goes through [RulerScrubber.onChanged] and
/// [RulerScrubber.onChangeEnd] as a key press does, so the value stays owned by
/// the parent. Like a key press it obeys `step`, `allowedValues` and the
/// selectable range, and does nothing while the scrubber is disabled or the
/// controller is not attached to one.
///
/// A controller drives one scrubber at a time: the last one it was given to.
/// Dispose it when you are done with it.
class RulerScrubberController extends ChangeNotifier {
  _RulerScrubberState? _state;
  bool _disposed = false;

  /// Whether a scrubber is using this controller.
  bool get isAttached => _state != null;

  /// Whether the attached ruler is moving under a finger, or coasting after a
  /// flick. Listeners are notified when this changes.
  bool get isScrubbing => _state?._isScrubbing ?? false;

  /// Moves to [value].
  void moveTo(double value) => _enabled
    ?.._stopCoast()
    .._moveTo(value);

  /// Moves [count] nudges up, or down when negative. A nudge is what one press
  /// of an arrow key moves: see [RulerScrubber.nudgeStep].
  void nudge([int count = 1]) {
    final state = _enabled;
    if (state == null || count == 0) return;
    state
      .._stopCoast()
      .._nudgeBy(state._nudge * count);
  }

  /// Gives the scrubber keyboard focus.
  void focus() => _enabled?._focusNode.requestFocus();

  _RulerScrubberState? get _enabled =>
      (_state?.widget.enabled ?? false) ? _state : null;

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _state = null;
    super.dispose();
  }
}
