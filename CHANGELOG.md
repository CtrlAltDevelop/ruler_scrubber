# Changelog

## 1.7.0 - 2026-12-30

New, all off or unchanged by default:

- `RulerScrubberController` (`controller`): `moveTo`, `nudge`, `focus`,
  `isScrubbing`.
- `showStepButtons`: minus and plus buttons; a long press repeats.
- `allowedValues`: only the listed values can be chosen.
- `nudgeStep`, `pageStep`: the strides of keys, accessibility actions, buttons
  and controller nudges.
- `fillFrom`, `fillColor`: a band from a value to the needle.
- `unselectableColor`: shades outside `selectableMin` / `selectableMax`.
- `tickColor`: colours single ticks by value.
- `mediumTickEvery`: a third tick height.
- `onTick`: called as a scrub moves onto another tick.
- `limitFeedback`: a thump on reaching an end of the selectable range.
- `settleDuration`, `settleCurve`: the run to a value set from outside.
- `RulerScale.power(exponent)`.
- `RulerScrubberFormField` now takes every option of `RulerScrubber`.
- `RulerTicks` also takes `mediumTickEvery`, `tickColor`, `fillFrom` and
  `fillColor`.

Fixed:

- Changing `enabled`, `tapToSelect`, `resetValue`, `longPressFineScrub` or
  `enableMouse`, or a vertical ruler's height becoming bounded, rebuilt the
  scroll view: it threw "ScrollController attached to multiple scroll views"
  or left the ruler at its first value.
- Disabling a scrubber mid-scrub rebuilt during layout.
- The ruler's scroll notifications reached widgets above it, so a vertical
  ruler could tint an app bar or trigger a refresh indicator. A
  `NotificationListener` around a scrubber no longer hears them; use
  `onChangeStart`, `onChanged`, `onChangeEnd` or the controller.
- Screen readers saw a second, unlabelled scrollable inside the slider.
- Arrow, Page and Home/End keys held with Ctrl, Alt or Meta were swallowed.
- A vertical ruler showed a scrollbar on desktop.
- The run to a new value ignored the platform's reduce-motion setting.

Performance: painting allocates fewer objects per frame (no label cache key
strings, one shared paint for zones).

## 1.6.1

No change to the package's API or behaviour.

- Search engines: canonical URL, clearer title, description and introduction on the published web page.
- CI: updated the GitHub Actions versions used by the workflows.

## 1.6.0

- New: `zones`, `markers`, `selectableMin` / `selectableMax`, `tapToSelect`,
  `tickMetrics`, `enableMouse`, `reverse`, `resetValue`, `longPressFineScrub` /
  `fineScrubFactor` and `RulerScrubberFormField`. All are off by default.
- Behaviour change: after a scrub the ruler comes to rest on `value`. A parent
  that ignores or alters `onChanged` now sees the ruler run back to what it
  holds. Update `value` in `onChanged` or `onChangeEnd` to keep a scrub.
- Behaviour change: keyboard and accessibility nudges now honour `snapTargets`.
- Behaviour change: `crossedMajorTick`, and so the `majorTicks` haptic, counts
  arriving on a major tick in both directions rather than leaving one.
- Fixed: float rounding could drop the last tick.
- Fixed: a tap while the ruler was running to a value stranded it mid-way.
- Tick gradient shaders are reused across rebuilds during a scrub.

## 1.5.0

- `snapTargets` and `snapThreshold`: a magnet. A scrub that comes within the
  threshold (one `tickStep` by default) of a target reports and rests on it.
- `hapticMode`: `RulerHapticMode.majorTicks` clicks firmly on the tall ticks
  only; `everyTick` (the default) keeps the old behaviour.
- `flingVelocityScale`: tunes the coast after a flick; `0` stops dead, above
  `1` coasts further. Exposed as `RulerFlingPhysics` too.
- `unit` and `unitOnLabels`: a unit appended to the spoken value, and
  optionally to every tick label.
- `axis: Axis.vertical`: a vertical ruler, min at the top, labels on the right.
- Ticks are now chosen by the exported `visibleTickRange`, covered by tests;
  only the ticks on screen are painted however long the range.
- `scale`: `RulerScale.logarithmic()` spaces values evenly in their logarithm
  (needs a `min` above zero); `RulerScale.piecewise(breakpoints)` gives every
  segment between breakpoints an equal share of the ruler. The default
  `RulerScale.linear()` is unchanged.
- `needleBuilder`: draw your own needle. The builder is told `isScrubbing`
  (true while the ruler moves, including the coast after a flick) and the
  needle `color` for that state. It is drawn upright and turned for a vertical
  ruler, and never takes touches. Optional; the default needle is unchanged.
- Every addition is optional and defaults to the previous behaviour.

## 1.4.1

- Licensed under BSD-3-Clause. Requires a newer Dart SDK and Flutter; dependencies upgraded. No change to the public API.

## 1.4.0

- `fadeEdges` turns off the fade towards both ends of the card, for a flat
  ruler that runs to the edges at full strength. On by default, so nothing
  changes for an existing scrubber.
- Faster scrubbing: the tick paints, and the gradient shaders they carry, are
  built once per size instead of twice on every frame of a scrub.
