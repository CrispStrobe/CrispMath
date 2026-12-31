// lib/utils/error_formatter.dart
//
// Translates the engine's raw "Error: ..." strings into friendly
// plain-language messages. Engine and bridge layers still emit
// technical detail (parse exceptions, "requires native library",
// "not implemented in SymEngine C API"); this formatter pattern-
// matches against the most common forms and replaces them with
// curated advice. Anything we don't recognize falls through as-is
// so power users keep the diagnostic detail.
//
// Applied at the UI layer (history rendering) — the engine continues
// to emit raw strings unchanged, so tests and the diagnostic
// batteries keep their original assertions.

import 'package:flutter/foundation.dart' show kIsWeb;

import '../localization/app_localizations.dart';

class EngineErrorFormatter {
  /// Returns a user-friendly version of [raw] for display, or [raw]
  /// itself when nothing matches. Only acts on strings that start
  /// with `Error:` — non-errors pass through untouched.
  /// History status lines (`Stored x = 2`, `Defined f(x)`) rather than
  /// values. They stay English in the stored history, because Ans skips
  /// them by prefix; [format] translates them for display.
  static bool isStatus(String raw) =>
      raw.startsWith('Stored ') || raw.startsWith('Defined ');

  /// `x = (no solutions)`
  static bool isWithoutSolution(String raw) =>
      raw.endsWith(' = (no solutions)') || raw.endsWith(' = (no real solutions)');

