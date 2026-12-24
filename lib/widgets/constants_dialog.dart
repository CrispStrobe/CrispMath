// lib/widgets/constants_dialog.dart
//
// Browse + search the constants catalog. Category chips at the top
// filter the list; a search field narrows further by substring
// match. Each row shows the symbol, name, value with unit, and an
// optional note. Tapping a row copies the numeric value to the
// clipboard so it can be pasted into the calculator (or anywhere
// else — Notion, code, a homework PDF).
//
// V1 deliberately doesn't insert directly into the calculator's
// LaTeX field because the dialog can be opened from Settings where
// there's no live LatexController in scope; clipboard is universal.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../engine/constants_catalog.dart';
import '../localization/app_localizations.dart';
import '../localization/workflow_localizations.dart';
import 'calculator_input_bar.dart' show typesOnKeyboard;

class ConstantsDialog extends StatefulWidget {
  const ConstantsDialog({super.key});

  @override
  State<ConstantsDialog> createState() => _ConstantsDialogState();
}

class _ConstantsDialogState extends State<ConstantsDialog> {
  ConstantCategory? _filter; // null = all categories
  final TextEditingController _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<PhysicalConstant> get _filtered {
    final pool = _filter == null
        ? ConstantsCatalog.all
        : ConstantsCatalog.byCategory(_filter!);
    final q = _search.text.trim().toLowerCase();
    if (q.isEmpty) return pool;
    return pool
        .where((c) =>
            c.symbol.toLowerCase().contains(q) ||
            c.name.toLowerCase().contains(q) ||
            c.unit.toLowerCase().contains(q))
        .toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final results = _filtered;

    return AlertDialog(
      title: Text(t.constantsTitle),
      content: SizedBox(
        width: 520,
        height: 480,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _search,
              autofocus: typesOnKeyboard,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                isDense: true,
                prefixIcon: Icon(Icons.search,
                    size: 18,
                    semanticLabel: WorkflowLocalizations.of(context)
                        .text(WorkflowLabel.search)),
                hintText: t.constantsSearchHint,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            // Category filter chips.
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                ChoiceChip(
                  label: Text(t.constantsAllCategory),
                  visualDensity: VisualDensity.compact,
                  selected: _filter == null,
                  onSelected: (_) => setState(() => _filter = null),
                ),
                for (final c in ConstantCategory.values)
                  ChoiceChip(
                    label: Text(_categoryLabel(c, t)),
                    visualDensity: VisualDensity.compact,
                    selected: _filter == c,
                    onSelected: (_) => setState(() => _filter = c),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Expanded(
              child: results.isEmpty
                  ? Center(child: Text(t.constantsNoMatches))
                  : ListView(children: [
                      for (final c in results) _row(context, c, t),
                    ]),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(t.dialogClose),
        ),
      ],
    );
  }

  Widget _row(BuildContext context, PhysicalConstant c, AppLocalizations t) {
    final quiet = TextStyle(
        fontSize: 13, color: Theme.of(context).colorScheme.onSurfaceVariant);
    return Tooltip(
      message: t.constantsCopyValue,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 4),
        horizontalTitleGap: 8,
        leading: SizedBox(
          width: 44,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(c.symbol,
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          ),
        ),
        title: Text(_formatValue(c), style: const TextStyle(fontSize: 15)),
        subtitle: Text([c.name, if (c.note != null) c.note!].join(' · '),
            style: quiet),
        onTap: () async {
          await Clipboard.setData(ClipboardData(text: c.value.toString()));
          if (!context.mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(t.constantsCopiedToast(c.symbol)),
              duration: const Duration(seconds: 2),
            ),
          );
        },
      ),
    );
  }

  static String _superscript(String exponent) => [
        for (final c in exponent.replaceAll('+', '').split(''))
          c == '-' ? '⁻' : '⁰¹²³⁴⁵⁶⁷⁸⁹'[int.parse(c)],
      ].join();

  String _formatValue(PhysicalConstant c) {
    final abs = c.value.abs();
    String num;
    if (abs == 0) {
      num = '0';
    } else if (abs >= 1e6 || abs < 1e-3) {
      // Every digit there is: the speed of light is exact.
      final parts = c.value.toStringAsExponential().split('e');
      num = '${parts[0]} × 10${_superscript(parts[1])}';
    } else {
      num = c.value.toStringAsPrecision(10);
      // Strip trailing zeros for readability.
      if (num.contains('.') && !num.contains('e')) {
        num = num.replaceAll(RegExp(r'0+$'), '');
        if (num.endsWith('.')) num = num.substring(0, num.length - 1);
      }
    }
    return c.unit.isEmpty ? num : '$num ${c.unit}';
  }

  String _categoryLabel(ConstantCategory c, AppLocalizations t) {
    switch (c) {
      case ConstantCategory.mathematical:
        return t.constantsCategoryMathematical;
      case ConstantCategory.physical:
        return t.constantsCategoryPhysical;
      case ConstantCategory.chemistry:
        return t.constantsCategoryChemistry;
      case ConstantCategory.astronomy:
        return t.constantsCategoryAstronomy;
    }
  }
}
