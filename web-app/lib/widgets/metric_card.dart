import 'package:flutter/material.dart';
import '../config/constants.dart';

class MetricCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final String unit;
  final Level? level;

  const MetricCard({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    required this.unit,
    this.level,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      width: 240,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, color: theme.colorScheme.primary),
                  const SizedBox(width: 8),
                  Text(label, style: theme.textTheme.titleMedium),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(value, style: theme.textTheme.displaySmall),
                  const SizedBox(width: 6),
                  Text(unit, style: theme.textTheme.titleMedium),
                ],
              ),
              const SizedBox(height: 12),
              if (level != null)
                Chip(
                  label: Text(level!.label),
                  backgroundColor: level!.color.withValues(alpha: 0.18),
                  side: BorderSide(color: level!.color),
                  visualDensity: VisualDensity.compact,
                ),
            ],
          ),
        ),
      ),
    );
  }
}