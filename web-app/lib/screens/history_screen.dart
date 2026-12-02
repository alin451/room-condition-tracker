import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../config/constants.dart';
import '../config/units.dart';
import '../models/alert_event.dart';
import '../models/csv_export.dart';
import '../models/parse_utils.dart';
import '../models/reading.dart';
import '../services/app_settings.dart';
import '../services/firestore_service.dart';
import '../widgets/alert_log.dart';
import '../widgets/metric_charts.dart';

enum _Preset {
  lastHour('Last hour'),
  today('Today'),
  yesterday('Yesterday'),
  last7Days('Last 7 days'),
  custom('Custom');

  const _Preset(this.label);
  final String label;
}

/// Readings for any date and time range: summary, alerts, charts and CSV.
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  /// The last range and its result, kept while the app is open so switching
  /// tabs does not load (and pay for) the same readings again.
  static ({
    _Preset preset,
    DateTime from,
    DateTime? to,
    Future<List<Reading>> result,
  })? _saved;

  _Preset _preset = _Preset.lastHour;
  late DateTime _from;

  /// End of the range, or null for "up to now".
  DateTime? _to;
  late Future<List<Reading>> _future;

  @override
  void initState() {
    super.initState();
    final saved = _saved;
    if (saved != null) {
      _preset = saved.preset;
      _from = saved.from;
      _to = saved.to;
      _future = saved.result;
      return;
    }
    final range = _rangeFor(_preset, DateTime.now());
    _from = range.$1;
    _to = range.$2;
    _future = _load();
  }

  Future<List<Reading>> _load() {
    final result = FirestoreService.instance.history(from: _from, to: _to);
    _saved = (preset: _preset, from: _from, to: _to, result: result);
    return result;
  }

  /// Start and end of a preset. The end is null when the range runs to now.
  static (DateTime, DateTime?) _rangeFor(_Preset p, DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    switch (p) {
      case _Preset.lastHour:
        return (now.subtract(const Duration(hours: 1)), null);
      case _Preset.today:
        return (today, null);
      case _Preset.yesterday:
        return (DateTime(now.year, now.month, now.day - 1), today);
      case _Preset.last7Days:
        return (DateTime(now.year, now.month, now.day - 6), null);
      case _Preset.custom:
        return (today, null);
    }
  }

  void _applyPreset(_Preset p) {
    final range = _rangeFor(p, DateTime.now());
    setState(() {
      _preset = p;
      _from = range.$1;
      _to = range.$2;
      _future = _load();
    });
  }

  void _reload() {
    if (_preset != _Preset.custom) {
      // Moves "Last hour", "Today", etc. up to the current time.
      _applyPreset(_preset);
      return;
    }
    setState(() => _future = _load());
  }

  Future<DateTime?> _pickDateTime(DateTime initial) async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: initial.isAfter(now) ? now : initial,
      firstDate: DateTime(2025),
      lastDate: now,
    );
    if (date == null || !mounted) return null;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (time == null) return null;
    return DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }

  Future<void> _pickFrom() async {
    final picked = await _pickDateTime(_from);
    if (picked == null || !mounted) return;
    setState(() {
      _preset = _Preset.custom;
      _from = picked;
      final end = _to;
      if (end != null && !end.isAfter(picked)) _to = null;
      _future = _load();
    });
  }

  Future<void> _pickTo() async {
    final picked = await _pickDateTime(_to ?? DateTime.now());
    if (picked == null || !mounted) return;
    if (!picked.isAfter(_from)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('The end has to be after the start.')));
      return;
    }
    setState(() {
      _preset = _Preset.custom;
      _to = picked;
      _future = _load();
    });
  }

  Future<void> _copyCsv(List<Reading> readings) async {
    final messenger = ScaffoldMessenger.of(context);
    await Clipboard.setData(ClipboardData(text: readingsToCsv(readings)));
    messenger.showSnackBar(const SnackBar(
        content: Text('Readings copied. Paste them into Excel or Sheets.')));
  }

  static String _errorText(Object? e) {
    final text = e.toString();
    if (text.contains('permission-denied')) {
      return 'Readings are not public yet. Publish the Firestore rules '
          '(app/firestore.rules), then reload this page.';
    }
    return 'Could not load readings: $text';
  }

  @override
  Widget build(BuildContext context) {
    final settings = AppSettings.instance;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 900),
        child: FutureBuilder<List<Reading>>(
          future: _future,
          builder: (context, snap) => ListenableBuilder(
            listenable:
                Listenable.merge([settings.thresholds, settings.celsius]),
            builder: (context, _) => _page(context, snap,
                settings.thresholds.value, settings.celsius.value),
          ),
        ),
      ),
    );
  }

  Widget _page(BuildContext context, AsyncSnapshot<List<Reading>> snap,
      ThresholdConfig cfg, bool celsius) {
    final loading = snap.connectionState != ConnectionState.done;
    final readings = (loading || snap.hasError)
        ? const <Reading>[]
        : (snap.data ?? const <Reading>[]);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _controls(context, readings, loading),
        const SizedBox(height: 16),
        if (loading)
          const Padding(
            padding: EdgeInsets.all(32),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (snap.hasError)
          _note(_errorText(snap.error))
        else if (readings.isEmpty)
          _note('No readings in this time range.')
        else ...[
          _SummaryCard(readings: readings, config: cfg, celsius: celsius),
          const SizedBox(height: 16),
          AlertLog(
            events: alertsFromReadings(readings, cfg),
            config: cfg,
            celsius: celsius,
          ),
          const SizedBox(height: 16),
          MetricCharts(readings: readings, config: cfg, celsius: celsius),
        ],
      ],
    );
  }

  Widget _note(String text) => Padding(
        padding: const EdgeInsets.all(32),
        child: Center(child: Text(text, textAlign: TextAlign.center)),
      );

  Widget _controls(BuildContext context, List<Reading> readings, bool loading) {
    final theme = Theme.of(context);
    final end = _to;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final p in _Preset.values)
                  if (p != _Preset.custom)
                    ChoiceChip(
                      label: Text(p.label),
                      selected: _preset == p,
                      onSelected: (_) => _applyPreset(p),
                    ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                OutlinedButton.icon(
                  onPressed: _pickFrom,
                  icon: const Icon(Icons.event),
                  label: Text('From ${formatDateTime(_from)}'),
                ),
                OutlinedButton.icon(
                  onPressed: _pickTo,
                  icon: const Icon(Icons.event),
                  label: Text(
                      end == null ? 'To now' : 'To ${formatDateTime(end)}'),
                ),
                IconButton(
                  tooltip: 'Reload',
                  icon: const Icon(Icons.refresh),
                  onPressed: loading ? null : _reload,
                ),
                IconButton(
                  tooltip: 'Copy these readings as CSV',
                  icon: const Icon(Icons.copy_all),
                  onPressed:
                      readings.isEmpty ? null : () => _copyCsv(readings),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Pick a preset, or set your own start and end date and time. '
              'Press reload to pull in newer readings.',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

/// Averages and worst level for the readings in the chosen range.
class _SummaryCard extends StatelessWidget {
  final List<Reading> readings; // oldest first, never empty
  final ThresholdConfig config;
  final bool celsius;

  const _SummaryCard({
    required this.readings,
    required this.config,
    required this.celsius,
  });

  static double? _average(Iterable<double?> values) {
    var sum = 0.0;
    var count = 0;
    for (final v in values) {
      if (v == null) continue;
      sum += v;
      count++;
    }
    return count == 0 ? null : sum / count;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final first = readings.first.time;
    final last = readings.last.time;
    final sound = _average(readings.map((r) => r.sound));
    final light = _average(readings.map((r) => r.light));
    final temp = _average(readings.map((r) => r.temp));
    final humidity = _average(readings.map((r) => r.humidity));
    final levels =
        readings.map((r) => r.overallFor(config)).whereType<Level>();
    final worst = levels.isEmpty ? null : worstLevel(levels);
    final capped = readings.length >= kHistoryMaxReadings;

    final rows = <String>[
      if (first != null && last != null)
        '${formatDateTime(first)} to ${formatDateTime(last)} '
            '(${formatDuration(last.difference(first))})',
      'Readings: ${readings.length}',
      if (sound != null) 'Average sound: ${sound.toStringAsFixed(1)} dB',
      if (light != null) 'Average light: ${light.toStringAsFixed(0)} lux',
      if (temp != null)
        'Average temperature: '
            '${tempForDisplay(temp, celsius).toStringAsFixed(1)} '
            '${tempUnit(celsius)}',
      if (humidity != null)
        'Average humidity: ${humidity.toStringAsFixed(0)} %',
    ];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 18,
              height: 18,
              margin: const EdgeInsets.only(top: 3, right: 12),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: worst?.color ?? Colors.grey,
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    worst == null ? 'Summary' : 'Worst level: ${worst.label}',
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 6),
                  for (final line in rows) Text(line),
                  if (capped) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Only the newest $kHistoryMaxReadings readings in this '
                      'range are shown. Pick a shorter range to see the rest.',
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: theme.colorScheme.error),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
