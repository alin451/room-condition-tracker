import 'package:classroom_monitor/config/constants.dart';
import 'package:classroom_monitor/widgets/metric_card.dart';
import 'package:classroom_monitor/widgets/status_light.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('MetricCard shows the value, unit and status', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: MetricCard(
          icon: Icons.volume_up,
          label: 'Sound',
          value: '55.0',
          unit: 'dB',
          level: Level.green,
        ),
      ),
    ));
    expect(find.text('Sound'), findsOneWidget);
    expect(find.text('55.0'), findsOneWidget);
    expect(find.text('dB'), findsOneWidget);
    expect(find.text('Safe'), findsOneWidget);
  });

  testWidgets('StatusLight draws three lamps', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: StatusLight(active: Level.red)),
    ));
    expect(find.byType(AnimatedContainer), findsNWidgets(3));
  });
}