import 'package:flutter/foundation.dart';
import 'package:flutter_fractals/l10n/app_localizations.dart';

/// A function that returns a localized string for the current locale.
///
/// Used for parameter labels and option descriptions.
typedef LocalizedText = String Function(AppLocalizations l10n);

/// The data type of a fractal parameter.
///
/// Determines how the parameter is rendered in the UI and how its
/// value is validated and stored.
enum FractalParamType {
  /// A floating-point number parameter.
  ///
  /// Rendered as a slider with continuous values.
  /// Value type: [double]
  float,

  /// An integer parameter.
  ///
  /// Rendered as a slider with discrete steps.
  /// Value type: [int]
  integer,

  /// A selection from a fixed set of options.
  ///
  /// Rendered as a dropdown or segmented control.
  /// Value type: depends on [FractalParamOption.value]
  enumeration,

  /// A canonical base-10 integer string, used where numeric conversion could
  /// lose precision (for example a large prime modulus).
  /// Value type: [String]
  decimalInteger,

  /// A canonical uppercase sequence of L/R turns.
  /// Value type: [String].
  turnRule,

  /// A boolean on/off parameter.
  ///
  /// Rendered as a switch or checkbox.
  /// Value type: [bool]
  boolean,
}

/// The widget a control surface should present for a parameter.
///
/// [FractalParamType] answers "what is the value"; this enum answers "how is it
/// edited". A parameter derives its control from its type unless it declares a
/// different one, so a control surface maps one declared enum instead of
/// guessing from module or parameter ids.
///
/// A declared control must stay compatible with the parameter type, because the
/// widget reads the stored value as that type.
enum FractalParamControl {
  /// A slider over [FractalParameter.min], [FractalParameter.max] and
  /// [FractalParameter.step]. Value type: num.
  slider,

  /// One chip per [FractalParamOption]. Value type: the option value.
  chips,

  /// A switch. Value type: [bool].
  toggle,

  /// An exact base-10 integer editor that validates a prime modulus.
  /// Value type: [String].
  prime,

  /// A validated L/R turn sequence editor. Value type: [String].
  turnRule,

  /// A colour swatch with an RGB editor. Value type: [int], 0xRRGGBB.
  color,
}

/// An option for an enumeration-type parameter.
///
/// Defines a single selectable value with its display label.
///
/// Example:
/// ```dart
/// FractalParamOption(
///   value: 0,
///   label: (l10n) => l10n.colorFire,
/// )
/// ```
class FractalParamOption {
  /// The underlying value for this option.
  ///
  /// This is what gets stored in the parameter map and passed to shaders.
  final Object value;

  /// Returns the localized display label for this option.
  final LocalizedText label;

  /// Creates a new parameter option.
  const FractalParamOption({
    required this.value,
    required this.label,
  });
}

/// Defines the schema for a configurable fractal parameter.
///
/// A [FractalParameter] describes how a single adjustable value should
/// behave: its valid range, step increment, default value, and UI
/// representation.
///
/// Parameters are defined per [FractalModule] and used to:
/// - Generate the controls UI automatically
/// - Validate user input
/// - Clamp values to valid ranges
/// - Store and restore presets
///
/// {@category Models}
///
/// Example:
/// ```dart
/// FractalParameter(
///   id: 'iterations',
///   label: (l10n) => l10n.paramIterations,
///   type: FractalParamType.integer,
///   min: 10,
///   max: 500,
///   step: 1,
///   defaultValue: 100,
/// )
/// ```
@immutable
class FractalParameter {
  /// Unique identifier for this parameter.
  ///
  /// Used as the key in parameter maps and for preset serialization.
  /// Should be a lowercase, camelCase string (e.g., 'iterations', 'colorScheme').
  final String id;

  /// Returns the localized display label for this parameter.
  ///
  /// Shown in the controls UI next to the input widget.
  final LocalizedText label;

  /// The data type of this parameter.
  ///
  /// Determines the UI widget and value handling.
  final FractalParamType type;

  /// The minimum allowed value (for numeric types).
  ///
  /// For [FractalParamType.enumeration] and [FractalParamType.boolean],
  /// this is typically 0.
  final double min;

  /// The maximum allowed value (for numeric types).
  ///
  /// For [FractalParamType.enumeration], this should match `options.length - 1`.
  final double max;

  /// The step increment for slider-based inputs.
  ///
  /// For integers, use 1.0. For floats, use an appropriate precision
  /// (e.g., 0.1 or 0.01).
  final double step;

  /// The initial value when no preset is applied.
  ///
  /// Must be within the [min]/[max] range and compatible with [type].
  final Object defaultValue;

  /// Available options for enumeration-type parameters.
  ///
  /// Only used when [type] is [FractalParamType.enumeration].
  /// Empty for other types.
  final List<FractalParamOption> options;

  /// Presentation hint for control surfaces.
  ///
  /// Leave null to accept the widget that [type] implies. Declare a value only
  /// where that widget would be wrong for this parameter: a colour stored as an
  /// integer needs a swatch, not a slider. The hint must stay compatible with
  /// [type], because the widget reads the value as that type.
  final FractalParamControl? control;

  /// Whether to show an editor for this parameter on control surfaces.
  ///
  /// This affects presentation only, not parameter values or persistence.
  final bool showInControls;

  /// Whether Randomize parameters keeps the current value of this parameter.
  final bool preserveOnRandomize;

  /// The presentation hint to render, with the [type] default filled in.
  FractalParamControl get resolvedControl =>
      control ??
      switch (type) {
        FractalParamType.float || FractalParamType.integer =>
          FractalParamControl.slider,
        FractalParamType.enumeration => FractalParamControl.chips,
        FractalParamType.boolean => FractalParamControl.toggle,
        FractalParamType.decimalInteger => FractalParamControl.prime,
        FractalParamType.turnRule => FractalParamControl.turnRule,
      };

  /// Creates a new [FractalParameter] with the specified schema.
  ///
  /// For enumeration types, ensure [options] is populated with
  /// all valid choices.
  const FractalParameter({
    required this.id,
    required this.label,
    required this.type,
    required this.min,
    required this.max,
    required this.step,
    required this.defaultValue,
    this.options = const [],
    this.control,
    this.showInControls = true,
    this.preserveOnRandomize = false,
  });
}
