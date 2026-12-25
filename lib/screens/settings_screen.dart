// lib/screens/settings_screen.dart
//
// Settings in a few groups of one-line rows: what is chosen stands at the end
// of its row, and everything larger opens a dialog.

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../engine/app_state.dart';
import '../engine/currency_evaluator.dart';
import '../services/exchange_rates.dart';
import '../engine/calc/calc_evaluator.dart';
import '../engine/calculator_engine.dart';
import '../engine/matrix_diagnostics.dart';
import '../localization/app_localizations.dart';
import '../services/crash_reporter.dart';
import '../services/sync_service.dart';
import '../widgets/ai_math_dialog.dart' deferred as ai;
import '../widgets/export_data_dialog.dart';
import '../widgets/function_reference_dialog.dart';
import '../widgets/import_data_dialog.dart';
import '../widgets/number_format_settings.dart';
import '../widgets/ocr_settings_dialog_stub.dart'
    if (dart.library.io) '../widgets/ocr_settings_dialog.dart';
import '../widgets/onboarding_tour.dart';
import '../widgets/sync_dialog.dart';
import '../widgets/user_functions_dialog.dart';
import '../widgets/worked_examples_dialog.dart';
import '../widgets/workspace_backup_dialog.dart';
import 'about_screen.dart';
import 'help_screen.dart';

class SettingsScreen extends StatelessWidget {
  final VoidCallback? onWorkspaceRestored;

  /// Replays the first-run tour, including its live-worksheet action.
  final Future<void> Function()? onReplayTour;
  const SettingsScreen(
      {super.key, this.onWorkspaceRestored, this.onReplayTour});

