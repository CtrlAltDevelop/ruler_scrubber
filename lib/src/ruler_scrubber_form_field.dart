import 'package:material_ui/material_ui.dart';

import 'ruler_behavior.dart';
import 'ruler_marks.dart';
import 'ruler_scale.dart';
import 'ruler_scrubber.dart';
import 'ruler_scrubber_metrics.dart';
import 'ruler_scrubber_style.dart';

/// A [RulerScrubber] that takes part in a [Form]: it holds its own value,
/// and saves, validates and resets with the form. The validator's message is
/// shown under the ruler.
///
/// The options mean what they do on [RulerScrubber].
class RulerScrubberFormField extends FormField<double> {
  /// Creates a form field starting at [initialValue].
  RulerScrubberFormField({
    super.key,
    required double super.initialValue,
    required double min,
    required double max,
    required double tickStep,
    required String semanticLabel,
    double? step,
    ValueChanged<double>? onChanged,
    ValueChanged<double>? onChangeEnd,
    String Function(double value)? formatValue,
    String Function(double value)? labelFormat,
    int? labelEvery,
    int majorTickEvery = kRulerMajorTickEvery,
    RulerScrubberStyle? style,
    Axis axis = Axis.horizontal,
    RulerScale scale = const RulerScale.linear(),
    List<double> snapTargets = const [],
    String? unit,
    List<RulerZone> zones = const [],
    List<RulerMarker> markers = const [],
    double? selectableMin,
    double? selectableMax,
    ValueChanged<double>? onChangeStart,
    bool enableFeedback = true,
    FocusNode? focusNode,
    bool autofocus = false,
    ScrollPhysics? physics,
    bool fadeEdges = true,
    double? snapThreshold,
    RulerHapticMode hapticMode = RulerHapticMode.everyTick,
    double flingVelocityScale = 1,
    bool unitOnLabels = false,
    RulerNeedleBuilder? needleBuilder,
    bool tapToSelect = false,
    RulerTickMetrics tickMetrics = const RulerTickMetrics(),
    bool enableMouse = false,
    bool reverse = false,
    double? resetValue,
    bool longPressFineScrub = false,
    double fineScrubFactor = 10,
    RulerScrubberController? controller,
    ValueChanged<double>? onTick,
    bool limitFeedback = false,
    List<double> allowedValues = const [],
    double? nudgeStep,
    double? pageStep,
    bool showStepButtons = false,
    double? fillFrom,
    Color? fillColor,
    Color? unselectableColor,
    Color? Function(double value)? tickColor,
    int? mediumTickEvery,
    Duration settleDuration = kRulerSettleDuration,
    Curve settleCurve = Curves.easeOutCubic,
    super.onSaved,
    super.validator,
    super.autovalidateMode,
    super.enabled,
    super.restorationId,
  }) : super(
         builder: (field) {
           final error = field.errorText;
           final theme = Theme.of(field.context);
           final scrubber = RulerScrubber(
             value: field.value ?? min,
             min: min,
             max: max,
             tickStep: tickStep,
             step: step,
             semanticLabel: semanticLabel,
             enabled: enabled,
             onChanged: (value) {
               field.didChange(value);
               onChanged?.call(value);
             },
             onChangeEnd: onChangeEnd,
             formatValue: formatValue,
             labelFormat: labelFormat,
             labelEvery: labelEvery,
             majorTickEvery: majorTickEvery,
             style: style,
             axis: axis,
             scale: scale,
             snapTargets: snapTargets,
             unit: unit,
             zones: zones,
             markers: markers,
             selectableMin: selectableMin,
             selectableMax: selectableMax,
             onChangeStart: onChangeStart,
             enableFeedback: enableFeedback,
             focusNode: focusNode,
             autofocus: autofocus,
             physics: physics,
             fadeEdges: fadeEdges,
             snapThreshold: snapThreshold,
             hapticMode: hapticMode,
             flingVelocityScale: flingVelocityScale,
             unitOnLabels: unitOnLabels,
             needleBuilder: needleBuilder,
             tapToSelect: tapToSelect,
             tickMetrics: tickMetrics,
             enableMouse: enableMouse,
             reverse: reverse,
             resetValue: resetValue,
             longPressFineScrub: longPressFineScrub,
             fineScrubFactor: fineScrubFactor,
             controller: controller,
             onTick: onTick,
             limitFeedback: limitFeedback,
             allowedValues: allowedValues,
             nudgeStep: nudgeStep,
             pageStep: pageStep,
             showStepButtons: showStepButtons,
             fillFrom: fillFrom,
             fillColor: fillColor,
             unselectableColor: unselectableColor,
             tickColor: tickColor,
             mediumTickEvery: mediumTickEvery,
             settleDuration: settleDuration,
             settleCurve: settleCurve,
           );
           // The same tree with or without an error, so that one appearing
           // mid-scrub does not replace the ruler under the finger.
           return LayoutBuilder(
             builder: (context, constraints) => Column(
               mainAxisSize: MainAxisSize.min,
               crossAxisAlignment: CrossAxisAlignment.stretch,
               children: [
                 // A vertical ruler takes its height from the space left over.
                 Flexible(
                   flex: axis == Axis.vertical && constraints.hasBoundedHeight
                       ? 1
                       : 0,
                   child: scrubber,
                 ),
                 if (error != null)
                   Text(
                     error,
                     style: theme.textTheme.bodySmall?.copyWith(
                       color: theme.colorScheme.error,
                     ),
                   ),
               ],
             ),
           );
         },
       );
}
