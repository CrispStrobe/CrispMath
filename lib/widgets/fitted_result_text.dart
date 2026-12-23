// lib/widgets/fitted_result_text.dart
//
// A result in the largest size that fits on one line. Longer ones wrap in the
// smallest size, so nothing is hidden.

import 'package:flutter/material.dart';

class FittedResultText extends StatelessWidget {
  const FittedResultText(this.text,
      {super.key,
      required this.style,
      this.sizes = const [28, 22, 18],
      this.textAlign = TextAlign.right});

  final String text;
  final TextStyle style;
  final List<double> sizes;
  final TextAlign textAlign;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          final base = DefaultTextStyle.of(context).style.merge(style);
          var size = sizes.last;
          for (final candidate in sizes) {
            final painter = TextPainter(
              text: TextSpan(
                  text: text, style: base.copyWith(fontSize: candidate)),
              textDirection: Directionality.of(context),
              textScaler: MediaQuery.textScalerOf(context),
              maxLines: 1,
            )..layout(maxWidth: constraints.maxWidth);
            final fits = !painter.didExceedMaxLines;
            painter.dispose();
            if (fits) {
              size = candidate;
              break;
            }
          }
          return Text(text,
              style: style.copyWith(fontSize: size),
              textAlign: textAlign);
        },
      );
}
