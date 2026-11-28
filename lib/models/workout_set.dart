class WorkoutSet {
  final int setNumber;
  double weightKg;
  int reps;
  String rpe; // "@6", "@7", "@8", "@9", "@10", "AMRAP", "BW"
  bool isCompleted;
  final double? previousWeight;
  final int? previousReps;

  WorkoutSet({
    required this.setNumber,
    required this.weightKg,
    required this.reps,
    this.rpe = '@8',
    this.isCompleted = false,
    this.previousWeight,
    this.previousReps,
  });

  /// Tính volume của set này (kg)
  double get volume => isCompleted ? weightKg * reps : 0.0;

  Map<String, dynamic> toMap() {
    return {
      'setNumber': setNumber,
      'weightKg': weightKg,
      'reps': reps,
      'rpe': rpe,
      'isCompleted': isCompleted,
      'previousWeight': previousWeight,
      'previousReps': previousReps,
    };
  }

  factory WorkoutSet.fromMap(Map<String, dynamic> map) {
    return WorkoutSet(
      setNumber: (map['setNumber'] as num?)?.toInt() ?? 1,
      weightKg: (map['weightKg'] as num?)?.toDouble() ?? 0.0,
      reps: (map['reps'] as num?)?.toInt() ?? 0,
      rpe: map['rpe'] ?? '@8',
      isCompleted: map['isCompleted'] ?? false,
      previousWeight: (map['previousWeight'] as num?)?.toDouble(),
      previousReps: (map['previousReps'] as num?)?.toInt(),
    );
  }

  WorkoutSet copyWith({
    int? setNumber,
    double? weightKg,
    int? reps,
    String? rpe,
    bool? isCompleted,
    double? previousWeight,
    int? previousReps,
  }) {
    return WorkoutSet(
      setNumber: setNumber ?? this.setNumber,
      weightKg: weightKg ?? this.weightKg,
      reps: reps ?? this.reps,
      rpe: rpe ?? this.rpe,
      isCompleted: isCompleted ?? this.isCompleted,
      previousWeight: previousWeight ?? this.previousWeight,
      previousReps: previousReps ?? this.previousReps,
    );
  }
}
