class TaskItem {
  String id;
  String title;
  bool isDone;
  DateTime dueDate;

  TaskItem(this.title, {
    String? id,
    this.isDone = false,
    required this.dueDate,
  }) : id = id ?? DateTime.now().millisecondsSinceEpoch.toString();

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'isDone': isDone,
    'dueDate': dueDate.toIso8601String(),
  };

  factory TaskItem.fromJson(Map<String, dynamic> json) => TaskItem(
    json['title'],
    id: json['id'],
    isDone: json['isDone'],
    dueDate: DateTime.parse(json['dueDate']),
  );
}
