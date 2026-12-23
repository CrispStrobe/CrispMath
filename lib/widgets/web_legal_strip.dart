// lib/widgets/web_legal_strip.dart
//
// The web page shows a legal notice link over its bottom right corner
// (web/index.html). It must stay visible everywhere and cover nothing, so
// the app leaves the lowest strip of the page to it, below every screen,
// dialog and navigation bar.

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

class WebLegalStrip extends StatelessWidget {
  const WebLegalStrip({super.key, required this.child, this.enabled = kIsWeb});

  /// Matches the height and offset of the link in web/index.html.
  static const double height = 28;

  final Widget child;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    if (!enabled) return child;
    final media = MediaQuery.of(context);
    // An on-screen keyboard covers the link; its space is better used.
    final strip = media.viewInsets.bottom > 0
        ? 0.0
        : height + media.viewPadding.bottom;
    return ColoredBox(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: MediaQuery(
              data: strip == 0
                  ? media
                  : media.copyWith(
                      size: Size(media.size.width, media.size.height - strip),
                      padding: media.padding.copyWith(bottom: 0),
                      viewPadding: media.viewPadding.copyWith(bottom: 0),
                    ),
              child: child,
            ),
          ),
          SizedBox(height: strip),
        ],
      ),
    );
  }
}
