// lib/utils/line_note.dart
//
// Apart from the editing helpers, which need Flutter: the calculator language
// also runs in workers and on the command line.

/// `2+3 # note` as `2+3` and ` # note`. A line that is only a note stays whole.
(String, String) splitNote(String text) {
  final at = RegExp(r'\s+\\?#').firstMatch(text)?.start ?? 0;
  final code = text.substring(0, at);
  return code.trim().isEmpty || code.contains('"')
      ? (text, '')
      : (code, text.substring(at));
}