- The live demo is linked from the README and published to GitHub Pages from
  main.

## 1.3.0

- The `material_ui` floor drops to 1.0.0, the first stable release, so an app
  already on it does not have to move. It asks for the same Dart and Flutter
  SDKs as 1.1.0.
- `majorTickEvery` sets how many ticks apart the tall marks are (default 5, as
  before). `labelEvery` is now nullable and defaults to `null`, which numbers
  every major tick — so a ruler with `majorTickEvery: 10` is numbered on its
  tall marks without a second setting.
- Fixed: with a `step`, a scrub that stopped between ticks left the needle
  resting on a different number from the one reported. The ruler now settles
  onto the value it reported.
- Fixed: a `tickStep` the parent changed during a scrub was only adopted by
  the next rebuild; it is now adopted when the ruler comes to rest.
- Fixed: an inline `labelFormat` closure emptied the label cache on every
  rebuild — every frame of a scrub — so each label was laid out again each
  frame. The cache is keyed by what a label says and is no longer flushed by a
  new closure.
- Fixed: the spoken value, and the increase and decrease values, are clamped
  to the range like the drawn one.
- Publishing to pub.dev is automated: pushing a `vX.Y.Z` tag on main runs
  `.github/workflows/publish.yml`, which verifies the tag against the pubspec
  and CHANGELOG and publishes with GitHub OIDC rather than a stored secret.

## 1.2.0

- `RulerScrubberStyle.borderless` draws the card without its border, keeping
  the corner, background and padding.
- Dartdoc on the remaining undocumented public members.
- The borderless screenshots are listed on pub.dev.
- CI moved to the shared reusable workflow in CtrlAltDevelop/ci-workflows:
  formatting, `analyze --fatal-infos`, the tests, the example, a changelog
  entry per version, and a pana score with no points lost — the same gate
  across every package here.
- Dependency bounds are explicit ranges rather than carets — a floor that
  resolves on the supported SDK, the next major as the ceiling — so a consumer
  already on an older version in the same major is not forced to move.
- The README carries the pub, pub points, CI and licence badges the other
  packages here carry.

## 1.1.0

Everything here is additive: a 1.0.0 scrubber compiles and behaves as it did.

### Keyboard and focus

- The scrubber is now reachable without a finger. Give it focus and the arrow
  keys nudge it by `step` (or a twentieth of the range when there is no step),
  Page Up and Page Down move it in strides of ten of those, and Home and End
  run it to either end of the range.
- `focusNode` and `autofocus` let the scrubber take part in an existing focus
  traversal, and a scrub takes focus so the keyboard picks up where the finger
  left off.
- `RulerScrubberStyle.focusedBorderColor` lights the card while it holds focus
  but is not being scrubbed. It falls back to `activeBorderColor`, so a style
  written against 1.0.0 shows focus without being changed.

### Numbered rulers

- `labelFormat` prints a number under labelled ticks; `labelEvery` sets how far
  apart they are. Labels are laid out once per number per step of the end fade
  and then reused, so numbering a ruler keeps text layout off the path of a
  scrub.
- Labels hang below the ruler rather than moving it, so the needle stays where
  it was and turning them on grows the scrubber by a known amount.
- `RulerScrubberStyle.labelStyle` sets the type. Only colour, size, weight,
  family and features are used — the strip is a fixed height, so a row of
  scrubbers cannot end up at different heights because one counts in a taller
  font.

### More control over the scrub

- `onChangeStart` reports the value a scrub began at, alongside the existing
  `onChangeEnd`.
- `enabled` draws the scrubber dimmed and inert, still readable and still a
  slider to assistive technology.
- `enableFeedback` turns off the per-tick haptics for a screen that has several
  scrubbers on it.
- `physics` overrides the scroll physics. The default is unchanged and still
  `ClampingScrollPhysics`: a ruler that bounced off its ends would report
  values it does not have.

### Wider SDK support

- The floor drops to Dart 3.12 and Flutter 3.44, matching what `material_ui`
  itself requires rather than sitting above it.

### Theming

- `RulerScrubberTheme` supplies a style to every scrubber beneath it, so an app
  sets its treatment once instead of threading it through every call site. A
  scrubber given a `style` of its own still wins.
- `RulerScrubberStyle.lerp` interpolates between two styles, for animating a
  scrubber between design states.

## 1.0.0

Initial release.

- `RulerScrubber`: a ruler-style numeric input that scrolls under a stationary
  needle, with platform scroll physics, flick-to-coast and per-tick haptics.
- `RulerScrubberStyle`: design-system colours, card shape and shadows, derived
  from the ambient `ThemeData` when omitted. `shape` takes any
  `OutlinedBorder`, so the card's corner is the caller's choice; its border is
  drawn with the shape's own side in the scrubber's border colour.
- Accessibility: the control exposes itself as a slider, with spoken label and
  value and working increase/decrease actions.
- Ticks are painted from the scroll offset rather than laid out, so the cost of
  a frame is set by the viewport instead of by the size of the range.
- Built on `material_ui`, the official Material Design library extracted from
  `package:flutter/material.dart`, rather than on the copy still inside the
  Flutter SDK.