  @override
  Widget build(BuildContext context) {
    final state = AppState();
    final t = AppLocalizations.of(context);
    void dialog(Widget child) =>
        showDialog<void>(context: context, builder: (_) => child);
    void page(Widget child) => Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => child));

    return Scaffold(
      appBar: AppBar(title: Text(t.settingsTitle)),
      body: ListenableBuilder(
        listenable: state,
        builder: (context, _) => LayoutBuilder(builder: (context, constraints) {
          // A row is one glance wide, also in a large window.
          final margin = ((constraints.maxWidth - 720) / 2)
              .clamp(12.0, double.infinity)
              .toDouble();
          return ListView(
            padding: EdgeInsets.fromLTRB(margin, 0, margin, 24),
            children: [
              _Group(t.settingsGroupAppearance, [
                _Choice(
                  icon: Icons.language,
                  title: t.settingsLanguage,
                  name: 'language',
                  value: state.locale.languageCode,
                  options: [
                    ('en', t.settingsLanguageEnglish),
                    ('de', t.settingsLanguageGerman),
                    ('fr', t.settingsLanguageFrench),
                    ('es', t.settingsLanguageSpanish),
                  ],
                  onChanged: (code) => state.setLocale(Locale(code)),
                ),
                _Choice(
                  icon: Icons.brightness_6_outlined,
                  title: t.settingsTheme,
                  name: 'theme',
                  value: state.themeMode,
                  options: [
                    (ThemeMode.system, t.settingsThemeSystem),
                    (ThemeMode.light, t.settingsThemeLight),
                    (ThemeMode.dark, t.settingsThemeDark),
                  ],
                  onChanged: state.setThemeMode,
                ),
                SwitchListTile(
                  secondary: const Icon(Icons.contrast),
                  title: Text(t.settingsHighContrast),
                  value: state.highContrast,
                  onChanged: state.setHighContrast,
                ),
                ListTile(
                  leading: const Icon(Icons.text_fields),
                  title: Text(t.settingsTextScale),
                  trailing: SizedBox(
                    width: 180,
                    child: Slider(
                      value: state.textScale,
                      min: 0.8,
                      max: 1.5,
                      divisions: 7,
                      label: '${(state.textScale * 100).round()}%',
                      onChanged: state.setTextScale,
                    ),
                  ),
                ),
              ]),
              _Group(t.navCalculator, [
                _Open(
                  icon: Icons.tag,
                  title: t.settingsNumberFormat,
                  subtitle: NumberFormatSettings.example(state),
                  onTap: () => showResultFormatDialog(context),
                ),
                _Choice(
                  icon: Icons.architecture,
                  title: t.settingsAngleMode,
                  name: 'angle',
                  value: state.angleMode,
                  options: [
                    (CalcAngleMode.radians, t.angleRadians),
                    (CalcAngleMode.degrees, t.angleDegrees),
                    (CalcAngleMode.gradians, t.angleGradians),
                  ],
                  onChanged: state.setAngleMode,
                ),
                SwitchListTile(
                  secondary: const Icon(Icons.pin_outlined),
                  title: Text(t.settingsExactIntegerMode),
                  subtitle: Text(t.settingsExactIntegerModeSubtitle),
                  value: state.exactIntegerMode,
                  onChanged: state.setExactIntegerMode,
                ),
                SwitchListTile(
                  secondary: const Icon(Icons.link),
                  title: Text(t.settingsAutoBindSolve),
                  subtitle: Text(t.settingsAutoBindSolveSubtitle),
                  value: state.autoBindSolve,
                  onChanged: state.setAutoBindSolve,
                ),
                _Open(
                  icon: Icons.functions,
                  title: t.settingsUserFunctions,
                  onTap: () => dialog(const UserFunctionsDialog()),
                ),
              ]),
              _Group(t.settingsGroupData, [
                _Open(
                  icon: Icons.backup_outlined,
                  title: t.backupDialogTitle,
                  onTap: () => dialog(
                      WorkspaceBackupDialog(onRestored: onWorkspaceRestored)),
                ),
                ListenableBuilder(
                  listenable: SyncService.instance,
                  builder: (context, _) => _Open(
                    icon: Icons.cloud_sync_outlined,
                    title: t.syncDialogTitle,
                    subtitle: SyncService.instance.isConfigured
                        ? t.syncSettingsConfigured
                        : t.syncSettingsOff,
                    onTap: () => dialog(SyncDialog(
                        appState: state, onRestored: onWorkspaceRestored)),
                  ),
                ),
                _Rates(state),
                _Open(
                  icon: Icons.ios_share,
                  title: t.settingsExportData,
                  onTap: () => dialog(const ExportDataDialog()),
                ),
                _Open(
                  icon: Icons.file_upload_outlined,
                  title: t.settingsImportData,
                  onTap: () => dialog(const ImportDataDialog()),
                ),
              ]),
              _Group(t.settingsGroupRecognition, [
                _Open(
                  icon: Icons.camera_alt_outlined,
                  title: t.settingsOcrModelsTitle,
                  subtitle: t.settingsOcrModelsSubtitle,
                  onTap: () => dialog(const OcrSettingsDialog()),
                ),
                ListTile(
                  leading: const Icon(Icons.auto_awesome_outlined),
                  title: Text(t.assistMathTitle),
                  subtitle: Text(t.assistMathSubtitle),
                  trailing: OutlinedButton(
                      onPressed: () async {
                        await ai.loadLibrary();
                        if (context.mounted) dialog(ai.AiMathDialog());
                      },
                      child: Text(t.assistOpenAssistant)),
                ),
                _CrispAssistSettingsCard(appState: state),
              ]),
              _Group(t.menuHelp, [
                _Open(
                  icon: Icons.flag_outlined,
                  title: t.settingsReplayTour,
                  onTap: () => onReplayTour != null
                      ? onReplayTour!()
                      : OnboardingTour.show(context),
                ),
                _Open(
                  icon: Icons.menu_book_outlined,
                  title: t.settingsWorkedExamples,
                  onTap: () => dialog(const WorkedExamplesDialog()),
                ),
                _Open(
                  icon: Icons.functions,
                  title: t.settingsFunctionRef,
                  onTap: () => dialog(const FunctionReferenceDialog()),
                ),
                _Open(
                  icon: Icons.help_outline,
                  title: t.settingsHelp,
                  onTap: () => page(const HelpScreen()),
                ),
                if (CrashReporter.instance.hasReports)
                  _Open(
                    icon: Icons.bug_report_outlined,
                    title: t.crashReportsCount(CrashReporter.instance.count),
                    subtitle: t.crashReportsSubtitle,
                    onTap: () => _showCrashReportDialog(context),
                  ),
                // Raw bridge output for development. CI reaches it with
                // CRISPMATH_DIAGNOSTIC=matrix at startup.
                if (kDebugMode)
                  _Open(
                    icon: Icons.fact_check_outlined,
                    title: t.matrixDiagnosticsTitle,
                    subtitle: t.matrixDiagnosticsSubtitle,
                    onTap: () => _showMatrixDiagnostics(context, t),
                  ),
                _Open(
                  icon: Icons.info_outline,
                  title: t.settingsAbout,
                  onTap: () => page(const AboutScreen()),
                ),
              ]),
            ],
          );
        }),
      ),
    );
  }

  void _showCrashReportDialog(BuildContext context) {
    final reporter = CrashReporter.instance;
    final t = AppLocalizations.of(context);
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t.crashReportsTitle),
        content: SizedBox(
          width: 420,
          height: 300,
          child: ListView(
            children: [
              for (final r in reporter.reports)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Text(
                      r.toReportString(),
                      style: const TextStyle(
                          fontFamily: 'monospace', fontSize: 11),
                      maxLines: 8,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              reporter.clear();
              Navigator.of(ctx).pop();
              // Trigger ListenableBuilder rebuild to hide the card.
              AppState().refresh();
            },
            child: Text(t.clearAll),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              reporter.launchGitHubIssue();
            },
            child: Text(t.crashReportOnGitHub),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              reporter.launchEmailReport();
            },
            child: Text(t.crashSendEmail),
          ),
        ],
      ),
    );
  }

  Future<void> _showMatrixDiagnostics(
      BuildContext context, AppLocalizations t) async {
    final engine = CalculatorEngine();
    final results = MatrixDiagnostics.run(engine);
    final passed = results.where((r) => r.passed).length;
    if (!context.mounted) return;

    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(t.matrixDiagnosticsTitle),
        content: SizedBox(
          width: 480,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  t.matrixDiagnosticsSummary(passed, results.length),
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 12),
                for (final r in results) ...[
                  Row(
                    children: [
                      Icon(
                        r.passed ? Icons.check_circle : Icons.cancel,
                        semanticLabel: r.passed
                            ? t.settingsDiagnosticPassed
                            : t.settingsDiagnosticFailed,
                        color: r.passed
                            ? Colors.green
                            : Theme.of(context).colorScheme.error,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          r.name,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.only(left: 26, bottom: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('expr: ${r.expression}',
                            style: const TextStyle(
                                fontFamily: 'monospace', fontSize: 12)),
                        Text('expected: ${r.expected}',
                            style: TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 12,
                                color: Colors.grey[400])),
                        Text('actual:   ${r.actual}',
                            style: TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 12,
                                color: r.passed
                                    ? Colors.grey[400]
                                    : Theme.of(context).colorScheme.error)),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(t.cancel),
          ),
        ],
      ),
    );
  }
}

