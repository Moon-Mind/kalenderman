import 'package:material_ui/material_ui.dart';

class CalendarModel {
  final String id;
  final String name;
  final String? accountName;
  final String? accountType;
  final Color color;
  final bool isPrimary;
  final bool isEnabled;
  final CalendarSource source;

  const CalendarModel({
    required this.id,
    required this.name,
    this.accountName,
    this.accountType,
    this.color = Colors.blue,
    this.isPrimary = false,
    this.isEnabled = true,
    this.source = CalendarSource.device,
  });

  CalendarModel copyWith({
    String? id,
    String? name,
    String? accountName,
    String? accountType,
    Color? color,
    bool? isPrimary,
    bool? isEnabled,
    CalendarSource? source,
  }) {
    return CalendarModel(
      id: id ?? this.id,
      name: name ?? this.name,
      accountName: accountName ?? this.accountName,
      accountType: accountType ?? this.accountType,
      color: color ?? this.color,
      isPrimary: isPrimary ?? this.isPrimary,
      isEnabled: isEnabled ?? this.isEnabled,
      source: source ?? this.source,
    );
  }
}

enum CalendarSource {
  device,
  caldav,
  icloud,
  icsSubscription,
  local,
  birthdays,
}
