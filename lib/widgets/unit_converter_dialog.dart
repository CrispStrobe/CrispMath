// lib/widgets/unit_converter_dialog.dart
//
// Modal unit conversion UI. Pick a category (length, time, mass,
// temperature, velocity, angle), pick from/to units within that
// category, type a value, see the converted result update live.
//
// Doesn't try to handle composite-dimension arithmetic — that's
// V2. For a quick "how many km is 5 miles" question, this is the
// shortest path.

import 'package:flutter/material.dart';

import '../engine/unit_catalog.dart';
import '../engine/unit_converter.dart';
import '../localization/app_localizations.dart';
import 'calculator_input_bar.dart' show typesOnKeyboard;
import 'module_page.dart';

class UnitConverterDialog extends StatefulWidget {
  const UnitConverterDialog({super.key});

  @override
  State<UnitConverterDialog> createState() => _UnitConverterDialogState();
}

class _UnitConverterDialogState extends State<UnitConverterDialog> {
  UnitDimension _dimension = UnitDimension.length;
  late Unit _from;
  late Unit _to;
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

  /// What a converter is mostly opened for.
  static (Unit, Unit) _pair(UnitDimension dimension) {
    const usual = {
      UnitDimension.length: ('km', 'mi'),
      UnitDimension.area: ('m²', 'sq ft'),
      UnitDimension.volume: ('L', 'gal'),
      UnitDimension.time: ('h', 'min'),
      UnitDimension.mass: ('kg', 'lb'),
      UnitDimension.temperature: ('°C', '°F'),
      UnitDimension.velocity: ('km/h', 'mph'),
      UnitDimension.angle: ('°', 'rad'),
    };
    final units = UnitCatalog.unitsFor(dimension);
    Unit? named(String? symbol) =>
        units.where((u) => u.symbol == symbol).firstOrNull;
    final pair = usual[dimension];
    return (named(pair?.$1) ?? units.first, named(pair?.$2) ?? units.last);
  }

  void _start() {
    final (from, to) = _pair(_dimension);
    _from = from;
    _to = to;
  }

  void _switchDimension(UnitDimension d) {
    setState(() {
      _dimension = d;
      _start();
    });
  }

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
    final r = UnitConverter.convert(value, _from, _to);
    if (!r.ok) return r.error ?? AppLocalizations.of(context).unitConvError;
    return UnitConverter.formatNumber(r.value);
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
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final d in UnitCatalog.allDimensions())
                    ChoiceChip(
                      label: Text(_dimensionLabel(d, t)),
                      selected: _dimension == d,
                      visualDensity: VisualDensity.compact,
                      onSelected: (_) => _switchDimension(d),
                    ),
                ],
              ),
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
                    _result ?? '–',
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

  /// A number and its unit; both sides of the conversion look the same.
  Widget _side(
      {required Widget child,
      required Unit unit,
      required ValueChanged<Unit> onUnit}) {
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
            child: DropdownButton<Unit>(
              value: unit,
              isExpanded: true,
              isDense: true,
              padding: const EdgeInsets.symmetric(vertical: 8),
              style: TextStyle(fontSize: 14, color: scheme.onSurfaceVariant),
              items: [
                for (final u in UnitCatalog.unitsFor(_dimension))
                  DropdownMenuItem(
                    value: u,
                    child: Text('${u.name} (${u.symbol})',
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

  String _dimensionLabel(UnitDimension d, AppLocalizations t) {
    switch (d) {
      case UnitDimension.length:
        return t.unitDimLength;
      case UnitDimension.time:
        return t.unitDimTime;
      case UnitDimension.mass:
        return t.unitDimMass;
      case UnitDimension.temperature:
        return t.unitDimTemperature;
      case UnitDimension.velocity:
        return t.unitDimVelocity;
      case UnitDimension.angle:
        return t.unitDimAngle;
      case UnitDimension.area:
        return t.unitConvDimArea;
      case UnitDimension.volume:
        return t.unitConvDimVolume;
    }
  }
}
