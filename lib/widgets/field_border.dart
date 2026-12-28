// lib/widgets/field_border.dart
//
// How a text field looks on every page: a soft box with a thin line, its name
// inside, and the accent colour while it is typed in.

import 'package:flutter/material.dart';

/// The border of [InputDecoration.border] for a field with `filled: true`.
/// [named] if there is a label, which needs room above the text.
InputBorder fieldBorder(BuildContext context, {bool named = true}) {
  final scheme = Theme.of(context).colorScheme;
  return WidgetStateInputBorder.resolveWith((states) {
    final focused = states.contains(WidgetState.focused);
    final color = states.contains(WidgetState.error)
        ? scheme.error
        : focused
            ? scheme.primary
            : MediaQuery.highContrastOf(context) || scheme.outlineVariant == scheme.onSurface
                ? scheme.onSurface
                : scheme.outlineVariant;
    return FieldBorder(
        named: named,
        borderSide: BorderSide(color: color, width: focused ? 2 : 1));
  });
}

/// Room around the name and the text below it
const fieldPadding = EdgeInsets.fromLTRB(16, 8, 12, 8);

/// A round line all around, without a gap: the name stands inside.
class FieldBorder extends OutlineInputBorder {
  const FieldBorder({this.named = true, super.borderSide, super.borderRadius = const BorderRadius.all(Radius.circular(12))});

  final bool named;

  /// Whether the name would sit on the line. Without one the text is centred.
  @override
  bool get isOutline => !named;

  @override
  FieldBorder copyWith(
          {BorderSide? borderSide, BorderRadius? borderRadius, double? gapPadding}) =>
      FieldBorder(
          named: named,
          borderSide: borderSide ?? this.borderSide,
          borderRadius: borderRadius ?? this.borderRadius);

  @override
  FieldBorder scale(double t) => FieldBorder(
      named: named,
      borderSide: borderSide.scale(t), borderRadius: borderRadius * t);

  @override
  ShapeBorder? lerpFrom(ShapeBorder? a, double t) => a is FieldBorder
      ? FieldBorder(
          named: named,
          borderSide: BorderSide.lerp(a.borderSide, borderSide, t),
          borderRadius: BorderRadius.lerp(a.borderRadius, borderRadius, t)!)
      : super.lerpFrom(a, t);

  @override
  ShapeBorder? lerpTo(ShapeBorder? b, double t) => b is FieldBorder
      ? FieldBorder(
          named: named,
          borderSide: BorderSide.lerp(borderSide, b.borderSide, t),
          borderRadius: BorderRadius.lerp(borderRadius, b.borderRadius, t)!)
      : super.lerpTo(b, t);

  @override
  void paint(Canvas canvas, Rect rect,
          {double? gapStart,
          double gapExtent = 0.0,
          double gapPercentage = 0.0,
          TextDirection? textDirection}) =>
      super.paint(canvas, rect, textDirection: textDirection);
}
