import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/task_item.dart';
import 'urgency_badge.dart';

bool _isInCurrentWeek(DateTime date) {
  final now = DateTime.now();
  final monday = now.subtract(Duration(days: now.weekday - 1));
  final sunday = monday.add(const Duration(days: 6));
  final target = DateTime(date.year, date.month, date.day);
  return !target.isBefore(monday) && !target.isAfter(sunday);
}

class TaskCard extends StatelessWidget {
  final TaskItem task;
  final ValueChanged<bool?> onToggleDone;
  final VoidCallback onDelete;
  final VoidCallback onEdit;

  const TaskCard({
    super.key,
    required this.task,
    required this.onToggleDone,
    required this.onDelete,
    required this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Dismissible(
      key: Key(task.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        decoration: BoxDecoration(color: cs.error, borderRadius: BorderRadius.circular(12)),
        child: const Icon(Icons.delete, color: Colors.white),
      ),
      onDismissed: (_) => onDelete(),
      child: GestureDetector(
        onLongPress: onEdit,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
          decoration: BoxDecoration(
            color: task.isDone ? cs.surfaceContainerLow : cs.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: cs.outlineVariant),
          ),
          child: CheckboxListTile(
            title: Text(
              task.title,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 15,
                decoration: task.isDone ? TextDecoration.lineThrough : null,
                color: task.isDone ? cs.onSurfaceVariant : cs.onSurface,
              ),
            ),
            subtitle: Text(
              () {
                final hasTime = task.dueDate.hour != 0 || task.dueDate.minute != 0;
                final timeStr = hasTime ? DateFormat('HH:mm', 'de_DE').format(task.dueDate) : '';
                final dayStr = _isInCurrentWeek(task.dueDate) && !hasTime
                    ? DateFormat('E', 'de_DE').format(task.dueDate)
                    : DateFormat('EEE, d. MMM', 'de_DE').format(task.dueDate);
                final dateStr = hasTime ? '$dayStr $timeStr' : dayStr;
                return 'Fällig: $dateStr';
              }(),
              style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
            ),
            secondary: UrgencyBadge(date: task.dueDate, isDone: task.isDone),
            value: task.isDone,
            onChanged: onToggleDone,
            controlAffinity: ListTileControlAffinity.trailing,
          ),
        ),
      ),
    );
  }
}