/// A heading and its rows on one surface.
class _Group extends StatelessWidget {
  final String title;
  final List<Widget> rows;
  const _Group(this.title, this.rows);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 6),
          child: Semantics(
            header: true,
            child: Text(title,
                style: Theme.of(context)
                    .textTheme
                    .labelLarge
                    ?.copyWith(color: scheme.onSurfaceVariant)),
          ),
        ),
        Card(
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          child: Column(children: [
            for (final (i, row) in rows.indexed) ...[
              if (i > 0)
                Divider(height: 1, indent: 56, color: scheme.outlineVariant),
              row,
            ],
          ]),
        ),
      ],
    );
  }
}

/// A row that opens something.
class _Rates extends StatefulWidget {
  const _Rates(this.state);
  final AppState state;
  @override
  State<_Rates> createState() => _RatesState();
}

class _RatesState extends State<_Rates> {
  bool _busy = false;

  Future<void> _update() async {
    setState(() => _busy = true);
    await ExchangeRateService.update(context);
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final dates = MaterialLocalizations.of(context);
    final rates = CurrencyEvaluator.current;
    return ListTile(
      leading: const Icon(Icons.currency_exchange),
      title: Text(t.ratesTitle),
      subtitle: Text(rates == null
          ? t.ratesBuiltIn(dates.formatMonthYear(CurrencyEvaluator.ratesOf))
          : t.ratesOfDay(dates.formatMediumDate(rates.of))),
      trailing: IconButton(
        tooltip: t.ratesUpdate,
        onPressed: _busy ? null : _update,
        icon: _busy
            ? const SizedBox.square(
                dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
            : const Icon(Icons.refresh),
      ),
    );
  }
}

class _Open extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;
  const _Open(
      {required this.icon,
      required this.title,
      this.subtitle,
      required this.onTap});

  @override
  Widget build(BuildContext context) => ListTile(
        leading: Icon(icon),
        title: Text(title),
        subtitle: subtitle == null ? null : Text(subtitle!),
        trailing: const Icon(Icons.chevron_right, size: 20),
        onTap: onTap,
      );
}

/// A row with one of a few values, chosen from a menu.
class _Choice<T> extends StatefulWidget {
  final IconData icon;
  final String title, name;
  final T value;
  final List<(T, String)> options;
  final ValueChanged<T> onChanged;
  const _Choice(
      {required this.icon,
      required this.title,
      required this.name,
      required this.value,
      required this.options,
      required this.onChanged});

  @override
  State<_Choice<T>> createState() => _ChoiceState<T>();
}

