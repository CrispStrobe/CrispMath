// lib/screens/constraints/cryptarithm_result.dart
//
// Cryptarithm solution rendering.

part of '../constraints_screen.dart';

class _CryptarithmResultBlock extends StatelessWidget {
  final String puzzle;
  final CryptarithmResult result;
  const _CryptarithmResultBlock({required this.puzzle, required this.result});

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    if (!result.ok) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: scheme.errorContainer,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          children: [
            Icon(Icons.error_outline, color: scheme.onErrorContainer),
            const SizedBox(width: 8),
            Expanded(
              child: Text(result.error!,
                  style: TextStyle(color: scheme.onErrorContainer)),
            ),
          ],
        ),
      );
    }
    final sorted = result.assignment.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    final body = sorted.map((e) => '${e.key} = ${e.value}').join('   ');
    // The sum itself says more than the letters one by one.
    final sum = puzzle
        .toUpperCase()
        .split('')
        .map((c) => result.assignment[c]?.toString() ?? c)
        .join();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(t.constraintsCryptarithmFoundHeader,
            style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: _panel(Theme.of(context).colorScheme),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SelectableText(
                sum,
                key: const ValueKey('cryptarithm-sum'),
                style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 22,
                    fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              SelectableText(
                body,
                style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 14,
                    color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// === FlatZinc tab (CSP Round E.1) =======================================
