import 'package:cloud_firestore/cloud_firestore.dart';

class Biometrics {
  final String id;
  final DateTime date;
  final double weight; // kg
  final double? bodyFatPct; // %
  final int? visceralFatLevel; // 1-12
  final double bmr;
  final double tdee;
  final double activityFactor;
  final double? skeletalMuscleMass; // kg (SMM)
  final int? inBodyScore; // Điểm InBody (VD: 78/100)
  final String? inBodyImageUrl;

  Biometrics({
    required this.id,
    required this.date,
    required this.weight,
    this.bodyFatPct,
    this.visceralFatLevel,
    required this.bmr,
    required this.tdee,
    this.activityFactor = 1.55,
    this.skeletalMuscleMass,
    this.inBodyScore,
    this.inBodyImageUrl,
  });

  Map<String, dynamic> toMap() {
    return {
      'date': Timestamp.fromDate(date),
      'weight': weight,
      'bodyFatPct': bodyFatPct,
      'visceralFatLevel': visceralFatLevel,
      'bmr': bmr,
      'tdee': tdee,
      'activityFactor': activityFactor,
      'skeletalMuscleMass': skeletalMuscleMass,
      'inBodyScore': inBodyScore,
    };
  }

  factory Biometrics.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return Biometrics(
      id: doc.id,
      date: (data['date'] as Timestamp?)?.toDate() ?? DateTime.now(),
      weight: (data['weight'] as num?)?.toDouble() ?? 0.0,
      bodyFatPct: (data['bodyFatPct'] as num?)?.toDouble(),
      visceralFatLevel: (data['visceralFatLevel'] as num?)?.toInt(),
      bmr: (data['bmr'] as num?)?.toDouble() ?? 0.0,
      tdee: (data['tdee'] as num?)?.toDouble() ?? 0.0,
      activityFactor: (data['activityFactor'] as num?)?.toDouble() ?? 1.55,
      skeletalMuscleMass: (data['skeletalMuscleMass'] as num?)?.toDouble(),
      inBodyScore: (data['inBodyScore'] as num?)?.toInt(),
      inBodyImageUrl: data['inBodyImageUrl'],
    );
  }

  Biometrics copyWith({
    String? id,
    DateTime? date,
    double? weight,
    double? bodyFatPct,
    int? visceralFatLevel,
    double? bmr,
    double? tdee,
    double? activityFactor,
    double? skeletalMuscleMass,
    int? inBodyScore,
    String? inBodyImageUrl,
  }) {
    return Biometrics(
      id: id ?? this.id,
      date: date ?? this.date,
      weight: weight ?? this.weight,
      bodyFatPct: bodyFatPct ?? this.bodyFatPct,
      visceralFatLevel: visceralFatLevel ?? this.visceralFatLevel,
      bmr: bmr ?? this.bmr,
      tdee: tdee ?? this.tdee,
      activityFactor: activityFactor ?? this.activityFactor,
      skeletalMuscleMass: skeletalMuscleMass ?? this.skeletalMuscleMass,
      inBodyScore: inBodyScore ?? this.inBodyScore,
      inBodyImageUrl: inBodyImageUrl ?? this.inBodyImageUrl,
    );
  }
}