class _ChoiceState<T> extends State<_Choice<T>> {
  final _menu = MenuController();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final chosen = widget.options.firstWhere((o) => o.$1 == widget.value,
        orElse: () => widget.options.first);
    return ListTile(
      key: ValueKey('setting:${widget.name}'),
      leading: Icon(widget.icon),
      title: Text(widget.title),
      onTap: () => _menu.isOpen ? _menu.close() : _menu.open(),
      trailing: MenuAnchor(
        controller: _menu,
        alignmentOffset: const Offset(-48, 8),
        menuChildren: [
          for (final (option, label) in widget.options)
            MenuItemButton(
              key: ValueKey('setting:${widget.name}:$label'),
              leadingIcon: Icon(Icons.check,
                  size: 20,
                  color: option == widget.value ? null : Colors.transparent),
              onPressed: () => widget.onChanged(option),
              child: Text(label),
            ),
        ],
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Text(chosen.$2,
              style: TextStyle(fontSize: 14, color: scheme.onSurfaceVariant)),
          const SizedBox(width: 4),
          const Icon(Icons.unfold_more, size: 20),
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// CrispAssist settings
// ---------------------------------------------------------------------------

class _CrispAssistSettingsCard extends StatefulWidget {
  final AppState appState;
  const _CrispAssistSettingsCard({required this.appState});

  @override
  State<_CrispAssistSettingsCard> createState() =>
      _CrispAssistSettingsCardState();
}

class _CrispAssistSettingsCardState extends State<_CrispAssistSettingsCard> {
  late final TextEditingController _urlCtl;
  late final TextEditingController _keyCtl;
  late final TextEditingController _modelCtl;
  bool _expanded = false;

  @override
  void initState() {
    super.initState();
    _urlCtl = TextEditingController(text: widget.appState.crispAssistApiUrl);
    _keyCtl = TextEditingController(text: widget.appState.crispAssistApiKey);
    _modelCtl = TextEditingController(text: widget.appState.crispAssistModel);
  }

  @override
  void dispose() {
    _urlCtl.dispose();
    _keyCtl.dispose();
    _modelCtl.dispose();
    super.dispose();
  }

  Widget _providerChip(String label, String url, String model) {
    return ActionChip(
      label: Text(label, style: const TextStyle(fontSize: 11)),
      visualDensity: VisualDensity.compact,
      onPressed: () => setState(() {
        _urlCtl.text = url;
        _modelCtl.text = model;
      }),
    );
  }

  void _save() {
    widget.appState.setCrispAssistApiUrl(_urlCtl.text.trim());
    widget.appState.setCrispAssistApiKey(_keyCtl.text.trim());
    final model = _modelCtl.text.trim();
    widget.appState.setCrispAssistModel(
        model.isEmpty ? 'claude-sonnet-4-20250514' : model);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context).assistSettingsSaved)),
    );
  }

  void _clear() {
    _urlCtl.text = '';
    _keyCtl.text = '';
    _modelCtl.text = 'claude-sonnet-4-20250514';
    widget.appState.setCrispAssistApiUrl('');
    widget.appState.setCrispAssistApiKey('');
    widget.appState.setCrispAssistModel('claude-sonnet-4-20250514');
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final t = AppLocalizations.of(context);
    final enabled = widget.appState.crispAssistEnabled;
    return Column(children: [
      ListTile(
        leading: Icon(Icons.auto_awesome, color: enabled ? cs.primary : null),
        title: const Text('CrispAssist'),
        subtitle: Text(enabled
            ? t.assistConfigured(widget.appState.crispAssistModel)
            : t.assistNotConfigured),
        trailing: Icon(_expanded ? Icons.expand_less : Icons.expand_more,
            size: 20,
            semanticLabel: _expanded ? t.assistCollapse : t.assistExpand),
        onTap: () => setState(() => _expanded = !_expanded),
      ),
      if (_expanded)
        Padding(
          padding: const EdgeInsets.fromLTRB(56, 0, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                t.assistDescription,
                style: TextStyle(
                  fontSize: 12,
                  color: cs.onSurface.withValues(alpha: 0.7),
                ),
              ),
              const SizedBox(height: 12),
              // Quick-fill presets for common providers
              Wrap(
                spacing: 6,
                children: [
                  _providerChip(
                      'Anthropic',
                      'https://api.anthropic.com/v1/messages',
                      'claude-sonnet-4-20250514'),
                  _providerChip(
                      'Mistral',
                      'https://api.mistral.ai/v1/chat/completions',
                      'mistral-small-latest'),
                  _providerChip(
                      'Scaleway',
                      'https://api.scaleway.ai/v1/chat/completions',
                      'llama-3.1-8b-instruct'),
                  _providerChip(
                      'OpenAI',
                      'https://api.openai.com/v1/chat/completions',
                      'gpt-4o-mini'),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _urlCtl,
                decoration: const InputDecoration(
                  labelText: 'API URL',
                  hintText: 'https://api.anthropic.com/v1/messages',
                  isDense: true,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _keyCtl,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: t.assistApiKey,
                  hintText: 'sk-ant-...',
                  isDense: true,
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _modelCtl,
                decoration: InputDecoration(
                  labelText: t.assistModel,
                  hintText: 'claude-sonnet-4-20250514',
                  isDense: true,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: _clear,
                    child: Text(t.sudokuClearCell),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: _save,
                    child: Text(t.storeButton),
                  ),
                ],
              ),
            ],
          ),
        ),
    ]);
  }
}
