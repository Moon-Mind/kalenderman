import 'package:flutter/material.dart';

class UrgencyBadge extends StatelessWidget {
  final DateTime date;
  final bool isEvent;
  final bool isDone;
  final Color? accentColor;

  const UrgencyBadge({
    super.key,
    required this.date,
    this.isEvent = false,
    this.isDone = false,
    this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final targetDay = DateTime(date.year, date.month, date.day);
    final daysLeft = targetDay.difference(today).inDays;

    Color urgencyColor;
    if (isDone || daysLeft < 0) {
      urgencyColor = Colors.grey;
    } else if (isEvent && accentColor != null) {
      urgencyColor = accentColor!;
    } else if (daysLeft == 0) {
      urgencyColor = Colors.redAccent;
    } else if (daysLeft <= 3) {
      urgencyColor = Colors.orangeAccent;
    } else {
      urgencyColor = isEvent ? Colors.grey : Colors.grey;
    }

    return Container(
      width: 50,
      height: 50,
      decoration: BoxDecoration(
        color: urgencyColor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            daysLeft < 0
                ? "✓"
                : (daysLeft == 0
                    ? "HEUTE"
                    : (daysLeft == 1 ? "MORGEN" : "$daysLeft")),
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: (daysLeft == 0 || daysLeft == 1) ? 10 : 18,
            ),
          ),
          if (daysLeft > 1)
            const Text(
              "TAGE",
              style: TextStyle(
                  color: Colors.white, fontSize: 8, fontWeight: FontWeight.bold),
            ),
        ],
      ),
    );
  }
}
