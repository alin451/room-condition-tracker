import 'dart:async';
import 'package:flutter/material.dart';
import '../config/constants.dart';
import '../config/units.dart';
import '../models/alert_event.dart';
import '../models/parse_utils.dart';
import '../models/reading.dart';
import '../services/app_settings.dart';
import '../services/firestore_service.dart';
import '../widgets/alert_log.dart';
import '../widgets/metric_card.dart';
import '../widgets/metric_charts.dart';
import '../widgets/status_light.dart';

class DashboardScreen extends StatefulWidget {
  /// Signed-in people can send a "Notify team" notice; visitors cannot.
  final bool signedIn;
  const DashboardScreen({super.key, this.signedIn = false});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  StreamSubscription<Reading?>? _liveSub;
  Timer? _tick;

  bool _waiting = true;
  Object? _error;
  Reading? _latest;

  /// Readings from the last [kRecentWindow], oldest first. Loaded once from
  /// sensorHistory, then kept up to date from live/current, so each new
  /// reading costs one Firestore read instead of two.
  final List<Reading> _recent = [];

  /// Kept while the app is open, so coming back to this tab only loads the
  /// readings saved since the last visit.
  static final List<Reading> _cache = [];

  @override
  void initState() {
    super.initState();
    _recent.addAll(_cache);
    _pruneRecent();
    _liveSub = FirestoreService.instance.liveStream().listen(
      (reading) {
        if (!mounted) return;
        setState(() {
          _waiting = false;
          _error = null;
          _latest = reading;
          if (reading != null) _addRecent(reading);
        });
      },
      onError: (Object e) {
        if (!mounted) return;
        setState(() {
          _waiting = false;
          _error = e;
        });
      },
    );
    _loadRecent();
    // Rebuild every few seconds so "not recording" and the chart window stay
    // current even when no new reading arrives.
    _tick = Timer.periodic(const Duration(seconds: 5), (_) {
      if (mounted) setState(_pruneRecent);
    });
  }

  @override
  void dispose() {
    _liveSub?.cancel();
    _tick?.cancel();
    _cache
      ..clear()
      ..addAll(_recent);
    super.dispose();
  }

  Future<void> _loadRecent() async {
    // Only ask Firestore for readings we do not already have.
    final windowStart = DateTime.now().subtract(kRecentWindow);
    final lastKnown = _recent.isEmpty ? null : _recent.last.time;
    final from = (lastKnown != null && lastKnown.isAfter(windowStart))
        ? lastKnown.add(const Duration(milliseconds: 1))
        : windowStart;
    try {
      final saved = await FirestoreService.instance.history(
        from: from,
        limit: kRecentMaxReadings,
      );
      if (!mounted) return;
      setState(() {
        final had = List<Reading>.of(_recent);
        _recent.clear();
        for (final r in had) {
          final t = r.time;
          if (t != null && t.isBefore(from)) _recent.add(r);
        }
        _recent.addAll(saved);
        // Live readings that arrived while we were loading.
        for (final r in had) {
          _addRecent(r);
        }
        _pruneRecent();
      });
    } catch (_) {
      // Not fatal: the charts just start from the live readings.
    }
  }

  /// Adds a reading to the chart data if it is newer than the last one.
  void _addRecent(Reading r) {
    final t = r.time;
    if (t == null) return;
    final lastTime = _recent.isEmpty ? null : _recent.last.time;
    if (lastTime != null && !t.isAfter(lastTime)) return;
    _recent.add(r);
  }

  void _pruneRecent() {
    final cutoff = DateTime.now().subtract(kRecentWindow);
    _recent.removeWhere((r) {
      final t = r.time;
      return t == null || t.isBefore(cutoff);
    });
  }

  static String _friendlyError(Object? e) {
    final text = e.toString();
    if (text.contains('permission-denied')) {
      return 'Readings are not public yet. Publish the Firestore rules '
          '(app/firestore.rules), then reload this page.';
    }
    return 'Could not load data: $text';
  }

  @override
  Widget build(BuildContext context) {
    final settings = AppSettings.instance;
    return ListenableBuilder(
      listenable: Listenable.merge([settings.thresholds, settings.celsius]),
      builder: (context, _) =>
          _body(context, settings.thresholds.value, settings.celsius.value),
    );
  }

  Widget _body(BuildContext context, ThresholdConfig cfg, bool celsius) {
    if (_error != null) return _message(_friendlyError(_error));
    if (_waiting) return const Center(child: CircularProgressIndicator());
    final latest = _latest;
    if (latest == null) {
      return _message('No readings yet. Press the start button on the board '
          'to begin recording.');
    }
    return _content(context, latest, cfg, celsius);
  }

