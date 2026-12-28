// lib/widgets/unit_converter_dialog.dart
//
// Modal unit conversion UI. Pick a category (currency, length, energy, …),
// pick from/to units within that category, type a value, see the converted
// result update live.
//
// Doesn't try to handle composite-dimension arithmetic — that's
// V2. For a quick "how many km is 5 miles" question, this is the
// shortest path.

import 'package:flutter/material.dart';

import '../engine/converter_units.dart';
import '../engine/unit_converter.dart';
import '../localization/app_localizations.dart';
import '../localization/calc_library_texts.dart';
import '../utils/number_separators.dart';
import 'calculator_input_bar.dart' show typesOnKeyboard;
import 'exchange_rates_tile.dart';
import 'module_page.dart';

class UnitConverterDialog extends StatefulWidget {
  const UnitConverterDialog({super.key});

  @override
  State<UnitConverterDialog> createState() => _UnitConverterDialogState();
}

class _UnitConverterDialogState extends State<UnitConverterDialog> {
  ConverterKind _kind = ConverterKind.length;
  late List<ConverterUnit> _units;
  late ConverterUnit _from, _to;
  // Selected, so that typing replaces it.
  final TextEditingController _input = TextEditingController.fromValue(
      const TextEditingValue(
          text: '1',
          selection: TextSelection(baseOffset: 0, extentOffset: 1)));

  @override
  void initState() {
    super.initState();
    _start();
    _input.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _start() {
    final (units, from, to) = converterUnits(_kind);
    _units = units;
    _from = from;
    _to = to;
  }

  void _switchKind(ConverterKind kind) => setState(() {
        _kind = kind;
        _start();
      });

  /// The same units with the rates of today.
  void _newRates() => setState(() {
        final (from, to) = (_from.symbol, _to.symbol);
        _start();
        _from = _units.firstWhere((u) => u.symbol == from);
        _to = _units.firstWhere((u) => u.symbol == to);
      });

  void _swap() {
    setState(() {
      final tmp = _from;
      _from = _to;
      _to = tmp;
    });
  }

  /// Null while the input is no number.
  String? get _result {
    final value = readModuleNumber(_input.text);
    if (value == null) return null;
    final result = _to.fromBase(_from.toBase(value));
    if (!result.isFinite) return null;
    // Money to the cent; a small amount to more than nothing.
    return _kind == ConverterKind.currency && (result == 0 || result.abs() >= 0.1)
        ? result.toStringAsFixed(2)
        : UnitConverter.formatNumber(result);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      title: Text(t.moduleUnitConverterTitle),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _kinds(t),
              const SizedBox(height: 20),
              _side(
                child: TextField(
                  controller: _input,
                  autofocus: typesOnKeyboard,
                  selectAllOnFocus: true,
                  // Not a number pad: 1/3 and sqrt(2) are numbers too.
                  keyboardType: TextInputType.text,
                  autocorrect: false,
                  enableSuggestions: false,
                  style: const TextStyle(fontSize: 22),
                  decoration: InputDecoration(
                    isDense: true,
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.zero,
                    hintText: t.dialogValue,
                  ),
                ),
                unit: _from,
                onUnit: (u) => setState(() => _from = u),
              ),
              Center(
                child: IconButton(
                  icon: const Icon(Icons.swap_vert),
                  color: scheme.onSurfaceVariant,
                  tooltip: t.unitConvSwap,
                  onPressed: _swap,
                ),
              ),
              _side(
                child: Semantics(
                  liveRegion: true,
                  child: SelectableText(
                    showLocalValues(_result ?? '–'),
                    key: const ValueKey('unit-result'),
                    style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w600,
                        color: _result == null
                            ? scheme.onSurfaceVariant
                            : scheme.primary),
                  ),
                ),
                unit: _to,
                onUnit: (u) => setState(() => _to = u),
              ),
              if (_kind == ConverterKind.currency)
                ExchangeRatesTile(compact: true, onUpdated: _newRates),
            ],
          ),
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

  /// All in sight, or on a phone in one row to be swiped.
  Widget _kinds(AppLocalizations t) {
    final chips = [
      for (final kind in ConverterKind.values)
        ChoiceChip(
          label: Text(_label(kind, t)),
          showCheckmark: false,
          selected: _kind == kind,
          visualDensity: VisualDensity.compact,
          onSelected: (_) => _switchKind(kind),
        ),
    ];
    return MediaQuery.sizeOf(context).width >= 500
        ? Wrap(spacing: 6, runSpacing: 6, children: chips)
        : SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(spacing: 6, children: chips));
  }

  /// A number and its unit; both sides of the conversion look the same.
  Widget _side(
      {required Widget child,
      required ConverterUnit unit,
      required ValueChanged<ConverterUnit> onUnit}) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          child,
          DropdownButtonHideUnderline(
            child: DropdownButton<ConverterUnit>(
              value: unit,
              isExpanded: true,
              isDense: true,
              padding: const EdgeInsets.symmetric(vertical: 8),
              style: TextStyle(fontSize: 14, color: scheme.onSurfaceVariant),
              items: [
                for (final u in _units)
                  DropdownMenuItem(
                    value: u,
                    child: Text('${_name(u)} (${u.symbol})',
                        overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (u) => onUnit(u!),
            ),
          ),
        ],
      ),
    );
  }

  String _name(ConverterUnit unit) =>
      Localizations.localeOf(context).languageCode == 'en'
          ? unit.name
          : libraryText(
              context,
              unit.name
                  .replaceAll('metre', 'meter')
                  .replaceAll('litre', 'liter'));

  static String _label(ConverterKind kind, AppLocalizations t) =>
      switch (kind) {
        ConverterKind.currency => t.converterCurrency,
        ConverterKind.length => t.unitDimLength,
        ConverterKind.area => t.unitConvDimArea,
        ConverterKind.volume => t.unitConvDimVolume,
        ConverterKind.mass => t.unitDimMass,
        ConverterKind.temperature => t.unitDimTemperature,
        ConverterKind.velocity => t.unitDimVelocity,
        ConverterKind.time => t.unitDimTime,
        ConverterKind.data => t.converterData,
        ConverterKind.energy => t.converterEnergy,
        ConverterKind.power => t.converterPower,
        ConverterKind.pressure => t.converterPressure,
        ConverterKind.fuel => t.converterFuel,
        ConverterKind.angle => t.unitDimAngle,
      };
}
