import 'package:flutter/material.dart';
import '../config/constants.dart';

class StatusLight extends StatelessWidget {
  final Level? active;
  const StatusLight({super.key, this.active});

  Widget _lamp(BuildContext context, Level level) {
    final on = active == level;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: on
            ? level.color
            : Theme.of(context).colorScheme.surfaceContainerHighest,
        boxShadow: on
            ? [
                BoxShadow(
                  color: level.color.withValues(alpha: 0.6),
                  blurRadius: 18,
                  spreadRadius: 1,
                ),
              ]
            : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _lamp(context, Level.red),
        const SizedBox(width: 12),
        _lamp(context, Level.yellow),
        const SizedBox(width: 12),
        _lamp(context, Level.green),
      ],
    );
  }
}