  static String format(String raw, AppLocalizations t) {
    // `v = [5, 6]` says it all; `Stored Y1` needs the word.
    if (RegExp(r'^Stored [^=()]+ = .').hasMatch(raw)) return raw.substring(7);
    if (raw.startsWith('Stored ')) return t.historyStored(raw.substring(7));
    if (raw.startsWith('Defined ')) return t.historyDefined(raw.substring(8));
    if (raw.endsWith(' = (no solutions)')) return t.resultNoSolution;
    if (raw.endsWith(' = (no real solutions)')) return t.resultNoRealSolution;
    if (!raw.startsWith('Error')) return raw;
    final lower = raw.toLowerCase();
    final complex = RegExp(
            r'^Error: the eigenvectors are complex; the eigenvalues are (.+)$')
        .firstMatch(raw);
    if (complex != null) return t.errorComplexEigenvectors(complex[1]!);
    if (raw == 'Error: linsolve has no solutions') return t.resultNoSolution;
    if (raw == 'Error: linsolve has no unique solution') {
      return t.errorManySolutions;
    }
    if (raw.startsWith('Error: linsolve requires a') ||
        raw.startsWith('Error: linsolve failed')) {
      return t.errorCannotSolveSystem;
    }

    if (raw == 'Error: No Ans in memory') return t.errorMissingAns;
    const reservedAnswer = 'Error: reserved answer name ';
    if (raw.startsWith(reservedAnswer)) {
      return t.userFunctionsReserved(raw.substring(reservedAnswer.length));
    }

    // Native library not loaded — affects most symbolic ops on
    // platforms without the bridge (Linux / Windows / Android in CI).
    if (lower.contains('requires native library')) {
      // On web the native bridge can never load — point at the app
      // instead of implying a transient platform gap.
      return kIsWeb ? t.errorNativeRequiredWeb : t.errorNativeRequired;
    }

    // Bridge integrate() is a stub in the current SymEngine build.
    if (lower.contains('not implemented in symengine c api') ||
        lower.contains('indefinite integrate() is not available')) {
      return t.errorIntegrateNotImplemented;
    }

    // Precise diagnoses from the pure-Dart parser
    // (`engineErrorForDiagnosis`). These are checked before the generic
    // parse-failure branch below because each one can name the actual
    // problem instead of listing everything it might have been.
    if (lower.contains('unbalanced parenthesis')) {
      return t.errorUnbalancedParen;
    }
    if (lower.contains('division by zero')) {
      return t.errorDivisionByZero;
    }
    final unknownFn = RegExp(r'unknown function\s+(\S+)').firstMatch(raw);
    if (unknownFn != null) {
      return t.errorUnknownFunction(unknownFn.group(1)!);
    }
    final arity =
        RegExp(r'wrong number of arguments for\s+(\S+)').firstMatch(raw);
    if (arity != null) {
      return t.errorWrongArity(arity.group(1)!);
    }

    // The extended calculator language.
    final message = raw.replaceFirst(RegExp(r'^Error:\s*'), '');
    String unit(String text) =>
        text == 'a plain number' ? t.errorPlainNumber : text;
    final pair = RegExp(r'^cannot (?:add|subtract|compare) (.+) (?:and|with|to|from) (.+)$')
        .firstMatch(message);
    if (pair != null) return t.errorUnitsDiffer(unit(pair[1]!), unit(pair[2]!));
    final conversion = RegExp(r'^cannot convert (.+) to (.+)$').firstMatch(message);
    if (conversion != null && !message.contains('"')) {
      return t.errorCannotConvert(unit(conversion[1]!), unit(conversion[2]!));
    }
    final twoWays =
        RegExp(r'^(.+) is ambiguous: write (.+) or (.+)$').firstMatch(message);
    if (twoWays != null) {
      return t.errorNumberAmbiguous(twoWays[1]!, twoWays[2]!, twoWays[3]!);
    }
    final noNumber = RegExp(r'^(.+) is not a number: check its separators$')
        .firstMatch(message);
    if (noNumber != null) return t.errorNotANumber(noNumber[1]!);
    if (message.startsWith('usage: ')) return t.errorUsage(message.substring(7));
    final needed =
        RegExp(r'^a plain number is required, not (.+)$').firstMatch(message);
    if (needed != null) return t.errorNeedsPlainNumber(needed[1]!);
    if (message == 'the sum does not converge') return t.errorSumDiverges;
    if (message == 'could not be determined') return t.errorUndetermined;
    if (message == 'there are no asymptotes') return t.errorNoAsymptotes;
    if (message == 'there is no end of solutions') return t.errorEndless;
    if (message == 'there is no such triangle') return t.triangleImpossible;
    if (message == 'nothing repeats') return t.errorNotPeriodic;
    if (message == 'there is no such point') return t.errorNoSuchPoint;
    if (message == 'no formula for this sum') return t.errorNoSumFormula;
    if (message == 'the infinite sum could not be calculated') {
      return t.errorInfiniteSum;
    }
    if (message.startsWith('unknown words: ')) {
      return t.errorUnknownWords(message.substring(15));
    }
    final apart = RegExp(r'^no operator between (\S+) and (\S+)$').firstMatch(message);
    if (apart != null) return t.errorNumbersSideBySide(apart[1]!, apart[2]!);
    final signs = RegExp(r'^nothing between (\S) and (\S)$').firstMatch(message);
    if (signs != null) return t.errorSignsSideBySide(signs[1]!, signs[2]!);
    final open = RegExp(r'^nothing after (\S)$').firstMatch(message);
    if (open != null) return t.errorNothingAfter(open[1]!);
    if (message == 'the integral does not converge' ||
        message.startsWith('integration interval contains a divergent pole')) {
      return t.errorIntegralDiverges;
    }
    if (message.startsWith('could not determine whether the integral') ||
        message.startsWith('cannot certify the rational integration')) {
      return t.errorIntegralUndecided;
    }
    if (message.startsWith('partial fractions need')) {
      return t.errorPartialFractions;
    }
    final start = RegExp(r'^not a starting value: (.+)$').firstMatch(message);
    if (start != null) return t.errorStartingValue(start[1]!);
    final misfit = RegExp(r'^the starting values do not fit the solution (.+)$')
        .firstMatch(message);
    if (misfit != null) return t.errorStartingValuesMisfit(misfit[1]!);
    if (message.startsWith('dsolve ')) return t.errorCannotSolveOde;
    if (message == 'argument is outside the domain') return t.errorOutsideDomain;
    if (message == 'no real solution found') return t.errorNoRealSolution;
    if (message.startsWith('could not integrate')) return t.errorNoAntiderivative;
    if (message.startsWith('could not solve the inequality')) {
      return t.errorCannotSolveInequality;
    }
    if (lower == 'error: solve failed') return t.errorCannotSolve;
    if (lower == 'error: differentiate failed') return t.errorCannotDifferentiate;
    final target =
        RegExp(r'^unknown unit or format "(.+)"$').firstMatch(message);
    if (target != null) return t.errorUnknownTarget(target[1]!);

    // A bridge call that failed with nothing to say. The pure-Dart
    // parser already had its turn by this point (see
    // `CalculatorEngine.evaluate`), so all that's left is the generic
    // advice — never the raw `[object Object]`.
    if (RegExp(r'^error:\s+\w+ failed$').hasMatch(lower)) {
      return t.errorParse;
    }

    // SymEngine parser couldn't make sense of the expression.
    if (lower.contains('parse failed') ||
        lower.contains('parseerror') ||
        lower.contains('parseexception')) {
      return t.errorParse;
    }

    // The matrix evaluator's invalid-literal message.
    if (lower.contains('invalid matrix literal')) {
      return t.errorMatrixLiteral;
    }

    // Various "Invalid X() syntax" messages.
    final invalidSyntax = RegExp(r'invalid\s+([a-zA-Z/]+)\(\)\s+syntax');
    final m = invalidSyntax.firstMatch(lower);
    if (m != null) {
      return t.errorInvalidSyntax(m.group(1)!);
    }

    // gcd/lcm "requires exactly 2 arguments" — keep close to the
    // original; just add an example.
    if (lower.contains('requires exactly')) {
      return raw.replaceFirst(RegExp(r'^Error:\s*'), '');
    }

    // solve() format hint — the engine already emits a usable message;
    // strip the "Error:" prefix for friendliness.
    if (lower.contains('format is')) {
      return raw.replaceFirst(RegExp(r'^Error:\s*'), '');
    }

    // Matrix has been disposed (internal lifecycle issue).
    if (lower.contains('matrix has been disposed')) {
      return t.errorInternalMatrixDisposed;
    }

    // Anything else — strip the "Error:" prefix to feel a little less
    // hostile, but leave the technical message intact.
    return raw.replaceFirst(RegExp(r'^Error:\s*'), '⚠ ');
  }

  /// Whether [text] looks like an error result (used by the UI to
  /// pick a different color).
  static bool isError(String text) =>
      text.startsWith('Error') || text.startsWith('⚠');
}
