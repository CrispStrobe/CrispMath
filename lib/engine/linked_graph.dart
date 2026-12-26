import 'notepad.dart';
import 'notepad_evaluator.dart';
import 'notepad_plot.dart';

class LinkedGraphSource {
  final String documentId;
  final String lineId;
  const LinkedGraphSource(this.documentId, this.lineId);
  Map<String, dynamic> toJson() => {'document': documentId, 'line': lineId};
  static LinkedGraphSource fromJson(Map<String, dynamic> json) =>
      LinkedGraphSource(json['document'] as String, json['line'] as String);
}

class LinkedGraphResolution {
  final String source;
  final String? expression;
  final Map<String, String> scope;
  final String? error;
  final PlotSpec? plot;
  const LinkedGraphResolution(
      this.source, this.expression, this.scope, this.error, {this.plot});
}

LinkedGraphResolution resolveLinkedGraph(NotepadDocument? doc, String lineId,
    {Map<String, String> globals = const {}}) {
  if (doc == null) {
    return const LinkedGraphResolution(
        '', null, {}, 'Source document is missing.');
  }
  final index = doc.lines.indexWhere((l) => l.id == lineId);
  if (index < 0) {
    return const LinkedGraphResolution('', null, {}, 'Source line is missing.');
  }
  if (doc.lines.where((line) => line.id == lineId).length != 1) {
    return const LinkedGraphResolution(
        '', null, {}, 'Source row ID is duplicated in this document.');
  }
  final line = doc.lines[index];
  final first = firstCodeLineIndexOf(doc);
  final parsed = classifyNotepadLine(pageSource(doc, line.source),
      lineIndex: index, firstCodeLineIndex: first);
  if (![
    NotepadLineKind.expression,
    NotepadLineKind.assignment,
    NotepadLineKind.plot
  ].contains(parsed.kind)) {
    return LinkedGraphResolution(line.source, null, {},
        'Choose an expression, assignment or plot line.');
  }
  if (line.cachedError != null) {
    return LinkedGraphResolution(
        line.source, null, {}, 'Fix the source line before plotting.');
  }
  final imports = <String, String>{};
  if (first >= 0) {
    final use = classifyNotepadLine(doc.lines[first].source,
        lineIndex: first, firstCodeLineIndex: first);
    if (use.kind == NotepadLineKind.useDirective) {
      for (final name in use.imports) {
        if (globals[name] != null) imports[name] = globals[name]!;
      }
    }
  }
  if (parsed.kind == NotepadLineKind.plot) {
    try {
      final resolved = resolveNotepadPlot(doc, index, externalScope: imports);
      return LinkedGraphResolution(line.source, resolved.spec.graphExpression,
          resolved.scope, null, plot: resolved.spec);
    } on FormatException catch (error) {
      return LinkedGraphResolution(
          line.source, null, {}, error.message.toString());
    }
  }
  final scope = buildNotepadScope(doc, externalScope: imports);
  for (var i = index - 1; i >= 0; i--) {
    final previous = doc.lines[i];
    final previousKind = classifyNotepadLine(pageSource(doc, previous.source),
        lineIndex: i, firstCodeLineIndex: first).kind;
    if (previousKind == NotepadLineKind.plot ||
        previousKind == NotepadLineKind.heading ||
        previousKind == NotepadLineKind.divider ||
        previousKind == NotepadLineKind.useDirective) {
      continue;
    }
    if (previous.cachedError == null && previous.cachedResult != null &&
        !previous.cachedResult!.startsWith(PlotSpec.prefix)) {
      scope['Ans'] = previous.cachedResult!;
      scope['ans'] = previous.cachedResult!;
      break;
    }
  }
  scope.remove('line${index + 1}');
  if (parsed.kind == NotepadLineKind.assignment) scope.remove(parsed.name);
  for (var i = 0; i < doc.lines.length; i++) {
    final l = doc.lines[i];
    if (l.cachedError == null) continue;
    scope.remove('line${i + 1}');
    final p =
        classifyNotepadLine(pageSource(doc, l.source), lineIndex: i, firstCodeLineIndex: first);
    if (p.kind == NotepadLineKind.assignment) scope.remove(p.name);
  }
  if (parsed.isFunction && parsed.parameters!.length != 1) {
    return LinkedGraphResolution(line.source, null, {},
        'Choose a function with one parameter or plot a call with fixed arguments.');
  }
  final variable = parsed.isFunction
      ? parsed.parameters!.single
      : 'x';
  scope.remove(variable);
  final bound = <String, String>{
    for (final name in dependenciesOfLine(parsed, scope.keys.toSet(),
        excludeKnownCallees: true)) name: scope[name]!,
  };
  String body;
  try {
    body = preprocessNotepadLine(parsed,
        doc: doc, lineIndex: index, scope: scope,
        externalScope: imports) ?? '';
  } on FormatException catch (error) {
    return LinkedGraphResolution(
        line.source, null, {}, error.message.toString());
  }
  if (body.trim().isEmpty) {
    return LinkedGraphResolution(
        line.source, null, {}, 'The source expression is empty.');
  }
  final missing = freeVariablesOfLine(
      ParsedNotepadLine.expression(body), const {})..remove(variable);
  if (missing.isNotEmpty) {
    return LinkedGraphResolution(line.source, null, bound,
        'Define ${missing.first} in this document or import it with use.');
  }
  final expression = PlotSpec(expression: body, variable: variable,
      lo: -10, hi: 10).graphExpression;
  return LinkedGraphResolution(line.source, expression, bound, null);
}

/// Return the effective document assignment, including forward definitions.
/// Imports and automatic aliases have no editable assignment in this document.
String? linkedVariableLine(NotepadDocument? document, String variable) {
  if (document == null) return null;
  final first = firstCodeLineIndexOf(document);
  for (var i = document.lines.length - 1; i >= 0; i--) {
    final line = document.lines[i];
    final parsed = classifyNotepadLine(pageSource(document, line.source),
        lineIndex: i, firstCodeLineIndex: first);
    if (parsed.kind == NotepadLineKind.assignment && parsed.name == variable) {
      return line.id;
    }
  }
  return null;
}
