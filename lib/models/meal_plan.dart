import 'package:cloud_firestore/cloud_firestore.dart';

class MealItem {
  final String name; // "Sáng", "Trưa", "Trước tập", "Sau tập", "Tối"
  final String menu;
  final String? timeLabel;
  final String? category; // 'breakfast' | 'pre_workout' | 'post_workout' | 'lunch' | 'dinner' | 'snack'
  final bool isCompleted;

  const MealItem({
    required this.name,
    required this.menu,
    this.timeLabel,
    this.category,
    this.isCompleted = false,
  });

  MealItem copyWith({
    String? name,
    String? menu,
    String? timeLabel,
    String? category,
    bool? isCompleted,
  }) {
    return MealItem(
      name: name ?? this.name,
      menu: menu ?? this.menu,
      timeLabel: timeLabel ?? this.timeLabel,
      category: category ?? this.category,
      isCompleted: isCompleted ?? this.isCompleted,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'menu': menu,
      if (timeLabel != null) 'timeLabel': timeLabel,
      if (category != null) 'category': category,
      'isCompleted': isCompleted,
    };
  }

  factory MealItem.fromMap(Map<String, dynamic> map) {
    return MealItem(
      name: (map['name'] ?? '').toString(),
      menu: (map['menu'] ?? '').toString(),
      timeLabel: map['timeLabel'] as String?,
      category: map['category'] as String?,
      isCompleted: map['isCompleted'] == true,
    );
  }

  static String inferCategory(String name, String menu) {
    final lowerName = name.toLowerCase();
    final combined = '$lowerName ${menu.toLowerCase()}';

    if (lowerName.contains('chính') ||
        lowerName.contains('chinh') ||
        lowerName.contains('trưa') ||
        lowerName.contains('trua') ||
        lowerName.contains('lunch')) {
      return 'lunch';
    }
    if (lowerName.contains('trước tập') ||
        lowerName.contains('truoc tap') ||
        lowerName.contains('pre')) {
      return 'pre_workout';
    }
    if (lowerName.contains('sau tập') ||
        lowerName.contains('sau tap') ||
        lowerName.contains('post') ||
        combined.contains('whey sau') ||
        combined.contains('sau tập')) {
      return 'post_workout';
    }
    if (lowerName.contains('sáng') ||
        lowerName.contains('sang') ||
        lowerName.contains('breakfast')) {
      return 'breakfast';
    }
    if (lowerName.contains('snack') ||
        lowerName.contains('phụ') ||
        lowerName.contains('phu')) {
      return 'snack';
    }
    if (lowerName.contains('tối') ||
        lowerName.contains('toi') ||
        lowerName.contains('dinner')) {
      return 'dinner';
    }

    if (combined.contains('trước tập') || combined.contains('pre')) {
      return 'pre_workout';
    }
    if (combined.contains('sáng') || combined.contains('breakfast')) {
      return 'breakfast';
    }
    if (combined.contains('snack') || combined.contains('phụ')) {
      return 'snack';
    }
    if (combined.contains('tối') || combined.contains('dinner')) {
      return 'dinner';
    }
    return 'lunch';
  }
}

class MealPlan {
  final String id;
  final int targetKcal;
  final int carbsG;
  final int proteinG;
  final int fatG;
  final List<MealItem> meals;
  final String? goalNote;
  final int? planKcal;
  final int? planCarbsG;
  final int? planProteinG;
  final int? planFatG;
  final double? bmr;
  final double? tdee;
  final String? sourceSheetName;

  const MealPlan({
    required this.id,
    required this.targetKcal,
    required this.carbsG,
    required this.proteinG,
    required this.fatG,
    required this.meals,
    this.goalNote,
    this.planKcal,
    this.planCarbsG,
    this.planProteinG,
    this.planFatG,
    this.bmr,
    this.tdee,
    this.sourceSheetName,
  });

  MealPlan copyWith({
    String? id,
    int? targetKcal,
    int? carbsG,
    int? proteinG,
    int? fatG,
    List<MealItem>? meals,
    String? goalNote,
    int? planKcal,
    int? planCarbsG,
    int? planProteinG,
    int? planFatG,
    double? bmr,
    double? tdee,
    String? sourceSheetName,
  }) {
    return MealPlan(
      id: id ?? this.id,
      targetKcal: targetKcal ?? this.targetKcal,
      carbsG: carbsG ?? this.carbsG,
      proteinG: proteinG ?? this.proteinG,
      fatG: fatG ?? this.fatG,
      meals: meals ?? this.meals,
      goalNote: goalNote ?? this.goalNote,
      planKcal: planKcal ?? this.planKcal,
      planCarbsG: planCarbsG ?? this.planCarbsG,
      planProteinG: planProteinG ?? this.planProteinG,
      planFatG: planFatG ?? this.planFatG,
      bmr: bmr ?? this.bmr,
      tdee: tdee ?? this.tdee,
      sourceSheetName: sourceSheetName ?? this.sourceSheetName,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'targetKcal': targetKcal,
      'carbsG': carbsG,
      'proteinG': proteinG,
      'fatG': fatG,
      'meals': meals.map((m) => m.toMap()).toList(),
      if (goalNote != null) 'goalNote': goalNote,
      if (planKcal != null) 'planKcal': planKcal,
      if (planCarbsG != null) 'planCarbsG': planCarbsG,
      if (planProteinG != null) 'planProteinG': planProteinG,
      if (planFatG != null) 'planFatG': planFatG,
      if (bmr != null) 'bmr': bmr,
      if (tdee != null) 'tdee': tdee,
      if (sourceSheetName != null) 'sourceSheetName': sourceSheetName,
    };
  }

  factory MealPlan.fromMap(String id, Map<String, dynamic> data) {
    final rawMeals = (data['meals'] as List<dynamic>?) ?? [];
    return MealPlan(
      id: id,
      targetKcal: (data['targetKcal'] as num?)?.toInt() ?? 2000,
      carbsG: (data['carbsG'] as num?)?.toInt() ?? 250,
      proteinG: (data['proteinG'] as num?)?.toInt() ?? 150,
      fatG: (data['fatG'] as num?)?.toInt() ?? 60,
      meals: rawMeals
          .whereType<Map>()
          .map((m) => MealItem.fromMap(Map<String, dynamic>.from(m)))
          .toList(),
      goalNote: data['goalNote'] as String?,
      planKcal: (data['planKcal'] as num?)?.toInt(),
      planCarbsG: (data['planCarbsG'] as num?)?.toInt(),
      planProteinG: (data['planProteinG'] as num?)?.toInt(),
      planFatG: (data['planFatG'] as num?)?.toInt(),
      bmr: (data['bmr'] as num?)?.toDouble(),
      tdee: (data['tdee'] as num?)?.toDouble(),
      sourceSheetName: data['sourceSheetName'] as String?,
    );
  }

  factory MealPlan.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return MealPlan.fromMap(doc.id, data);
  }
}
