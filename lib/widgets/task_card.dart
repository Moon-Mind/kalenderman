import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/task_item.dart';
import 'urgency_badge.dart';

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
    return Dismissible(
      key: Key(task.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        decoration: BoxDecoration(color: Colors.red, borderRadius: BorderRadius.circular(12)),
        child: const Icon(Icons.delete, color: Colors.white),
      ),
      onDismissed: (_) => onDelete(),
      child: GestureDetector(
        onLongPress: onEdit,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
          decoration: BoxDecoration(
            color: task.isDone
                ? (Theme.of(context).brightness == Brightness.light ? Colors.grey[100] : Colors.grey[900])
                : (Theme.of(context).brightness == Brightness.light ? Colors.white : Colors.black),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Theme.of(context).brightness == Brightness.light ? Colors.grey[300]! : Colors.grey[800]!),
          ),
          child: CheckboxListTile(
            title: Text(
              task.title,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 15,
                decoration: task.isDone ? TextDecoration.lineThrough : null,
                color: task.isDone ? Colors.grey : null,
              ),
            ),
            subtitle: Text(
              "Fällig: ${DateFormat('EEE, d. MMM', 'de_DE').format(task.dueDate)}",
              style: TextStyle(color: Colors.grey[600], fontSize: 12),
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
