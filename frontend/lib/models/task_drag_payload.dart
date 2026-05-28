import 'task.dart';

enum TaskDragSource {
  today,
  queue,
}

class TaskDragPayload {
  const TaskDragPayload({
    required this.task,
    required this.source,
    required this.sourceIndex,
  });

  final Task task;
  final TaskDragSource source;
  final int sourceIndex;
}
