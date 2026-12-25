import 'package:flutter/material.dart';

import '../engine/currency_evaluator.dart';
import '../localization/app_localizations.dart';
import '../services/exchange_rates.dart';

/// The day of the exchange rates, and a button that gets newer ones.
class ExchangeRatesTile extends StatefulWidget {
  const ExchangeRatesTile({super.key, this.onUpdated, this.compact = false});

  final VoidCallback? onUpdated;

  /// Only the day, in small letters, below something about money.
  final bool compact;

  @override
  State<ExchangeRatesTile> createState() => _ExchangeRatesTileState();
}

class _ExchangeRatesTileState extends State<ExchangeRatesTile> {
  bool _busy = false;

  Future<void> _update() async {
    setState(() => _busy = true);
    await ExchangeRateService.update(context);
    if (!mounted) return;
    setState(() => _busy = false);
    widget.onUpdated?.call();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final dates = MaterialLocalizations.of(context);
    final rates = CurrencyEvaluator.current;
    final day = Text(
        rates == null
            ? t.ratesBuiltIn(dates.formatMonthYear(CurrencyEvaluator.ratesOf))
            : t.ratesOfDay(dates.formatMediumDate(rates.of)),
        style: widget.compact
            ? TextStyle(
                fontSize: 13,
                color: Theme.of(context).colorScheme.onSurfaceVariant)
            : null);
    final update = IconButton(
      tooltip: t.ratesUpdate,
      iconSize: widget.compact ? 20 : null,
      onPressed: _busy ? null : _update,
      icon: _busy
          ? const SizedBox.square(
              dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
          : const Icon(Icons.refresh),
    );
    if (widget.compact) {
      return Row(children: [
        const SizedBox(width: 16),
        Expanded(child: day),
        update,
      ]);
    }
    return ListTile(
      leading: const Icon(Icons.currency_exchange),
      title: Text(t.ratesTitle),
      subtitle: day,
      trailing: update,
    );
  }
}
