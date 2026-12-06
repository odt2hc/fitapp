import 'package:cloud_firestore/cloud_firestore.dart';
import 'biometrics.dart';
import 'client.dart';
import 'meal_plan.dart';
import 'workout_exercise.dart';
import 'workout_session.dart';

/// Hồ sơ học viên đầy đủ (Thông tin, Giáo án, InBody, Dinh dưỡng) được đóng gói ở chế độ CHỈ XEM.
class SharedProfileBundle {
  final String shareCode;
  final String clientId;
  final String ownerPtId;
  final String ownerName;
  final bool isActive;
  final DateTime createdAt;
  final DateTime updatedAt;
  final Client client;
  final List<WorkoutSession> sessions;
  final List<Biometrics> biometrics;
  final MealPlan? mealPlan;
  final int totalOriginalSessions;

  const SharedProfileBundle({
    required this.shareCode,
    required this.clientId,
    required this.ownerPtId,
    required this.ownerName,
    required this.isActive,
    required this.createdAt,
    required this.updatedAt,
    required this.client,
    required this.sessions,
    required this.biometrics,
    this.mealPlan,
    required this.totalOriginalSessions,
  });

  String get shareUrl => 'https://fitapp-pt.web.app/?share=$shareCode';

  /// Đóng gói để lưu vào `shared_profiles/{shareCode}` trên Firestore.
  /// Ẩn số điện thoại cá nhân và giới hạn tối đa 60 buổi gần nhất để giữ kích thước gọn nhẹ.
  Map<String, dynamic> toFirestoreMap() {
    final sortedSessions = List<WorkoutSession>.from(sessions)
      ..sort((a, b) {
        final w = a.weekNumber.compareTo(b.weekNumber);
        return w != 0 ? w : a.sessionNumber.compareTo(b.sessionNumber);
      });

    final cappedSessions = sortedSessions.length > 60
        ? sortedSessions.sublist(sortedSessions.length - 60)
        : sortedSessions;

    final sortedBio = List<Biometrics>.from(biometrics)
      ..sort((a, b) => b.date.compareTo(a.date));

    final sanitizedClientMap = client.toMap()..['phone'] = null;

    return {
      'shareCode': shareCode,
      'clientId': clientId,
      'ownerPtId': ownerPtId,
      'ownerName': ownerName,
      'isActive': isActive,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
      'totalOriginalSessions': sortedSessions.length,
      'client': sanitizedClientMap,
      'sessions': cappedSessions.map((s) {
        final m = s.toMap();
        m['id'] = s.id;
        return m;
      }).toList(),
      'biometrics': sortedBio.map((b) {
        final m = b.toMap();
        m['id'] = b.id;
        if (b.inBodyImageUrl != null) {
          m['inBodyImageUrl'] = b.inBodyImageUrl;
        }
        return m;
      }).toList(),
      if (mealPlan != null)
        'mealPlan': {
          ...mealPlan!.toMap(),
          'id': mealPlan!.id,
        },
    };
  }

  factory SharedProfileBundle.fromMap(Map<String, dynamic> data, {String? id}) {
    final code = (id ?? data['shareCode'] ?? '').toString().toUpperCase().trim();
    final clientMap = Map<String, dynamic>.from((data['client'] as Map?) ?? {});
    final clientId = (data['clientId'] ?? clientMap['id'] ?? '').toString();

    final parsedClient = _clientFromMap(clientId, clientMap);

    final rawSessions = (data['sessions'] as List<dynamic>?) ?? const [];
    final parsedSessions = rawSessions
        .whereType<Map>()
        .map((m) => _sessionFromMap(Map<String, dynamic>.from(m)))
        .toList()
      ..sort((a, b) {
        final w = a.weekNumber.compareTo(b.weekNumber);
        return w != 0 ? w : a.sessionNumber.compareTo(b.sessionNumber);
      });

    final rawBio = (data['biometrics'] as List<dynamic>?) ?? const [];
    final parsedBio = rawBio
        .whereType<Map>()
        .map((m) => _biometricsFromMap(Map<String, dynamic>.from(m)))
        .toList()
      ..sort((a, b) => b.date.compareTo(a.date));

    MealPlan? parsedMealPlan;
    if (data['mealPlan'] is Map) {
      final mealMap = Map<String, dynamic>.from(data['mealPlan'] as Map);
      parsedMealPlan = MealPlan.fromMap(
        (mealMap['id'] ?? 'default_plan').toString(),
        mealMap,
      );
    }

    return SharedProfileBundle(
      shareCode: code,
      clientId: clientId,
      ownerPtId: (data['ownerPtId'] ?? parsedClient.ptId).toString(),
      ownerName: (data['ownerName'] ?? 'Huấn luyện viên PT').toString(),
      isActive: data['isActive'] != false,
      createdAt: _parseDate(data['createdAt']) ?? DateTime.now(),
      updatedAt: _parseDate(data['updatedAt']) ?? DateTime.now(),
      client: parsedClient,
      sessions: parsedSessions,
      biometrics: parsedBio,
      mealPlan: parsedMealPlan,
      totalOriginalSessions:
          (data['totalOriginalSessions'] as num?)?.toInt() ?? parsedSessions.length,
    );
  }

