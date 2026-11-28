import 'workout_set.dart';

class WorkoutExercise {
  final String exerciseId;
  final String exerciseName;
  final String primaryMuscle; // "Chân" | "Ngực" | "Lưng" | "Vai" | "Tay" | "Bụng"
  final String? supersetGroup; // null hoặc "SS1", "SS2"
  final int orderIndex;
  final List<WorkoutSet> sets;

  WorkoutExercise({
    required this.exerciseId,
    required this.exerciseName,
    required this.primaryMuscle,
    this.supersetGroup,
    this.orderIndex = 0,
    required this.sets,
  });

  /// Tính tổng volume của bài tập này
  double get totalVolume => sets.fold(0.0, (acc, s) => acc + s.volume);

  /// Đếm số set đã hoàn thành
  int get completedSetsCount => sets.where((s) => s.isCompleted).length;

  Map<String, dynamic> toMap() {
    return {
      'exerciseId': exerciseId,
      'exerciseName': exerciseName,
      'primaryMuscle': primaryMuscle,
      'supersetGroup': supersetGroup,
      'orderIndex': orderIndex,
      'sets': sets.map((s) => s.toMap()).toList(),
    };
  }

  factory WorkoutExercise.fromMap(Map<String, dynamic> map) {
    final rawSets = (map['sets'] as List<dynamic>?) ?? [];
    return WorkoutExercise(
      exerciseId: map['exerciseId'] ?? '',
      exerciseName: map['exerciseName'] ?? '',
      primaryMuscle: map['primaryMuscle'] ?? 'Toàn thân',
      supersetGroup: map['supersetGroup'],
      orderIndex: (map['orderIndex'] as num?)?.toInt() ?? 0,
      sets: rawSets.map((s) => WorkoutSet.fromMap(s as Map<String, dynamic>)).toList(),
    );
  }
}
