import 'package:cloud_firestore/cloud_firestore.dart';
import 'workout_exercise.dart';

enum SessionStatus {
  pending,
  inProgress,
  completed;

  String get value {
    switch (this) {
      case SessionStatus.pending:
        return 'pending';
      case SessionStatus.inProgress:
        return 'in_progress';
      case SessionStatus.completed:
        return 'completed';
    }
  }

  static SessionStatus fromString(String val) {
    switch (val) {
      case 'in_progress':
        return SessionStatus.inProgress;
      case 'completed':
        return SessionStatus.completed;
      default:
        return SessionStatus.pending;
    }
  }
}

class WorkoutSession {
  final String id;
  final int weekNumber; // 1..8
  final int sessionNumber; // 1..3
  final String dayOfWeek; // "T2", "T4", "T6"
  SessionStatus status;
  double totalVolumeKg;
  Map<String, int> muscleVolumeCount; // VD: {"Chân": 7, "Ngực": 8}
  String coachNotes;
  DateTime? startTime;
  DateTime? endTime;
  int durationSeconds;
  final List<WorkoutExercise> exercises;

  WorkoutSession({
    required this.id,
    required this.weekNumber,
    required this.sessionNumber,
    required this.dayOfWeek,
    this.status = SessionStatus.pending,
    this.totalVolumeKg = 0.0,
    this.muscleVolumeCount = const {},
    this.coachNotes = '',
    this.startTime,
    this.endTime,
    this.durationSeconds = 0,
    required this.exercises,
  });

  /// Tổng số sets đã hoàn thành trong toàn bộ buổi tập
  int get completedSetsCount => exercises.fold(0, (acc, e) => acc + e.completedSetsCount);

  /// Tổng số sets được lên lịch trong buổi tập
  int get totalSetsCount => exercises.fold(0, (acc, e) => acc + e.sets.length);

  WorkoutSession copyWith({
    String? id,
    int? weekNumber,
    int? sessionNumber,
    String? dayOfWeek,
    SessionStatus? status,
    double? totalVolumeKg,
    Map<String, int>? muscleVolumeCount,
    String? coachNotes,
    DateTime? startTime,
    DateTime? endTime,
    int? durationSeconds,
    List<WorkoutExercise>? exercises,
  }) {
    return WorkoutSession(
      id: id ?? this.id,
      weekNumber: weekNumber ?? this.weekNumber,
      sessionNumber: sessionNumber ?? this.sessionNumber,
      dayOfWeek: dayOfWeek ?? this.dayOfWeek,
      status: status ?? this.status,
      totalVolumeKg: totalVolumeKg ?? this.totalVolumeKg,
      muscleVolumeCount: muscleVolumeCount ?? this.muscleVolumeCount,
      coachNotes: coachNotes ?? this.coachNotes,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      durationSeconds: durationSeconds ?? this.durationSeconds,
      exercises: exercises ?? this.exercises,
    );
  }

  /// Tự động cập nhật tổng volume và đếm volume theo nhóm cơ
  void recalculateVolume() {
    double vol = 0.0;
    final Map<String, int> counts = {};

    for (final ex in exercises) {
      vol += ex.totalVolume;
      final completed = ex.completedSetsCount;
      if (completed > 0) {
        counts[ex.primaryMuscle] = (counts[ex.primaryMuscle] ?? 0) + completed;
      }
    }

    totalVolumeKg = vol;
    muscleVolumeCount = counts;
  }

  Map<String, dynamic> toMap() {
    return {
      'weekNumber': weekNumber,
      'sessionNumber': sessionNumber,
      'dayOfWeek': dayOfWeek,
      'status': status.value,
      'totalVolumeKg': totalVolumeKg,
      'muscleVolumeCount': muscleVolumeCount,
      'coachNotes': coachNotes,
      'startTime': startTime != null ? Timestamp.fromDate(startTime!) : null,
      'endTime': endTime != null ? Timestamp.fromDate(endTime!) : null,
      'durationSeconds': durationSeconds,
      'exercises': exercises.map((e) => e.toMap()).toList(),
    };
  }

  factory WorkoutSession.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    final rawExercises = (data['exercises'] as List<dynamic>?) ?? [];
    final rawCounts = (data['muscleVolumeCount'] as Map<String, dynamic>?) ?? {};

    return WorkoutSession(
      id: doc.id,
      weekNumber: (data['weekNumber'] as num?)?.toInt() ?? 1,
      sessionNumber: (data['sessionNumber'] as num?)?.toInt() ?? 1,
      dayOfWeek: data['dayOfWeek'] ?? 'T2',
      status: SessionStatus.fromString(data['status'] ?? 'pending'),
      totalVolumeKg: (data['totalVolumeKg'] as num?)?.toDouble() ?? 0.0,
      muscleVolumeCount: rawCounts.map((k, v) => MapEntry(k, (v as num).toInt())),
      coachNotes: data['coachNotes'] ?? '',
      startTime: (data['startTime'] as Timestamp?)?.toDate(),
      endTime: (data['endTime'] as Timestamp?)?.toDate(),
      durationSeconds: (data['durationSeconds'] as num?)?.toInt() ?? 0,
      exercises: rawExercises.map((e) => WorkoutExercise.fromMap(e as Map<String, dynamic>)).toList(),
    );
  }
}