  factory SharedProfileBundle.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return SharedProfileBundle.fromMap(data, id: doc.id);
  }

  static DateTime? _parseDate(dynamic val) {
    if (val == null) return null;
    if (val is Timestamp) return val.toDate();
    if (val is DateTime) return val;
    if (val is int) return DateTime.fromMillisecondsSinceEpoch(val);
    if (val is String) return DateTime.tryParse(val);
    return null;
  }

  static Client _clientFromMap(String id, Map<String, dynamic> data) {
    return Client(
      id: id,
      ptId: (data['ptId'] ?? '').toString(),
      fullName: (data['fullName'] ?? 'Học viên FitApp').toString(),
      gender: (data['gender'] ?? 'Nam').toString(),
      birthYear: (data['birthYear'] as num?)?.toInt() ?? 2000,
      height: (data['height'] as num?)?.toDouble() ?? 170.0,
      weight: (data['weight'] as num?)?.toDouble(),
      primaryGoal: (data['primaryGoal'] ?? 'Tăng sức mạnh').toString(),
      startDate: _parseDate(data['startDate']) ?? DateTime.now(),
      endDate:
          _parseDate(data['endDate']) ?? DateTime.now().add(const Duration(days: 60)),
      phone: null, // Luôn ẩn số điện thoại khi xem bản chia sẻ
      notes: data['notes'] as String?,
      status: (data['status'] ?? 'active').toString(),
      cycleNumber: (data['cycleNumber'] as num?)?.toInt() ?? 1,
      finishedDate: _parseDate(data['finishedDate']),
    );
  }

  static WorkoutSession _sessionFromMap(Map<String, dynamic> data) {
    final rawExercises = (data['exercises'] as List<dynamic>?) ?? const [];
    final rawCounts = (data['muscleVolumeCount'] as Map?) ?? const {};
    return WorkoutSession(
      id: (data['id'] ?? '').toString(),
      weekNumber: (data['weekNumber'] as num?)?.toInt() ?? 1,
      sessionNumber: (data['sessionNumber'] as num?)?.toInt() ?? 1,
      dayOfWeek: (data['dayOfWeek'] ?? 'T2').toString(),
      status: SessionStatus.fromString((data['status'] ?? 'pending').toString()),
      totalVolumeKg: (data['totalVolumeKg'] as num?)?.toDouble() ?? 0.0,
      muscleVolumeCount: rawCounts.map(
        (k, v) => MapEntry(k.toString(), (v as num?)?.toInt() ?? 0),
      ),
      coachNotes: (data['coachNotes'] ?? '').toString(),
      startTime: _parseDate(data['startTime']),
      endTime: _parseDate(data['endTime']),
      durationSeconds: (data['durationSeconds'] as num?)?.toInt() ?? 0,
      exercises: rawExercises
          .whereType<Map>()
          .map((e) => WorkoutExercise.fromMap(Map<String, dynamic>.from(e)))
          .toList(),
    );
  }

  static Biometrics _biometricsFromMap(Map<String, dynamic> data) {
    return Biometrics(
      id: (data['id'] ?? '').toString(),
      date: _parseDate(data['date']) ?? DateTime.now(),
      weight: (data['weight'] as num?)?.toDouble() ?? 0.0,
      bodyFatPct: (data['bodyFatPct'] as num?)?.toDouble(),
      visceralFatLevel: (data['visceralFatLevel'] as num?)?.toInt(),
      bmr: (data['bmr'] as num?)?.toDouble() ?? 0.0,
      tdee: (data['tdee'] as num?)?.toDouble() ?? 0.0,
      activityFactor: (data['activityFactor'] as num?)?.toDouble() ?? 1.55,
      skeletalMuscleMass: (data['skeletalMuscleMass'] as num?)?.toDouble(),
      inBodyScore: (data['inBodyScore'] as num?)?.toInt(),
      inBodyImageUrl: data['inBodyImageUrl'] as String?,
      note: data['note'] as String?,
    );
  }
}

/// Mục lưu nhanh hồ sơ được chia sẻ trên thiết bị của người nhận.
class SavedSharedProfileRef {
  final String shareCode;
  final String clientName;
  final String ownerName;
  final String primaryGoal;
  final DateTime savedAt;

  const SavedSharedProfileRef({
    required this.shareCode,
    required this.clientName,
    required this.ownerName,
    required this.primaryGoal,
    required this.savedAt,
  });

  Map<String, dynamic> toJson() {
    return {
      'shareCode': shareCode,
      'clientName': clientName,
      'ownerName': ownerName,
      'primaryGoal': primaryGoal,
      'savedAt': savedAt.toIso8601String(),
    };
  }

  factory SavedSharedProfileRef.fromJson(Map<String, dynamic> json) {
    return SavedSharedProfileRef(
      shareCode: (json['shareCode'] ?? '').toString(),
      clientName: (json['clientName'] ?? 'Học viên').toString(),
      ownerName: (json['ownerName'] ?? 'PT FitApp').toString(),
      primaryGoal: (json['primaryGoal'] ?? 'Tăng sức mạnh').toString(),
      savedAt: DateTime.tryParse((json['savedAt'] ?? '').toString()) ?? DateTime.now(),
    );
  }
}
