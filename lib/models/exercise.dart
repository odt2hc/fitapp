import 'package:cloud_firestore/cloud_firestore.dart';

class Exercise {
  final String id;
  final String name;
  final String? vietnameseName;
  final String primaryMuscle; // "Chân" | "Ngực" | "Lưng" | "Vai" | "Tay" | "Bụng"
  final List<String> secondaryMuscles;
  final String equipment; // "Barbell", "Dumbbell", "Machine", "Cable"...
  final String category; // "Compound", "Isolation", "Unilateral", "Core"

  Exercise({
    required this.id,
    required this.name,
    this.vietnameseName,
    required this.primaryMuscle,
    this.secondaryMuscles = const [],
    required this.equipment,
    required this.category,
  });

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'vietnameseName': vietnameseName,
      'primaryMuscle': primaryMuscle,
      'secondaryMuscles': secondaryMuscles,
      'equipment': equipment,
      'category': category,
    };
  }

  factory Exercise.fromMap(Map<String, dynamic> map, {String? id}) {
    final rawSec = (map['secondaryMuscles'] as List<dynamic>?) ?? [];
    return Exercise(
      id: id ?? map['id'] ?? '',
      name: map['name'] ?? '',
      vietnameseName: map['vietnameseName'],
      primaryMuscle: map['primaryMuscle'] ?? 'Toàn thân',
      secondaryMuscles: rawSec.map((e) => e.toString()).toList(),
      equipment: map['equipment'] ?? 'Khác',
      category: map['category'] ?? 'Compound',
    );
  }

  factory Exercise.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return Exercise.fromMap(data, id: doc.id);
  }
}
