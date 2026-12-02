import 'package:flutter/material.dart';
import '../config/constants.dart';
import '../models/alert_event.dart';
import '../models/parse_utils.dart';

/// Lists the alerts found in a set of readings (newest first).
class AlertLog extends StatelessWidget {
  final List<AlertEvent> events; // oldest first
  final ThresholdConfig config;
  final bool celsius;
  final int maxShown;
  final String emptyText;

  const AlertLog({
    super.key,
    required this.events,
    required this.config,
    required this.celsius,
    this.maxShown = 20,
    this.emptyText = 'No alerts in this time range.',
  });

  /// "9:05:30 PM", with the date in front when it was not today.
  String _time(DateTime? t) {
    if (t == null) return '';
    final l = t.toLocal();
    final now = DateTime.now();
    final today =
        l.year == now.year && l.month == now.month && l.day == now.day;
    final clock = formatClock(l, seconds: true);
    return today ? clock : '${l.month}/${l.day} $clock';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final newestFirst = events.reversed.toList();
    final shown = newestFirst.take(maxShown).toList();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              events.isEmpty ? 'Alerts' : 'Alerts (${events.length})',
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            if (events.isEmpty)
              Row(
                children: [
                  Icon(Icons.check_circle, color: Level.green.color),
                  const SizedBox(width: 8),
                  Expanded(child: Text(emptyText)),
                ],
              )
            else ...[
              for (final e in shown)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.warning_amber_rounded,
                      color: Level.red.color),
                  title: Text(e.summary(config, celsius)),
                  trailing:
                      Text(_time(e.time), style: theme.textTheme.bodySmall),
                ),
              if (newestFirst.length > shown.length)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    '+ ${newestFirst.length - shown.length} earlier alerts',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
