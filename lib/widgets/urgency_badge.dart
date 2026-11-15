import 'package:material_ui/material_ui.dart';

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
    final normalizedDaysLeft = daysLeft < 0 ? 0 : daysLeft;

    Color urgencyColor;
    if (isEvent && accentColor != null) {
      urgencyColor = accentColor!;
    } else if (normalizedDaysLeft == 0) {
      urgencyColor = Colors.redAccent;
    } else if (normalizedDaysLeft <= 3) {
      urgencyColor = Colors.orangeAccent;
    } else {
      urgencyColor = Colors.grey;
    }

    final displayText = normalizedDaysLeft == 0
        ? 'HEUTE'
        : (normalizedDaysLeft == 1 ? 'MORGEN' : '$normalizedDaysLeft');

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
            displayText,
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: (normalizedDaysLeft == 0 || normalizedDaysLeft == 1) ? 10 : 18,
            ),
          ),
          if (normalizedDaysLeft > 1)
            const Text(
              'TAGE',
              style: TextStyle(
                  color: Colors.white, fontSize: 8, fontWeight: FontWeight.bold),
            ),
        ],
      ),
    );
  }
}