  Widget _message(String text) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(text, textAlign: TextAlign.center),
        ),
      );

  Widget _content(
      BuildContext context, Reading r, ThresholdConfig cfg, bool celsius) {
    final theme = Theme.of(context);
    final t = r.time;
    final recording =
        t != null && DateTime.now().difference(t) <= kStaleAfter;
    final overall = r.overallFor(cfg);
    final alerts = recording ? currentAlerts(r, cfg) : const <AlertEvent>[];

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 900),
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            if (alerts.isNotEmpty) ...[
              _AlertBanner(
                alerts: alerts,
                config: cfg,
                celsius: celsius,
                canNotify: widget.signedIn,
              ),
              const SizedBox(height: 16),
            ],
            Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Wrap(
                  spacing: 32,
                  runSpacing: 20,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    StatusLight(active: recording ? overall : null),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(recording ? 'Recording' : 'Not recording',
                            style: theme.textTheme.headlineMedium),
                        const SizedBox(height: 4),
                        if (recording)
                          Text(overall?.label ?? 'Waiting for readings',
                              style: theme.textTheme.titleMedium
                                  ?.copyWith(color: overall?.color))
                        else
                          Text('The board is stopped or offline.',
                              style: theme.textTheme.titleMedium),
                        const SizedBox(height: 4),
                        Text(
                          t == null
                              ? "Waiting for the board's clock to sync"
                              : 'Last reading ${formatDateTime(t)}',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            Wrap(
              spacing: 16,
              runSpacing: 16,
              children: [
                MetricCard(
                  icon: Icons.volume_up,
                  label: 'Sound',
                  value: r.sound?.toStringAsFixed(1) ?? '--',
                  unit: 'dB',
                  level: r.sound == null ? null : cfg.sound(r.sound!),
                ),
                MetricCard(
                  icon: Icons.light_mode,
                  label: 'Light',
                  value: r.light?.toStringAsFixed(0) ?? '--',
                  unit: 'lux',
                  level: r.light == null ? null : cfg.light(r.light!),
                ),
                MetricCard(
                  icon: Icons.thermostat,
                  label: 'Temperature',
                  value: r.temp == null
                      ? '--'
                      : tempForDisplay(r.temp!, celsius).toStringAsFixed(1),
                  unit: tempUnit(celsius),
                  level: r.temp == null ? null : cfg.temp(r.temp!),
                ),
                MetricCard(
                  icon: Icons.water_drop,
                  label: 'Humidity',
                  value: r.humidity?.toStringAsFixed(1) ?? '--',
                  unit: '%',
                  level: r.humidity == null ? null : cfg.humidity(r.humidity!),
                ),
              ],
            ),
            const SizedBox(height: 24),
            _recentPanel(theme, cfg, celsius),
          ],
        ),
      ),
    );
  }

  /// Trend charts and alert log for the last [kRecentWindow].
  Widget _recentPanel(ThemeData theme, ThresholdConfig cfg, bool celsius) {
    final minutes = kRecentWindow.inMinutes;
    final readings = List<Reading>.of(_recent);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Last $minutes minutes', style: theme.textTheme.titleLarge),
        const SizedBox(height: 4),
        Text(
          readings.isEmpty
              ? 'No readings in the last $minutes minutes. Open History to '
                  'look at earlier dates and times.'
              : 'Updates with each new reading.',
          style: theme.textTheme.bodySmall,
        ),
        if (readings.isNotEmpty) ...[
          const SizedBox(height: 12),
          AlertLog(
            events: alertsFromReadings(readings, cfg),
            config: cfg,
            celsius: celsius,
            emptyText: 'No alerts in the last $minutes minutes.',
          ),
          const SizedBox(height: 16),
          MetricCharts(readings: readings, config: cfg, celsius: celsius),
        ],
      ],
    );
  }
}

/// Red box shown while a sensor is past its alert threshold (FR7).
class _AlertBanner extends StatelessWidget {
  final List<AlertEvent> alerts;
  final ThresholdConfig config;
  final bool celsius;
  final bool canNotify;

  const _AlertBanner({
    required this.alerts,
    required this.config,
    required this.celsius,
    required this.canNotify,
  });

  Future<void> _notify(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final text =
        'ALERT: ${alerts.map((a) => a.summary(config, celsius)).join('; ')}';
    try {
      await FirestoreService.instance.sendMessage(text: text, isAlert: true);
      messenger.showSnackBar(
          const SnackBar(content: Text('Team notified on the Team board.')));
    } catch (e) {
      messenger.showSnackBar(
          const SnackBar(content: Text('Could not send the notice.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final red = Level.red.color;
    return Card(
      color: red.withValues(alpha: 0.12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: red, width: 1.5),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.warning_amber_rounded, color: red, size: 32),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('ALERT: threshold exceeded',
                      style: theme.textTheme.titleMedium
                          ?.copyWith(color: red, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  for (final a in alerts) Text(a.summary(config, celsius)),
                  if (canNotify) ...[
                    const SizedBox(height: 12),
                    FilledButton.tonalIcon(
                      onPressed: () => _notify(context),
                      icon: const Icon(Icons.campaign),
                      label: const Text('Notify team'),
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
