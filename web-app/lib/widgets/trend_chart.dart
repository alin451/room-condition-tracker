import 'dart:math' as math;
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import '../config/constants.dart';
import '../models/parse_utils.dart';

HorizontalLine thresholdLine(double y, Level level) => HorizontalLine(
      y: y,
      color: level.color,
      strokeWidth: 1,
      dashArray: [6, 4],
    );

class ChartRange {
  final double min;
  final double max;
  const ChartRange(this.min, this.max);
}

/// Picks y-axis limits that always include every data point and every
/// threshold line, with a little padding, so nothing is cut off.
ChartRange chartRange(List<FlSpot> spots, List<double> refs) {
  final all = <double>[...spots.map((s) => s.y), ...refs];
  if (all.isEmpty) return const ChartRange(0, 1);
  var lo = all.reduce(math.min);
  var hi = all.reduce(math.max);
  final pad = hi == lo ? 1.0 : (hi - lo) * 0.08;
  lo -= pad;
  hi += pad;
  return ChartRange(lo.floorToDouble(), hi.ceilToDouble());
}

class TrendChart extends StatelessWidget {
  final String title;
  final String unit;

  /// x = minutes since [start], y = the value.
  final List<FlSpot> spots;

  /// Time of the first reading; used to label the time axis.
  final DateTime? start;
  final Color color;
  final double minY;
  final double maxY;
  final List<HorizontalLine> lines;

  const TrendChart({
    super.key,
    required this.title,
    required this.unit,
    required this.spots,
    required this.color,
    required this.minY,
    required this.maxY,
    this.start,
    this.lines = const [],
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = start;
    final span = spots.length < 2 ? 0.0 : spots.last.x - spots.first.x;
    // Add the date when a chart covers more than about a day, and seconds
    // when it covers only a few minutes.
    final withDate = span > 20 * 60;
    final withSeconds = span < 4;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 24, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('$title ($unit)', style: theme.textTheme.titleMedium),
            const SizedBox(height: 16),
            SizedBox(
              height: 200,
              child: spots.isEmpty
                  ? Center(
                      child: Text('Waiting for readings...',
                          style: theme.textTheme.bodyMedium),
                    )
                  : LineChart(
                      LineChartData(
                        minY: minY,
                        maxY: maxY,
                        gridData:
                            FlGridData(show: true, drawVerticalLine: false),
                        borderData: FlBorderData(show: false),
                        titlesData: FlTitlesData(
                          topTitles: AxisTitles(
                              sideTitles: SideTitles(showTitles: false)),
                          rightTitles: AxisTitles(
                              sideTitles: SideTitles(showTitles: false)),
                          bottomTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: s != null && span > 0,
                              reservedSize: 28,
                              interval: span > 0 ? span / 4 : null,
                              getTitlesWidget: (value, meta) {
                                if (s == null ||
                                    value == meta.min ||
                                    value == meta.max) {
                                  return const SizedBox.shrink();
                                }
                                final t = s.add(Duration(
                                    milliseconds: (value * 60000).round()));
                                final clock =
                                    formatClock(t, seconds: withSeconds);
                                return Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: Text(
                                    withDate
                                        ? '${t.month}/${t.day} $clock'
                                        : clock,
                                    style: theme.textTheme.labelSmall,
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                        extraLinesData: ExtraLinesData(horizontalLines: lines),
                        lineBarsData: [
                          LineChartBarData(
                            spots: spots,
                            isCurved: true,
                            color: color,
                            barWidth: 2.5,
                            dotData: FlDotData(show: false),
                            belowBarData: BarAreaData(
                              show: true,
                              color: color.withValues(alpha: 0.12),
                            ),
                          ),
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
