import 'package:cloud_firestore/cloud_firestore.dart';

class Client {
  final String id;
  final String ptId;
  final String fullName;
  final String gender; // "Nam" | "Nữ"
  final int birthYear;
  final double height; // cm
  final double? weight; // kg
  final String primaryGoal; // "Tăng cân" | "Giảm mỡ" | "Tăng sức mạnh"
  final DateTime startDate;
  final DateTime endDate;
  final String? phone;
  final String? notes;
  final String status; // 'active' | 'finished'
  final int cycleNumber; // Chu kỳ tập: 1, 2, 3...
  final DateTime? finishedDate;

  Client({
    required this.id,
    required this.ptId,
    required this.fullName,
    required this.gender,
    required this.birthYear,
    required this.height,
    this.weight,
    required this.primaryGoal,
    required this.startDate,
    required this.endDate,
    this.phone,
    this.notes,
    this.status = 'active',
    this.cycleNumber = 1,
    this.finishedDate,
  });

  int get age => DateTime.now().year - birthYear;
  bool get isMale => gender.trim().toLowerCase() == 'nam';
  bool get isFinished => status == 'finished';

  Map<String, dynamic> toMap() {
    return {
      'ptId': ptId,
      'fullName': fullName,
      'gender': gender,
      'birthYear': birthYear,
      'height': height,
      if (weight != null) 'weight': weight,
      'primaryGoal': primaryGoal,
      'startDate': Timestamp.fromDate(startDate),
      'endDate': Timestamp.fromDate(endDate),
      'phone': phone,
      'notes': notes,
      'status': status,
      'cycleNumber': cycleNumber,
      if (finishedDate != null) 'finishedDate': Timestamp.fromDate(finishedDate!),
    };
  }

  factory Client.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return Client(
      id: doc.id,
      ptId: data['ptId'] ?? '',
      fullName: data['fullName'] ?? '',
      gender: data['gender'] ?? 'Nam',
      birthYear: (data['birthYear'] as num?)?.toInt() ?? 2000,
      height: (data['height'] as num?)?.toDouble() ?? 170.0,
      weight: (data['weight'] as num?)?.toDouble(),
      primaryGoal: data['primaryGoal'] ?? 'Tăng sức mạnh',
      startDate: (data['startDate'] as Timestamp?)?.toDate() ?? DateTime.now(),
      endDate: (data['endDate'] as Timestamp?)?.toDate() ?? DateTime.now().add(const Duration(days: 60)),
      phone: data['phone'],
      notes: data['notes'],
      status: data['status'] ?? 'active',
      cycleNumber: (data['cycleNumber'] as num?)?.toInt() ?? 1,
      finishedDate: (data['finishedDate'] as Timestamp?)?.toDate(),
    );
  }

  Client copyWith({
    String? id,
    String? ptId,
    String? fullName,
    String? gender,
    int? birthYear,
    double? height,
    double? weight,
    String? primaryGoal,
    DateTime? startDate,
    DateTime? endDate,
    String? phone,
    String? notes,
    String? status,
    int? cycleNumber,
    DateTime? finishedDate,
  }) {
    return Client(
      id: id ?? this.id,
      ptId: ptId ?? this.ptId,
      fullName: fullName ?? this.fullName,
      gender: gender ?? this.gender,
      birthYear: birthYear ?? this.birthYear,
      height: height ?? this.height,
      weight: weight ?? this.weight,
      primaryGoal: primaryGoal ?? this.primaryGoal,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      phone: phone ?? this.phone,
      notes: notes ?? this.notes,
      status: status ?? this.status,
      cycleNumber: cycleNumber ?? this.cycleNumber,
      finishedDate: finishedDate ?? this.finishedDate,
    );
  }
}
