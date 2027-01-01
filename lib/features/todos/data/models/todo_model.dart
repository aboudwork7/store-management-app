import 'package:equatable/equatable.dart';

class TodoModel extends Equatable {
  final String recordKey;
  final int? remoteId;
  final String userKey;
  final String title;
  final bool completed;

  static final RegExp _remoteKeyPattern = RegExp(
    r'^remote:[1-9]\d*$',
  );

  static final RegExp _localKeyPattern = RegExp(
    r'^local:[a-zA-Z0-9_-]+$',
  );

  TodoModel({
    required this.recordKey,
    required this.remoteId,
    required this.userKey,
    required String title,
    required this.completed,
  }) : title = title.trim() {
    if (remoteId != null) {
      if (remoteId! <= 0 ||
          recordKey != 'remote:$remoteId') {
        throw ArgumentError('Invalid remote todo key');
      }
    } else if (!_localKeyPattern.hasMatch(recordKey)) {
      throw ArgumentError('Invalid local todo key');
    }

    if (!_remoteKeyPattern.hasMatch(userKey) &&
        !_localKeyPattern.hasMatch(userKey)) {
      throw ArgumentError('Invalid user key');
    }

    if (this.title.isEmpty) {
      throw ArgumentError('Todo title cannot be empty');
    }
  }

  // Getters

  bool get isLocalOnly => remoteId == null;

  bool get isCompleted => completed;

  bool get isPending => !completed;

  int? get userId {
    if (!_remoteKeyPattern.hasMatch(userKey)) {
      return null;
    }

    return int.tryParse(
      userKey.substring('remote:'.length),
    );
  }

  // Create todo from API response.

  factory TodoModel.fromJson(
    Map<String, dynamic> json,
  ) {
    final id = json['id'];
    final userId = json['userId'];
    final title = json['todo'];
    final completed = json['completed'];

    if (id is! int ||
        id <= 0 ||
        userId is! int ||
        userId <= 0 ||
        title is! String ||
        title.trim().isEmpty ||
        completed is! bool) {
      throw const FormatException(
        'Invalid todo response',
      );
    }

    return TodoModel(
      recordKey: 'remote:$id',
      remoteId: id,
      userKey: 'remote:$userId',
      title: title,
      completed: completed,
    );
  }

  // Create todo from SQLite override.

  factory TodoModel.fromOverride({
    required String recordKey,
    required int? remoteId,
    required String userKey,
    required Map<String, dynamic> payload,
  }) {
    final title = payload['todo'];
    final completed = payload['completed'];

    if (title is! String ||
        title.trim().isEmpty ||
        completed is! bool) {
      throw const FormatException(
        'Invalid local todo payload',
      );
    }

    return TodoModel(
      recordKey: recordKey,
      remoteId: remoteId,
      userKey: userKey,
      title: title,
      completed: completed,
    );
  }

  // Convert todo to SQLite JSON payload.

  Map<String, dynamic> toPayload() {
    return {
      'todo': title,
      'completed': completed,
    };
  }

  // Update todo without changing its identity.

  TodoModel copyWith({
    String? userKey,
    String? title,
    bool? completed,
  }) {
    return TodoModel(
      recordKey: recordKey,
      remoteId: remoteId,
      userKey: userKey ?? this.userKey,
      title: title ?? this.title,
      completed: completed ?? this.completed,
    );
  }

  @override
  List<Object?> get props => [
        recordKey,
        remoteId,
        userKey,
        title,
        completed,
      ];
}